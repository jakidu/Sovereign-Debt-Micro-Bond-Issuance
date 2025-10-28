;; title: Sovereign-Debt-Micro-Bond

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u1))
(define-constant ERR-BOND-NOT-FOUND (err u2))
(define-constant ERR-INSUFFICIENT-FUNDS (err u3))
(define-constant ERR-BOND-MATURED (err u4))
(define-constant ERR-BOND-NOT-MATURED (err u5))
(define-constant ERR-ALREADY-CLAIMED (err u6))
(define-constant ERR-INVALID-AMOUNT (err u7))
(define-constant ERR-ISSUER-NOT-APPROVED (err u8))
(define-constant ERR-INVALID-TRANSFER (err u9))

(define-map approved-issuers principal bool)

(define-map bonds
  { bond-id: uint }
  {
    issuer: principal,
    total-amount: uint,
    remaining-amount: uint,
    interest-rate: uint,
    maturity-block: uint,
    min-investment: uint,
    created-block: uint,
    active: bool
  }
)

(define-map investments
  { bond-id: uint, investor: principal }
  {
    amount: uint,
    purchase-block: uint,
    claimed: bool
  }
)

(define-map issuer-stats
  { issuer: principal }
  {
    total-issued: uint,
    bonds-count: uint,
    reputation-score: uint
  }
)

(define-map investor-portfolios
  { investor: principal }
  {
    total-invested: uint,
    active-bonds: uint,
    total-returns: uint
  }
)

(define-data-var next-bond-id uint u1)
(define-data-var total-bonds-issued uint u0)
(define-data-var total-volume uint u0)
(define-data-var platform-fee-rate uint u250)

(define-public (approve-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set approved-issuers issuer true))
  )
)

(define-public (revoke-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-delete approved-issuers issuer))
  )
)

(define-public (create-bond 
  (amount uint) 
  (interest-rate uint) 
  (maturity-blocks uint) 
  (min-investment uint)
)
  (let (
    (bond-id (var-get next-bond-id))
    (maturity-block (+ stacks-block-height maturity-blocks))
  )
    (asserts! (is-approved-issuer tx-sender) ERR-ISSUER-NOT-APPROVED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> maturity-blocks u0) ERR-INVALID-AMOUNT)
    (asserts! (<= min-investment amount) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set bonds 
      { bond-id: bond-id }
      {
        issuer: tx-sender,
        total-amount: amount,
        remaining-amount: amount,
        interest-rate: interest-rate,
        maturity-block: maturity-block,
        min-investment: min-investment,
        created-block: stacks-block-height,
        active: true
      }
    )
    
    (update-issuer-stats tx-sender amount)
    (var-set next-bond-id (+ bond-id u1))
    (var-set total-bonds-issued (+ (var-get total-bonds-issued) u1))
    (var-set total-volume (+ (var-get total-volume) amount))
    
    (ok bond-id)
  )
)

(define-public (invest-in-bond (bond-id uint) (investment-amount uint))
  (let (
    (bond-data (unwrap! (map-get? bonds { bond-id: bond-id }) ERR-BOND-NOT-FOUND))
    (platform-fee (/ (* investment-amount (var-get platform-fee-rate)) u10000))
    (net-investment (- investment-amount platform-fee))
  )
    (asserts! (get active bond-data) ERR-BOND-NOT-FOUND)
    (asserts! (>= investment-amount (get min-investment bond-data)) ERR-INVALID-AMOUNT)
    (asserts! (>= (get remaining-amount bond-data) net-investment) ERR-INSUFFICIENT-FUNDS)
    (asserts! (< stacks-block-height (get maturity-block bond-data)) ERR-BOND-MATURED)
    
    (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
    (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT-OWNER)))
    (try! (as-contract (stx-transfer? net-investment tx-sender (get issuer bond-data))))
    
    (map-set investments
      { bond-id: bond-id, investor: tx-sender }
      {
        amount: net-investment,
        purchase-block: stacks-block-height,
        claimed: false
      }
    )
    
    (map-set bonds 
      { bond-id: bond-id }
      (merge bond-data { remaining-amount: (- (get remaining-amount bond-data) net-investment) })
    )
    
    (update-investor-portfolio tx-sender net-investment true)
    
    (ok net-investment)
  )
)

(define-public (claim-returns (bond-id uint))
  (let (
    (bond-data (unwrap! (map-get? bonds { bond-id: bond-id }) ERR-BOND-NOT-FOUND))
    (investment-data (unwrap! (map-get? investments { bond-id: bond-id, investor: tx-sender }) ERR-BOND-NOT-FOUND))
    (interest-amount (calculate-interest 
      (get amount investment-data) 
      (get interest-rate bond-data) 
      (get maturity-block bond-data) 
      (get purchase-block investment-data)
    ))
    (total-return (+ (get amount investment-data) interest-amount))
  )
    (asserts! (>= stacks-block-height (get maturity-block bond-data)) ERR-BOND-NOT-MATURED)
    (asserts! (not (get claimed investment-data)) ERR-ALREADY-CLAIMED)
    
    (try! (as-contract (stx-transfer? total-return tx-sender tx-sender)))
    
    (map-set investments
      { bond-id: bond-id, investor: tx-sender }
      (merge investment-data { claimed: true })
    )
    
    (update-investor-portfolio tx-sender u0 false)
    (update-investor-returns tx-sender interest-amount)
    
    (ok total-return)
  )
)

