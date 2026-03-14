;; SeedGrant - Environmental Grant Funding Contract
;; Allocates environmental grant funding through transparent project scoring
;; and impact-measurement governance on the Stacks blockchain.

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

(define-constant ERR-NOT-AUTHORIZED          (err u100))
(define-constant ERR-NOT-FOUND               (err u101))
(define-constant ERR-ALREADY-EXISTS          (err u102))
(define-constant ERR-INVALID-PARAM           (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS      (err u104))
(define-constant ERR-GRANT-CLOSED            (err u105))
(define-constant ERR-GRANT-ACTIVE            (err u106))
(define-constant ERR-ALREADY-VOTED           (err u107))
(define-constant ERR-NOT-REVIEWER            (err u108))
(define-constant ERR-MILESTONE-INVALID       (err u109))
(define-constant ERR-DISBURSEMENT-FAILED     (err u110))
(define-constant ERR-ROUND-CLOSED            (err u111))
(define-constant ERR-ROUND-ACTIVE            (err u112))
(define-constant ERR-ALREADY-APPLIED         (err u113))
(define-constant ERR-SCORE-OUT-OF-RANGE      (err u114))
(define-constant ERR-MILESTONE-COMPLETE      (err u115))
(define-constant ERR-IMPACT-REPORTED         (err u116))

;; Score dimensions (max 100 each, total max 500)
(define-constant MAX-SCORE-PER-DIMENSION u100)
(define-constant SCORE-DIMENSIONS        u5)
(define-constant MAX-TOTAL-SCORE         u500)

;; Funding threshold: projects must achieve >= 60% of max score to be funded
(define-constant FUNDING-THRESHOLD-PCT   u60)

;; Maximum reviewers per round
(define-constant MAX-REVIEWERS           u20)

;; ============================================================
;; DATA VARS
;; ============================================================

(define-data-var next-round-id      uint u1)
(define-data-var next-project-id    uint u1)
(define-data-var treasury-balance   uint u0)
(define-data-var total-disbursed    uint u0)

;; ============================================================
;; DATA MAPS
;; ============================================================

;; --- Grant Rounds ---
;; status: 0=pending, 1=open, 2=scoring, 3=closed, 4=disbursed
(define-map grant-rounds
  { round-id: uint }
  {
    title:             (string-ascii 128),
    description:       (string-ascii 512),
    total-pool:        uint,
    remaining-pool:    uint,
    start-block:       uint,
    end-block:         uint,
    scoring-end-block: uint,
    status:            uint,
    project-count:     uint,
    funded-count:      uint,
    created-by:        principal
  }
)

;; --- Projects ---
;; status: 0=pending, 1=approved, 2=rejected, 3=funded, 4=completed
(define-map projects
  { project-id: uint }
  {
    round-id:          uint,
    title:             (string-ascii 128),
    description:       (string-ascii 512),
    applicant:         principal,
    requested-amount:  uint,
    awarded-amount:    uint,
    total-score:       uint,
    reviewer-count:    uint,
    status:            uint,
    milestone-count:   uint,
    milestones-done:   uint,
    impact-verified:   bool,
    submitted-block:   uint
  }
)

;; --- Project categories (environmental focus areas) ---
(define-map project-categories
  { project-id: uint }
  {
    reforestation:       bool,
    renewable-energy:    bool,
    ocean-cleanup:       bool,
    biodiversity:        bool,
    carbon-capture:      bool,
    sustainable-ag:      bool,
    water-conservation:  bool,
    other:               bool
  }
)

;; --- Reviewers per round ---
(define-map round-reviewers
  { round-id: uint, reviewer: principal }
  { active: bool, review-count: uint }
)

;; --- Review count tracking ---
(define-map round-reviewer-count
  { round-id: uint }
  { count: uint }
)

;; --- Scores per reviewer per project ---
;; Dimensions: environmental-impact, feasibility, team-capacity, innovation, scalability
(define-map project-scores
  { project-id: uint, reviewer: principal }
  {
    environmental-impact: uint,
    feasibility:          uint,
    team-capacity:        uint,
    innovation:           uint,
    scalability:          uint,
    total:                uint,
    comment:              (string-ascii 256),
    scored-block:         uint
  }
)

;; --- Milestones ---
(define-map milestones
  { project-id: uint, milestone-index: uint }
  {
    description:     (string-ascii 256),
    target-block:    uint,
    pct-of-award:    uint,
    completed:       bool,
    verified-by:     (optional principal),
    completed-block: (optional uint),
    disbursed:       bool
  }
)

;; --- Impact Reports ---
(define-map impact-reports
  { project-id: uint }
  {
    co2-kg-sequestered: uint,
    trees-planted:      uint,
    area-hectares:      uint,
    water-liters-saved: uint,
    beneficiaries:      uint,
    renewable-kwh:      uint,
    report-uri:         (string-ascii 256),
    submitted-block:    uint,
    verified:           bool,
    verified-by:        (optional principal)
  }
)

;; --- Treasury contributions ---
(define-map contributions
  { contributor: principal }
  { total-contributed: uint, last-block: uint }
)

;; --- Admin / governance roles ---
(define-map admins
  { addr: principal }
  { active: bool }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-admin (addr principal))
  (default-to false (get active (map-get? admins { addr: addr })))
)

