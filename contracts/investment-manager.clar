;; Tokenized Rainwater Harvesting - Investment Manager Contract
;; Handles investor participation, token management, and returns distribution

;; Import project registry functions (note: in real deployment, this would be proper contract calls)
;; For simplicity, we'll define necessary constants and error handling here

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-AMOUNT (err u201))
(define-constant ERR-INSUFFICIENT-FUNDS (err u202))
(define-constant ERR-INVESTMENT-NOT-FOUND (err u203))
(define-constant ERR-PROJECT-NOT-FOUND (err u204))
(define-constant ERR-TOKEN-TRANSFER-FAILED (err u205))
(define-constant ERR-INVALID-PARAMETERS (err u206))
(define-constant ERR-INVESTMENT-CLOSED (err u207))
(define-constant ERR-MINIMUM-INVESTMENT (err u208))
(define-constant ERR-MAXIMUM-INVESTMENT-EXCEEDED (err u209))
(define-constant ERR-WITHDRAWAL-FAILED (err u210))
(define-constant ERR-DISTRIBUTION-FAILED (err u211))

;; Investment and trading constants
(define-constant MINIMUM-INVESTMENT u100) ;; Minimum investment in microSTX
(define-constant MAXIMUM-INVESTMENT u1000000) ;; Maximum single investment
(define-constant TRADING-FEE-RATE u100) ;; 1% trading fee
(define-constant PLATFORM-FEE-RATE u250) ;; 2.5% platform fee

;; Contract administrative variables
(define-data-var contract-owner principal tx-sender)
(define-data-var total-investments uint u0)
(define-data-var total-returns-distributed uint u0)
(define-data-var investment-counter uint u0)
(define-data-var trading-enabled bool true)
(define-data-var minimum-holding-period uint u4320) ;; Approximately 30 days in blocks

;; Investor position tracking
(define-map investor-positions
  { investor: principal, project-id: uint }
  {
    token-balance: uint,
    initial-investment: uint,
    investment-date: uint,
    total-returns-received: uint,
    last-return-claim: uint,
    average-purchase-price: uint,
    is-locked: bool,
    lock-expiry: uint
  }
)

;; Investment transaction history
(define-map investment-transactions
  uint
  {
    transaction-id: uint,
    investor: principal,
    project-id: uint,
    transaction-type: (string-ascii 20), ;; "invest", "withdraw", "trade", "claim"
    amount: uint,
    token-amount: uint,
    price-per-token: uint,
    timestamp: uint,
    status: (string-ascii 20) ;; "pending", "completed", "failed"
  }
)

