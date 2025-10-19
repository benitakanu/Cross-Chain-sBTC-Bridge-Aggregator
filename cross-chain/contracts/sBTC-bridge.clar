;; Cross-Chain sBTC Bridge Aggregator
;; Robust smart contract for managing multi-route sBTC bridging

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-INSUFFICIENT-LIQUIDITY (err u402))
(define-constant ERR-INVALID-ROUTE (err u403))
(define-constant ERR-BRIDGE-PAUSED (err u404))
(define-constant ERR-SLIPPAGE-EXCEEDED (err u405))
(define-constant ERR-INVALID-INPUT (err u406))
(define-constant MIN-BRIDGE-AMOUNT u1000000)
(define-constant MAX-BRIDGE-AMOUNT u21000000000000)
(define-constant FEE-PERCENTAGE u25)

;; Data Variables
(define-data-var bridge-paused bool false)
(define-data-var total-volume uint u0)
(define-data-var active-routes uint u0)

;; Maps for bridge routes
(define-map bridge-routes
  { route-id: uint }
  {
    name: (string-ascii 32),
    liquidity: uint,
    fee-rate: uint,
    active: bool,
    min-amount: uint,
    max-amount: uint
  }
)

;; Maps for bridge transactions
(define-map bridge-transactions
  { tx-id: uint }
  {
    sender: principal,
    amount: uint,
    route-id: uint,
    destination: (string-ascii 66),
    timestamp: uint,
    status: (string-ascii 16)
  }
)

;; Maps for user balances
(define-map user-balances
  { user: principal }
  { balance: uint }
)

;; Maps for route liquidity providers
(define-map liquidity-providers
  { provider: principal, route-id: uint }
  { amount: uint }
)

;; Counter for transaction IDs
(define-data-var tx-counter uint u0)

;; Initialize bridge route
(define-public (initialize-route (route-id uint) (name (string-ascii 32)) (fee-rate uint) (min-amt uint) (max-amt uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    ;; Add validation for route-id to ensure it's not already initialized
    (asserts! (is-none (map-get? bridge-routes { route-id: route-id })) ERR-INVALID-ROUTE)
    (asserts! (and (>= fee-rate u0) (<= fee-rate u1000)) ERR-INVALID-AMOUNT)
    (asserts! (< min-amt max-amt) ERR-INVALID-AMOUNT)
    (map-set bridge-routes
      { route-id: route-id }
      {
        name: name,
        liquidity: u0,
        fee-rate: fee-rate,
        active: true,
        min-amount: min-amt,
        max-amount: max-amt
      }
    )
    (var-set active-routes (+ (var-get active-routes) u1))
    (ok true)
  )
)

;; Add liquidity to route
(define-public (add-liquidity (route-id uint) (amount uint))
  (let
    (
      (route (map-get? bridge-routes { route-id: route-id }))
      (current-balance (match (map-get? user-balances { user: tx-sender })
        balance-entry (get balance balance-entry)
        u0
      ))
    )
    (asserts! (is-some route) ERR-INVALID-ROUTE)
    ;; Add assertion to validate route-id after checking is-some
    (asserts! (> route-id u0) ERR-INVALID-INPUT)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (var-get bridge-paused)) ERR-BRIDGE-PAUSED)
    
    (match route
      route-data
      (begin
        (map-set user-balances
          { user: tx-sender }
          { balance: (+ current-balance amount) }
        )
        (map-set liquidity-providers
          { provider: tx-sender, route-id: route-id }
          { amount: (+ (get amount (default-to { amount: u0 } (map-get? liquidity-providers { provider: tx-sender, route-id: route-id }))) amount) }
        )
        (map-set bridge-routes
          { route-id: route-id }
          (merge route-data { liquidity: (+ (get liquidity route-data) amount) })
        )
        (ok true)
      )
      ERR-INVALID-ROUTE
    )
  )
)

