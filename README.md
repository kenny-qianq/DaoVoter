# DaoVoter

A Clarity smart contract for minting DAO contribution tokens that quantify on-chain participation and governance power on the Stacks blockchain.

## Overview

DaoVoter is a comprehensive DAO governance system that tracks member contributions through a fungible token mechanism. Members earn tokens by participating in governance activities such as voting on proposals, creating proposals, and delegating voting power. The accumulated tokens directly represent a member's governance power within the DAO.

## Features

### Contribution Token System
- Fungible token (`dao-contribution-token`) that represents governance power
- Automatic token minting based on participation activities
- Token-weighted voting for proposals

### Membership Management
- Self-registration for new members with initial token allocation (100 tokens)
- Admin-controlled member addition
- Member activation/deactivation controls
- Comprehensive member statistics tracking (join date, proposals created, votes cast)

### Proposal System
- Create proposals with title and description
- Vote for or against proposals with token-weighted voting power
- Close proposals (by creator or admin)
- Query proposal results and status

### Delegation System
- Delegate voting power to other members
- Remove delegation at any time
- Track delegation relationships

### Multi-Admin Support
- Contract owner can add/remove administrators
- Admins can manage members and mint tokens
- Protected admin operations with access controls

### Reward Mechanism
| Activity | Token Reward |
|----------|-------------|
| Joining DAO | 100 tokens |
| Creating a proposal | 500 tokens |
| Voting on a proposal | 100 tokens |
| Delegating voting power | 50 tokens |

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Token Type**: Fungible Token (SIP-010 compatible)

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-NOT-MEMBER | Caller is not a registered member |
| u102 | ERR-ALREADY-MEMBER | Address is already registered as member |
| u103 | ERR-INVALID-AMOUNT | Invalid token amount specified |
| u104 | ERR-MEMBER-NOT-FOUND | Specified member does not exist |
| u105 | ERR-PROPOSAL-NOT-FOUND | Specified proposal does not exist |
| u106 | ERR-ALREADY-VOTED | Member has already voted on this proposal |
| u107 | ERR-PROPOSAL-CLOSED | Proposal is no longer active |
| u108 | ERR-INSUFFICIENT-TOKENS | Not enough tokens for operation |

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- Node.js (for running tests)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/DaoVoter.git
cd DaoVoter
```

2. Install dependencies:
```bash
cd DaoVoter_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

## Usage Examples

### Register as a Member

```clarity
;; Any address can register as a member
(contract-call? .DaoVoter register-member)
;; Returns: (ok true)
;; Effect: Registers caller, mints 100 initial tokens
```

### Create a Proposal

```clarity
;; Members can create proposals
(contract-call? .DaoVoter create-proposal
    "Increase Treasury Allocation"
    "Proposal to increase monthly treasury allocation for development grants from 1000 STX to 1500 STX"
)
;; Returns: (ok u1) - the proposal ID
;; Effect: Creates proposal, mints 500 reward tokens to creator
```

### Vote on a Proposal

```clarity
;; Vote in favor of proposal #1
(contract-call? .DaoVoter vote-on-proposal u1 true)

;; Vote against proposal #1
(contract-call? .DaoVoter vote-on-proposal u1 false)
;; Returns: (ok true)
;; Effect: Records vote weighted by voter's token balance, mints 100 reward tokens
```

### Delegate Voting Power

```clarity
;; Delegate voting power to another member
(contract-call? .DaoVoter delegate-to 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok true)
;; Effect: Sets delegation, mints 50 reward tokens
```

### Query Member Information

```clarity
;; Get member info
(contract-call? .DaoVoter get-member-info 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (some { joined-at: u123, proposals-created: u2, votes-cast: u5, is-active: true })

;; Get voting power (token balance)
(contract-call? .DaoVoter get-voting-power 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: u750
```

### Query Proposal Information

```clarity
;; Get proposal details
(contract-call? .DaoVoter get-proposal u1)
;; Returns proposal data structure

;; Get proposal result
(contract-call? .DaoVoter get-proposal-result u1)
;; Returns: (ok { votes-for: u1500, votes-against: u500, passed: true, is-active: false })
```

