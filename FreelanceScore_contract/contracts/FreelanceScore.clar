;; FreelanceScore - Freelancer Reputation Contract
;; Tracks delivery reliability, quality ratings, and client satisfaction
;; Features escrow-based score attestation and dispute mechanics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-rating (err u105))
(define-constant err-job-not-active (err u106))
(define-constant err-job-completed (err u107))
(define-constant err-insufficient-funds (err u108))
(define-constant err-dispute-exists (err u109))
(define-constant err-no-dispute (err u110))
(define-constant err-invalid-status (err u111))

;; Job status constants
(define-constant status-active u1)
(define-constant status-completed u2)
(define-constant status-disputed u3)
(define-constant status-cancelled u4)

;; Dispute resolution constants
(define-constant resolution-client-favor u1)
(define-constant resolution-freelancer-favor u2)
(define-constant resolution-split u3)

;; Data Variables
(define-data-var platform-fee-percent uint u2) ;; 2% platform fee
(define-data-var min-escrow-amount uint u1000000) ;; 1 STX minimum

;; Data Maps

;; Freelancer profiles with reputation scores
(define-map freelancer-profiles
    principal
    {
        total-jobs: uint,
        completed-jobs: uint,
        cancelled-jobs: uint,
        total-earned: uint,
        average-rating: uint, ;; scaled by 100 (e.g., 450 = 4.5 stars)
        on-time-delivery-rate: uint, ;; percentage scaled by 100
        dispute-count: uint,
        joined-at: uint
    }
)

;; Client profiles
(define-map client-profiles
    principal
    {
        total-jobs-posted: uint,
        total-spent: uint,
        disputes-filed: uint,
        joined-at: uint
    }
)

;; Job escrow details
(define-map jobs
    uint ;; job-id
    {
        client: principal,
        freelancer: principal,
        amount: uint,
        deadline: uint,
        status: uint,
        created-at: uint,
        completed-at: (optional uint),
        quality-rating: (optional uint), ;; 1-5 stars scaled by 100
        delivery-rating: (optional uint), ;; 1-5 stars scaled by 100
        satisfaction-rating: (optional uint) ;; 1-5 stars scaled by 100
    }
)

;; Dispute records
(define-map disputes
    uint ;; job-id
    {
        filed-by: principal,
        reason: (string-ascii 256),
        filed-at: uint,
        resolution: (optional uint),
        resolved-at: (optional uint),
        resolver: (optional principal)
    }
)

;; Job counter
(define-data-var job-nonce uint u0)

;; Private Functions

;; Calculate platform fee
(define-private (calculate-fee (amount uint))
    (/ (* amount (var-get platform-fee-percent)) u100)
)

;; Update freelancer rating after job completion
(define-private (update-freelancer-rating (freelancer principal) (quality uint) (delivery uint) (satisfaction uint))
    (match (map-get? freelancer-profiles freelancer)
        profile
            (let
                (
                    (completed (get completed-jobs profile))
                    (old-rating (get average-rating profile))
                    (new-rating-raw (+ quality delivery satisfaction))
                    (new-rating-avg (/ new-rating-raw u3))
                    (combined-rating (if (is-eq old-rating u0)
                        new-rating-avg
                        (/ (+ (* old-rating completed) new-rating-avg) (+ completed u1))))
                )
                (map-set freelancer-profiles freelancer
                    (merge profile {
                        average-rating: combined-rating
                    })
                )
            )
        true ;; Profile doesn't exist, skip rating update
    )
)

;; Public Functions

;; Initialize freelancer profile
(define-public (register-freelancer)
    (let ((existing (map-get? freelancer-profiles tx-sender)))
        (if (is-some existing)
            err-already-exists
            (ok (map-set freelancer-profiles tx-sender {
                total-jobs: u0,
                completed-jobs: u0,
                cancelled-jobs: u0,
                total-earned: u0,
                average-rating: u0,
                on-time-delivery-rate: u0,
                dispute-count: u0,
                joined-at: stacks-block-height
            }))
        )
    )
)

