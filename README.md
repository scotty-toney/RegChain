# RegChain

Industry protocol governance with multi-stakeholder participation and enforcement oracle integration.

RegChain is a decentralized governance smart contract built on the Stacks blockchain using the Clarity language. It enables regulated industries to manage protocol rules on-chain through structured stakeholder voting, with a dedicated enforcement oracle that can report and act on compliance violations in real time.

---

## Table of Contents

- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
  - [Administrative Functions](#administrative-functions)
  - [Stakeholder Registration](#stakeholder-registration)
  - [Governance: Proposals and Voting](#governance-proposals-and-voting)
  - [Enforcement Oracle Integration](#enforcement-oracle-integration)
  - [Read-Only Functions](#read-only-functions)
- [Deployment Guide](#deployment-guide)
- [Error Reference](#error-reference)
- [Security Notes](#security-notes)

---

## Features

- **Role-based stakeholder registry** - Three distinct roles (Regulator, Operator, Observer) with differentiated access rights and governance participation levels.
- **On-chain protocol proposals** - Regulators and Operators can author governance proposals with free-form titles and descriptions recorded immutably on-chain.
- **Configurable voting windows** - Voting duration is expressed in Stacks block heights and can be updated by the contract owner without redeployment. The default is 144 blocks (approximately 24 hours at a 10-minute block time).
- **Quorum-enforced outcomes** - Proposals require a simple majority (>=51%) of cast votes to pass. Ties and low-participation polls are automatically rejected.
- **Permissionless finalization** - Any caller can trigger proposal finalization after the voting window closes, removing the need for a privileged keeper role.
- **Enforcement oracle integration** - A designated oracle address can submit violation reports against registered stakeholders, recording severity levels (minor, moderate, critical) on-chain.
- **Graduated enforcement actions** - The oracle or Regulators can apply named enforcement actions (warn, fine, suspend) and optionally suspend offending stakeholders from further governance participation.
- **Suspension and reinstatement** - Suspended stakeholders are barred from voting and proposing. Regulators or the contract owner can lift suspensions after remediation.
- **Tamper-resistant audit trail** - Every proposal, vote, violation report, and enforcement action is stored permanently in on-chain data maps, providing a complete governance audit log.
- **Double-vote prevention** - The contract enforces one vote per stakeholder per proposal using a composite key map.

---

## Technical Specifications

| Property               | Value                                                   |
|------------------------|---------------------------------------------------------|
| Blockchain             | Stacks                                                  |
| Smart Contract Language| Clarity 3                                               |
| Contract Name          | RegChain                                                |
| Contract Version       | 1.0.0                                                   |
| Epoch                  | latest                                                  |
| Default Voting Duration| 144 blocks (~24 hours)                                  |
| Quorum Threshold       | 51% of cast votes (yes / (yes + no) >= 0.51)           |
| Severity Levels        | 1 = Minor, 2 = Moderate, 3 = Critical                  |
| Stakeholder Roles      | Regulator (u1), Operator (u2), Observer (u3)           |
| Proposal States        | Active (u1), Passed (u2), Rejected (u3), Executed (u4) |
| Test Framework         | Vitest + Clarinet SDK (`vitest-environment-clarinet`)  |
| Node SDK               | `@hirosystems/clarinet-sdk` v3.6.0                     |
| Stacks Transactions    | `@stacks/transactions` v7.2.0                          |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.x or later
- [Node.js](https://nodejs.org/) v18 or later and npm

### Clone the Repository

```bash
git clone <repository-url>
cd RegChain
```

### Install Test Dependencies

```bash
cd RegChain_contract
npm install
```

### Verify Contract Syntax

```bash
clarinet check
```

### Run the Test Suite

```bash
npm test
```

To run tests with coverage and cost reporting:

```bash
npm run test:report
```

To watch for changes during development:

```bash
npm run test:watch
```

---

## Usage Examples

All examples use the Clarinet console. Start it with:

```bash
clarinet console
```

### Register a Regulator

Only the contract owner can register stakeholders.

```clarity
(contract-call? .RegChain register-stakeholder
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ  ;; address
    u1                                            ;; ROLE_REGULATOR
    "National Energy Authority"                   ;; display name
)
```

### Register an Operator

```clarity
(contract-call? .RegChain register-stakeholder
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
    u2     ;; ROLE_OPERATOR
    "Grid Operator Alpha"
)
```

### Register an Observer

Observers can view state and report violations but cannot vote or propose.

```clarity
(contract-call? .RegChain register-stakeholder
    'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QN
    u3     ;; ROLE_OBSERVER
    "Consumer Watchdog Group"
)
```

### Create a Governance Proposal

Called by a Regulator or Operator.

```clarity
(contract-call? .RegChain create-proposal
    "Amend Frequency Regulation Rule FR-7"
    "This proposal updates the response time requirement for primary frequency regulation from 30 seconds to 20 seconds for all grid operators with installed capacity above 100 MW, effective 60 days from enactment."
)
;; Returns: (ok u1)  ;; proposal-id
```

### Cast a Vote

```clarity
(contract-call? .RegChain cast-vote u1 true)   ;; vote YES on proposal 1
(contract-call? .RegChain cast-vote u1 false)  ;; vote NO on proposal 1
```

### Finalize a Proposal

Can be called by anyone after the voting window has closed.

```clarity
(contract-call? .RegChain finalize-proposal u1)
;; Returns: (ok u2) if passed, (ok u3) if rejected
```

### Execute a Passed Proposal

Only Regulators or the contract owner can execute.

```clarity
(contract-call? .RegChain execute-proposal u1)
```

### Set the Enforcement Oracle (Owner Only)

```clarity
(contract-call? .RegChain set-enforcement-oracle
    'SP4ORACLE00000000000000000000000000000ADDR
)
```

### Report a Violation (Oracle Only)

```clarity
(contract-call? .RegChain report-violation
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE  ;; offending stakeholder
    "Operator failed to maintain required 99.9% uptime SLA during the January maintenance window."
    u2  ;; severity: moderate
)
;; Returns: (ok u1)  ;; violation-id
```

### Enforce a Violation (Oracle or Regulator)

```clarity
(contract-call? .RegChain enforce-violation
    u1       ;; violation-id
    "formal-warning"  ;; action label
    false    ;; do not suspend
)

;; Enforce with suspension:
(contract-call? .RegChain enforce-violation
    u2
    "suspend"
    true
)
```

### Lift a Suspension (Owner or Regulator)

```clarity
(contract-call? .RegChain lift-suspension
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
)
```

### Query Contract State

```clarity
;; Get overall statistics
(contract-call? .RegChain get-stats)

;; Get a stakeholder's profile
(contract-call? .RegChain get-stakeholder 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ)

;; Get a proposal
(contract-call? .RegChain get-proposal u1)

;; Check if a proposal is currently accepting votes
(contract-call? .RegChain is-proposal-active u1)

;; Get a stakeholder's vote on a proposal
(contract-call? .RegChain get-vote u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ)

;; Get a violation record
(contract-call? .RegChain get-violation u1)

;; Get cumulative violation count for a stakeholder
(contract-call? .RegChain get-stakeholder-violations 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)
```

---

## Contract Functions

### Administrative Functions

These functions are restricted to the `CONTRACT_OWNER` (the principal that deployed the contract).

---

#### `set-enforcement-oracle`

Updates the address authorized to submit and enforce violation reports.

```clarity
(define-public (set-enforcement-oracle (new-oracle principal)) ...)
```

| Parameter    | Type        | Description                          |
|--------------|-------------|--------------------------------------|
| `new-oracle` | `principal` | The new oracle principal address.    |

Returns `(ok true)` on success.

---

#### `set-voting-duration`

Sets the number of blocks that a proposal's voting window remains open after creation.

```clarity
(define-public (set-voting-duration (blocks uint)) ...)
```

| Parameter | Type   | Description                                      |
|-----------|--------|--------------------------------------------------|
| `blocks`  | `uint` | Number of blocks. Must be greater than zero.     |

Returns `(ok true)` on success.

---

#### `deactivate-stakeholder`

Permanently deactivates a registered stakeholder. Deactivated stakeholders cannot vote, propose, or have their status restored through the normal flow.

```clarity
(define-public (deactivate-stakeholder (addr principal)) ...)
```

| Parameter | Type        | Description                            |
|-----------|-------------|----------------------------------------|
| `addr`    | `principal` | Address of the stakeholder to remove.  |

Returns `(ok true)` on success.

---

### Stakeholder Registration

#### `register-stakeholder`

Onboards a new stakeholder into the registry. Only the contract owner can call this function.

```clarity
(define-public (register-stakeholder
    (addr principal)
    (role uint)
    (name (string-ascii 64))) ...)
```

| Parameter | Type                  | Description                                          |
|-----------|-----------------------|------------------------------------------------------|
| `addr`    | `principal`           | Stacks address to register.                          |
| `role`    | `uint`                | Role identifier: `u1` Regulator, `u2` Operator, `u3` Observer. |
| `name`    | `(string-ascii 64)`   | Human-readable display name (max 64 characters).     |

Only Regulators and Operators are counted toward the eligible voter pool that determines quorum. Observers are recorded in the registry but excluded from vote tallies.

Returns `(ok true)` on success.

---

### Governance: Proposals and Voting

#### `create-proposal`

Submits a new protocol governance proposal. Active Regulators and Operators may call this function. Observers and suspended stakeholders are barred.

```clarity
(define-public (create-proposal
    (title (string-ascii 80))
    (description (string-ascii 500))) ...)
```

| Parameter     | Type                   | Description                                        |
|---------------|------------------------|----------------------------------------------------|
| `title`       | `(string-ascii 80)`    | Short proposal title (max 80 characters).          |
| `description` | `(string-ascii 500)`   | Full proposal text (max 500 characters).           |

Returns `(ok proposal-id)` where `proposal-id` is the auto-incremented identifier for the new proposal. The voting window opens immediately at the current block height and closes at `current-block + voting-duration`.

---

#### `cast-vote`

Records a yes or no vote from the calling stakeholder on an active proposal. Each stakeholder may vote at most once per proposal.

```clarity
(define-public (cast-vote (proposal-id uint) (support bool)) ...)
```

| Parameter     | Type   | Description                                         |
|---------------|--------|-----------------------------------------------------|
| `proposal-id` | `uint` | ID of the proposal to vote on.                      |
| `support`     | `bool` | `true` for a yes vote, `false` for a no vote.       |

Returns `(ok true)` on success. Fails if the caller has already voted, if the voting window is closed, or if the caller lacks voting rights.

---

#### `finalize-proposal`

Transitions a proposal from `Active` to `Passed` or `Rejected` after the voting window has closed. This is a permissionless function; any caller may invoke it.

```clarity
(define-public (finalize-proposal (proposal-id uint)) ...)
```

| Parameter     | Type   | Description                          |
|---------------|--------|--------------------------------------|
| `proposal-id` | `uint` | ID of the proposal to finalize.      |

Returns `(ok u2)` (Passed) if the yes-vote proportion meets or exceeds the 51% quorum threshold, or `(ok u3)` (Rejected) otherwise. Proposals with zero total votes are automatically rejected.

---

#### `execute-proposal`

Marks a `Passed` proposal as `Executed`, signaling on-chain that the governance decision has been enacted. Only the contract owner or an active Regulator may call this function.

```clarity
(define-public (execute-proposal (proposal-id uint)) ...)
```

| Parameter     | Type   | Description                           |
|---------------|--------|---------------------------------------|
| `proposal-id` | `uint` | ID of the passed proposal to execute. |

Returns `(ok true)` on success. A proposal can only be executed once.

---

### Enforcement Oracle Integration

#### `report-violation`

Submits a compliance violation report against a registered stakeholder. Only the designated enforcement oracle may call this function.

```clarity
(define-public (report-violation
    (offender principal)
    (description (string-ascii 300))
    (severity uint)) ...)
```

| Parameter     | Type                   | Description                                                   |
|---------------|------------------------|---------------------------------------------------------------|
| `offender`    | `principal`            | Address of the stakeholder in violation.                      |
| `description` | `(string-ascii 300)`   | Human-readable violation description (max 300 characters).    |
| `severity`    | `uint`                 | `u1` = Minor, `u2` = Moderate, `u3` = Critical.              |

Returns `(ok violation-id)` on success. Each report increments the offender's cumulative violation count.

---

#### `enforce-violation`

Applies a named enforcement action to a reported violation and optionally suspends the offending stakeholder. Can be called by the oracle or an active Regulator.

```clarity
(define-public (enforce-violation
    (violation-id uint)
    (action (string-ascii 100))
    (suspend-offender bool)) ...)
```

| Parameter          | Type                   | Description                                                     |
|--------------------|------------------------|-----------------------------------------------------------------|
| `violation-id`     | `uint`                 | ID of the violation to enforce.                                 |
| `action`           | `(string-ascii 100)`   | Label for the enforcement action (e.g., `"warn"`, `"suspend"`). |
| `suspend-offender` | `bool`                 | If `true`, the offender's account is flagged as suspended.      |

Returns `(ok true)` on success. Each violation may only be enforced once.

---

#### `lift-suspension`

Removes the suspension flag from a stakeholder, restoring their ability to vote and propose. Only the contract owner or an active Regulator may call this function.

```clarity
(define-public (lift-suspension (addr principal)) ...)
```

| Parameter | Type        | Description                                  |
|-----------|-------------|----------------------------------------------|
| `addr`    | `principal` | Address of the suspended stakeholder.        |

Returns `(ok true)` on success. Fails if the stakeholder is not currently suspended.

---

### Read-Only Functions

These functions do not modify state and can be called without a transaction.

| Function                             | Parameters                          | Returns                                               |
|--------------------------------------|-------------------------------------|-------------------------------------------------------|
| `get-stakeholder`                    | `addr: principal`                   | Optional stakeholder record or `none`                 |
| `get-proposal`                       | `proposal-id: uint`                 | Optional proposal record or `none`                    |
| `get-vote`                           | `proposal-id: uint, voter: principal` | Optional vote record or `none`                      |
| `get-violation`                      | `violation-id: uint`                | Optional violation record or `none`                   |
| `get-stakeholder-violations`         | `addr: principal`                   | `uint` - cumulative violation count (0 if none)       |
| `is-proposal-active`                 | `proposal-id: uint`                 | `bool` - true if voting window is currently open      |
| `get-stats`                          | none                                | Tuple with `stakeholder-count`, `next-proposal-id`, `next-violation-id`, `voting-duration`, `enforcement-oracle`, `current-block` |

---

## Deployment Guide

### Local Deployment with Clarinet

1. Navigate to the contract directory:

   ```bash
   cd RegChain_contract
   ```

2. Check contract validity:

   ```bash
   clarinet check
   ```

3. Launch the local devnet console:

   ```bash
   clarinet console
   ```

4. After deployment, configure the oracle and register initial stakeholders:

   ```clarity
   ;; Set enforcement oracle
   (contract-call? .RegChain set-enforcement-oracle 'ORACLE_PRINCIPAL)

   ;; Register founding regulator
   (contract-call? .RegChain register-stakeholder 'REGULATOR_PRINCIPAL u1 "Founding Regulator")
   ```

### Testnet Deployment

1. Configure your deployment account in `settings/Devnet.toml` (or `Testnet.toml`).

2. Deploy using the Clarinet deployment workflow:

   ```bash
   clarinet deployments apply --testnet
   ```

3. Verify deployment on the [Hiro Explorer](https://explorer.hiro.so/?chain=testnet) by searching for the contract identifier.

4. Use the Hiro API or a Stacks-compatible wallet to interact with the deployed contract.

### Mainnet Deployment

1. Audit the contract thoroughly before mainnet deployment (see [Security Notes](#security-notes)).

2. Set the deployment account in `settings/Mainnet.toml`.

3. Deploy:

   ```bash
   clarinet deployments apply --mainnet
   ```

4. Immediately after deployment:
   - Call `set-enforcement-oracle` with the intended oracle address.
   - Call `set-voting-duration` if the default (144 blocks) requires adjustment.
   - Register initial Regulator stakeholders to bootstrap governance.

---

## Error Reference

| Error Constant           | Code  | Trigger Condition                                                          |
|--------------------------|-------|----------------------------------------------------------------------------|
| `ERR_UNAUTHORIZED`       | u100  | Caller does not have permission to perform the action.                     |
| `ERR_ALREADY_REGISTERED` | u101  | The address is already present in the stakeholder registry.                |
| `ERR_NOT_REGISTERED`     | u102  | The address is not found in the stakeholder registry.                      |
| `ERR_PROPOSAL_NOT_FOUND` | u103  | No proposal exists with the given ID.                                      |
| `ERR_ALREADY_VOTED`      | u104  | The caller has already cast a vote on this proposal.                       |
| `ERR_VOTING_CLOSED`      | u105  | The voting window for the proposal has ended.                              |
| `ERR_VOTING_OPEN`        | u106  | An action requires the voting window to be closed, but it is still open.   |
| `ERR_QUORUM_NOT_MET`     | u107  | Proposal has not reached `STATE_PASSED` and cannot be executed.            |
| `ERR_ALREADY_EXECUTED`   | u108  | The proposal has already been executed.                                    |
| `ERR_VIOLATION_NOT_FOUND`| u109  | No violation record exists with the given ID.                              |
| `ERR_ALREADY_ENFORCED`   | u110  | The violation has already been enforced.                                   |
| `ERR_INVALID_ROLE`       | u111  | The provided role value is not one of the recognized role constants.       |
| `ERR_INVALID_PARAM`      | u112  | A parameter value is out of the accepted range (e.g., severity not 1-3).  |
| `ERR_NOT_SUSPENDED`      | u113  | Attempted to lift a suspension from a stakeholder who is not suspended.    |

---

## Security Notes

### Access Control

- **Contract owner** - Set at deployment time to `tx-sender` and is immutable. The deployer retains permanent administrative authority over stakeholder onboarding, oracle configuration, voting duration, and stakeholder deactivation. Transfer of ownership is not supported; the deploying principal must be a securely controlled account (e.g., a hardware wallet or multi-sig).
- **Enforcement oracle** - A single address holds oracle authority. Compromise of this address would allow fraudulent violation reports against any registered stakeholder. The oracle address should be an automated, audited system account with limited key exposure. Rotate it immediately via `set-enforcement-oracle` if compromise is suspected.
- **Regulator role** - Regulators hold broad powers: they can execute proposals and enforce or lift violations. Grant this role only to principals representing verified regulatory entities.

### Stakeholder Suspension

Suspended stakeholders lose voting and proposal rights but remain in the registry. Their historical votes and proposals are preserved. A Regulator or the owner can reinstate them at any time via `lift-suspension`, so suspension is a reversible administrative measure rather than a permanent ban.

### Quorum Calculation

Quorum is computed against the number of votes actually cast, not against the total number of registered voting stakeholders. A proposal with low participation can pass if the votes that are cast meet the 51% threshold. Governance operators should monitor voter turnout and consider adjusting the quorum model via contract upgrade if low-participation attacks become a concern.

### Voting Duration

Voting duration is measured in Stacks block heights. Block times on Stacks are approximately 10 minutes but may vary. Time-sensitive governance decisions should account for block time variability when setting the voting duration.

### String Length Limits

All user-supplied strings are bounded by the contract's type constraints: proposal titles (80 chars), descriptions (500 chars), stakeholder names (64 chars), violation descriptions (300 chars), and enforcement action labels (100 chars). These limits protect against data bloat but also constrain the richness of on-chain records; lengthy regulatory text should be stored off-chain with an on-chain content hash if needed.

### Immutability of Records

All proposals, votes, and violation reports are written permanently to on-chain data maps. There is no mechanism to delete or redact records. Exercise caution before submitting violation descriptions that contain personally identifiable or legally sensitive information.

### No Upgradeability

The contract does not include a proxy or upgrade mechanism. Any changes to governance logic require deploying a new contract and migrating stakeholder coordination off-chain or via a new registry. Plan for versioning from the outset if long-term protocol evolution is anticipated.

### Static Analysis

The Clarinet configuration enables the `check_checker` analysis pass, which helps detect tainted input flows. Review all `check_checker` warnings before mainnet deployment. The current configuration uses non-strict mode; consider enabling strict mode (`strict = true`) for production.
