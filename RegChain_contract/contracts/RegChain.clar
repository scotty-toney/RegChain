;; title: RegChain
;; version: 1.0.0
;; summary: Industry Protocol Governance with Multi-Stakeholder Participation and Enforcement Oracle Integration
;; description:
;;   RegChain is a decentralized governance contract that enables industry protocol management
;;   through multi-stakeholder voting. Registered stakeholders (regulators, operators, observers)
;;   can propose and vote on protocol rules. An enforcement oracle can flag violations and
;;   trigger on-chain enforcement actions against non-compliant participants.

;; ============================================================
;; Constants
;; ============================================================

(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED        (err u100))
(define-constant ERR_ALREADY_REGISTERED  (err u101))
(define-constant ERR_NOT_REGISTERED      (err u102))
(define-constant ERR_PROPOSAL_NOT_FOUND  (err u103))
(define-constant ERR_ALREADY_VOTED       (err u104))
(define-constant ERR_VOTING_CLOSED       (err u105))
(define-constant ERR_VOTING_OPEN         (err u106))
(define-constant ERR_QUORUM_NOT_MET      (err u107))
(define-constant ERR_ALREADY_EXECUTED    (err u108))
(define-constant ERR_VIOLATION_NOT_FOUND (err u109))
(define-constant ERR_ALREADY_ENFORCED    (err u110))
(define-constant ERR_INVALID_ROLE        (err u111))
(define-constant ERR_INVALID_PARAM       (err u112))
(define-constant ERR_NOT_SUSPENDED       (err u113))

;; Stakeholder role identifiers
(define-constant ROLE_REGULATOR  u1)   ;; Full governance rights + enforcement review
(define-constant ROLE_OPERATOR   u2)   ;; Can propose and vote on protocols
(define-constant ROLE_OBSERVER   u3)   ;; Read-only participant; can report violations

;; Proposal states
(define-constant STATE_ACTIVE    u1)
(define-constant STATE_PASSED    u2)
(define-constant STATE_REJECTED  u3)
(define-constant STATE_EXECUTED  u4)

;; Quorum threshold: proposals need >= 51% of registered voting stakeholders
(define-constant QUORUM_NUMERATOR   u51)
(define-constant QUORUM_DENOMINATOR u100)

;; Default voting duration in blocks (~1 day at 10-min block times)
(define-constant DEFAULT_VOTING_DURATION u144)

;; ============================================================
;; Data Variables
;; ============================================================

(define-data-var next-proposal-id   uint u1)
(define-data-var next-violation-id  uint u1)
(define-data-var stakeholder-count  uint u0)   ;; Regulators + Operators (eligible voters)
(define-data-var voting-duration    uint DEFAULT_VOTING_DURATION)

;; The enforcement oracle address (set by CONTRACT_OWNER, can be updated)
(define-data-var enforcement-oracle  principal CONTRACT_OWNER)

;; ============================================================
;; Data Maps
;; ============================================================

;; Stakeholder registry
(define-map stakeholders
    { address: principal }
    {
        role:            uint,        ;; ROLE_REGULATOR | ROLE_OPERATOR | ROLE_OBSERVER
        name:            (string-ascii 64),
        registered-at:   uint,        ;; block height
        active:          bool,
        suspended:       bool         ;; enforcement suspension flag
    }
)

;; Governance proposals (protocol rules / amendments)
(define-map proposals
    { proposal-id: uint }
    {
        proposer:        principal,
        title:           (string-ascii 80),
        description:     (string-ascii 500),
        start-block:     uint,
        end-block:       uint,
        yes-votes:       uint,
        no-votes:        uint,
        state:           uint,        ;; STATE_* constant
        executed:        bool
    }
)

;; Votes cast on proposals (prevents double-voting)
(define-map proposal-votes
    { proposal-id: uint, voter: principal }
    { support: bool, block-cast: uint }
)