;; Initialize client profile
(define-public (register-client)
    (let ((existing (map-get? client-profiles tx-sender)))
        (if (is-some existing)
            err-already-exists
            (ok (map-set client-profiles tx-sender {
                total-jobs-posted: u0,
                total-spent: u0,
                disputes-filed: u0,
                joined-at: stacks-block-height
            }))
        )
    )
)

;; Create a job with escrow
(define-public (create-job (freelancer principal) (amount uint) (deadline uint))
    (let
        (
            (job-id (+ (var-get job-nonce) u1))
            (current-height stacks-block-height)
            (client-profile (default-to
                {
                    total-jobs-posted: u0,
                    total-spent: u0,
                    disputes-filed: u0,
                    joined-at: u0
                }
                (map-get? client-profiles tx-sender)))
        )
        (asserts! (>= amount (var-get min-escrow-amount)) err-invalid-amount)
        (asserts! (> deadline current-height) err-invalid-amount)

        ;; Transfer funds to contract escrow
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Create job record
        (map-set jobs job-id {
            client: tx-sender,
            freelancer: freelancer,
            amount: amount,
            deadline: deadline,
            status: status-active,
            created-at: current-height,
            completed-at: none,
            quality-rating: none,
            delivery-rating: none,
            satisfaction-rating: none
        })

        ;; Update client profile
        (map-set client-profiles tx-sender
            (merge client-profile {
                total-jobs-posted: (+ (get total-jobs-posted client-profile) u1)
            })
        )

        ;; Update freelancer total jobs
        (match (map-get? freelancer-profiles freelancer)
            profile (map-set freelancer-profiles freelancer
                (merge profile {
                    total-jobs: (+ (get total-jobs profile) u1)
                }))
            true ;; Freelancer not registered yet, that's ok
        )

        (var-set job-nonce job-id)
        (ok job-id)
    )
)

;; Complete job and release escrow with ratings
(define-public (complete-job (job-id uint) (quality-rating uint) (delivery-rating uint) (satisfaction-rating uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (client (get client job))
            (freelancer (get freelancer job))
            (amount (get amount job))
            (fee (calculate-fee amount))
            (freelancer-payment (- amount fee))
            (current-height stacks-block-height)
            (freelancer-profile (default-to
                {
                    total-jobs: u1,
                    completed-jobs: u0,
                    cancelled-jobs: u0,
                    total-earned: u0,
                    average-rating: u0,
                    on-time-delivery-rate: u0,
                    dispute-count: u0,
                    joined-at: u0
                }
                (map-get? freelancer-profiles freelancer)))
            (client-profile (unwrap! (map-get? client-profiles client) err-not-found))
            (on-time (if (<= current-height (get deadline job)) u1 u0))
            (completed-count (get completed-jobs freelancer-profile))
            (new-on-time-rate (if (is-eq completed-count u0)
                (if (is-eq on-time u1) u10000 u0)
                (/ (+ (* (get on-time-delivery-rate freelancer-profile) completed-count)
                      (* on-time u10000))
                   (+ completed-count u1))))
        )
        ;; Validate caller is client
        (asserts! (is-eq tx-sender client) err-unauthorized)

        ;; Validate job status
        (asserts! (is-eq (get status job) status-active) err-job-not-active)

        ;; Validate ratings (1-5 stars, scaled by 100)
        (asserts! (and (>= quality-rating u100) (<= quality-rating u500)) err-invalid-rating)
        (asserts! (and (>= delivery-rating u100) (<= delivery-rating u500)) err-invalid-rating)
        (asserts! (and (>= satisfaction-rating u100) (<= satisfaction-rating u500)) err-invalid-rating)

        ;; Transfer payment to freelancer
        (try! (as-contract (stx-transfer? freelancer-payment tx-sender freelancer)))

        ;; Transfer fee to contract owner
        (try! (as-contract (stx-transfer? fee tx-sender contract-owner)))

        ;; Update job status
        (map-set jobs job-id
            (merge job {
                status: status-completed,
                completed-at: (some stacks-block-height),
                quality-rating: (some quality-rating),
                delivery-rating: (some delivery-rating),
                satisfaction-rating: (some satisfaction-rating)
            })
        )

        ;; Update freelancer profile
        (map-set freelancer-profiles freelancer
            (merge freelancer-profile {
                completed-jobs: (+ (get completed-jobs freelancer-profile) u1),
                total-earned: (+ (get total-earned freelancer-profile) freelancer-payment),
                on-time-delivery-rate: new-on-time-rate
            })
        )

        ;; Update client profile
        (map-set client-profiles client
            (merge client-profile {
                total-spent: (+ (get total-spent client-profile) amount)
            })
        )

        ;; Update freelancer rating
        (update-freelancer-rating freelancer quality-rating delivery-rating satisfaction-rating)

        (ok true)
    )
)

