;; NGO Microgrant Platform Contract
;; Handles grant program creation, proposal submission, verification, and instant disbursement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-program-inactive (err u107))
(define-constant err-program-closed (err u108))
(define-constant err-already-approved (err u109))
(define-constant err-already-rejected (err u110))
(define-constant err-proposal-not-approved (err u111))
(define-constant err-already-disbursed (err u112))
(define-constant err-invalid-reviewer (err u113))
(define-constant err-milestone-not-found (err u114))
(define-constant err-invalid-milestone (err u115))

;; Data Variables
(define-data-var program-nonce uint u0)
(define-data-var proposal-nonce uint u0)
(define-data-var milestone-nonce uint u0)

;; Data Maps

;; Grant Programs
(define-map grant-programs
  { program-id: uint }
  {
    ngo-admin: principal,
    program-name: (string-ascii 100),
    description: (string-utf8 500),
    total-budget: uint,
    remaining-budget: uint,
    max-grant-amount: uint,
    min-grant-amount: uint,
    is-active: bool,
    is-open: bool,
    created-at: uint,
    application-deadline: uint,
    total-proposals: uint,
    approved-count: uint,
    disbursed-count: uint
  }
)

;; Proposals
(define-map proposals
  { proposal-id: uint }
  {
    program-id: uint,
    applicant: principal,
    project-name: (string-ascii 100),
    description: (string-utf8 500),
    requested-amount: uint,
    duration-days: uint,
    status: (string-ascii 20),
    reviewer: (optional principal),
    review-notes: (string-utf8 300),
    score: uint,
    submitted-at: uint,
    reviewed-at: uint,
    disbursed: bool,
    disbursed-at: uint,
    milestones-completed: uint,
    total-milestones: uint
  }
)

;; Reviewers authorized for programs
(define-map program-reviewers
  { program-id: uint, reviewer: principal }
  { authorized: bool, reviews-completed: uint }
)

;; Milestones for proposals
(define-map proposal-milestones
  { milestone-id: uint }
  {
    proposal-id: uint,
    description: (string-utf8 200),
    target-date: uint,
    completed: bool,
    completed-at: uint,
    verification-notes: (string-utf8 200)
  }
)

;; Disbursement records
(define-map disbursements
  { proposal-id: uint }
  {
    amount: uint,
    recipient: principal,
    disbursed-by: principal,
    timestamp: uint,
    transaction-memo: (string-utf8 200)
  }
)

;; Program statistics
(define-map program-stats
  { program-id: uint }
  {
    total-disbursed: uint,
    avg-grant-size: uint,
    success-rate: uint,
    active-projects: uint
  }
)

;; Read-only functions

(define-read-only (get-program (program-id uint))
  (map-get? grant-programs { program-id: program-id })
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-program-stats (program-id uint))
  (map-get? program-stats { program-id: program-id })
)

(define-read-only (get-disbursement (proposal-id uint))
  (map-get? disbursements { proposal-id: proposal-id })
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? proposal-milestones { milestone-id: milestone-id })
)

(define-read-only (is-reviewer (program-id uint) (reviewer principal))
  (default-to 
    false
    (get authorized (map-get? program-reviewers { program-id: program-id, reviewer: reviewer }))
  )
)

(define-read-only (get-current-program-nonce)
  (var-get program-nonce)
)

(define-read-only (get-current-proposal-nonce)
  (var-get proposal-nonce)
)

(define-read-only (get-current-milestone-nonce)
  (var-get milestone-nonce)
)

;; Public functions

;; Create a new grant program
(define-public (create-grant-program
    (program-name (string-ascii 100))
    (description (string-utf8 500))
    (total-budget uint)
    (max-grant-amount uint)
    (min-grant-amount uint)
    (application-deadline uint)
  )
  (let
    (
      (new-program-id (+ (var-get program-nonce) u1))
    )
    (asserts! (> total-budget u0) err-invalid-amount)
    (asserts! (> max-grant-amount min-grant-amount) err-invalid-amount)
    (asserts! (<= max-grant-amount total-budget) err-invalid-amount)
    (asserts! (> application-deadline burn-block-height) err-invalid-amount)
    
    (map-set grant-programs
      { program-id: new-program-id }
      {
        ngo-admin: tx-sender,
        program-name: program-name,
        description: description,
        total-budget: total-budget,
        remaining-budget: total-budget,
        max-grant-amount: max-grant-amount,
        min-grant-amount: min-grant-amount,
        is-active: true,
        is-open: true,
        created-at: burn-block-height,
        application-deadline: application-deadline,
        total-proposals: u0,
        approved-count: u0,
        disbursed-count: u0
      }
    )
    
    (map-set program-stats
      { program-id: new-program-id }
      {
        total-disbursed: u0,
        avg-grant-size: u0,
        success-rate: u0,
        active-projects: u0
      }
    )
    
    (var-set program-nonce new-program-id)
    (ok new-program-id)
  )
)

