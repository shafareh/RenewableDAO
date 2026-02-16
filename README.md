# RenewableDAO

A decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain for governing renewable energy initiatives and decarbonization targets. RenewableDAO enables collective decision-making on clean power adoption through democratic voting with escrow-locked implementation funding.

## Overview

RenewableDAO is a governance contract that allows community members to propose, vote on, and execute renewable energy projects. The contract ensures accountability by holding proposal funding in escrow and only releasing it when proposals pass community voting thresholds.

## Features

- **Membership Management**: Open membership system where any user can join the DAO
- **Proposal Creation**: Members can create proposals for renewable energy initiatives with escrow-locked funding
- **Democratic Voting**: One-member-one-vote system with extensible voting power mechanism
- **Escrow Protection**: Proposal funds are held in escrow and only released when proposals pass
- **Automatic Execution**: Passed proposals can be executed to release funding to proposers
- **Fund Reclamation**: Failed proposals allow proposers to reclaim their escrowed funds
- **Transparent Tracking**: All proposals, votes, and escrow amounts are publicly readable
- **Target Metrics**: Support for various renewable energy metrics (MW capacity, CO2 reduction, etc.)

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks (Bitcoin-anchored Layer 1)
- **Language**: Clarity
- **Version**: 1.0.0

### Governance Parameters
- **Voting Period**: 1,008 blocks (approximately 1 week at 10 minutes per block)
- **Quorum Threshold**: 60% of votes must be "yes" for a proposal to pass
- **Voting Power**: 1 vote per member (extensible to weighted voting)