;; File a dispute
(define-public (file-dispute (job-id uint) (reason (string-ascii 256)))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (client (get client job))
            (freelancer (get freelancer job))
        )
        ;; Verify caller is either client or freelancer
        (asserts! (or (is-eq tx-sender client) (is-eq tx-sender freelancer)) err-unauthorized)

        ;; Verify job is active
        (asserts! (is-eq (get status job) status-active) err-job-not-active)

        ;; Verify no existing dispute
        (asserts! (is-none (map-get? disputes job-id)) err-dispute-exists)

        ;; Create dispute record
        (map-set disputes job-id {
            filed-by: tx-sender,
            reason: reason,
            filed-at: stacks-block-height,
            resolution: none,
            resolved-at: none,
            resolver: none
        })

        ;; Update job status
        (map-set jobs job-id
            (merge job { status: status-disputed })
        )

        ;; Update profile dispute counts
        (if (is-eq tx-sender client)
            (match (map-get? client-profiles client)
                profile (map-set client-profiles client
                    (merge profile {
                        disputes-filed: (+ (get disputes-filed profile) u1)
                    }))
                false
            )
            (match (map-get? freelancer-profiles freelancer)
                profile (map-set freelancer-profiles freelancer
                    (merge profile {
                        dispute-count: (+ (get dispute-count profile) u1)
                    }))
                false
            )
        )

        (ok true)
    )
)

;; Resolve dispute (contract owner only)
(define-public (resolve-dispute (job-id uint) (resolution-type uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (dispute (unwrap! (map-get? disputes job-id) err-no-dispute))
            (client (get client job))
            (freelancer (get freelancer job))
            (amount (get amount job))
            (fee (calculate-fee amount))
        )
        ;; Only contract owner can resolve
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        ;; Verify job is disputed
        (asserts! (is-eq (get status job) status-disputed) err-invalid-status)

        ;; Validate resolution type
        (asserts! (or (is-eq resolution-type resolution-client-favor)
                     (or (is-eq resolution-type resolution-freelancer-favor)
                         (is-eq resolution-type resolution-split)))
                 err-invalid-status)

        ;; Execute resolution based on type
        (if (is-eq resolution-type resolution-client-favor)
            ;; Refund client (minus fee)
            (try! (as-contract (stx-transfer? (- amount fee) tx-sender client)))
            (if (is-eq resolution-type resolution-freelancer-favor)
                ;; Pay freelancer (minus fee)
                (try! (as-contract (stx-transfer? (- amount fee) tx-sender freelancer)))
                ;; Split payment (each gets half minus proportional fee)
                (let
                    (
                        (half-amount (/ amount u2))
                        (half-fee (/ fee u2))
                    )
                    (try! (as-contract (stx-transfer? (- half-amount half-fee) tx-sender client)))
                    (try! (as-contract (stx-transfer? (- half-amount half-fee) tx-sender freelancer)))
                )
            )
        )

        ;; Transfer fee to contract owner
        (try! (as-contract (stx-transfer? fee tx-sender contract-owner)))

        ;; Update dispute record
        (map-set disputes job-id
            (merge dispute {
                resolution: (some resolution-type),
                resolved-at: (some stacks-block-height),
                resolver: (some tx-sender)
            })
        )

        ;; Update job status
        (map-set jobs job-id
            (merge job { status: status-completed })
        )

        (ok true)
    )
)