## Contract Functions Documentation

### Public Functions

#### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `add-admin` | `(new-admin principal)` | Add a new administrator (owner only) |
| `remove-admin` | `(admin principal)` | Remove an administrator (owner only) |
| `add-member` | `(new-member principal)` | Directly add a member (admin only) |
| `admin-mint-tokens` | `(recipient principal) (amount uint)` | Mint tokens to a member (admin only) |
| `deactivate-member` | `(member principal)` | Deactivate a member (admin only) |
| `reactivate-member` | `(member principal)` | Reactivate a member (admin only) |

#### Member Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-member` | None | Self-register as a new DAO member |
| `create-proposal` | `(title string-ascii 100) (description string-ascii 500)` | Create a new governance proposal |
| `vote-on-proposal` | `(proposal-id uint) (vote-for bool)` | Cast a vote on an active proposal |
| `close-proposal` | `(proposal-id uint)` | Close a proposal (creator or admin) |
| `delegate-to` | `(delegate principal)` | Delegate voting power to another member |
| `remove-delegation` | None | Remove existing delegation |
| `transfer-tokens` | `(amount uint) (recipient principal)` | Transfer tokens to another member |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-balance` | `(account principal)` | Token balance wrapped in response |
| `get-total-supply` | None | Total token supply |
| `get-member-info` | `(account principal)` | Member data structure or none |
| `get-proposal` | `(proposal-id uint)` | Proposal data structure or none |
| `has-voted` | `(proposal-id uint) (voter principal)` | Boolean indicating if voted |
| `get-vote` | `(proposal-id uint) (voter principal)` | Vote details or none |
| `get-delegate` | `(member principal)` | Delegate address or none |
| `get-voting-power` | `(account principal)` | Token balance (voting power) |
| `get-total-members` | None | Count of registered members |
| `get-total-proposals` | None | Count of created proposals |
| `is-admin-check` | `(account principal)` | Boolean indicating admin status |
| `is-active-member` | `(account principal)` | Boolean indicating active membership |
| `get-proposal-result` | `(proposal-id uint)` | Voting results and pass status |

## Deployment Guide

### Local Development (Clarinet)

1. Start the Clarinet console:
```bash
cd DaoVoter_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Running Tests

```bash
cd DaoVoter_contract
npm test
```

Or using Clarinet directly:
```bash
clarinet test
```

## Project Structure

```
DaoVoter/
├── README.md
├── DaoVoter_contract/
│   ├── Clarinet.toml           # Clarinet configuration
│   ├── contracts/
│   │   └── DaoVoter.clar       # Main smart contract
│   ├── tests/                  # Test files
│   ├── settings/               # Network configurations
│   ├── package.json            # Node.js dependencies
│   ├── tsconfig.json           # TypeScript configuration
│   └── vitest.config.js        # Test runner configuration
└── .gitignore
```

## Security Considerations

### Access Control
- Contract owner has exclusive rights to add/remove admins
- Only admins can directly add members, mint tokens, and manage member status
- Proposal closure is restricted to the creator or admins
- Self-delegation is prevented

### Token Security
- Tokens can only be minted through authorized functions
- Transfer requires both sender and recipient to be active members
- Token amounts must be greater than zero for transfers and admin minting

### Voting Integrity
- Each member can only vote once per proposal
- Votes are weighted by token balance at time of voting
- Closed proposals cannot receive additional votes
- Vote records are immutable once cast

### Best Practices for Deployment
1. Verify the contract owner address before deployment
2. Test thoroughly on testnet before mainnet deployment
3. Consider implementing time-locks for sensitive operations in production
4. Audit admin actions and maintain an off-chain record of admin changes
5. Monitor token supply and unusual minting patterns

### Known Limitations
- Delegation does not automatically transfer voting power; it serves as a record
- Proposal voting does not have a time limit built-in; use `close-proposal` to end voting
- Token transfers between members require both parties to be active members

## License

This project is open source. See the LICENSE file for details.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.