### Error Codes
- `u100`: Owner-only operation
- `u101`: Not a DAO member
- `u102`: Proposal not found
- `u103`: Already voted on this proposal
- `u104`: Voting period has closed
- `u105`: Insufficient funds
- `u106`: Proposal did not pass
- `u107`: Proposal already executed
- `u108`: Voting still active
- `u109`: Invalid parameters
- `u110`: Already a member

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js and npm (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd RenewableDAO
```

2. Navigate to the contract directory:
```bash
cd RenewableDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Joining the DAO

Any user can become a DAO member by calling the `join-dao` function:

```clarity
(contract-call? .RenewableDAO join-dao)
```

### Creating a Proposal

Members can create proposals for renewable energy initiatives:

```clarity
(contract-call? .RenewableDAO create-proposal
  "Solar Farm Installation"
  "Install 50 MW solar capacity in rural communities to reduce carbon emissions"
  "solar-adoption"
  u50  ;; 50 MW target
  u1000000  ;; 1,000,000 microSTX escrow
)
```

### Voting on a Proposal

Members can vote "yes" or "no" on active proposals:

```clarity
;; Vote yes
(contract-call? .RenewableDAO vote u1 true)

;; Vote no
(contract-call? .RenewableDAO vote u1 false)
```

### Executing a Passed Proposal

After voting ends, anyone can execute a passed proposal to release escrow funds:

```clarity
(contract-call? .RenewableDAO execute-proposal u1)
```

### Reclaiming Funds from Failed Proposals

Proposers can reclaim their escrow if a proposal fails:

```clarity
(contract-call? .RenewableDAO reclaim-funds u1)
```

## Contract Functions Documentation

### Public Functions

#### `join-dao`
Allows a new user to join the DAO as a member.

**Parameters**: None

**Returns**: `(response bool uint)`

**Access**: Public

---

#### `create-proposal`
Creates a new proposal with escrow-locked funding.

**Parameters**:
- `title` (string-ascii 100): Proposal title
- `description` (string-ascii 500): Detailed description
- `target-type` (string-ascii 50): Type of initiative (e.g., "solar-adoption", "carbon-reduction", "wind-energy")
- `target-metric` (uint): Quantitative target (e.g., MW of capacity, tons of CO2 reduced)
- `funding-amount` (uint): STX amount to lock in escrow (in microSTX)

**Returns**: `(response uint uint)` - Proposal ID on success

**Access**: Members only

**Requirements**:
- Caller must be a DAO member
- `target-metric` must be greater than 0
- `funding-amount` must be greater than 0
- Caller must have sufficient STX balance

---

#### `vote`
Cast a vote on an active proposal.

**Parameters**:
- `proposal-id` (uint): ID of the proposal to vote on
- `vote-yes` (bool): `true` for yes, `false` for no

**Returns**: `(response bool uint)`

**Access**: Members only

**Requirements**:
- Caller must be a DAO member
- Proposal must exist
- Voting period must be active
- Caller must not have already voted on this proposal

---

#### `execute-proposal`
Executes a passed proposal and releases escrow funds to the proposer.

**Parameters**:
- `proposal-id` (uint): ID of the proposal to execute

**Returns**: `(response bool uint)`

**Access**: Public

**Requirements**:
- Proposal must exist
- Voting period must have ended
- Proposal must not be already executed
- Proposal must have passed (≥60% yes votes)

---

#### `reclaim-funds`
Allows proposers to reclaim escrow funds from failed proposals.

**Parameters**:
- `proposal-id` (uint): ID of the proposal

**Returns**: `(response bool uint)`

**Access**: Proposer only

**Requirements**:
- Proposal must exist
- Voting period must have ended
- Caller must be the original proposer
- Funds must not have been released
- Proposal must have failed

---

### Read-Only Functions

#### `is-member`
Check if an address is a DAO member.

**Parameters**: `account` (principal)

**Returns**: `bool`

---

#### `get-proposal`
Retrieve full proposal details.

**Parameters**: `proposal-id` (uint)

**Returns**: `(optional proposal-data)`

---

#### `get-voting-power`
Get the voting power of a member.

**Parameters**: `account` (principal)

**Returns**: `uint`

---

#### `get-vote`
Check if and how a user voted on a proposal.

**Parameters**: `proposal-id` (uint), `voter` (principal)

**Returns**: `(optional {vote: bool})`

---

#### `get-proposal-count`
Get the total number of proposals created.

**Returns**: `(response uint uint)`

---

#### `get-member-count`
Get the total number of DAO members.

**Returns**: `(response uint uint)`

---

#### `get-escrow-amount`
Get the escrow amount for a specific proposal.

**Parameters**: `proposal-id` (uint)

**Returns**: `(optional uint)`

---

#### `has-passed`
Check if a proposal has passed the quorum threshold.

**Parameters**: `proposal-id` (uint)

**Returns**: `bool`

---

#### `get-proposal-status`
Get comprehensive status information for a proposal.

**Parameters**: `proposal-id` (uint)

**Returns**: `(response {voting-active: bool, executed: bool, passed: bool, yes-votes: uint, no-votes: uint} uint)`

---

#### `get-yes-percentage`
Calculate the percentage of yes votes.

**Parameters**: `proposal-id` (uint)

**Returns**: `(response uint uint)` - Percentage (0-100)

---

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL:
```clarity
(contract-call? .RenewableDAO join-dao)
```

### Testnet Deployment

1. Configure your testnet settings in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Configure mainnet settings and ensure thorough testing

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

## Security Notes

### Auditing Recommendations
- This contract has not been professionally audited. A third-party security audit is strongly recommended before mainnet deployment.
- Review all economic parameters (voting period, quorum threshold) for your specific use case.

### Known Considerations
- **Voting Power**: Currently implements one-member-one-vote. The `member-voting-power` map allows for weighted voting in future upgrades.
- **Escrow Safety**: Funds are locked in the contract and can only be released to the original proposer based on voting outcomes.
- **No Proposal Cancellation**: Once created, proposals cannot be cancelled, only voted on and executed or reclaimed after voting ends.
- **Block Time Assumptions**: Voting period calculations assume 10-minute block times. Actual block times may vary.
- **Sybil Resistance**: The current implementation has no built-in Sybil resistance. Consider adding stake requirements or proof-of-identity mechanisms.

### Best Practices
- Always verify proposal details before voting
- Ensure sufficient STX balance before creating proposals
- Monitor proposal voting periods using `get-proposal-status`
- Test all interactions on testnet before mainnet use
- Keep track of proposal IDs for execution or fund reclamation

## Project Structure

```
RenewableDAO/
├── README.md
└── RenewableDAO_contract/
    ├── contracts/
    │   └── RenewableDAO.clar    # Main DAO contract
    ├── tests/                    # Contract tests
    ├── settings/                 # Network configurations
    ├── Clarinet.toml            # Clarinet configuration
    ├── package.json             # Dependencies
    └── vitest.config.js         # Test configuration
```

## Contributing

Contributions are welcome! Please ensure:
- All tests pass before submitting pull requests
- New features include corresponding tests
- Code follows Clarity best practices
- Documentation is updated for any functional changes

## License

Please refer to the LICENSE file in the repository for licensing information.

## Support

For questions, issues, or feature requests, please open an issue in the repository.

---

**Note**: This is a governance contract for renewable energy initiatives. Always conduct thorough due diligence on proposals before voting or committing funds.
