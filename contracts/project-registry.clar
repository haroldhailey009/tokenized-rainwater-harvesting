;; Tokenized Rainwater Harvesting - Project Registry Contract
;; Manages the registration, tracking, and performance of rainwater harvesting projects

;; Constants for error handling
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-PROJECT-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMETERS (err u103))
(define-constant ERR-PROJECT-INACTIVE (err u104))
(define-constant ERR-INVALID-STATUS (err u105))
(define-constant ERR-INSUFFICIENT-TOKENS (err u106))
(define-constant ERR-PROJECT-COMPLETED (err u107))

;; Project status constants
(define-constant STATUS-PLANNING u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-SUSPENDED u4)

;; Contract owner and administrative variables
(define-data-var contract-owner principal tx-sender)
(define-data-var project-counter uint u0)
(define-data-var total-water-collected uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% platform fee

;; Project data structure definition
(define-map projects 
  uint 
  {
    project-id: uint,
    owner: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 100),
    capacity-liters: uint,
    investment-target: uint,
    total-raised: uint,
    status: uint,
    created-at: uint,
    last-updated: uint,
    water-collected: uint,
    efficiency-rating: uint, ;; Scale of 1-100
    carbon-credits-earned: uint,
    revenue-generated: uint,
    distribution-count: uint,
    is-verified: bool
  }
)

;; Performance metrics mapping
(define-map project-performance 
  uint 
  {
    collection-cycles: uint,
    average-monthly-collection: uint,
    peak-collection-month: uint,
    maintenance-costs: uint,
    operational-efficiency: uint,
    environmental-impact-score: uint,
    community-satisfaction: uint
  }
)

;; Project token supply mapping
(define-map project-tokens
  uint
  {
    total-supply: uint,
    circulating-supply: uint,
    token-price: uint,
    last-distribution: uint,
    yield-rate: uint
  }
)

;; Revenue distribution tracking
(define-map revenue-distributions
  { project-id: uint, distribution-id: uint }
  {
    amount: uint,
    per-token-amount: uint,
    distribution-date: uint,
    source: (string-ascii 50) ;; "water-sales", "carbon-credits", "maintenance-savings"
  }
)

;; Project verification and certification
(define-map project-certifications
  uint
  {
    environmental-cert: bool,
    technical-cert: bool,
    financial-audit: bool,
    community-approval: bool,
    government-permit: bool
  }
)

;; Read-only functions for project information
(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-project-performance (project-id uint))
  (map-get? project-performance project-id)
)

(define-read-only (get-project-tokens (project-id uint))
  (map-get? project-tokens project-id)
)

(define-read-only (get-project-certifications (project-id uint))
  (map-get? project-certifications project-id)
)

(define-read-only (get-revenue-distribution (project-id uint) (distribution-id uint))
  (map-get? revenue-distributions { project-id: project-id, distribution-id: distribution-id })
)

(define-read-only (get-total-projects)
  (var-get project-counter)
)

(define-read-only (get-total-water-collected)
  (var-get total-water-collected)
)

(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

(define-read-only (is-project-owner (project-id uint) (caller principal))
  (match (map-get? projects project-id)
    project-data (is-eq (get owner project-data) caller)
    false
  )
)

(define-read-only (get-project-efficiency (project-id uint))
  (match (map-get? projects project-id)
    project-data 
      (if (> (get capacity-liters project-data) u0)
        (/ (* (get water-collected project-data) u100) (get capacity-liters project-data))
        u0
      )
    u0
  )
)

;; Administrative functions
(define-public (set-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (<= new-rate u1000) ERR-INVALID-PARAMETERS) ;; Max 10% fee
    (var-set platform-fee-rate new-rate)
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

;; Core project management functions
(define-public (register-project 
  (name (string-ascii 100))
  (description (string-ascii 500))
  (location (string-ascii 100))
  (capacity-liters uint)
  (investment-target uint)
  (token-supply uint)
  (token-price uint))
  (let (
    (new-project-id (+ (var-get project-counter) u1))
    (current-block stacks-block-height)
  )
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> capacity-liters u0) ERR-INVALID-PARAMETERS)
    (asserts! (> investment-target u0) ERR-INVALID-PARAMETERS)
    (asserts! (> token-supply u0) ERR-INVALID-PARAMETERS)
    (asserts! (> token-price u0) ERR-INVALID-PARAMETERS)
    
    ;; Create project record
    (map-set projects new-project-id {
      project-id: new-project-id,
      owner: tx-sender,
      name: name,
      description: description,
      location: location,
      capacity-liters: capacity-liters,
      investment-target: investment-target,
      total-raised: u0,
      status: STATUS-PLANNING,
      created-at: current-block,
      last-updated: current-block,
      water-collected: u0,
      efficiency-rating: u0,
      carbon-credits-earned: u0,
      revenue-generated: u0,
      distribution-count: u0,
      is-verified: false
    })
    
    ;; Initialize token information
    (map-set project-tokens new-project-id {
      total-supply: token-supply,
      circulating-supply: u0,
      token-price: token-price,
      last-distribution: u0,
      yield-rate: u0
    })
    
    ;; Initialize performance metrics
    (map-set project-performance new-project-id {
      collection-cycles: u0,
      average-monthly-collection: u0,
      peak-collection-month: u0,
      maintenance-costs: u0,
      operational-efficiency: u0,
      environmental-impact-score: u0,
      community-satisfaction: u0
    })
    
    ;; Initialize certifications
    (map-set project-certifications new-project-id {
      environmental-cert: false,
      technical-cert: false,
      financial-audit: false,
      community-approval: false,
      government-permit: false
    })
    
    (var-set project-counter new-project-id)
    (ok new-project-id)
  )
)