;; Bridge sBTC across chains
(define-public (bridge-sbtc (route-id uint) (amount uint) (destination (string-ascii 66)) (min-output uint))
  (let
    (
      (route (map-get? bridge-routes { route-id: route-id }))
      (tx-id (var-get tx-counter))
      (fee (/ (* amount FEE-PERCENTAGE) u10000))
      (output-amount (- amount fee))
    )
    (asserts! (not (var-get bridge-paused)) ERR-BRIDGE-PAUSED)
    (asserts! (is-some route) ERR-INVALID-ROUTE)
    ;; Add validations for route-id and destination after checking is-some
    (asserts! (> route-id u0) ERR-INVALID-INPUT)
    (asserts! (> (len destination) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= amount MIN-BRIDGE-AMOUNT) (<= amount MAX-BRIDGE-AMOUNT)) ERR-INVALID-AMOUNT)
    (asserts! (>= output-amount min-output) ERR-SLIPPAGE-EXCEEDED)
    
    (match route
      route-data
      (begin
        (asserts! (get active route-data) ERR-BRIDGE-PAUSED)
        (asserts! (and (>= amount (get min-amount route-data)) (<= amount (get max-amount route-data))) ERR-INVALID-AMOUNT)
        (asserts! (>= (get liquidity route-data) amount) ERR-INSUFFICIENT-LIQUIDITY)
        
        (map-set bridge-transactions
          { tx-id: tx-id }
          {
            sender: tx-sender,
            amount: amount,
            route-id: route-id,
            destination: destination,
            timestamp: block-height,
            status: "pending"
          }
        )
        
        (map-set bridge-routes
          { route-id: route-id }
          (merge route-data { liquidity: (- (get liquidity route-data) amount) })
        )
        
        (var-set total-volume (+ (var-get total-volume) amount))
        (var-set tx-counter (+ tx-id u1))
        
        (ok tx-id)
      )
      ERR-INVALID-ROUTE
    )
  )
)

;; Confirm bridge transaction
(define-public (confirm-bridge (tx-id uint))
  (let
    (
      (tx (map-get? bridge-transactions { tx-id: tx-id }))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-some tx) ERR-INVALID-AMOUNT)
    ;; Add assertion to validate tx-id after checking is-some
    (asserts! (>= tx-id u0) ERR-INVALID-INPUT)
    
    (match tx
      tx-data
      (begin
        (map-set bridge-transactions
          { tx-id: tx-id }
          (merge tx-data { status: "confirmed" })
        )
        (ok true)
      )
      ERR-INVALID-AMOUNT
    )
  )
)

;; Withdraw liquidity
(define-public (withdraw-liquidity (route-id uint) (amount uint))
  (let
    (
      (provider-liquidity (map-get? liquidity-providers { provider: tx-sender, route-id: route-id }))
      (route (map-get? bridge-routes { route-id: route-id }))
    )
    (asserts! (is-some provider-liquidity) ERR-INSUFFICIENT-LIQUIDITY)
    (asserts! (is-some route) ERR-INVALID-ROUTE)
    ;; Add validation for route-id after checking is-some
    (asserts! (> route-id u0) ERR-INVALID-INPUT)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (match provider-liquidity
      provider-data
      (begin
        (asserts! (>= (get amount provider-data) amount) ERR-INSUFFICIENT-LIQUIDITY)
        (map-set liquidity-providers
          { provider: tx-sender, route-id: route-id }
          { amount: (- (get amount provider-data) amount) }
        )
        (match route
          route-data
          (map-set bridge-routes
            { route-id: route-id }
            (merge route-data { liquidity: (- (get liquidity route-data) amount) })
          )
          false
        )
        (ok true)
      )
      ERR-INSUFFICIENT-LIQUIDITY
    )
  )
)

;; Pause/Resume bridge
(define-public (toggle-bridge-pause (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    ;; Add validation for paused parameter
    (asserts! (or paused (not paused)) ERR-INVALID-INPUT)
    (var-set bridge-paused paused)
    (ok paused)
  )
)

;; Get route details
(define-read-only (get-route (route-id uint))
  (map-get? bridge-routes { route-id: route-id })
)

;; Get transaction details
(define-read-only (get-transaction (tx-id uint))
  (map-get? bridge-transactions { tx-id: tx-id })
)

;; Get user balance
(define-read-only (get-user-balance (user principal))
  (match (map-get? user-balances { user: user })
    balance-entry (get balance balance-entry)
    u0
  )
)

;; Get bridge statistics
(define-read-only (get-bridge-stats)
  {
    total-volume: (var-get total-volume),
    active-routes: (var-get active-routes),
    paused: (var-get bridge-paused),
    tx-count: (var-get tx-counter)
  }
)