;; Token order book for secondary trading
(define-map sell-orders
  uint
  {
    order-id: uint,
    seller: principal,
    project-id: uint,
    token-amount: uint,
    price-per-token: uint,
    created-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

(define-map buy-orders
  uint
  {
    order-id: uint,
    buyer: principal,
    project-id: uint,
    token-amount: uint,
    max-price-per-token: uint,
    total-stx-committed: uint,
    created-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

;; Return claim tracking
(define-map return-claims
  { investor: principal, project-id: uint, distribution-id: uint }
  {
    amount-eligible: uint,
    amount-claimed: uint,
    claim-date: uint,
    is-claimed: bool
  }
)

;; Project investment statistics
(define-map project-investment-stats
  uint
  {
    total-investors: uint,
    total-investment-amount: uint,
    average-investment: uint,
    tokens-sold: uint,
    current-token-price: uint,
    last-price-update: uint,
    trading-volume: uint,
    price-appreciation: int ;; Can be negative for depreciation
  }
)

;; Investor portfolio summary
(define-map investor-portfolios
  principal
  {
    total-invested: uint,
    total-token-value: uint,
    total-returns: uint,
    active-projects: uint,
    portfolio-performance: int, ;; Overall performance percentage
    last-activity: uint
  }
)

;; Data variables for order book management
(define-data-var sell-order-counter uint u0)
(define-data-var buy-order-counter uint u0)
(define-data-var last-trade-price uint u0)

;; Read-only functions for investment information
(define-read-only (get-investor-position (investor principal) (project-id uint))
  (map-get? investor-positions { investor: investor, project-id: project-id })
)

(define-read-only (get-investment-transaction (transaction-id uint))
  (map-get? investment-transactions transaction-id)
)

(define-read-only (get-project-investment-stats (project-id uint))
  (map-get? project-investment-stats project-id)
)

(define-read-only (get-investor-portfolio (investor principal))
  (map-get? investor-portfolios investor)
)

(define-read-only (get-sell-order (order-id uint))
  (map-get? sell-orders order-id)
)

(define-read-only (get-buy-order (order-id uint))
  (map-get? buy-orders order-id)
)

(define-read-only (get-return-claim (investor principal) (project-id uint) (distribution-id uint))
  (map-get? return-claims { investor: investor, project-id: project-id, distribution-id: distribution-id })
)

(define-read-only (get-total-investments)
  (var-get total-investments)
)

(define-read-only (get-total-returns-distributed)
  (var-get total-returns-distributed)
)

(define-read-only (is-trading-enabled)
  (var-get trading-enabled)
)

(define-read-only (calculate-token-value (project-id uint) (token-amount uint))
  (match (map-get? project-investment-stats project-id)
    stats (* token-amount (get current-token-price stats))
    u0
  )
)

(define-read-only (get-investor-token-balance (investor principal) (project-id uint))
  (match (map-get? investor-positions { investor: investor, project-id: project-id })
    position (get token-balance position)
    u0
  )
)

;; Administrative functions
(define-public (set-trading-enabled (enabled bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (var-set trading-enabled enabled)
    (ok true)
  )
)

(define-public (set-minimum-holding-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (var-set minimum-holding-period new-period)
    (ok true)
  )
)

(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Core investment functions
(define-public (invest-in-project (project-id uint) (investment-amount uint))
  (let (
    (new-transaction-id (+ (var-get investment-counter) u1))
    (current-position (default-to 
      {
        token-balance: u0,
        initial-investment: u0,
        investment-date: stacks-block-height,
        total-returns-received: u0,
        last-return-claim: u0,
        average-purchase-price: u0,
        is-locked: false,
        lock-expiry: u0
      }
      (map-get? investor-positions { investor: tx-sender, project-id: project-id })
    ))
    (project-stats (default-to
      {
        total-investors: u0,
        total-investment-amount: u0,
        average-investment: u0,
        tokens-sold: u0,
        current-token-price: u100, ;; Default price
        last-price-update: stacks-block-height,
        trading-volume: u0,
        price-appreciation: 0
      }
      (map-get? project-investment-stats project-id)
    ))
    (token-price (get current-token-price project-stats))
    (tokens-to-receive (/ investment-amount token-price))
  )
    ;; Validation checks
    (asserts! (>= investment-amount MINIMUM-INVESTMENT) ERR-MINIMUM-INVESTMENT)
    (asserts! (<= investment-amount MAXIMUM-INVESTMENT) ERR-MAXIMUM-INVESTMENT-EXCEEDED)
    (asserts! (> tokens-to-receive u0) ERR-INVALID-AMOUNT)
    
    ;; Record investment transaction
    (map-set investment-transactions new-transaction-id {
      transaction-id: new-transaction-id,
      investor: tx-sender,
      project-id: project-id,
      transaction-type: "invest",
      amount: investment-amount,
      token-amount: tokens-to-receive,
      price-per-token: token-price,
      timestamp: stacks-block-height,
      status: "completed"
    })
    
    ;; Update investor position
    (let (
      (new-token-balance (+ (get token-balance current-position) tokens-to-receive))
      (new-total-investment (+ (get initial-investment current-position) investment-amount))
      (new-average-price (if (> new-token-balance u0)
                          (/ new-total-investment new-token-balance)
                          token-price))
    )
      (map-set investor-positions { investor: tx-sender, project-id: project-id }
        (merge current-position {
          token-balance: new-token-balance,
          initial-investment: new-total-investment,
          investment-date: (if (is-eq (get token-balance current-position) u0) 
                            stacks-block-height 
                            (get investment-date current-position)),
          average-purchase-price: new-average-price
        })
      )
    )
    
    ;; Update project statistics
    (let (
      (new-investor-count (if (is-eq (get token-balance current-position) u0)
                           (+ (get total-investors project-stats) u1)
                           (get total-investors project-stats)))
      (new-total-investment (+ (get total-investment-amount project-stats) investment-amount))
      (new-tokens-sold (+ (get tokens-sold project-stats) tokens-to-receive))
    )
      (map-set project-investment-stats project-id
        (merge project-stats {
          total-investors: new-investor-count,
          total-investment-amount: new-total-investment,
          average-investment: (if (> new-investor-count u0)
                               (/ new-total-investment new-investor-count)
                               u0),
          tokens-sold: new-tokens-sold,
          last-price-update: stacks-block-height
        })
      )
    )
    
    ;; Update investor portfolio
    (update-investor-portfolio tx-sender)
    
    ;; Update global counters
    (var-set investment-counter new-transaction-id)
    (var-set total-investments (+ (var-get total-investments) investment-amount))
    
    (ok new-transaction-id)
  )
)

(define-public (create-sell-order 
  (project-id uint)
  (token-amount uint)
  (price-per-token uint)
  (duration-blocks uint))
  (let (
    (new-order-id (+ (var-get sell-order-counter) u1))
    (investor-position (unwrap! (map-get? investor-positions { investor: tx-sender, project-id: project-id })
                                ERR-INVESTMENT-NOT-FOUND))
    (expiry-block (+ stacks-block-height duration-blocks))
  )
    ;; Validation
    (asserts! (var-get trading-enabled) ERR-INVESTMENT-CLOSED)
    (asserts! (>= (get token-balance investor-position) token-amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (> price-per-token u0) ERR-INVALID-PARAMETERS)
    (asserts! (> token-amount u0) ERR-INVALID-PARAMETERS)
    
    ;; Check minimum holding period
    (asserts! (>= stacks-block-height 
                  (+ (get investment-date investor-position) (var-get minimum-holding-period)))
              ERR-INVESTMENT-CLOSED)
    
    ;; Create sell order
    (map-set sell-orders new-order-id {
      order-id: new-order-id,
      seller: tx-sender,
      project-id: project-id,
      token-amount: token-amount,
      price-per-token: price-per-token,
      created-at: stacks-block-height,
      expires-at: expiry-block,
      is-active: true
    })
    
    ;; Lock tokens in investor position
    (map-set investor-positions { investor: tx-sender, project-id: project-id }
      (merge investor-position {
        is-locked: true,
        lock-expiry: expiry-block
      })
    )
    
    (var-set sell-order-counter new-order-id)
    (ok new-order-id)
  )
)

(define-public (execute-buy-order (sell-order-id uint))
  (let (
    (sell-order (unwrap! (map-get? sell-orders sell-order-id) ERR-INVESTMENT-NOT-FOUND))
    (seller-position (unwrap! (map-get? investor-positions 
                                { investor: (get seller sell-order), 
                                  project-id: (get project-id sell-order) })
                              ERR-INVESTMENT-NOT-FOUND))
    (buyer-position (default-to
      {
        token-balance: u0,
        initial-investment: u0,
        investment-date: stacks-block-height,
        total-returns-received: u0,
        last-return-claim: u0,
        average-purchase-price: u0,
        is-locked: false,
        lock-expiry: u0
      }
      (map-get? investor-positions { investor: tx-sender, project-id: (get project-id sell-order) })
    ))
    (total-cost (* (get token-amount sell-order) (get price-per-token sell-order)))
    (trading-fee (/ (* total-cost TRADING-FEE-RATE) u10000))
    (seller-receives (- total-cost trading-fee))
  )
    ;; Validation
    (asserts! (var-get trading-enabled) ERR-INVESTMENT-CLOSED)
    (asserts! (get is-active sell-order) ERR-INVESTMENT-CLOSED)
    (asserts! (< stacks-block-height (get expires-at sell-order)) ERR-INVESTMENT-CLOSED)
    (asserts! (>= (get token-balance seller-position) (get token-amount sell-order)) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer tokens from seller to buyer
    (let (
      (new-seller-balance (- (get token-balance seller-position) (get token-amount sell-order)))
      (new-buyer-balance (+ (get token-balance buyer-position) (get token-amount sell-order)))
      (buyer-total-investment (+ (get initial-investment buyer-position) total-cost))
      (new-buyer-avg-price (if (> new-buyer-balance u0)
                            (/ buyer-total-investment new-buyer-balance)
                            (get price-per-token sell-order)))
    )
      ;; Update seller position
      (map-set investor-positions { investor: (get seller sell-order), project-id: (get project-id sell-order) }
        (merge seller-position {
          token-balance: new-seller-balance,
          is-locked: false,
          lock-expiry: u0
        })
      )
      
      ;; Update buyer position
      (map-set investor-positions { investor: tx-sender, project-id: (get project-id sell-order) }
        (merge buyer-position {
          token-balance: new-buyer-balance,
          initial-investment: buyer-total-investment,
          investment-date: (if (is-eq (get token-balance buyer-position) u0)
                            stacks-block-height
                            (get investment-date buyer-position)),
          average-purchase-price: new-buyer-avg-price
        })
      )
      
      ;; Deactivate sell order
      (map-set sell-orders sell-order-id
        (merge sell-order { is-active: false })
      )
      
      ;; Record trade transaction for both parties
      (let (
        (sell-transaction-id (+ (var-get investment-counter) u1))
        (buy-transaction-id (+ (var-get investment-counter) u2))
      )
        (map-set investment-transactions sell-transaction-id {
          transaction-id: sell-transaction-id,
          investor: (get seller sell-order),
          project-id: (get project-id sell-order),
          transaction-type: "trade-sell",
          amount: seller-receives,
          token-amount: (get token-amount sell-order),
          price-per-token: (get price-per-token sell-order),
          timestamp: stacks-block-height,
          status: "completed"
        })
        
        (map-set investment-transactions buy-transaction-id {
          transaction-id: buy-transaction-id,
          investor: tx-sender,
          project-id: (get project-id sell-order),
          transaction-type: "trade-buy",
          amount: total-cost,
          token-amount: (get token-amount sell-order),
          price-per-token: (get price-per-token sell-order),
          timestamp: stacks-block-height,
          status: "completed"
        })
        
        (var-set investment-counter buy-transaction-id)
      )
      
      ;; Update project statistics
      (let (
        (project-stats (unwrap! (map-get? project-investment-stats (get project-id sell-order))
                               ERR-PROJECT-NOT-FOUND))
      )
        (map-set project-investment-stats (get project-id sell-order)
          (merge project-stats {
            current-token-price: (get price-per-token sell-order),
            last-price-update: stacks-block-height,
            trading-volume: (+ (get trading-volume project-stats) total-cost)
          })
        )
      )
      
      ;; Update both investor portfolios
      (update-investor-portfolio (get seller sell-order))
      (update-investor-portfolio tx-sender)
      
      (var-set last-trade-price (get price-per-token sell-order))
      (ok true)
    )
  )
)

;; Private function to update investor portfolio summary
(define-private (update-investor-portfolio (investor principal))
  (let (
    (current-portfolio (default-to
      {
        total-invested: u0,
        total-token-value: u0,
        total-returns: u0,
        active-projects: u0,
        portfolio-performance: 0,
        last-activity: stacks-block-height
      }
      (map-get? investor-portfolios investor)
    ))
  )
    ;; Note: In a real implementation, we would iterate through all positions
    ;; For simplicity, we'll update with basic information
    (map-set investor-portfolios investor
      (merge current-portfolio {
        last-activity: stacks-block-height
      })
    )
    true
  )
)

(define-public (claim-returns (project-id uint) (distribution-id uint))
  (let (
    (investor-position (unwrap! (map-get? investor-positions { investor: tx-sender, project-id: project-id })
                               ERR-INVESTMENT-NOT-FOUND))
    (existing-claim (map-get? return-claims { investor: tx-sender, project-id: project-id, distribution-id: distribution-id }))
  )
    ;; Check if already claimed
    (asserts! (is-none existing-claim) ERR-DISTRIBUTION-FAILED)
    (asserts! (> (get token-balance investor-position) u0) ERR-INSUFFICIENT-FUNDS)
    
    ;; Calculate eligible amount (simplified calculation)
    (let (
      (eligible-amount (* (get token-balance investor-position) u10)) ;; Simplified: 10 microSTX per token
    )
      ;; Record the claim
      (map-set return-claims { investor: tx-sender, project-id: project-id, distribution-id: distribution-id }
        {
          amount-eligible: eligible-amount,
          amount-claimed: eligible-amount,
          claim-date: stacks-block-height,
          is-claimed: true
        }
      )
      
      ;; Update investor position
      (map-set investor-positions { investor: tx-sender, project-id: project-id }
        (merge investor-position {
          total-returns-received: (+ (get total-returns-received investor-position) eligible-amount),
          last-return-claim: stacks-block-height
        })
      )
      
      ;; Update global counter
      (var-set total-returns-distributed (+ (var-get total-returns-distributed) eligible-amount))
      
      (ok eligible-amount)
    )
  )
)


;; title: investment-manager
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

