;; Payouta Smart Contract
;; A decentralized insurance claims processing system with adjusters

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u200))
(define-constant ERR-INVALID-CLAIM-AMOUNT (err u201))
(define-constant ERR-CLAIM-NOT-FOUND (err u202))
(define-constant ERR-CLAIM-ALREADY-SETTLED (err u203))
(define-constant ERR-CLAIM-DEADLINE-PASSED (err u204))
(define-constant ERR-INSUFFICIENT-RESERVES (err u205))
(define-constant ERR-INVALID-CLAIM-STATUS (err u206))
(define-constant ERR-ALREADY-ASSESSED (err u207))
(define-constant ERR-ASSESSMENT-PERIOD-CLOSED (err u208))

;; Contract constants
(define-constant INSURANCE-PROVIDER tx-sender)
(define-constant ASSESSMENT-PERIOD u288) ;; 48 hours in blocks (assuming 10 min blocks)
(define-constant MIN-CLAIM-AMOUNT u5000000) ;; 5 STX minimum

;; Data variables
(define-data-var next-claim-id uint u1)
(define-data-var insurance-reserves uint u0)
(define-data-var total-claims-settled uint u0)

;; Claim status enumeration
(define-constant STATUS-SUBMITTED u0)
(define-constant STATUS-APPROVED u1)
(define-constant STATUS-DENIED u2)
(define-constant STATUS-PAID u3)
(define-constant STATUS-LAPSED u4)

;; Data maps
(define-map insurance-claims
  { claim-id: uint }
  {
    claimant: principal,
    claim-amount: uint,
    incident-description: (string-ascii 256),
    submitted-at: uint,
    deadline: uint,
    claim-status: uint,
    adjuster: (optional principal),
    settlement-date: (optional uint)
  }
)

(define-map policyholder-records
  { holder: principal }
  {
    total-claims: uint,
    total-payouts: uint,
    latest-claim-id: uint
  }
)

(define-map certified-adjusters
  { adjuster: principal }
  { authorized: bool }
)

;; Initialize insurance provider as certified adjuster
(map-set certified-adjusters { adjuster: INSURANCE-PROVIDER } { authorized: true })

;; Private helper functions
(define-private (is-certified-adjuster (user principal))
  (default-to false
    (get authorized (map-get? certified-adjusters { adjuster: user }))
  )
)

(define-private (adjust-reserves (amount uint) (is-contribution bool))
  (let ((current-reserves (var-get insurance-reserves)))
    (if is-contribution
      (var-set insurance-reserves (+ current-reserves amount))
      (var-set insurance-reserves (- current-reserves amount))
    )
  )
)

(define-private (update-policyholder-record (holder principal) (claim-id uint) (amount uint))
  (let ((current-record (default-to 
                         { total-claims: u0, total-payouts: u0, latest-claim-id: u0 }
                         (map-get? policyholder-records { holder: holder }))))
    (map-set policyholder-records 
      { holder: holder }
      {
        total-claims: (+ (get total-claims current-record) u1),
        total-payouts: (+ (get total-payouts current-record) amount),
        latest-claim-id: claim-id
      }
    )
  )
)

;; Public functions

;; Contribute to insurance reserves
(define-public (contribute-reserves (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-CLAIM-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (adjust-reserves amount true)
    (ok amount)
  )
)

;; Submit an insurance claim
(define-public (submit-claim (claim-amount uint) (incident-description (string-ascii 256)))
  (let ((claim-id (var-get next-claim-id))
        (current-block stacks-block-height)
        (deadline-block (+ current-block ASSESSMENT-PERIOD)))
    (begin
      (asserts! (>= claim-amount MIN-CLAIM-AMOUNT) ERR-INVALID-CLAIM-AMOUNT)
      (asserts! (<= (var-get insurance-reserves) claim-amount) ERR-INSUFFICIENT-RESERVES)
      
      (map-set insurance-claims
        { claim-id: claim-id }
        {
          claimant: tx-sender,
          claim-amount: claim-amount,
          incident-description: incident-description,
          submitted-at: current-block,
          deadline: deadline-block,
          claim-status: STATUS-SUBMITTED,
          adjuster: none,
          settlement-date: none
        }
      )
      
      (var-set next-claim-id (+ claim-id u1))
      (ok claim-id)
    )
  )
)

;; Approve a claim (only certified adjusters)
(define-public (approve-claim (claim-id uint))
  (let ((claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (is-certified-adjuster tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get claim-status claim-data) STATUS-SUBMITTED) ERR-INVALID-CLAIM-STATUS)
      (asserts! (<= stacks-block-height (get deadline claim-data)) ERR-ASSESSMENT-PERIOD-CLOSED)
      
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim-data {
          claim-status: STATUS-APPROVED,
          adjuster: (some tx-sender)
        })
      )
      
      (ok true)
    )
  )
)