;; Violation reports submitted by oracle
(define-map violations
    { violation-id: uint }
    {
        reported-by:     principal,   ;; oracle address
        offender:        principal,   ;; stakeholder in violation
        description:     (string-ascii 300),
        severity:        uint,        ;; 1=minor, 2=moderate, 3=critical
        reported-at:     uint,
        enforced:        bool,
        enforcement-action: (string-ascii 100)
    }
)

;; Tracks active violation count per stakeholder
(define-map stakeholder-violations
    { address: principal }
    { count: uint }
)

;; ============================================================
;; Private Helper Functions
;; ============================================================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

;; Check if an address is the enforcement oracle
(define-private (is-oracle (caller principal))
    (is-eq caller (var-get enforcement-oracle))
)

;; Check if a stakeholder exists and is active
(define-private (is-active-stakeholder (addr principal))
    (match (map-get? stakeholders { address: addr })
        info (and (get active info) (not (get suspended info)))
        false
    )
)

;; Check if a stakeholder has voting rights (REGULATOR or OPERATOR)
(define-private (can-vote (addr principal))
    (match (map-get? stakeholders { address: addr })
        info
            (and
                (get active info)
                (not (get suspended info))
                (or (is-eq (get role info) ROLE_REGULATOR)
                    (is-eq (get role info) ROLE_OPERATOR))
            )
        false
    )
)

;; Compute whether a proposal has met quorum
;; yes-votes / (yes-votes + no-votes) >= QUORUM_NUMERATOR / QUORUM_DENOMINATOR
(define-private (quorum-met (yes uint) (no uint))
    (let ((total (+ yes no)))
        (if (is-eq total u0)
            false
            (>= (* yes QUORUM_DENOMINATOR) (* QUORUM_NUMERATOR total))
        )
    )
)

;; Increment violation count for a stakeholder
(define-private (increment-violations (addr principal))
    (let ((current (default-to { count: u0 }
                    (map-get? stakeholder-violations { address: addr }))))
        (map-set stakeholder-violations
            { address: addr }
            { count: (+ (get count current) u1) }
        )
    )
)

;; ============================================================
;; Read-Only Functions
;; ============================================================

;; Get stakeholder info
(define-read-only (get-stakeholder (addr principal))
    (map-get? stakeholders { address: addr })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote cast by a specific voter on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

;; Get violation record
(define-read-only (get-violation (violation-id uint))
    (map-get? violations { violation-id: violation-id })
)

;; Get violation count for a stakeholder
(define-read-only (get-stakeholder-violations (addr principal))
    (default-to u0 (get count (map-get? stakeholder-violations { address: addr })))
)

;; Check if a proposal's voting window is currently open
(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        p (and
                (is-eq (get state p) STATE_ACTIVE)
                (>= stacks-block-height (get start-block p))
                (<= stacks-block-height (get end-block p))
          )
        false
    )
)

;; Get contract-level stats
(define-read-only (get-stats)
    {
        stakeholder-count:  (var-get stakeholder-count),
        next-proposal-id:   (var-get next-proposal-id),
        next-violation-id:  (var-get next-violation-id),
        voting-duration:    (var-get voting-duration),
        enforcement-oracle: (var-get enforcement-oracle),
        current-block:      stacks-block-height
    }
)

;; ============================================================
;; Administrative Functions (CONTRACT_OWNER only)
;; ============================================================

;; Update the enforcement oracle address
(define-public (set-enforcement-oracle (new-oracle principal))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (var-set enforcement-oracle new-oracle)
        (ok true)
    )
)

;; Update the default voting duration
(define-public (set-voting-duration (blocks uint))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (asserts! (> blocks u0) ERR_INVALID_PARAM)
        (var-set voting-duration blocks)
        (ok true)
    )
)

;; Deactivate a stakeholder (owner-level removal)
(define-public (deactivate-stakeholder (addr principal))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (match (map-get? stakeholders { address: addr })
            info
                (begin
                    (map-set stakeholders
                        { address: addr }
                        (merge info { active: false })
                    )
                    (var-set stakeholder-count (- (var-get stakeholder-count) u1))
                    (ok true)
                )
            ERR_NOT_REGISTERED
        )
    )
)

