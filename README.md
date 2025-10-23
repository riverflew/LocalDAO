# LocalDAO

A hyperlocal coordination protocol for residential communities built on the Stacks blockchain using Clarity smart contracts.

## Description

LocalDAO is a decentralized autonomous organization (DAO) contract designed specifically for managing residential communities. It enables community members to create and participate in local governance through proposal creation, weighted voting, and treasury management. The protocol facilitates transparent decision-making and resource allocation at the neighborhood level.

## Features

- **Community Management**: Create and manage residential communities with distinct treasuries and membership rosters
- **Membership System**: Join and leave communities with tracked reputation scores
- **Proposal Creation**: Submit governance proposals with customizable voting periods
- **Weighted Voting**: Vote on proposals with reputation-based vote weighting
- **Treasury Management**: Pool community funds and allocate resources through approved proposals
- **Reputation System**: Earn reputation through treasury contributions and community participation
- **Proposal Execution**: Automatically execute approved proposals after voting concludes
- **Access Control**: Role-based permissions for administrators and members
- **Transparent Governance**: All actions recorded immutably on the Stacks blockchain

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Name**: LocalDAO
- **Version**: 1.0.0

### Data Structures

**Communities**
- Name and description
- Admin address
- Member count
- Treasury balance (in microSTX)
- Creation timestamp

**Members**
- Join timestamp
- Active status
- Reputation score

**Proposals**
- Community association
- Proposer address
- Title and description
- Funding amount
- Recipient address (optional)
- Vote tallies (for/against)
- Start and end blocks
- Execution and cancellation status

**Votes**
- Vote direction (for/against)
- Block height timestamp

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development tool
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd LocalDAO
```

2. Navigate to the contract directory:
```bash
cd LocalDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract compiles:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating a Community

```clarity
(contract-call? .LocalDAO create-community
  "Sunset Heights HOA"
  u"Residential community for Sunset Heights neighborhood")
```

Returns the new community ID on success.

### Joining a Community

```clarity
(contract-call? .LocalDAO join-community u1)
```

### Creating a Proposal

```clarity
(contract-call? .LocalDAO create-proposal
  u1                                    ;; community-id
  "Repair Community Pool"               ;; title
  u"Fund repairs for the community swimming pool including resurfacing and equipment upgrades"  ;; description
  u5000000                              ;; amount in microSTX
  (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)  ;; recipient
  u144)                                 ;; voting-period in blocks (~1 day)
```

Returns the new proposal ID on success.

### Voting on a Proposal

```clarity
;; Vote in favor
(contract-call? .LocalDAO vote-on-proposal u1 true)

;; Vote against
(contract-call? .LocalDAO vote-on-proposal u1 false)
```

### Contributing to Treasury

```clarity
(contract-call? .LocalDAO contribute-to-treasury
  u1          ;; community-id
  u1000000)   ;; amount in microSTX (1 STX = 1,000,000 microSTX)
```

### Executing a Proposal

```clarity
(contract-call? .LocalDAO execute-proposal u1)
```

Can only be executed after the voting period ends and if the proposal passed.

### Querying Community Information

```clarity
;; Get community details
(contract-call? .LocalDAO get-community u1)

;; Get member information
(contract-call? .LocalDAO get-member u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get proposal details
(contract-call? .LocalDAO get-proposal u1)

;; Check if user is a member
(contract-call? .LocalDAO is-community-member u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Check if proposal is active
(contract-call? .LocalDAO is-proposal-active u1)
```

## Contract Functions Documentation

### Public Functions

#### create-community
```clarity
(create-community (name (string-ascii 100)) (description (string-utf8 500)))
```
Creates a new community with the caller as admin and first member.

**Parameters:**
- `name`: Community name (max 100 ASCII characters)
- `description`: Community description (max 500 UTF-8 characters)

**Returns:** `(ok uint)` with the new community ID

**Initial Values:**
- Admin: transaction sender
- Member count: 1
- Treasury: 0
- Creator reputation: 10

#### join-community
```clarity
(join-community (community-id uint))
```
Allows a user to join an existing community.

**Parameters:**
- `community-id`: ID of the community to join

**Returns:** `(ok true)` on success