(define-private (is-owner-or-admin (addr principal))
  (or (is-eq addr CONTRACT-OWNER) (is-admin addr))
)

(define-private (is-round-reviewer (round-id uint) (addr principal))
  (default-to false
    (get active (map-get? round-reviewers { round-id: round-id, reviewer: addr }))
  )
)

(define-private (score-valid (s uint))
  (<= s MAX-SCORE-PER-DIMENSION)
)

(define-private (calc-funding-threshold)
  (/ (* MAX-TOTAL-SCORE FUNDING-THRESHOLD-PCT) u100)
)

(define-private (get-reviewer-count (round-id uint))
  (default-to u0
    (get count (map-get? round-reviewer-count { round-id: round-id }))
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

(define-read-only (get-round (round-id uint))
  (map-get? grant-rounds { round-id: round-id })
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-project-categories (project-id uint))
  (map-get? project-categories { project-id: project-id })
)

(define-read-only (get-score (project-id uint) (reviewer principal))
  (map-get? project-scores { project-id: project-id, reviewer: reviewer })
)

(define-read-only (get-milestone (project-id uint) (milestone-index uint))
  (map-get? milestones { project-id: project-id, milestone-index: milestone-index })
)

(define-read-only (get-impact-report (project-id uint))
  (map-get? impact-reports { project-id: project-id })
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-total-disbursed)
  (var-get total-disbursed)
)

(define-read-only (get-contribution (contributor principal))
  (map-get? contributions { contributor: contributor })
)

(define-read-only (get-round-reviewer-info (round-id uint) (reviewer principal))
  (map-get? round-reviewers { round-id: round-id, reviewer: reviewer })
)

(define-read-only (check-is-admin (addr principal))
  (is-admin addr)
)

(define-read-only (get-funding-threshold)
  (calc-funding-threshold)
)

(define-read-only (project-meets-threshold (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project
      (let
        (
          (reviewer-count (get reviewer-count project))
          (total-score    (get total-score project))
        )
        (if (is-eq reviewer-count u0)
          false
          (>= (/ total-score reviewer-count) (calc-funding-threshold))
        )
      )
    false
  )
)

(define-read-only (get-average-score (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project
      (let ((rc (get reviewer-count project)))
        (if (is-eq rc u0)
          u0
          (/ (get total-score project) rc)
        )
      )
    u0
  )
)

(define-read-only (get-next-round-id)
  (var-get next-round-id)
)

(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

;; ============================================================
;; ADMIN MANAGEMENT
;; ============================================================

(define-public (add-admin (addr principal))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq addr CONTRACT-OWNER)) ERR-INVALID-PARAM)
    (map-set admins { addr: addr } { active: true })
    (ok true)
  )
)

(define-public (remove-admin (addr principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set admins { addr: addr } { active: false })
    (ok true)
  )
)

