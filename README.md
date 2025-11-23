# FreelanceScore

A comprehensive freelancer reputation smart contract for the Stacks blockchain that tracks delivery reliability, quality ratings, and client satisfaction with escrow-based score attestation and dispute resolution mechanics.

## Overview

FreelanceScore is a decentralized reputation system designed to create trust and transparency in freelance work relationships. The contract manages job escrows, tracks freelancer performance metrics, handles client feedback, and provides dispute resolution mechanisms. All transactions are secured on the Stacks blockchain, ensuring immutability and transparency of reputation data.

## Features

### Core Functionality

- **Escrow Management**: Secure STX-based escrow system for job payments
- **Reputation Tracking**: Comprehensive freelancer reputation scoring based on multiple metrics
- **Multi-dimensional Ratings**: Three-factor rating system (quality, delivery, satisfaction)
- **Dispute Resolution**: Built-in dispute filing and resolution mechanisms
- **Profile Management**: Separate profiles for freelancers and clients
- **On-chain Verification**: All reputation data and transactions are verifiable on-chain

### Reputation Metrics

The contract tracks the following metrics for freelancers:

- **Total Jobs**: Complete job history
- **Completed Jobs**: Successfully finished projects
- **Cancelled Jobs**: Projects cancelled by clients
- **Total Earned**: Cumulative earnings in STX
- **Average Rating**: Composite rating from quality, delivery, and satisfaction scores
- **On-time Delivery Rate**: Percentage of jobs delivered before deadline
- **Dispute Count**: Number of disputes filed
- **Reputation Score**: Calculated score (0-100) based on weighted performance metrics

### Client Metrics

- **Total Jobs Posted**: Number of jobs created
- **Total Spent**: Cumulative amount spent on freelance work
- **Disputes Filed**: Number of disputes initiated
- **Account Age**: Registration timestamp

## Technical Specifications

### Blockchain

- **Platform**: Stacks Blockchain
- **Language**: Clarity (Version 3)
- **Epoch**: Latest

### Contract Details

- **Platform Fee**: 2% (configurable by contract owner, max 10%)
- **Minimum Escrow**: 1,000,000 micro-STX (1 STX)
- **Rating Scale**: 100-500 (representing 1.0-5.0 stars)
- **Reputation Score**: 0-100 scale

### Reputation Score Calculation

The reputation score is calculated using the following weighted components:

- **Rating Component** (0-50 points): Based on average of quality, delivery, and satisfaction ratings
- **On-time Delivery** (0-30 points): Percentage of jobs delivered before deadline
- **Completion Rate** (0-15 points): Ratio of completed jobs to total jobs
- **Dispute Penalty** (0-5 points deducted): Reduces score based on number of disputes

### Job Status Types

- `status-active` (1): Job is currently active
- `status-completed` (2): Job has been completed successfully
- `status-disputed` (3): Job is under dispute
- `status-cancelled` (4): Job was cancelled by client

### Dispute Resolution Types

