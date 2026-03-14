# SeedGrant

SeedGrant is a Clarity smart contract deployed on the Stacks blockchain that allocates environmental grant funding through transparent, multi-dimensional project scoring and on-chain impact-measurement governance. It coordinates the full grant lifecycle — from treasury funding and round creation through competitive project scoring, milestone-based disbursement, and verified impact reporting — without any off-chain intermediary.

---

## Table of Contents

- [Features](#features)
- [Architecture Overview](#architecture-overview)
- [Status Codes](#status-codes)
- [Error Codes](#error-codes)
- [Contract Functions](#contract-functions)
  - [Read-Only Functions](#read-only-functions)
  - [Admin Management](#admin-management)
  - [Treasury Management](#treasury-management)
  - [Grant Round Management](#grant-round-management)
  - [Reviewer Management](#reviewer-management)
  - [Project Application](#project-application)
  - [Milestone Setup](#milestone-setup)
  - [Scoring](#scoring)
  - [Grant Award and Rejection](#grant-award-and-rejection)
  - [Milestone Verification and Disbursement](#milestone-verification-and-disbursement)
  - [Impact Reporting](#impact-reporting)
  - [Fund Reclamation](#fund-reclamation)
  - [Emergency Withdrawal](#emergency-withdrawal)
- [Scoring Model](#scoring-model)
- [Grant Lifecycle](#grant-lifecycle)
- [Installation](#installation)
- [Deployment](#deployment)
- [Testing](#testing)
- [Security Considerations](#security-considerations)

---

## Features

- **Transparent on-chain scoring** — Reviewers score each project across five independent dimensions. All scores are permanently stored on-chain and publicly queryable.
- **Multi-dimensional impact categories** — Projects self-classify across up to eight environmental focus areas: reforestation, renewable energy, ocean cleanup, biodiversity, carbon capture, sustainable agriculture, water conservation, and other.
- **Funding threshold enforcement** — Only projects whose average reviewer score meets or exceeds 60% of the maximum possible score (300 out of 500) are eligible to receive a grant award.
- **Milestone-based disbursement** — Awarded funds are released in proportional tranches as each project milestone is verified by an admin, reducing risk and incentivising delivery.
- **Impact report verification** — Grantees submit quantified impact reports (CO2 sequestered, trees planted, water saved, etc.) that admins verify and record permanently on-chain.
- **Configurable reviewer panels** — Each grant round has its own panel of up to 20 approved reviewers, preventing conflicts of interest across rounds.
- **Treasury management** — A shared on-chain treasury accepts STX contributions from any address and allocates pools to individual rounds. Unallocated round funds can be reclaimed back to the treasury.
- **Role-based access control** — A two-tier admin system distinguishes between the immutable contract owner and appointed admins, with clearly scoped permissions for each role.
- **Emergency withdrawal** — The contract owner retains a single-use emergency path to recover treasury funds to a specified recipient.

---

## Architecture Overview

The contract is organised around four core entities:

| Entity | Storage | Description |
|---|---|---|
| Grant Round | `grant-rounds` map | A funding competition with a fixed STX pool, block-based timeline, and reviewer panel |
| Project | `projects` map | A grant application submitted by an applicant principal within an open round |
| Milestone | `milestones` map | A deliverable tied to a project, with a percentage of the award released on completion |
| Impact Report | `impact-reports` map | A quantified environmental outcome report submitted by the grantee after work begins |

Supporting maps track reviewer assignments (`round-reviewers`), individual dimension scores (`project-scores`), environmental category flags (`project-categories`), treasury contributions (`contributions`), and admin roles (`admins`).

---

## Status Codes

### Grant Round Status

| Code | Label | Description |
|---|---|---|
| 0 | Pending | Round created but not yet open for applications |
| 1 | Open | Accepting project applications |
| 2 | Scoring | Applications closed; reviewers are scoring projects |
| 3 | Closed | Scoring complete; awards can be made |
| 4 | Disbursed | Round finalised; unallocated remainder returned to treasury |

### Project Status

| Code | Label | Description |
|---|---|---|
| 0 | Pending | Application submitted; awaiting scoring and award decision |
| 1 | Approved | Reserved for future use |
| 2 | Rejected | Project did not meet threshold or was manually rejected |
| 3 | Funded | Grant awarded; milestone disbursements in progress |
| 4 | Completed | All milestones verified and disbursed |

---

## Error Codes

| Constant | Code | Thrown When |
|---|---|---|
| `ERR-NOT-AUTHORIZED` | u100 | Caller lacks the required role (owner, admin, reviewer, or applicant) |
| `ERR-NOT-FOUND` | u101 | The referenced round, project, milestone, or report does not exist |
| `ERR-ALREADY-EXISTS` | u102 | Reserved for duplicate-entry prevention |
| `ERR-INVALID-PARAM` | u103 | A parameter is out of range, empty, or logically inconsistent |
| `ERR-INSUFFICIENT-FUNDS` | u104 | Treasury or round pool cannot cover the requested amount |
| `ERR-GRANT-CLOSED` | u105 | The project is not in an active state for the operation |
| `ERR-GRANT-ACTIVE` | u106 | The project has already progressed past the stage required |
| `ERR-ALREADY-VOTED` | u107 | This reviewer has already submitted a score for this project |
| `ERR-NOT-REVIEWER` | u108 | Caller is not an approved reviewer for this round |
| `ERR-MILESTONE-INVALID` | u109 | Milestone index is out of bounds |
| `ERR-DISBURSEMENT-FAILED` | u110 | STX transfer during disbursement failed |
| `ERR-ROUND-CLOSED` | u111 | Round is not in the expected open state |
| `ERR-ROUND-ACTIVE` | u112 | Round is not in the expected closed/pending state |
| `ERR-ALREADY-APPLIED` | u113 | Reserved for duplicate application prevention |
| `ERR-SCORE-OUT-OF-RANGE` | u114 | A score dimension exceeds the maximum of 100 |
| `ERR-MILESTONE-COMPLETE` | u115 | Milestone has already been completed or disbursed |
| `ERR-IMPACT-REPORTED` | u116 | An impact report has already been submitted or verified for this project |

---

## Contract Functions

### Read-Only Functions

These functions do not modify state and can be called without a transaction.

---

#### `get-round`

```clarity
(define-read-only (get-round (round-id uint)))
```

Returns the full `grant-rounds` map entry for a given round ID, or `none` if it does not exist.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the grant round |

---

#### `get-project`

```clarity
(define-read-only (get-project (project-id uint)))
```

Returns the full `projects` map entry for a given project ID, or `none` if it does not exist.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |

---

#### `get-project-categories`

```clarity
(define-read-only (get-project-categories (project-id uint)))
```

Returns the environmental category flags for the given project.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |

---

#### `get-score`

```clarity
(define-read-only (get-score (project-id uint) (reviewer principal)))
```

Returns the full score breakdown submitted by a specific reviewer for a specific project, or `none` if no score has been submitted.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |
| `reviewer` | `principal` | Address of the reviewer |

---

#### `get-milestone`

```clarity
(define-read-only (get-milestone (project-id uint) (milestone-index uint)))
```

Returns the milestone record at the specified index for the given project.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |
| `milestone-index` | `uint` | Zero-based index of the milestone |

---

#### `get-impact-report`

```clarity
(define-read-only (get-impact-report (project-id uint)))
```

Returns the impact report submitted for the given project, or `none` if none has been submitted.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |

---

#### `get-treasury-balance`

```clarity
(define-read-only (get-treasury-balance))
```

Returns the current unallocated STX balance held in the contract treasury.

---

#### `get-total-disbursed`

```clarity
(define-read-only (get-total-disbursed))
```

Returns the cumulative total of STX disbursed to grantees across all rounds and milestones.

---

#### `get-contribution`

```clarity
(define-read-only (get-contribution (contributor principal)))
```

Returns the total STX contributed and the block height of the last contribution for a given address.

| Parameter | Type | Description |
|---|---|---|
| `contributor` | `principal` | Address of the contributor |

---

#### `get-round-reviewer-info`

```clarity
(define-read-only (get-round-reviewer-info (round-id uint) (reviewer principal)))
```

Returns the reviewer's activity status and review count for a given round.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the grant round |
| `reviewer` | `principal` | Address of the reviewer |

---

#### `check-is-admin`

```clarity
(define-read-only (check-is-admin (addr principal)))
```

Returns `true` if the given address has an active admin role, `false` otherwise.

| Parameter | Type | Description |
|---|---|---|
| `addr` | `principal` | Address to check |

---

#### `get-funding-threshold`

```clarity
(define-read-only (get-funding-threshold))
```

Returns the minimum average score (absolute value) a project must achieve to be eligible for funding. Currently 300 (60% of the 500-point maximum).

---

#### `project-meets-threshold`

```clarity
(define-read-only (project-meets-threshold (project-id uint)))
```

Returns `true` if the project's current average reviewer score meets or exceeds the funding threshold, `false` otherwise. Returns `false` if no reviews have been submitted.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |

---

#### `get-average-score`

```clarity
(define-read-only (get-average-score (project-id uint)))
```

Returns the current average total score across all reviewers who have scored the project. Returns `u0` if no reviews have been submitted.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |

---

#### `get-next-round-id`

```clarity
(define-read-only (get-next-round-id))
```

Returns the ID that will be assigned to the next created grant round.

---

#### `get-next-project-id`

```clarity
(define-read-only (get-next-project-id))
```

Returns the ID that will be assigned to the next submitted project application.

---

### Admin Management

#### `add-admin`

```clarity
(define-public (add-admin (addr principal)))
```

Grants admin role to the specified address. Can be called by the contract owner or any existing admin. The contract owner's address cannot be added as a separate admin entry.

| Parameter | Type | Description |
|---|---|---|
| `addr` | `principal` | Address to promote to admin |

**Requires:** Owner or admin caller.

---

#### `remove-admin`

```clarity
(define-public (remove-admin (addr principal)))
```

Revokes admin role from the specified address by setting their `active` flag to `false`. Can only be called by the contract owner.

| Parameter | Type | Description |
|---|---|---|
| `addr` | `principal` | Address whose admin role will be revoked |

**Requires:** Contract owner caller.

---

### Treasury Management

#### `fund-treasury`

```clarity
(define-public (fund-treasury (amount uint)))
```

Transfers the specified STX amount from the caller to the contract and increases the treasury balance. Updates the contributor's cumulative contribution record. Any principal may call this function.

| Parameter | Type | Description |
|---|---|---|
| `amount` | `uint` | Amount of STX (in microstacks) to deposit |

**Returns:** `(ok uint)` — the updated treasury balance.

---

### Grant Round Management

#### `create-round`

```clarity
(define-public (create-round
  (title             (string-ascii 128))
  (description       (string-ascii 512))
  (total-pool        uint)
  (start-block       uint)
  (end-block         uint)
  (scoring-end-block uint)
))
```

Creates a new grant round in `Pending` (status 0) state. Immediately deducts `total-pool` from the treasury balance and locks it to the round. The round does not accept applications until explicitly opened.

| Parameter | Type | Description |
|---|---|---|
| `title` | `string-ascii 128` | Short display name for the round |
| `description` | `string-ascii 512` | Detailed description of the round's focus or criteria |
| `total-pool` | `uint` | STX amount (microstacks) allocated to this round |
| `start-block` | `uint` | Informational block height for when applications open |
| `end-block` | `uint` | Must be greater than `start-block` |
| `scoring-end-block` | `uint` | Must be greater than `end-block` |

**Requires:** Owner or admin caller. Treasury balance must cover `total-pool`.

**Returns:** `(ok uint)` — the new round ID.

---

#### `open-round`

```clarity
(define-public (open-round (round-id uint)))
```

Transitions a round from `Pending` (status 0) to `Open` (status 1), enabling project applications.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the round to open |

**Requires:** Owner or admin caller. Round must be in Pending state.

---

#### `close-round-for-scoring`

```clarity
(define-public (close-round-for-scoring (round-id uint)))
```

Transitions an open round to `Scoring` (status 2). Applications are no longer accepted; approved reviewers may now submit scores.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the round to close for scoring |

**Requires:** Owner or admin caller. Round must be in Open state.

---

#### `finalize-round`

```clarity
(define-public (finalize-round (round-id uint)))
```

Transitions a round from `Scoring` (status 2) to `Closed` (status 3). Grant awards can now be made for qualifying projects.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the round to finalise |

**Requires:** Owner or admin caller. Round must be in Scoring state.

---

### Reviewer Management

#### `add-reviewer`

```clarity
(define-public (add-reviewer (round-id uint) (reviewer principal)))
```

Assigns a reviewer to a specific round. A round may have at most 20 active reviewers. Each reviewer is tracked independently per round.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the round |
| `reviewer` | `principal` | Address of the reviewer to add |

**Requires:** Owner or admin caller. Round must exist. Reviewer cap (20) must not be exceeded.

---

#### `remove-reviewer`

```clarity
(define-public (remove-reviewer (round-id uint) (reviewer principal)))
```

Deactivates a reviewer's assignment for a specific round without deleting their historical score records.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the round |
| `reviewer` | `principal` | Address of the reviewer to remove |

**Requires:** Owner or admin caller. Reviewer entry must exist.

---

### Project Application

#### `apply-for-grant`

```clarity
(define-public (apply-for-grant
  (round-id           uint)
  (title              (string-ascii 128))
  (description        (string-ascii 512))
  (requested-amount   uint)
  (milestone-count    uint)
  (reforestation      bool)
  (renewable-energy   bool)
  (ocean-cleanup      bool)
  (biodiversity       bool)
  (carbon-capture     bool)
  (sustainable-ag     bool)
  (water-conservation bool)
  (other              bool)
))
```

Submits a new project application to an open round. The `tx-sender` becomes the project's `applicant`. Environmental category flags are stored separately in `project-categories`. Between 1 and 10 milestones must be declared; the applicant must subsequently call `add-milestone` for each index.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the open round |
| `title` | `string-ascii 128` | Project name |
| `description` | `string-ascii 512` | Project summary |
| `requested-amount` | `uint` | STX requested from the round pool |
| `milestone-count` | `uint` | Number of milestones (1–10) the project will define |
| `reforestation` | `bool` | Project contributes to reforestation |
| `renewable-energy` | `bool` | Project involves renewable energy |
| `ocean-cleanup` | `bool` | Project focuses on ocean cleanup |
| `biodiversity` | `bool` | Project supports biodiversity |
| `carbon-capture` | `bool` | Project captures or sequesters carbon |
| `sustainable-ag` | `bool` | Project promotes sustainable agriculture |
| `water-conservation` | `bool` | Project conserves water |
| `other` | `bool` | Project covers another environmental focus |

**Requires:** Round must be in Open state. Requested amount must not exceed the round's remaining pool.

**Returns:** `(ok uint)` — the new project ID.

---

### Milestone Setup

#### `add-milestone`

```clarity
(define-public (add-milestone
  (project-id      uint)
  (milestone-index uint)
  (description     (string-ascii 256))
  (target-block    uint)
  (pct-of-award    uint)
))
```

Defines a single milestone for a project. Must be called by the project applicant before the project advances past Pending status. The `pct-of-award` values across all milestones should collectively sum to 100; the contract does not enforce this sum but relies on the applicant's accuracy for correct disbursement.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |
| `milestone-index` | `uint` | Zero-based index (must be less than `milestone-count`) |
| `description` | `string-ascii 256` | Description of the deliverable |
| `target-block` | `uint` | Informational target block height for completion |
| `pct-of-award` | `uint` | Percentage of `awarded-amount` to disburse on completion (1–100) |

**Requires:** `tx-sender` must be the project applicant. Project must be in Pending (status 0) state.

---

### Scoring

#### `score-project`

```clarity
(define-public (score-project
  (project-id           uint)
  (environmental-impact uint)
  (feasibility          uint)
  (team-capacity        uint)
  (innovation           uint)
  (scalability          uint)
  (comment              (string-ascii 256))
))
```

Submits a multi-dimensional score for a project. Each dimension must be in the range 0–100, giving a maximum total of 500 per review. A reviewer may score each project only once. The project's cumulative `total-score` and `reviewer-count` are updated atomically.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project to score |
| `environmental-impact` | `uint` | Score for projected environmental impact (0–100) |
| `feasibility` | `uint` | Score for technical and operational feasibility (0–100) |
| `team-capacity` | `uint` | Score for team experience and capacity (0–100) |
| `innovation` | `uint` | Score for novelty and innovation (0–100) |
| `scalability` | `uint` | Score for potential to scale impact (0–100) |
| `comment` | `string-ascii 256` | Qualitative comment to accompany the score |

**Requires:** Caller must be an active reviewer for the project's round. Round must be in Scoring (status 2) state. Caller must not have previously scored this project.

**Returns:** `(ok uint)` — the total score submitted for this review.

---

### Grant Award and Rejection

#### `award-grant`

```clarity
(define-public (award-grant (project-id uint) (awarded-amount uint)))
```

Awards a grant to a qualifying project. Sets the project's `awarded-amount` and transitions it to Funded (status 3). Deducts the awarded amount from the round's remaining pool and increments the round's `funded-count`. The project must pass the funding threshold check before an award is possible.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project to award |
| `awarded-amount` | `uint` | STX amount to award (must not exceed remaining pool) |

**Requires:** Owner or admin caller. Project must be in Pending (status 0) state. Project must meet the funding threshold. Round must be in Closed (status 3) state.

---

#### `reject-project`

```clarity
(define-public (reject-project (project-id uint)))
```

Manually rejects a project, transitioning it to Rejected (status 2). The requested amount is not deducted from the round pool.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project to reject |

**Requires:** Owner or admin caller. Project must be in Pending (status 0) state.

---

### Milestone Verification and Disbursement

#### `complete-milestone`

```clarity
(define-public (complete-milestone (project-id uint) (milestone-index uint)))
```

Verifies a milestone as complete and immediately disburses the proportional STX share of the awarded amount to the project applicant. The disbursement amount is calculated as `(awarded-amount * pct-of-award) / 100`. When all milestones are completed, the project automatically transitions to Completed (status 4).

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the funded project |
| `milestone-index` | `uint` | Zero-based index of the milestone to complete |

**Requires:** Owner or admin caller. Project must be in Funded (status 3) state. Milestone must not have been previously completed or disbursed.

**Returns:** `(ok uint)` — the STX amount disbursed.

---

### Impact Reporting

#### `submit-impact-report`

```clarity
(define-public (submit-impact-report
  (project-id         uint)
  (co2-kg-sequestered uint)
  (trees-planted      uint)
  (area-hectares      uint)
  (water-liters-saved uint)
  (beneficiaries      uint)
  (renewable-kwh      uint)
  (report-uri         (string-ascii 256))
))
```

Allows the project applicant to submit a quantified impact report once the project is Funded or Completed. Only one report may be submitted per project. The report URI should point to a publicly accessible document (e.g., IPFS hash or HTTPS URL) containing supporting evidence.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project |
| `co2-kg-sequestered` | `uint` | Kilograms of CO2 sequestered or avoided |
| `trees-planted` | `uint` | Number of trees planted |
| `area-hectares` | `uint` | Land area restored or protected in hectares |
| `water-liters-saved` | `uint` | Litres of water conserved |
| `beneficiaries` | `uint` | Number of people positively impacted |
| `renewable-kwh` | `uint` | Kilowatt-hours of clean energy generated |
| `report-uri` | `string-ascii 256` | URI pointing to the full impact report |

**Requires:** `tx-sender` must be the project applicant. Project must be in Funded (status 3) or Completed (status 4) state. No prior report may exist for this project.

---

#### `verify-impact-report`

```clarity
(define-public (verify-impact-report (project-id uint)))
```

Marks an existing impact report as verified and records the verifying admin's address. Also sets the project's `impact-verified` flag to `true`.

| Parameter | Type | Description |
|---|---|---|
| `project-id` | `uint` | Identifier of the project whose report is to be verified |

**Requires:** Owner or admin caller. An unverified impact report must exist for the project.

---

### Fund Reclamation

#### `reclaim-round-remainder`

```clarity
(define-public (reclaim-round-remainder (round-id uint)))
```

Returns any unallocated STX remaining in a closed round's pool back to the shared treasury balance. Transitions the round to Disbursed (status 4). If there are no remaining funds, the round status is still updated.

| Parameter | Type | Description |
|---|---|---|
| `round-id` | `uint` | Identifier of the closed round |

**Requires:** Contract owner caller. Round must be in Closed (status 3) state.

**Returns:** `(ok uint)` — the amount of STX reclaimed.

---

### Emergency Withdrawal

#### `emergency-withdraw`

```clarity
(define-public (emergency-withdraw (amount uint) (recipient principal)))
```

Transfers STX directly from the contract treasury to a specified recipient. Intended for emergency recovery only. Decrements the treasury balance accordingly.

| Parameter | Type | Description |
|---|---|---|
| `amount` | `uint` | STX amount to withdraw (must not exceed treasury balance) |
| `recipient` | `principal` | Address to receive the withdrawn STX |

**Requires:** Contract owner caller only.

---

## Scoring Model

Projects are scored across five dimensions by each assigned reviewer:

| Dimension | Description | Max Points |
|---|---|---|
| Environmental Impact | Magnitude and permanence of projected environmental benefit | 100 |
| Feasibility | Technical, operational, and financial viability | 100 |
| Team Capacity | Track record, expertise, and capacity to deliver | 100 |
| Innovation | Novelty of approach and potential to demonstrate new solutions | 100 |
| Scalability | Potential to scale or replicate the impact beyond the initial scope | 100 |

**Maximum score per review:** 500 points

**Funding threshold:** A project's average score across all reviewers must be at least 300 points (60% of 500) for the project to be eligible for a grant award.

The threshold is calculated as:

```
funding_threshold = (MAX_TOTAL_SCORE * FUNDING_THRESHOLD_PCT) / 100
                  = (500 * 60) / 100
                  = 300
```

---

## Grant Lifecycle

The complete end-to-end flow for a grant round proceeds as follows:

```
1. Admin funds the treasury via fund-treasury
2. Admin creates a round via create-round (status: Pending)
3. Admin assigns reviewers via add-reviewer
4. Admin opens the round via open-round (status: Open)
5. Applicants submit projects via apply-for-grant
6. Applicants define milestones via add-milestone
7. Admin closes for scoring via close-round-for-scoring (status: Scoring)
8. Reviewers submit scores via score-project
9. Admin finalises the round via finalize-round (status: Closed)
10. Admin awards grants via award-grant (project status: Funded)
    or rejects projects via reject-project (project status: Rejected)
11. Admin verifies milestones via complete-milestone (STX disbursed per milestone)
    -- project transitions to Completed when all milestones are done --
12. Grantee submits impact report via submit-impact-report
13. Admin verifies impact report via verify-impact-report
14. Admin reclaims unallocated funds via reclaim-round-remainder (round status: Disbursed)
```

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org/) v18 or later (for integration tests)
- [Git](https://git-scm.com/)

### Install Clarinet

**macOS (Homebrew)**

```bash
brew install clarinet
```

**Linux / macOS (direct install)**

```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64-glibc.tar.gz | tar xz
sudo mv clarinet /usr/local/bin
```

**Windows**

Download the latest MSI installer from the [Clarinet releases page](https://github.com/hirosystems/clarinet/releases).

Verify installation:

```bash
clarinet --version
```

### Clone the Repository

```bash
git clone https://github.com/your-org/seedgrant.git
cd seedgrant
```

### Project Structure

```
seedgrant/
├── contracts/
│   └── seed-grant.clar
├── tests/
│   └── seed-grant_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
└── Clarinet.toml
```

### Check Contract Validity

```bash
clarinet check
```

---

## Deployment

### Local Development (Devnet)

Start a local Stacks devnet instance with a console:

```bash
clarinet devnet start
```

This launches a local Stacks node, Bitcoin node, and the Stacks API. The contract is automatically deployed to the first configured deployer account.

To interact with the contract in an interactive REPL session:

```bash
clarinet console
```

Example: fund the treasury and create a round

```clarity
(contract-call? .seed-grant fund-treasury u10000000000)

(contract-call? .seed-grant create-round
  "Round 1 - Reforestation"
  "Funding reforestation projects in the Amazon basin"
  u5000000000
  u100
  u200
  u300
)
```

### Testnet Deployment

1. Configure your testnet deployer account in `settings/Testnet.toml` with a funded STX address and its mnemonic.

2. Deploy to testnet:

```bash
clarinet deployments apply --manifest deployments/testnet.yaml
```

If no deployment plan exists, generate one:

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment by querying the contract on the [Hiro Explorer (Testnet)](https://explorer.hiro.so/?chain=testnet).

### Mainnet Deployment

> **Warning:** Deploying to mainnet involves real STX. Ensure the contract has been thoroughly audited and tested before proceeding.

1. Configure your mainnet deployer account in `settings/Mainnet.toml`.

2. Generate and review the deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

4. Record the deployed contract address and confirm the deployment on the [Hiro Explorer (Mainnet)](https://explorer.hiro.so/).

---

## Testing

Run the full test suite with Clarinet:

```bash
clarinet test
```

Run a specific test file:

```bash
clarinet test tests/seed-grant_test.ts
```

Run tests with cost analysis to inspect execution costs per function call:

```bash
clarinet test --costs
```

Generate a test coverage report:

```bash
clarinet test --coverage
```

---

## Security Considerations

- **Admin key management:** The contract owner key is set immutably to `tx-sender` at deployment time. Compromise of this key grants full emergency withdrawal rights. Use a hardware wallet or multi-sig scheme for mainnet deployments.
- **Milestone percentage sums:** The contract does not enforce that milestone `pct-of-award` values sum to 100. If they sum to less than 100, a portion of the award will remain undisbursed in the contract. If they sum to more than 100, disbursements may exceed the awarded amount. Verify milestone percentages off-chain before funding.
- **Integer division truncation:** Clarity performs integer division with truncation. Milestone disbursement amounts are subject to rounding. Small awarded amounts combined with small percentages may produce a disbursement of zero, which is explicitly rejected by the contract.
- **Block height parameters:** `start-block`, `end-block`, and `scoring-end-block` in `create-round` are informational and are not enforced on-chain. Admins are responsible for calling `open-round`, `close-round-for-scoring`, and `finalize-round` at the appropriate block heights.
- **Single impact report:** Only one impact report can be submitted per project. Ensure the report is complete and accurate before submission, as it cannot be amended.
- **Emergency withdrawal:** The `emergency-withdraw` function bypasses normal treasury lifecycle checks. It should only be called in a genuine emergency and its use should be publicly disclosed.
- **Reviewer panel size:** The maximum of 20 reviewers per round is a soft cap governed by `MAX-REVIEWERS`. Ensure reviewer panels are large enough to provide statistically meaningful average scores for fair funding decisions.