;; Add authorized reviewer to a program
(define-public (add-reviewer (program-id uint) (reviewer principal))
  (let
    (
      (program (unwrap! (map-get? grant-programs { program-id: program-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get ngo-admin program)) err-unauthorized)
    
    (ok (map-set program-reviewers
      { program-id: program-id, reviewer: reviewer }
      { authorized: true, reviews-completed: u0 }
    ))
  )
)

;; Submit a proposal for grant funding
(define-public (submit-proposal
    (program-id uint)
    (project-name (string-ascii 100))
    (description (string-utf8 500))
    (requested-amount uint)
    (duration-days uint)
    (total-milestones uint)
  )
  (let
    (
      (program (unwrap! (map-get? grant-programs { program-id: program-id }) err-not-found))
      (new-proposal-id (+ (var-get proposal-nonce) u1))
    )
    (asserts! (get is-active program) err-program-inactive)
    (asserts! (get is-open program) err-program-closed)
    (asserts! (<= burn-block-height (get application-deadline program)) err-program-closed)
    (asserts! (>= requested-amount (get min-grant-amount program)) err-invalid-amount)
    (asserts! (<= requested-amount (get max-grant-amount program)) err-invalid-amount)
    (asserts! (<= requested-amount (get remaining-budget program)) err-insufficient-funds)
    (asserts! (> total-milestones u0) err-invalid-milestone)
    
    (map-set proposals
      { proposal-id: new-proposal-id }
      {
        program-id: program-id,
        applicant: tx-sender,
        project-name: project-name,
        description: description,
        requested-amount: requested-amount,
        duration-days: duration-days,
        status: "pending",
        reviewer: none,
        review-notes: u"",
        score: u0,
        submitted-at: burn-block-height,
        reviewed-at: u0,
        disbursed: false,
        disbursed-at: u0,
        milestones-completed: u0,
        total-milestones: total-milestones
      }
    )
    
    (map-set grant-programs
      { program-id: program-id }
      (merge program { total-proposals: (+ (get total-proposals program) u1) })
    )
    
    (var-set proposal-nonce new-proposal-id)
    (ok new-proposal-id)
  )
)

;; Review and approve a proposal
(define-public (approve-proposal
    (proposal-id uint)
    (review-notes (string-utf8 300))
    (score uint)
  )
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (program (unwrap! (map-get? grant-programs { program-id: (get program-id proposal) }) err-not-found))
    )
    (asserts! 
      (or 
        (is-eq tx-sender (get ngo-admin program))
        (is-reviewer (get program-id proposal) tx-sender)
      )
      err-unauthorized
    )
    (asserts! (is-eq (get status proposal) "pending") err-invalid-status)
    (asserts! (<= score u100) err-invalid-amount)
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        status: "approved",
        reviewer: (some tx-sender),
        review-notes: review-notes,
        score: score,
        reviewed-at: burn-block-height
      })
    )
    
    (map-set grant-programs
      { program-id: (get program-id proposal) }
      (merge program { approved-count: (+ (get approved-count program) u1) })
    )
    
    (if (is-reviewer (get program-id proposal) tx-sender)
      (let
        (
          (reviewer-record (unwrap! (map-get? program-reviewers 
            { program-id: (get program-id proposal), reviewer: tx-sender }) 
            err-invalid-reviewer))
        )
        (map-set program-reviewers
          { program-id: (get program-id proposal), reviewer: tx-sender }
          (merge reviewer-record { reviews-completed: (+ (get reviews-completed reviewer-record) u1) })
        )
      )
      true
    )
    
    (ok true)
  )
)

;; Reject a proposal
(define-public (reject-proposal
    (proposal-id uint)
    (review-notes (string-utf8 300))
  )
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (program (unwrap! (map-get? grant-programs { program-id: (get program-id proposal) }) err-not-found))
    )
    (asserts! 
      (or 
        (is-eq tx-sender (get ngo-admin program))
        (is-reviewer (get program-id proposal) tx-sender)
      )
      err-unauthorized
    )
    (asserts! (is-eq (get status proposal) "pending") err-invalid-status)
    
    (ok (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        status: "rejected",
        reviewer: (some tx-sender),
        review-notes: review-notes,
        reviewed-at: burn-block-height
      })
    ))
  )
)

