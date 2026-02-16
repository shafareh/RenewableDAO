;; title: RenewableDAO
;; version: 1.0.0
;; summary: Clean power governance contract enabling collective voting on renewable adoption and decarbonization targets
;; description: A DAO contract that allows members to propose and vote on renewable energy initiatives,
;;              with escrow-locked implementation funding that is released upon proposal execution.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-proposal-not-found (err u102))
(define-constant err-already-voted (err u103))
(define-constant err-voting-closed (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-proposal-not-passed (err u106))
(define-constant err-already-executed (err u107))
(define-constant err-voting-still-active (err u108))
(define-constant err-invalid-parameters (err u109))

;; Voting duration in blocks (approximately 1 week at 10 min/block)
(define-constant voting-period u1008)

;; Minimum percentage of yes votes required (60%)
(define-constant quorum-percentage u60)

;; data vars
(define-data-var proposal-count uint u0)
(define-data-var total-members uint u0)

;; data maps

;; Track DAO members
(define-map members principal bool)

;; Track member voting power (can be expanded for weighted voting)
(define-map member-voting-power principal uint)

;; Proposal structure
(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-type: (string-ascii 50), ;; e.g., "solar-adoption", "carbon-reduction", "wind-energy"
    target-metric: uint, ;; e.g., MW of capacity, tons of CO2 reduced
    funding-amount: uint, ;; STX locked in escrow
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    executed: bool,
    funds-released: bool
  }
)

;; Track votes per proposal per member
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool } ;; true = yes, false = no
)

;; Escrow funds for each proposal
(define-map proposal-escrow uint uint)

;; public functions

;; Initialize DAO membership
(define-public (join-dao)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? members caller)) (err u110)) ;; err-already-member
    (map-set members caller true)
    (map-set member-voting-power caller u1)
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

;; Create a new proposal with escrow funding
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target-type (string-ascii 50))
    (target-metric uint)
    (funding-amount uint))
  (let
    (
      (proposal-id (+ (var-get proposal-count) u1))
      (caller tx-sender)
    )
    ;; Validate caller is a member
    (asserts! (is-member caller) err-not-member)

    ;; Validate parameters
    (asserts! (> target-metric u0) err-invalid-parameters)
    (asserts! (> funding-amount u0) err-invalid-parameters)

    ;; Transfer funds to contract as escrow
    (try! (stx-transfer? funding-amount caller (as-contract tx-sender)))

    ;; Create proposal
    (map-set proposals proposal-id
      {
        proposer: caller,
        title: title,
        description: description,
        target-type: target-type,
        target-metric: target-metric,
        funding-amount: funding-amount,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height voting-period),
        yes-votes: u0,
        no-votes: u0,
        executed: false,
        funds-released: false
      }
    )

    ;; Store escrow amount
    (map-set proposal-escrow proposal-id funding-amount)

    ;; Increment proposal count
    (var-set proposal-count proposal-id)

    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-yes bool))
  (let
    (
      (caller tx-sender)
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (voting-power (default-to u1 (map-get? member-voting-power caller)))
    )
    ;; Validate caller is a member
    (asserts! (is-member caller) err-not-member)

    ;; Check if voting is still active
    (asserts! (<= stacks-block-height (get end-block proposal)) err-voting-closed)

    ;; Check if already voted
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) err-already-voted)

    ;; Record vote
    (map-set votes { proposal-id: proposal-id, voter: caller } { vote: vote-yes })

    ;; Update vote counts
    (if vote-yes
      (map-set proposals proposal-id
        (merge proposal { yes-votes: (+ (get yes-votes proposal) voting-power) })
      )
      (map-set proposals proposal-id
        (merge proposal { no-votes: (+ (get no-votes proposal) voting-power) })
      )
    )

    (ok true)
  )
)

;; Execute a passed proposal and release escrow funds to proposer
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (escrow-amount (unwrap! (map-get? proposal-escrow proposal-id) err-proposal-not-found))
    )
    ;; Check voting has ended
    (asserts! (> stacks-block-height (get end-block proposal)) err-voting-still-active)

    ;; Check not already executed
    (asserts! (not (get executed proposal)) err-already-executed)

    ;; Check if proposal passed
    (asserts! (has-passed proposal-id) err-proposal-not-passed)

    ;; Mark as executed
    (map-set proposals proposal-id (merge proposal { executed: true, funds-released: true }))

    ;; Release escrow funds to proposer
    (try! (as-contract (stx-transfer? escrow-amount tx-sender (get proposer proposal))))

    (ok true)
  )
)

;; Reclaim funds if proposal failed
(define-public (reclaim-funds (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (escrow-amount (unwrap! (map-get? proposal-escrow proposal-id) err-proposal-not-found))
      (caller tx-sender)
    )
    ;; Check voting has ended
    (asserts! (> stacks-block-height (get end-block proposal)) err-voting-still-active)

    ;; Check caller is the proposer
    (asserts! (is-eq caller (get proposer proposal)) err-owner-only)

    ;; Check not already executed or funds released
    (asserts! (not (get funds-released proposal)) err-already-executed)

    ;; Check if proposal failed
    (asserts! (not (has-passed proposal-id)) err-proposal-not-passed)

    ;; Mark funds as released
    (map-set proposals proposal-id (merge proposal { funds-released: true }))

    ;; Return escrow funds to proposer
    (try! (as-contract (stx-transfer? escrow-amount tx-sender caller)))

    (ok true)
  )
)

;; read only functions

;; Check if an address is a DAO member
(define-read-only (is-member (account principal))
  (default-to false (map-get? members account))
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get voting power of a member
(define-read-only (get-voting-power (account principal))
  (default-to u0 (map-get? member-voting-power account))
)

;; Check if user voted on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get total number of proposals
(define-read-only (get-proposal-count)
  (ok (var-get proposal-count))
)

;; Get total number of members
(define-read-only (get-member-count)
  (ok (var-get total-members))
)

;; Get escrow amount for a proposal
(define-read-only (get-escrow-amount (proposal-id uint))
  (map-get? proposal-escrow proposal-id)
)

;; Check if proposal has passed based on votes
(define-read-only (has-passed (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (let
        (
          (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
        )
        (and
          (> total-votes u0) ;; At least one vote
          (>= (* (get yes-votes proposal) u100) (* total-votes quorum-percentage))
        )
      )
    false
  )
)

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (let
        (
          (voting-active (<= stacks-block-height (get end-block proposal)))
        )
        (ok {
          voting-active: voting-active,
          executed: (get executed proposal),
          passed: (has-passed proposal-id),
          yes-votes: (get yes-votes proposal),
          no-votes: (get no-votes proposal)
        })
      )
    err-proposal-not-found
  )
)

;; Calculate current vote percentage for yes votes
(define-read-only (get-yes-percentage (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (let
        (
          (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
        )
        (if (is-eq total-votes u0)
          (ok u0)
          (ok (/ (* (get yes-votes proposal) u100) total-votes))
        )
      )
    err-proposal-not-found
  )
)