;; ============================================================
;; Stakeholder Registration
;; ============================================================

;; Register a new stakeholder (owner-managed onboarding)
(define-public (register-stakeholder
    (addr    principal)
    (role    uint)
    (name    (string-ascii 64)))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (asserts! (is-none (map-get? stakeholders { address: addr })) ERR_ALREADY_REGISTERED)
        (asserts!
            (or (is-eq role ROLE_REGULATOR)
                (is-eq role ROLE_OPERATOR)
                (is-eq role ROLE_OBSERVER))
            ERR_INVALID_ROLE
        )

        (map-set stakeholders
            { address: addr }
            {
                role:           role,
                name:           name,
                registered-at:  stacks-block-height,
                active:         true,
                suspended:      false
            }
        )

        ;; Only regulators and operators count as eligible voters
        (if (or (is-eq role ROLE_REGULATOR) (is-eq role ROLE_OPERATOR))
            (var-set stakeholder-count (+ (var-get stakeholder-count) u1))
            true
        )

        (ok true)
    )
)

;; ============================================================
;; Protocol Governance (Proposals & Voting)
;; ============================================================

;; Create a new protocol governance proposal
(define-public (create-proposal
    (title       (string-ascii 80))
    (description (string-ascii 500)))
    (let ((proposal-id (var-get next-proposal-id)))
        (begin
            (asserts! (is-active-stakeholder tx-sender) ERR_NOT_REGISTERED)
            ;; Observers may not propose; only regulators and operators
            (asserts! (can-vote tx-sender) ERR_UNAUTHORIZED)

            (map-set proposals
                { proposal-id: proposal-id }
                {
                    proposer:    tx-sender,
                    title:       title,
                    description: description,
                    start-block: stacks-block-height,
                    end-block:   (+ stacks-block-height (var-get voting-duration)),
                    yes-votes:   u0,
                    no-votes:    u0,
                    state:       STATE_ACTIVE,
                    executed:    false
                }
            )

            (var-set next-proposal-id (+ proposal-id u1))
            (ok proposal-id)
        )
    )
)

;; Cast a vote on an active proposal
(define-public (cast-vote (proposal-id uint) (support bool))
    (begin
        (asserts! (can-vote tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-proposal-active proposal-id) ERR_VOTING_CLOSED)
        (asserts!
            (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender }))
            ERR_ALREADY_VOTED
        )

        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
                (begin
                    ;; Record the vote
                    (map-set proposal-votes
                        { proposal-id: proposal-id, voter: tx-sender }
                        { support: support, block-cast: stacks-block-height }
                    )

                    ;; Update vote tallies
                    (if support
                        (map-set proposals
                            { proposal-id: proposal-id }
                            (merge proposal { yes-votes: (+ (get yes-votes proposal) u1) })
                        )
                        (map-set proposals
                            { proposal-id: proposal-id }
                            (merge proposal { no-votes: (+ (get no-votes proposal) u1) })
                        )
                    )

                    (ok true)
                )
            ERR_PROPOSAL_NOT_FOUND
        )
    )
)