;; ============================================================
;; TREASURY MANAGEMENT
;; ============================================================

(define-public (fund-treasury (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-PARAM)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (match (map-get? contributions { contributor: tx-sender })
      existing
        (map-set contributions
          { contributor: tx-sender }
          {
            total-contributed: (+ (get total-contributed existing) amount),
            last-block:        stacks-block-height
          }
        )
      (map-set contributions
        { contributor: tx-sender }
        { total-contributed: amount, last-block: stacks-block-height }
      )
    )
    (ok (var-get treasury-balance))
  )
)

;; ============================================================
;; GRANT ROUND MANAGEMENT
;; ============================================================

(define-public (create-round
  (title             (string-ascii 128))
  (description       (string-ascii 512))
  (total-pool        uint)
  (start-block       uint)
  (end-block         uint)
  (scoring-end-block uint)
)
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-PARAM)
    (asserts! (> total-pool u0) ERR-INVALID-PARAM)
    (asserts! (> end-block start-block) ERR-INVALID-PARAM)
    (asserts! (> scoring-end-block end-block) ERR-INVALID-PARAM)
    (asserts! (>= (var-get treasury-balance) total-pool) ERR-INSUFFICIENT-FUNDS)
    (let
      (
        (round-id (var-get next-round-id))
      )
      (map-set grant-rounds
        { round-id: round-id }
        {
          title:             title,
          description:       description,
          total-pool:        total-pool,
          remaining-pool:    total-pool,
          start-block:       start-block,
          end-block:         end-block,
          scoring-end-block: scoring-end-block,
          status:            u0,
          project-count:     u0,
          funded-count:      u0,
          created-by:        tx-sender
        }
      )
      (var-set treasury-balance (- (var-get treasury-balance) total-pool))
      (var-set next-round-id (+ round-id u1))
      (ok round-id)
    )
  )
)