**Effects:**
- Adds member with reputation score of 1
- Increments community member count

**Errors:**
- `ERR_NOT_FOUND`: Community does not exist
- `ERR_ALREADY_EXISTS`: Already a member

#### leave-community
```clarity
(leave-community (community-id uint))
```
Allows a member to leave a community (except the admin).

**Parameters:**
- `community-id`: ID of the community to leave

**Returns:** `(ok true)` on success

**Effects:**
- Marks member as inactive
- Decrements community member count

**Errors:**
- `ERR_NOT_FOUND`: Community does not exist
- `ERR_NOT_MEMBER`: Not a member of the community
- `ERR_UNAUTHORIZED`: Cannot leave if you are the admin

#### create-proposal
```clarity
(create-proposal
  (community-id uint)
  (title (string-ascii 100))
  (description (string-utf8 500))
  (amount uint)
  (recipient (optional principal))
  (voting-period uint))
```
Creates a new proposal for community voting.

**Parameters:**
- `community-id`: ID of the community
- `title`: Proposal title (max 100 ASCII characters)
- `description`: Proposal description (max 500 UTF-8 characters)
- `amount`: Amount in microSTX requested
- `recipient`: Optional recipient address for funds
- `voting-period`: Duration in blocks for voting

**Returns:** `(ok uint)` with the new proposal ID

**Requirements:**
- Caller must be an active community member
- Title must not be empty
- Voting period must be greater than 0

#### vote-on-proposal
```clarity
(vote-on-proposal (proposal-id uint) (vote-for bool))
```
Cast a vote on an active proposal. Votes are weighted by member reputation.

**Parameters:**
- `proposal-id`: ID of the proposal
- `vote-for`: `true` to vote in favor, `false` to vote against

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be an active member of the proposal's community
- Caller must not have already voted
- Proposal must be active (before end-block and not cancelled)

**Effects:**
- Records the vote
- Updates proposal vote counts weighted by voter's reputation

**Errors:**
- `ERR_NOT_FOUND`: Proposal does not exist
- `ERR_NOT_MEMBER`: Not an active member
- `ERR_ALREADY_VOTED`: Already voted on this proposal
- `ERR_PROPOSAL_ENDED`: Voting period has ended or proposal is cancelled

#### execute-proposal
```clarity
(execute-proposal (proposal-id uint))
```
Executes a proposal after voting ends if it passed. Can be called by anyone.

**Parameters:**
- `proposal-id`: ID of the proposal to execute

**Returns:** `(ok true)` on success

**Requirements:**
- Voting period must have ended
- Proposal must not already be executed or cancelled
- Proposal must have more votes for than against

**Errors:**
- `ERR_NOT_FOUND`: Proposal does not exist
- `ERR_PROPOSAL_ACTIVE`: Voting period has not ended
- `ERR_INVALID_PARAMS`: Already executed or cancelled
- `ERR_INSUFFICIENT_VOTES`: Did not receive enough votes to pass

#### cancel-proposal
```clarity
(cancel-proposal (proposal-id uint))
```
Cancels an active proposal. Only the proposer or community admin can cancel.

**Parameters:**
- `proposal-id`: ID of the proposal to cancel

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be the proposer or community admin
- Proposal must still be active (before end-block)
- Proposal must not be executed

**Errors:**
- `ERR_NOT_FOUND`: Proposal does not exist
- `ERR_UNAUTHORIZED`: Not the proposer or admin
- `ERR_PROPOSAL_ENDED`: Voting period has ended
- `ERR_INVALID_PARAMS`: Already executed

#### contribute-to-treasury
```clarity
(contribute-to-treasury (community-id uint) (amount uint))
```
Contribute STX to a community's treasury and earn reputation.

**Parameters:**
- `community-id`: ID of the community
- `amount`: Amount in microSTX to contribute

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be an active member
- Amount must be greater than 0

**Effects:**
- Transfers STX from caller to contract
- Updates community treasury balance
- Increases member reputation by 1

**Errors:**
- `ERR_NOT_FOUND`: Community does not exist
- `ERR_NOT_MEMBER`: Not an active member
- `ERR_INVALID_PARAMS`: Invalid amount

### Read-Only Functions