- `resolution-client-favor` (1): Funds returned to client
- `resolution-freelancer-favor` (2): Funds paid to freelancer
- `resolution-split` (3): Funds split equally between parties

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (latest version)
- [Node.js](https://nodejs.org/) (v18 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd FreelanceScore
```

2. Navigate to the contract directory:
```bash
cd FreelanceScore_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Check contract with Clarinet:
```bash
clarinet check
```

## Usage Examples

### Register as a Freelancer

```clarity
(contract-call? .FreelanceScore register-freelancer)
```

### Register as a Client

```clarity
(contract-call? .FreelanceScore register-client)
```

### Create a Job with Escrow

```clarity
;; Create a job with 10 STX payment, deadline at block 1000
(contract-call? .FreelanceScore create-job
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; freelancer address
  u10000000  ;; 10 STX (in micro-STX)
  u1000      ;; deadline block height
)
```

### Complete a Job with Ratings

```clarity
;; Complete job #1 with ratings (scale: 100-500)
(contract-call? .FreelanceScore complete-job
  u1      ;; job-id
  u450    ;; quality rating (4.5 stars)
  u500    ;; delivery rating (5.0 stars)
  u400    ;; satisfaction rating (4.0 stars)
)
```

### File a Dispute

```clarity
(contract-call? .FreelanceScore file-dispute
  u1                                    ;; job-id
  "Work not delivered as specified"    ;; reason
)
```

### Cancel a Job

```clarity
;; Client cancels job #1 (incurs platform fee)
(contract-call? .FreelanceScore cancel-job u1)
```

### Query Freelancer Profile

```clarity
(contract-call? .FreelanceScore get-freelancer-profile
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
)
```

### Query Reputation Score

```clarity
(contract-call? .FreelanceScore get-reputation-score
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
)
```

### Query Job Details

```clarity
(contract-call? .FreelanceScore get-job u1)
```

## Contract Functions Documentation

### Public Functions

#### User Registration

**`register-freelancer`**
- Initializes a freelancer profile
- Can only be called once per address
- Returns: `(response bool uint)`

**`register-client`**
- Initializes a client profile
- Can only be called once per address
- Returns: `(response bool uint)`

#### Job Management

**`create-job`**
- Creates a new job with escrow
- Parameters:
  - `freelancer` (principal): Freelancer's address
  - `amount` (uint): Payment amount in micro-STX
  - `deadline` (uint): Deadline block height
- Transfers funds to contract escrow
- Returns: `(response uint uint)` - job ID on success

**`complete-job`**
- Completes a job and releases escrow with ratings
- Parameters:
  - `job-id` (uint): Job identifier
  - `quality-rating` (uint): Quality score (100-500)
  - `delivery-rating` (uint): Delivery score (100-500)
  - `satisfaction-rating` (uint): Satisfaction score (100-500)
- Must be called by the client
- Updates freelancer reputation
- Transfers payment minus platform fee to freelancer
- Returns: `(response bool uint)`

**`cancel-job`**
- Cancels an active job
- Parameters:
  - `job-id` (uint): Job identifier
- Must be called by the client
- Refunds client minus cancellation fee
- Updates freelancer's cancelled job count
- Returns: `(response bool uint)`

#### Dispute Handling

**`file-dispute`**
- Files a dispute for an active job
- Parameters:
  - `job-id` (uint): Job identifier
  - `reason` (string-ascii 256): Dispute reason
- Can be called by either client or freelancer
- Changes job status to disputed
- Returns: `(response bool uint)`

**`resolve-dispute`**
- Resolves a dispute (contract owner only)
- Parameters:
  - `job-id` (uint): Job identifier
  - `resolution-type` (uint): Resolution type (1=client favor, 2=freelancer favor, 3=split)
- Distributes funds according to resolution type
- Platform fee still applies
- Returns: `(response bool uint)`

#### Admin Functions

**`set-platform-fee`**
- Updates platform fee percentage (owner only)
- Parameters:
  - `new-fee` (uint): New fee percentage (max 10)
- Returns: `(response bool uint)`

**`set-min-escrow`**
- Updates minimum escrow amount (owner only)
- Parameters:
  - `new-min` (uint): New minimum amount in micro-STX
- Returns: `(response bool uint)`

### Read-Only Functions

**`get-freelancer-profile`**
- Retrieves freelancer profile data
- Parameters: `freelancer` (principal)
- Returns: `(response (optional profile) uint)`

**`get-client-profile`**
- Retrieves client profile data
- Parameters: `client` (principal)
- Returns: `(response (optional profile) uint)`

**`get-job`**
- Retrieves job details
- Parameters: `job-id` (uint)
- Returns: `(response (optional job) uint)`

**`get-dispute`**
- Retrieves dispute details
- Parameters: `job-id` (uint)
- Returns: `(response (optional dispute) uint)`

**`get-reputation-score`**
- Calculates and returns reputation score (0-100)
- Parameters: `freelancer` (principal)
- Returns: `(response uint uint)`

**`get-platform-stats`**
- Retrieves platform statistics
- Returns: Job count, platform fee, minimum escrow
- Returns: `(response {job-count: uint, platform-fee: uint, min-escrow: uint} uint)`

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy .FreelanceScore
```

3. Test interactions in the console

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Review and audit contract thoroughly

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

**WARNING**: Always test thoroughly on testnet before mainnet deployment. Ensure adequate STX balance for deployment fees.

## Testing

### Run Test Suite

```bash
cd FreelanceScore_contract
npm test
```

### Run Tests with Coverage

```bash
npm run test:report
```

### Watch Mode for Development

```bash
npm run test:watch
```

Tests are written using Vitest and the Clarinet SDK. Test files should be placed in the `tests/` directory.

## Security Notes

### Security Considerations

1. **Escrow Safety**: All funds are held in contract escrow until job completion or dispute resolution
2. **Access Control**: Critical functions are protected with authorization checks
3. **Owner Privileges**: Contract owner can resolve disputes and adjust platform parameters
4. **Rating Integrity**: Ratings can only be submitted once per job by the client
5. **Dispute Protection**: Jobs can only have one active dispute at a time
6. **Fee Cap**: Platform fee is capped at maximum 10%

### Known Limitations

1. **Centralized Dispute Resolution**: Disputes are resolved by the contract owner, which introduces centralization
2. **No Milestone Support**: The contract doesn't support multi-milestone payments
3. **No Amendment**: Job terms cannot be modified after creation
4. **Single Rating**: Clients can only rate freelancers once per job (no revision)
5. **No Withdrawal**: Freelancers cannot withdraw from jobs they accepted

### Best Practices

1. **Verify Addresses**: Always verify freelancer/client addresses before creating jobs
2. **Reasonable Deadlines**: Set realistic deadline block heights
3. **Document Work**: Keep external records of work agreements and deliverables
4. **Fair Ratings**: Provide honest and fair ratings based on actual performance
5. **Clear Disputes**: Provide detailed dispute reasons for proper resolution

### Audit Recommendations

Before mainnet deployment, consider:

- Professional smart contract audit
- Extended testing period on testnet
- Community review of contract logic
- Comprehensive integration testing
- Gas cost optimization analysis

## Error Codes

- `u100` - Owner-only function called by non-owner
- `u101` - Resource not found
- `u102` - Unauthorized access
- `u103` - Resource already exists
- `u104` - Invalid amount
- `u105` - Invalid rating
- `u106` - Job not active
- `u107` - Job already completed
- `u108` - Insufficient funds
- `u109` - Dispute already exists
- `u110` - No dispute found
- `u111` - Invalid status

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with clear description

## License

This project is provided as-is for educational and commercial use. Review the LICENSE file for details.

## Support

For issues, questions, or contributions:

- Open an issue on the repository
- Review existing documentation
- Check Clarity language documentation: https://docs.stacks.co/clarity/

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language. Developed with Clarinet development tooling from Hiro Systems.