;; Disburse funds to approved proposal
(define-public (disburse-grant (proposal-id uint) (memo (string-utf8 200)))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (program (unwrap! (map-get? grant-programs { program-id: (get program-id proposal) }) err-not-found))
      (stats (unwrap! (map-get? program-stats { program-id: (get program-id proposal) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get ngo-admin program)) err-unauthorized)
    (asserts! (is-eq (get status proposal) "approved") err-proposal-not-approved)
    (asserts! (not (get disbursed proposal)) err-already-disbursed)
    (asserts! (<= (get requested-amount proposal) (get remaining-budget program)) err-insufficient-funds)
    
    (try! (stx-transfer? (get requested-amount proposal) tx-sender (get applicant proposal)))
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        disbursed: true,
        disbursed-at: burn-block-height,
        status: "funded"
      })
    )
    
    (map-set disbursements
      { proposal-id: proposal-id }
      {
        amount: (get requested-amount proposal),
        recipient: (get applicant proposal),
        disbursed-by: tx-sender,
        timestamp: burn-block-height,
        transaction-memo: memo
      }
    )
    
    (let
      (
        (new-remaining (- (get remaining-budget program) (get requested-amount proposal)))
        (new-disbursed-count (+ (get disbursed-count program) u1))
        (new-total-disbursed (+ (get total-disbursed stats) (get requested-amount proposal)))
        (new-avg (/ new-total-disbursed new-disbursed-count))
      )
      (map-set grant-programs
        { program-id: (get program-id proposal) }
        (merge program {
          remaining-budget: new-remaining,
          disbursed-count: new-disbursed-count
        })
      )
      
      (map-set program-stats
        { program-id: (get program-id proposal) }
        (merge stats {
          total-disbursed: new-total-disbursed,
          avg-grant-size: new-avg,
          active-projects: (+ (get active-projects stats) u1)
        })
      )
    )
    
    (ok true)
  )
)

;; Add milestone to a proposal
(define-public (add-milestone
    (proposal-id uint)
    (description (string-utf8 200))
    (target-date uint)
  )
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (new-milestone-id (+ (var-get milestone-nonce) u1))
    )
    (asserts! (is-eq tx-sender (get applicant proposal)) err-unauthorized)
    (asserts! (> target-date burn-block-height) err-invalid-amount)
    
    (map-set proposal-milestones
      { milestone-id: new-milestone-id }
      {
        proposal-id: proposal-id,
        description: description,
        target-date: target-date,
        completed: false,
        completed-at: u0,
        verification-notes: u""
      }
    )
    
    (var-set milestone-nonce new-milestone-id)
    (ok new-milestone-id)
  )
)

;; Mark milestone as completed
(define-public (complete-milestone
    (milestone-id uint)
    (verification-notes (string-utf8 200))
  )
  (let
    (
      (milestone (unwrap! (map-get? proposal-milestones { milestone-id: milestone-id }) err-milestone-not-found))
      (proposal (unwrap! (map-get? proposals { proposal-id: (get proposal-id milestone) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant proposal)) err-unauthorized)
    (asserts! (not (get completed milestone)) err-already-approved)
    
    (map-set proposal-milestones
      { milestone-id: milestone-id }
      (merge milestone {
        completed: true,
        completed-at: burn-block-height,
        verification-notes: verification-notes
      })
    )
    
    (map-set proposals
      { proposal-id: (get proposal-id milestone) }
      (merge proposal {
        milestones-completed: (+ (get milestones-completed proposal) u1)
      })
    )
    
    (ok true)
  )
)

;; Close a program to new applications
(define-public (close-program (program-id uint))
  (let
    (
      (program (unwrap! (map-get? grant-programs { program-id: program-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get ngo-admin program)) err-unauthorized)
    
    (ok (map-set grant-programs
      { program-id: program-id }
      (merge program { is-open: false })
    ))
  )
)

;; Deactivate a program completely
(define-public (deactivate-program (program-id uint))
  (let
    (
      (program (unwrap! (map-get? grant-programs { program-id: program-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get ngo-admin program)) err-unauthorized)
    
    (ok (map-set grant-programs
      { program-id: program-id }
      (merge program { is-active: false, is-open: false })
    ))
  )
)

;; Update program budget
(define-public (add-program-funds (program-id uint) (additional-funds uint))
  (let
    (
      (program (unwrap! (map-get? grant-programs { program-id: program-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get ngo-admin program)) err-unauthorized)
    (asserts! (> additional-funds u0) err-invalid-amount)
    
    (ok (map-set grant-programs
      { program-id: program-id }
      (merge program {
        total-budget: (+ (get total-budget program) additional-funds),
        remaining-budget: (+ (get remaining-budget program) additional-funds)
      })
    ))
  )
)

;; Submit progress report
(define-public (submit-progress-report
    (proposal-id uint)
    (report-notes (string-utf8 300))
  )
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant proposal)) err-unauthorized)
    (asserts! (get disbursed proposal) err-proposal-not-approved)
    
    (ok (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { review-notes: report-notes })
    ))
  )
)

;; title: microgrant-platform
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