;; Cancel job (before completion, only by client)
(define-public (cancel-job (job-id uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (client (get client job))
            (freelancer (get freelancer job))
            (amount (get amount job))
            (fee (calculate-fee amount))
            (refund (- amount fee))
            (freelancer-profile (unwrap! (map-get? freelancer-profiles freelancer) err-not-found))
        )
        ;; Verify caller is client
        (asserts! (is-eq tx-sender client) err-unauthorized)

        ;; Verify job is active
        (asserts! (is-eq (get status job) status-active) err-job-not-active)

        ;; Refund client (minus cancellation fee)
        (try! (as-contract (stx-transfer? refund tx-sender client)))

        ;; Transfer fee to contract owner
        (try! (as-contract (stx-transfer? fee tx-sender contract-owner)))

        ;; Update job status
        (map-set jobs job-id
            (merge job { status: status-cancelled })
        )

        ;; Update freelancer profile
        (map-set freelancer-profiles freelancer
            (merge freelancer-profile {
                cancelled-jobs: (+ (get cancelled-jobs freelancer-profile) u1)
            })
        )

        (ok true)
    )
)

;; Read-Only Functions

;; Get freelancer profile
(define-read-only (get-freelancer-profile (freelancer principal))
    (ok (map-get? freelancer-profiles freelancer))
)

;; Get client profile
(define-read-only (get-client-profile (client principal))
    (ok (map-get? client-profiles client))
)

;; Get job details
(define-read-only (get-job (job-id uint))
    (ok (map-get? jobs job-id))
)

;; Get dispute details
(define-read-only (get-dispute (job-id uint))
    (ok (map-get? disputes job-id))
)

;; Get freelancer reputation score (0-100 scale)
(define-read-only (get-reputation-score (freelancer principal))
    (match (map-get? freelancer-profiles freelancer)
        profile
            (let
                (
                    (avg-rating (get average-rating profile))
                    (on-time-rate (get on-time-delivery-rate profile))
                    (completed (get completed-jobs profile))
                    (total (get total-jobs profile))
                    (dispute-count-val (get dispute-count profile))
                    ;; Rating component (0-50 points): average rating / 5 * 50
                    (rating-score (/ (* avg-rating u50) u500))
                    ;; On-time delivery component (0-30 points)
                    (delivery-score (/ (* on-time-rate u30) u10000))
                    ;; Completion rate component (0-15 points)
                    (completion-rate (if (> total u0) (/ (* completed u10000) total) u0))
                    (completion-score (/ (* completion-rate u15) u10000))
                    ;; Dispute penalty (0-5 points deducted)
                    (dispute-penalty (if (> dispute-count-val u5) u5 dispute-count-val))
                    (total-score (if (>= (+ rating-score delivery-score completion-score) dispute-penalty)
                        (- (+ rating-score delivery-score completion-score) dispute-penalty)
                        u0))
                )
                (ok total-score)
            )
        (ok u0)
    )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    (ok {
        job-count: (var-get job-nonce),
        platform-fee: (var-get platform-fee-percent),
        min-escrow: (var-get min-escrow-amount)
    })
)

;; Admin function to update platform fee (owner only)
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u10) err-invalid-amount) ;; Max 10% fee
        (ok (var-set platform-fee-percent new-fee))
    )
)

;; Admin function to update minimum escrow (owner only)
(define-public (set-min-escrow (new-min uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set min-escrow-amount new-min))
    )
)