(define-public (open-round (round-id uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? grant-rounds { round-id: round-id })
      round
        (begin
          (asserts! (is-eq (get status round) u0) ERR-ROUND-ACTIVE)
          (map-set grant-rounds
            { round-id: round-id }
            (merge round { status: u1 })
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

(define-public (close-round-for-scoring (round-id uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? grant-rounds { round-id: round-id })
      round
        (begin
          (asserts! (is-eq (get status round) u1) ERR-ROUND-CLOSED)
          (map-set grant-rounds
            { round-id: round-id }
            (merge round { status: u2 })
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

(define-public (finalize-round (round-id uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? grant-rounds { round-id: round-id })
      round
        (begin
          (asserts! (is-eq (get status round) u2) ERR-INVALID-PARAM)
          (map-set grant-rounds
            { round-id: round-id }
            (merge round { status: u3 })
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; REVIEWER MANAGEMENT
;; ============================================================

(define-public (add-reviewer (round-id uint) (reviewer principal))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts!
      (is-some (map-get? grant-rounds { round-id: round-id }))
      ERR-NOT-FOUND
    )
    (let ((current-count (get-reviewer-count round-id)))
      (asserts! (< current-count MAX-REVIEWERS) ERR-INVALID-PARAM)
      (map-set round-reviewers
        { round-id: round-id, reviewer: reviewer }
        { active: true, review-count: u0 }
      )
      (map-set round-reviewer-count
        { round-id: round-id }
        { count: (+ current-count u1) }
      )
      (ok true)
    )
  )
)

(define-public (remove-reviewer (round-id uint) (reviewer principal))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? round-reviewers { round-id: round-id, reviewer: reviewer })
      rr
        (begin
          (map-set round-reviewers
            { round-id: round-id, reviewer: reviewer }
            (merge rr { active: false })
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; PROJECT APPLICATION
;; ============================================================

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
)
  (begin
    (asserts! (> (len title) u0) ERR-INVALID-PARAM)
    (asserts! (> requested-amount u0) ERR-INVALID-PARAM)
    (asserts! (> milestone-count u0) ERR-INVALID-PARAM)
    (asserts! (<= milestone-count u10) ERR-INVALID-PARAM)
    (match (map-get? grant-rounds { round-id: round-id })
      round
        (begin
          (asserts! (is-eq (get status round) u1) ERR-ROUND-CLOSED)
          (asserts!
            (<= requested-amount (get remaining-pool round))
            ERR-INSUFFICIENT-FUNDS
          )
          (let
            (
              (project-id (var-get next-project-id))
            )
            (map-set projects
              { project-id: project-id }
              {
                round-id:         round-id,
                title:            title,
                description:      description,
                applicant:        tx-sender,
                requested-amount: requested-amount,
                awarded-amount:   u0,
                total-score:      u0,
                reviewer-count:   u0,
                status:           u0,
                milestone-count:  milestone-count,
                milestones-done:  u0,
                impact-verified:  false,
                submitted-block:  stacks-block-height
              }
            )
            (map-set project-categories
              { project-id: project-id }
              {
                reforestation:      reforestation,
                renewable-energy:   renewable-energy,
                ocean-cleanup:      ocean-cleanup,
                biodiversity:       biodiversity,
                carbon-capture:     carbon-capture,
                sustainable-ag:     sustainable-ag,
                water-conservation: water-conservation,
                other:              other
              }
            )
            (map-set grant-rounds
              { round-id: round-id }
              (merge round
                { project-count: (+ (get project-count round) u1) }
              )
            )
            (var-set next-project-id (+ project-id u1))
            (ok project-id)
          )
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; MILESTONE SETUP
;; ============================================================

;; Called by the project applicant to define a milestone before scoring begins.
;; pct-of-award values across all milestones should sum to 100 (caller responsibility).
(define-public (add-milestone
  (project-id      uint)
  (milestone-index uint)
  (description     (string-ascii 256))
  (target-block    uint)
  (pct-of-award    uint)
)
  (begin
    (asserts! (> (len description) u0) ERR-INVALID-PARAM)
    (asserts! (> pct-of-award u0) ERR-INVALID-PARAM)
    (asserts! (<= pct-of-award u100) ERR-INVALID-PARAM)
    (match (map-get? projects { project-id: project-id })
      project
        (begin
          (asserts! (is-eq (get applicant project) tx-sender) ERR-NOT-AUTHORIZED)
          (asserts! (is-eq (get status project) u0) ERR-GRANT-ACTIVE)
          (asserts!
            (< milestone-index (get milestone-count project))
            ERR-MILESTONE-INVALID
          )
          (map-set milestones
            { project-id: project-id, milestone-index: milestone-index }
            {
              description:     description,
              target-block:    target-block,
              pct-of-award:    pct-of-award,
              completed:       false,
              verified-by:     none,
              completed-block: none,
              disbursed:       false
            }
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; SCORING
;; ============================================================

(define-public (score-project
  (project-id           uint)
  (environmental-impact uint)
  (feasibility          uint)
  (team-capacity        uint)
  (innovation           uint)
  (scalability          uint)
  (comment              (string-ascii 256))
)
  (begin
    (asserts! (score-valid environmental-impact) ERR-SCORE-OUT-OF-RANGE)
    (asserts! (score-valid feasibility)          ERR-SCORE-OUT-OF-RANGE)
    (asserts! (score-valid team-capacity)        ERR-SCORE-OUT-OF-RANGE)
    (asserts! (score-valid innovation)           ERR-SCORE-OUT-OF-RANGE)
    (asserts! (score-valid scalability)          ERR-SCORE-OUT-OF-RANGE)
    (match (map-get? projects { project-id: project-id })
      project
        (begin
          (asserts!
            (is-round-reviewer (get round-id project) tx-sender)
            ERR-NOT-REVIEWER
          )
          (match (map-get? grant-rounds { round-id: (get round-id project) })
            round
              (begin
                (asserts! (is-eq (get status round) u2) ERR-ROUND-CLOSED)
                (asserts!
                  (is-none
                    (map-get? project-scores
                      { project-id: project-id, reviewer: tx-sender }
                    )
                  )
                  ERR-ALREADY-VOTED
                )
                (let
                  (
                    (total
                      (+
                        environmental-impact
                        (+ feasibility
                           (+ team-capacity
                              (+ innovation scalability)
                           )
                        )
                      )
                    )
                  )
                  (map-set project-scores
                    { project-id: project-id, reviewer: tx-sender }
                    {
                      environmental-impact: environmental-impact,
                      feasibility:          feasibility,
                      team-capacity:        team-capacity,
                      innovation:           innovation,
                      scalability:          scalability,
                      total:                total,
                      comment:              comment,
                      scored-block:         stacks-block-height
                    }
                  )
                  (map-set projects
                    { project-id: project-id }
                    (merge project
                      {
                        total-score:    (+ (get total-score project) total),
                        reviewer-count: (+ (get reviewer-count project) u1)
                      }
                    )
                  )
                  (match
                    (map-get? round-reviewers
                      { round-id: (get round-id project), reviewer: tx-sender }
                    )
                    rr
                      (map-set round-reviewers
                        { round-id: (get round-id project), reviewer: tx-sender }
                        (merge rr { review-count: (+ (get review-count rr) u1) })
                      )
                    true
                  )
                  (ok total)
                )
              )
            ERR-NOT-FOUND
          )
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; GRANT AWARD
;; ============================================================

;; Admin approves a project after scoring. Sets awarded-amount and marks it funded.
(define-public (award-grant (project-id uint) (awarded-amount uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> awarded-amount u0) ERR-INVALID-PARAM)
    (match (map-get? projects { project-id: project-id })
      project
        (begin
          (asserts! (is-eq (get status project) u0) ERR-GRANT-ACTIVE)
          (asserts! (project-meets-threshold project-id) ERR-INVALID-PARAM)
          (match (map-get? grant-rounds { round-id: (get round-id project) })
            round
              (begin
                (asserts! (is-eq (get status round) u3) ERR-ROUND-ACTIVE)
                (asserts!
                  (<= awarded-amount (get remaining-pool round))
                  ERR-INSUFFICIENT-FUNDS
                )
                (map-set projects
                  { project-id: project-id }
                  (merge project
                    {
                      status:         u3,
                      awarded-amount: awarded-amount
                    }
                  )
                )
                (map-set grant-rounds
                  { round-id: (get round-id project) }
                  (merge round
                    {
                      remaining-pool: (- (get remaining-pool round) awarded-amount),
                      funded-count:   (+ (get funded-count round) u1)
                    }
                  )
                )
                (ok true)
              )
            ERR-NOT-FOUND
          )
        )
      ERR-NOT-FOUND
    )
  )
)

(define-public (reject-project (project-id uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? projects { project-id: project-id })
      project
        (begin
          (asserts! (is-eq (get status project) u0) ERR-GRANT-ACTIVE)
          (map-set projects
            { project-id: project-id }
            (merge project { status: u2 })
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; MILESTONE VERIFICATION AND DISBURSEMENT
;; ============================================================

;; Admin verifies a milestone is complete and triggers proportional STX disbursement.
(define-public (complete-milestone (project-id uint) (milestone-index uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? projects { project-id: project-id })
      project
        (begin
          (asserts! (is-eq (get status project) u3) ERR-GRANT-CLOSED)
          (match
            (map-get? milestones
              { project-id: project-id, milestone-index: milestone-index }
            )
            milestone
              (begin
                (asserts! (not (get completed milestone)) ERR-MILESTONE-COMPLETE)
                (asserts! (not (get disbursed milestone)) ERR-MILESTONE-COMPLETE)
                (let
                  (
                    (awarded  (get awarded-amount project))
                    (pct      (get pct-of-award milestone))
                    (disburse (/ (* awarded pct) u100))
                  )
                  (asserts! (> disburse u0) ERR-INVALID-PARAM)
                  (try!
                    (as-contract
                      (stx-transfer? disburse tx-sender (get applicant project))
                    )
                  )
                  (var-set total-disbursed (+ (var-get total-disbursed) disburse))
                  (map-set milestones
                    { project-id: project-id, milestone-index: milestone-index }
                    (merge milestone
                      {
                        completed:       true,
                        verified-by:     (some tx-sender),
                        completed-block: (some stacks-block-height),
                        disbursed:       true
                      }
                    )
                  )
                  (let
                    (
                      (new-done  (+ (get milestones-done project) u1))
                      (total-ms  (get milestone-count project))
                    )
                    (map-set projects
                      { project-id: project-id }
                      (merge project
                        {
                          milestones-done: new-done,
                          status: (if (>= new-done total-ms) u4 u3)
                        }
                      )
                    )
                  )
                  (ok disburse)
                )
              )
            ERR-MILESTONE-INVALID
          )
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; IMPACT REPORTING
;; ============================================================

;; Project applicant submits an impact report once work is underway or complete.
(define-public (submit-impact-report
  (project-id         uint)
  (co2-kg-sequestered uint)
  (trees-planted      uint)
  (area-hectares      uint)
  (water-liters-saved uint)
  (beneficiaries      uint)
  (renewable-kwh      uint)
  (report-uri         (string-ascii 256))
)
  (begin
    (asserts! (> (len report-uri) u0) ERR-INVALID-PARAM)
    (match (map-get? projects { project-id: project-id })
      project
        (begin
          (asserts! (is-eq (get applicant project) tx-sender) ERR-NOT-AUTHORIZED)
          (asserts!
            (or (is-eq (get status project) u3) (is-eq (get status project) u4))
            ERR-GRANT-CLOSED
          )
          (asserts!
            (is-none (map-get? impact-reports { project-id: project-id }))
            ERR-IMPACT-REPORTED
          )
          (map-set impact-reports
            { project-id: project-id }
            {
              co2-kg-sequestered: co2-kg-sequestered,
              trees-planted:      trees-planted,
              area-hectares:      area-hectares,
              water-liters-saved: water-liters-saved,
              beneficiaries:      beneficiaries,
              renewable-kwh:      renewable-kwh,
              report-uri:         report-uri,
              submitted-block:    stacks-block-height,
              verified:           false,
              verified-by:        none
            }
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; Admin verifies the impact report, updating the project's impact-verified flag.
(define-public (verify-impact-report (project-id uint))
  (begin
    (asserts! (is-owner-or-admin tx-sender) ERR-NOT-AUTHORIZED)
    (match (map-get? impact-reports { project-id: project-id })
      report
        (begin
          (asserts! (not (get verified report)) ERR-IMPACT-REPORTED)
          (map-set impact-reports
            { project-id: project-id }
            (merge report
              {
                verified:    true,
                verified-by: (some tx-sender)
              }
            )
          )
          (match (map-get? projects { project-id: project-id })
            project
              (map-set projects
                { project-id: project-id }
                (merge project { impact-verified: true })
              )
            true
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; RECLAIM UNALLOCATED ROUND FUNDS
;; ============================================================

;; After a round is fully closed, the owner can reclaim the remaining pool
;; funds back into the shared treasury for future rounds.
(define-public (reclaim-round-remainder (round-id uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (match (map-get? grant-rounds { round-id: round-id })
      round
        (begin
          (asserts! (is-eq (get status round) u3) ERR-ROUND-ACTIVE)
          (let ((remainder (get remaining-pool round)))
            (if (> remainder u0)
              (begin
                (var-set treasury-balance (+ (var-get treasury-balance) remainder))
                (map-set grant-rounds
                  { round-id: round-id }
                  (merge round { remaining-pool: u0, status: u4 })
                )
                (ok remainder)
              )
              (begin
                (map-set grant-rounds
                  { round-id: round-id }
                  (merge round { status: u4 })
                )
                (ok u0)
              )
            )
          )
        )
      ERR-NOT-FOUND
    )
  )
)

;; ============================================================
;; EMERGENCY WITHDRAW (owner only)
;; ============================================================

(define-public (emergency-withdraw (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAM)
    (asserts! (<= amount (var-get treasury-balance)) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (ok amount)
  )
)