(define-public (cancel-bond (bond-id uint))
  (let (
    (bond-data (unwrap! (map-get? bonds { bond-id: bond-id }) ERR-BOND-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get issuer bond-data)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get remaining-amount bond-data) (get total-amount bond-data)) ERR-INSUFFICIENT-FUNDS)
    (asserts! (get active bond-data) ERR-BOND-NOT-FOUND)
    
    (try! (as-contract (stx-transfer? (get total-amount bond-data) tx-sender (get issuer bond-data))))
    
    (map-set bonds 
      { bond-id: bond-id }
      (merge bond-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (set-platform-fee (new-fee-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee-rate u1000) ERR-INVALID-AMOUNT)
    (ok (var-set platform-fee-rate new-fee-rate))
  )
)

(define-public (transfer-bond (bond-id uint) (recipient principal))
  (let (
    (bond-data (unwrap! (map-get? bonds { bond-id: bond-id }) ERR-BOND-NOT-FOUND))
    (investment-data (unwrap! (map-get? investments { bond-id: bond-id, investor: tx-sender }) ERR-BOND-NOT-FOUND))
    (existing-recipient-investment (map-get? investments { bond-id: bond-id, investor: recipient }))
  )
    (asserts! (get active bond-data) ERR-BOND-NOT-FOUND)
    (asserts! (not (get claimed investment-data)) ERR-ALREADY-CLAIMED)
    (asserts! (< stacks-block-height (get maturity-block bond-data)) ERR-BOND-MATURED)
    (asserts! (is-none existing-recipient-investment) ERR-INVALID-TRANSFER)
    
    (map-set investments
      { bond-id: bond-id, investor: recipient }
      {
        amount: (get amount investment-data),
        purchase-block: (get purchase-block investment-data),
        claimed: false
      }
    )
    
    (map-delete investments { bond-id: bond-id, investor: tx-sender })
    
    (update-investor-portfolio tx-sender u0 false)
    (update-investor-portfolio recipient (get amount investment-data) true)
    
    (ok true)
  )
)

(define-private (calculate-interest (principal-amount uint) (rate uint) (maturity-block uint) (purchase-block uint))
  (let (
    (blocks-held (- maturity-block purchase-block))
    (annual-blocks u52560)
    (interest (/ (* (* principal-amount rate) blocks-held) (* u10000 annual-blocks)))
  )
    interest
  )
)

(define-private (update-issuer-stats (issuer principal) (amount uint))
  (let (
    (current-stats (default-to 
      { total-issued: u0, bonds-count: u0, reputation-score: u100 }
      (map-get? issuer-stats { issuer: issuer })
    ))
  )
    (map-set issuer-stats
      { issuer: issuer }
      {
        total-issued: (+ (get total-issued current-stats) amount),
        bonds-count: (+ (get bonds-count current-stats) u1),
        reputation-score: (if (> (+ (get reputation-score current-stats) u10) u1000) u1000 (+ (get reputation-score current-stats) u10))
      }
    )
  )
)

(define-private (update-investor-portfolio (investor principal) (amount uint) (is-new-investment bool))
  (let (
    (current-portfolio (default-to 
      { total-invested: u0, active-bonds: u0, total-returns: u0 }
      (map-get? investor-portfolios { investor: investor })
    ))
  )
    (map-set investor-portfolios
      { investor: investor }
      {
        total-invested: (if is-new-investment (+ (get total-invested current-portfolio) amount) (get total-invested current-portfolio)),
        active-bonds: (if is-new-investment 
          (+ (get active-bonds current-portfolio) u1) 
          (if (> (get active-bonds current-portfolio) u0) (- (get active-bonds current-portfolio) u1) u0)
        ),
        total-returns: (get total-returns current-portfolio)
      }
    )
  )
)

(define-private (update-investor-returns (investor principal) (returns uint))
  (let (
    (current-portfolio (unwrap-panic (map-get? investor-portfolios { investor: investor })))
  )
    (map-set investor-portfolios
      { investor: investor }
      (merge current-portfolio { total-returns: (+ (get total-returns current-portfolio) returns) })
    )
  )
)

(define-read-only (get-bond-info (bond-id uint))
  (map-get? bonds { bond-id: bond-id })
)

(define-read-only (get-investment-info (bond-id uint) (investor principal))
  (map-get? investments { bond-id: bond-id, investor: investor })
)

(define-read-only (get-issuer-stats (issuer principal))
  (map-get? issuer-stats { issuer: issuer })
)

(define-read-only (get-investor-portfolio (investor principal))
  (map-get? investor-portfolios { investor: investor })
)

(define-read-only (is-approved-issuer (issuer principal))
  (default-to false (map-get? approved-issuers issuer))
)

(define-read-only (get-platform-stats)
  {
    total-bonds: (var-get total-bonds-issued),
    total-volume: (var-get total-volume),
    platform-fee-rate: (var-get platform-fee-rate),
    next-bond-id: (var-get next-bond-id)
  }
)

(define-read-only (calculate-bond-yield (bond-id uint) (investment-amount uint))
  (let (
    (bond-data (unwrap! (map-get? bonds { bond-id: bond-id }) (err u0)))
    (blocks-to-maturity (- (get maturity-block bond-data) stacks-block-height))
  )
    (if (> blocks-to-maturity u0)
      (ok (calculate-interest investment-amount (get interest-rate bond-data) (get maturity-block bond-data) stacks-block-height))
      (err u0)
    )
  )
)