(define-public (update-project-status (project-id uint) (new-status uint))
  (let (
    (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get owner project-data)) ERR-UNAUTHORIZED)
    (asserts! (<= new-status STATUS-SUSPENDED) ERR-INVALID-STATUS)
    (asserts! (>= new-status STATUS-PLANNING) ERR-INVALID-STATUS)
    
    (map-set projects project-id 
      (merge project-data {
        status: new-status,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (update-water-collection 
  (project-id uint)
  (water-amount uint)
  (collection-date uint))
  (let (
    (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (performance-data (unwrap! (map-get? project-performance project-id) ERR-PROJECT-NOT-FOUND))
    (new-total-collected (+ (get water-collected project-data) water-amount))
    (new-efficiency (if (> (get capacity-liters project-data) u0)
                     (/ (* new-total-collected u100) (get capacity-liters project-data))
                     u0))
  )
    (asserts! (or (is-eq tx-sender (get owner project-data)) 
                  (is-eq tx-sender (var-get contract-owner))) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status project-data) STATUS-ACTIVE) ERR-PROJECT-INACTIVE)
    (asserts! (> water-amount u0) ERR-INVALID-PARAMETERS)
    
    ;; Update project water collection
    (map-set projects project-id 
      (merge project-data {
        water-collected: new-total-collected,
        efficiency-rating: new-efficiency,
        last-updated: stacks-block-height
      })
    )
    
    ;; Update performance metrics
    (map-set project-performance project-id
      (merge performance-data {
        collection-cycles: (+ (get collection-cycles performance-data) u1),
        average-monthly-collection: (/ new-total-collected 
                                      (if (> (get collection-cycles performance-data) u0)
                                        (get collection-cycles performance-data)
                                        u1)),
        peak-collection-month: (if (> water-amount (get peak-collection-month performance-data))
                                water-amount
                                (get peak-collection-month performance-data))
      })
    )
    
    ;; Update global water collection counter
    (var-set total-water-collected (+ (var-get total-water-collected) water-amount))
    (ok true)
  )
)

(define-public (record-revenue-distribution 
  (project-id uint)
  (amount uint)
  (source (string-ascii 50)))
  (let (
    (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (token-data (unwrap! (map-get? project-tokens project-id) ERR-PROJECT-NOT-FOUND))
    (new-distribution-count (+ (get distribution-count project-data) u1))
    (per-token-amount (if (> (get circulating-supply token-data) u0)
                       (/ amount (get circulating-supply token-data))
                       u0))
  )
    (asserts! (is-eq tx-sender (get owner project-data)) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (get circulating-supply token-data) u0) ERR-INSUFFICIENT-TOKENS)
    
    ;; Record the distribution
    (map-set revenue-distributions 
      { project-id: project-id, distribution-id: new-distribution-count }
      {
        amount: amount,
        per-token-amount: per-token-amount,
        distribution-date: stacks-block-height,
        source: source
      }
    )
    
    ;; Update project revenue tracking
    (map-set projects project-id
      (merge project-data {
        revenue-generated: (+ (get revenue-generated project-data) amount),
        distribution-count: new-distribution-count,
        last-updated: stacks-block-height
      })
    )
    
    ;; Update token information
    (map-set project-tokens project-id
      (merge token-data {
        last-distribution: stacks-block-height,
        yield-rate: (if (> (get token-price token-data) u0)
                     (/ (* per-token-amount u10000) (get token-price token-data))
                     u0)
      })
    )
    
    (ok new-distribution-count)
  )
)

(define-public (update-project-certification 
  (project-id uint)
  (cert-type (string-ascii 20))
  (certified bool))
  (let (
    (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (cert-data (unwrap! (map-get? project-certifications project-id) ERR-PROJECT-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender (var-get contract-owner))
                  (is-eq tx-sender (get owner project-data))) ERR-UNAUTHORIZED)
    
    (let (
      (updated-certs (if (is-eq cert-type "environmental")
                       (merge cert-data { environmental-cert: certified })
                       (if (is-eq cert-type "technical")
                         (merge cert-data { technical-cert: certified })
                         (if (is-eq cert-type "financial")
                           (merge cert-data { financial-audit: certified })
                           (if (is-eq cert-type "community")
                             (merge cert-data { community-approval: certified })
                             (if (is-eq cert-type "government")
                               (merge cert-data { government-permit: certified })
                               cert-data))))))
    )
      (map-set project-certifications project-id updated-certs)
      
      ;; Update project verification status if all certifications are complete
      (let (
        (all-certified (and 
                        (get environmental-cert updated-certs)
                        (get technical-cert updated-certs)
                        (get financial-audit updated-certs)
                        (get community-approval updated-certs)
                        (get government-permit updated-certs)))
      )
        (map-set projects project-id
          (merge project-data {
            is-verified: all-certified,
            last-updated: stacks-block-height
          })
        )
      )
      
      (ok true)
    )
  )
)

(define-public (update-token-circulation 
  (project-id uint)
  (new-circulating-supply uint))
  (let (
    (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (token-data (unwrap! (map-get? project-tokens project-id) ERR-PROJECT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get owner project-data)) ERR-UNAUTHORIZED)
    (asserts! (<= new-circulating-supply (get total-supply token-data)) ERR-INVALID-PARAMETERS)
    
    (map-set project-tokens project-id
      (merge token-data {
        circulating-supply: new-circulating-supply
      })
    )
    
    ;; Update project funding progress
    (let (
      (funding-raised (* new-circulating-supply (get token-price token-data)))
    )
      (map-set projects project-id
        (merge project-data {
          total-raised: funding-raised,
          last-updated: stacks-block-height
        })
      )
    )
    
    (ok true)
  )
)


;; title: project-registry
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