;; Finalize a proposal after its voting window has closed
;; Anyone may call this to trigger state transition
(define-public (finalize-proposal (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
            (begin
                (asserts! (is-eq (get state proposal) STATE_ACTIVE) ERR_VOTING_OPEN)
                ;; Ensure the voting window has actually closed
                (asserts! (> stacks-block-height (get end-block proposal)) ERR_VOTING_OPEN)

                (let ((yes  (get yes-votes proposal))
                      (no   (get no-votes  proposal))
                      (new-state (if (quorum-met yes no) STATE_PASSED STATE_REJECTED)))
                    (map-set proposals
                        { proposal-id: proposal-id }
                        (merge proposal { state: new-state })
                    )
                    (ok new-state)
                )
            )
        ERR_PROPOSAL_NOT_FOUND
    )
)

;; Execute a passed proposal (marks it as executed on-chain; integration hook)
;; Only regulators or the contract owner may execute
(define-public (execute-proposal (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
            (begin
                (asserts!
                    (or (is-owner)
                        (match (map-get? stakeholders { address: tx-sender })
                            info (is-eq (get role info) ROLE_REGULATOR)
                            false
                        )
                    )
                    ERR_UNAUTHORIZED
                )
                (asserts! (is-eq (get state proposal) STATE_PASSED) ERR_QUORUM_NOT_MET)
                (asserts! (not (get executed proposal)) ERR_ALREADY_EXECUTED)

                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal { state: STATE_EXECUTED, executed: true })
                )

                (ok true)
            )
        ERR_PROPOSAL_NOT_FOUND
    )
)

;; ============================================================
;; Enforcement Oracle Integration
;; ============================================================

;; Oracle reports a compliance violation against a registered stakeholder
(define-public (report-violation
    (offender    principal)
    (description (string-ascii 300))
    (severity    uint))
    (let ((violation-id (var-get next-violation-id)))
        (begin
            (asserts! (is-oracle tx-sender) ERR_UNAUTHORIZED)
            (asserts! (is-some (map-get? stakeholders { address: offender })) ERR_NOT_REGISTERED)
            (asserts!
                (or (is-eq severity u1) (is-eq severity u2) (is-eq severity u3))
                ERR_INVALID_PARAM
            )

            (map-set violations
                { violation-id: violation-id }
                {
                    reported-by:        tx-sender,
                    offender:           offender,
                    description:        description,
                    severity:           severity,
                    reported-at:        stacks-block-height,
                    enforced:           false,
                    enforcement-action: ""
                }
            )

            (increment-violations offender)
            (var-set next-violation-id (+ violation-id u1))
            (ok violation-id)
        )
    )
)

;; Oracle (or regulator) enforces a reported violation
;; Applies a named action (e.g., "suspend", "fine", "warn") and optionally suspends the offender
(define-public (enforce-violation
    (violation-id       uint)
    (action             (string-ascii 100))
    (suspend-offender   bool))
    (begin
        (asserts!
            (or (is-oracle tx-sender)
                (match (map-get? stakeholders { address: tx-sender })
                    info (is-eq (get role info) ROLE_REGULATOR)
                    false
                )
            )
            ERR_UNAUTHORIZED
        )

        (match (map-get? violations { violation-id: violation-id })
            violation
                (begin
                    (asserts! (not (get enforced violation)) ERR_ALREADY_ENFORCED)

                    ;; Mark violation as enforced
                    (map-set violations
                        { violation-id: violation-id }
                        (merge violation
                            {
                                enforced:           true,
                                enforcement-action: action
                            }
                        )
                    )

                    ;; Optionally suspend the offending stakeholder
                    (if suspend-offender
                        (match (map-get? stakeholders { address: (get offender violation) })
                            sh-info
                                (map-set stakeholders
                                    { address: (get offender violation) }
                                    (merge sh-info { suspended: true })
                                )
                            false
                        )
                        true
                    )

                    (ok true)
                )
            ERR_VIOLATION_NOT_FOUND
        )
    )
)

;; Lift a suspension from a stakeholder (owner or regulator only)
(define-public (lift-suspension (addr principal))
    (begin
        (asserts!
            (or (is-owner)
                (match (map-get? stakeholders { address: tx-sender })
                    info (is-eq (get role info) ROLE_REGULATOR)
                    false
                )
            )
            ERR_UNAUTHORIZED
        )

        (match (map-get? stakeholders { address: addr })
            sh-info
                (begin
                    (asserts! (get suspended sh-info) ERR_NOT_SUSPENDED)
                    (map-set stakeholders
                        { address: addr }
                        (merge sh-info { suspended: false })
                    )
                    (ok true)
                )
            ERR_NOT_REGISTERED
        )
    )
)