#### get-community
```clarity
(get-community (community-id uint))
```
Returns community details or `none` if not found.

#### get-member
```clarity
(get-member (community-id uint) (member principal))
```
Returns member details or `none` if not found.

#### get-proposal
```clarity
(get-proposal (proposal-id uint))
```
Returns proposal details or `none` if not found.

#### get-vote
```clarity
(get-vote (proposal-id uint) (voter principal))
```
Returns vote details or `none` if not found.

#### get-community-count
```clarity
(get-community-count)
```
Returns the total number of communities created.

#### get-proposal-count
```clarity
(get-proposal-count)
```
Returns the total number of proposals created.

#### is-community-member
```clarity
(is-community-member (community-id uint) (member principal))
```
Returns `(ok true)` if the address is an active member, `(ok false)` otherwise.

#### is-proposal-active
```clarity
(is-proposal-active (proposal-id uint))
```
Returns `(ok true)` if the proposal is active (not ended, executed, or cancelled).

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify the deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and configure mainnet settings in `settings/Mainnet.toml`

2. Ensure thorough testing on testnet before mainnet deployment

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

6. Verify the contract on the Stacks Explorer

### Post-Deployment

After deployment, note the contract identifier which will be in the format:
```
<deployer-address>.LocalDAO
```

This identifier is required for all contract interactions.

## Security Notes

### Access Control

- Community admins cannot leave their communities (prevents orphaned communities)
- Only proposers and community admins can cancel proposals
- Members must be active to vote or create proposals

### Vote Integrity

- Single vote per member per proposal (enforced by map constraint)
- Votes cannot be changed once cast
- Voting only allowed during the active proposal period
- Votes are weighted by member reputation to incentivize participation

### Treasury Security

- Treasury funds are held by the contract, not individuals
- STX transfers use the `stx-transfer?` built-in function
- All treasury contributions are recorded on-chain

### Known Limitations

1. **No Proposal Fund Distribution**: The current implementation marks proposals as executed but does not automatically transfer funds to recipients. This functionality needs to be implemented for production use.

2. **Admin Lock-In**: Community admins cannot transfer ownership or leave, which could be problematic for long-term governance.

3. **No Quorum Requirements**: Proposals pass with any number of votes as long as more members vote for than against. Consider implementing minimum participation requirements.

4. **Reputation Simplicity**: Reputation increases linearly with contributions. More sophisticated reputation mechanics may be beneficial.

5. **No Proposal Deposit**: There is no cost to create proposals, which could lead to spam. Consider requiring a deposit or minimum reputation.

6. **Fixed Vote Weights**: Reputation-based voting weights cannot be customized per community.

### Best Practices

- Always verify community IDs and proposal IDs before interacting
- Test all operations on testnet before using on mainnet
- Keep track of proposal end blocks to ensure timely voting
- Monitor community treasuries and proposal execution
- Regularly audit member reputation scores
- Consider implementing additional governance mechanisms for high-value decisions

### Audit Status

This contract has not been professionally audited. Use at your own risk. It is recommended to conduct a thorough security audit before deploying to mainnet with significant funds.

## Error Codes

- `u100` - `ERR_UNAUTHORIZED`: Caller does not have permission
- `u101` - `ERR_NOT_FOUND`: Resource not found
- `u102` - `ERR_ALREADY_EXISTS`: Resource already exists
- `u103` - `ERR_INVALID_PARAMS`: Invalid parameters provided
- `u104` - `ERR_NOT_MEMBER`: Not a member of the community
- `u105` - `ERR_ALREADY_VOTED`: Already voted on this proposal
- `u106` - `ERR_PROPOSAL_ENDED`: Proposal voting period has ended
- `u107` - `ERR_PROPOSAL_ACTIVE`: Proposal is still active
- `u108` - `ERR_INSUFFICIENT_VOTES`: Proposal did not receive enough votes

## Contributing

Contributions are welcome! Please ensure:

1. All changes are tested with Clarinet
2. Code follows Clarity best practices
3. Documentation is updated for new features
4. Security implications are considered and documented

## License

Please refer to the project license file for licensing information.

## Support

For issues, questions, or contributions, please open an issue in the project repository.