;; Deny a claim (only certified adjusters)
(define-public (deny-claim (claim-id uint))
  (let ((claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (is-certified-adjuster tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get claim-status claim-data) STATUS-SUBMITTED) ERR-INVALID-CLAIM-STATUS)
      (asserts! (<= stacks-block-height (get deadline claim-data)) ERR-ASSESSMENT-PERIOD-CLOSED)
      
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim-data {
          claim-status: STATUS-DENIED,
          adjuster: (some tx-sender)
        })
      )
      
      (ok true)
    )
  )
)

;; Process an approved claim payout
(define-public (settle-claim (claim-id uint))
  (let ((claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (is-eq (get claim-status claim-data) STATUS-APPROVED) ERR-INVALID-CLAIM-STATUS)
      (asserts! (>= (var-get insurance-reserves) (get claim-amount claim-data)) ERR-INSUFFICIENT-RESERVES)
      
      (try! (as-contract (stx-transfer? (get claim-amount claim-data) tx-sender (get claimant claim-data))))
      
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim-data {
          claim-status: STATUS-PAID,
          settlement-date: (some stacks-block-height)
        })
      )
      
      (adjust-reserves (get claim-amount claim-data) false)
      (update-policyholder-record (get claimant claim-data) claim-id (get claim-amount claim-data))
      (var-set total-claims-settled (+ (var-get total-claims-settled) u1))
      
      (ok (get claim-amount claim-data))
    )
  )
)

;; Mark lapsed claims
(define-public (mark-lapsed-claim (claim-id uint))
  (let ((claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (is-eq (get claim-status claim-data) STATUS-SUBMITTED) ERR-INVALID-CLAIM-STATUS)
      (asserts! (> stacks-block-height (get deadline claim-data)) ERR-CLAIM-DEADLINE-PASSED)
      
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim-data { claim-status: STATUS-LAPSED })
      )
      
      (ok true)
    )
  )
)

;; Certify new adjuster (only insurance provider)
(define-public (certify-adjuster (new-adjuster principal))
  (begin
    (asserts! (is-eq tx-sender INSURANCE-PROVIDER) ERR-UNAUTHORIZED-ACCESS)
    (map-set certified-adjusters { adjuster: new-adjuster } { authorized: true })
    (ok true)
  )
)

;; Revoke adjuster certification (only insurance provider)
(define-public (revoke-adjuster (adjuster principal))
  (begin
    (asserts! (is-eq tx-sender INSURANCE-PROVIDER) ERR-UNAUTHORIZED-ACCESS)
    (map-set certified-adjusters { adjuster: adjuster } { authorized: false })
    (ok true)
  )
)

;; Emergency fund withdrawal (only insurance provider)
(define-public (emergency-withdrawal (amount uint))
  (begin
    (asserts! (is-eq tx-sender INSURANCE-PROVIDER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (>= (var-get insurance-reserves) amount) ERR-INSUFFICIENT-RESERVES)
    
    (try! (as-contract (stx-transfer? amount tx-sender INSURANCE-PROVIDER)))
    (adjust-reserves amount false)
    (ok amount)
  )
)

;; Read-only functions

;; Get claim details
(define-read-only (get-claim-details (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

;; Get policyholder records
(define-read-only (get-policyholder-record (holder principal))
  (map-get? policyholder-records { holder: holder })
)

;; Check adjuster certification
(define-read-only (is-adjuster-certified (user principal))
  (is-certified-adjuster user)
)

;; Get insurance reserves
(define-read-only (get-insurance-reserves)
  (var-get insurance-reserves)
)

;; Get total claims settled
(define-read-only (get-total-claims-settled)
  (var-get total-claims-settled)
)

;; Get next claim ID
(define-read-only (get-next-claim-id)
  (var-get next-claim-id)
)

;; Get insurance provider
(define-read-only (get-insurance-provider)
  INSURANCE-PROVIDER
)

;; Check if claim has lapsed
(define-read-only (is-claim-lapsed (claim-id uint))
  (match (map-get? insurance-claims { claim-id: claim-id })
    claim-data (> stacks-block-height (get deadline claim-data))
    false
  )
)

;; Get claim status description
(define-read-only (get-status-description (status uint))
  (if (is-eq status STATUS-SUBMITTED)
    "SUBMITTED"
    (if (is-eq status STATUS-APPROVED)
      "APPROVED"
      (if (is-eq status STATUS-DENIED)
        "DENIED"
        (if (is-eq status STATUS-PAID)
          "PAID"
          "LAPSED"
        )
      )
    )
  )
)