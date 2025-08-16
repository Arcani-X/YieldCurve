
;; title: YieldCurve
;; version: 1.0.0
;; summary: Synthetic Assets Protocol for Traditional Asset Exposure
;; description: Creates synthetic exposure to traditional assets by modeling yield curve dynamics and interest rate movements

;; traits
;;

;; token definitions
(define-fungible-token synthetic-asset)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_ASSET_NOT_FOUND (err u103))
(define-constant ERR_INVALID_MATURITY (err u104))
(define-constant ERR_ORACLE_ERROR (err u105))
(define-constant ERR_ALREADY_EXISTS (err u106))

;; Precision for calculations (6 decimal places)
(define-constant PRECISION u1000000)

;; Maximum maturity in blocks (approximately 1 year)
(define-constant MAX_MATURITY u52560)

;; data vars
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var oracle-address (optional principal) none)
(define-data-var base-rate uint u50000) ;; 5% annual base rate (in basis points)
(define-data-var total-synthetic-supply uint u0)

;; data maps
;; Asset registry: asset-id -> asset details
(define-map assets
  { asset-id: uint }
  {
    name: (string-ascii 50),
    symbol: (string-ascii 10),
    underlying-price: uint,
    volatility: uint,
    last-updated: uint,
    is-active: bool
  }
)

;; Yield curve points: maturity -> rate
(define-map yield-curve
  { maturity: uint }
  { rate: uint, last-updated: uint }
)

;; User positions: (user, asset-id) -> position details
(define-map user-positions
  { user: principal, asset-id: uint }
  {
    amount: uint,
    entry-price: uint,
    entry-block: uint,
    maturity: uint
  }
)

;; Asset counter for unique IDs
(define-data-var next-asset-id uint u1)

;; public functions

;; Initialize the contract with basic yield curve
(define-public (initialize (oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (var-set oracle-address (some oracle))
    ;; Set initial yield curve points
    (map-set yield-curve { maturity: u2160 } { rate: u45000, last-updated: block-height }) ;; 3 months: 4.5%
    (map-set yield-curve { maturity: u4320 } { rate: u50000, last-updated: block-height }) ;; 6 months: 5.0%
    (map-set yield-curve { maturity: u8640 } { rate: u55000, last-updated: block-height }) ;; 1 year: 5.5%
    (ok true)
  )
)

;; Add a new synthetic asset
(define-public (add-asset (name (string-ascii 50)) (symbol (string-ascii 10)) (initial-price uint) (volatility uint))
  (let ((asset-id (var-get next-asset-id)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (asserts! (> initial-price u0) ERR_INVALID_AMOUNT)
    (asserts! (<= volatility u1000000) ERR_INVALID_AMOUNT) ;; Max 100% volatility
    
    (map-set assets
      { asset-id: asset-id }
      {
        name: name,
        symbol: symbol,
        underlying-price: initial-price,
        volatility: volatility,
        last-updated: block-height,
        is-active: true
      }
    )
    (var-set next-asset-id (+ asset-id u1))
    (ok asset-id)
  )
)

;; Update asset price (oracle function)
(define-public (update-asset-price (asset-id uint) (new-price uint))
  (let ((asset (unwrap! (map-get? assets { asset-id: asset-id }) ERR_ASSET_NOT_FOUND)))
    (asserts! (is-eq tx-sender (unwrap! (var-get oracle-address) ERR_UNAUTHORIZED)) ERR_UNAUTHORIZED)
    (asserts! (> new-price u0) ERR_INVALID_AMOUNT)
    
    (map-set assets
      { asset-id: asset-id }
      (merge asset { underlying-price: new-price, last-updated: block-height })
    )
    (ok true)
  )
)

;; Update yield curve point
(define-public (update-yield-curve (maturity uint) (rate uint))
  (begin
    (asserts! (is-eq tx-sender (unwrap! (var-get oracle-address) ERR_UNAUTHORIZED)) ERR_UNAUTHORIZED)
    (asserts! (<= maturity MAX_MATURITY) ERR_INVALID_MATURITY)
    (asserts! (<= rate u2000000) ERR_INVALID_AMOUNT) ;; Max 200% rate
    
    (map-set yield-curve
      { maturity: maturity }
      { rate: rate, last-updated: block-height }
    )
    (ok true)
  )
)

;; Mint synthetic asset position
(define-public (mint-synthetic (asset-id uint) (amount uint) (maturity uint))
  (let (
    (asset (unwrap! (map-get? assets { asset-id: asset-id }) ERR_ASSET_NOT_FOUND))
    (current-price (get underlying-price asset))
    (synthetic-amount (calculate-synthetic-amount amount current-price maturity))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= maturity MAX_MATURITY) ERR_INVALID_MATURITY)
    (asserts! (>= maturity u144) ERR_INVALID_MATURITY) ;; Min 1 day maturity
    (asserts! (get is-active asset) ERR_ASSET_NOT_FOUND)
    
    ;; Record user position
    (map-set user-positions
      { user: tx-sender, asset-id: asset-id }
      {
        amount: synthetic-amount,
        entry-price: current-price,
        entry-block: block-height,
        maturity: (+ block-height maturity)
      }
    )
    
    ;; Mint synthetic tokens
    (try! (ft-mint? synthetic-asset synthetic-amount tx-sender))
    (var-set total-synthetic-supply (+ (var-get total-synthetic-supply) synthetic-amount))
    
    (ok synthetic-amount)
  )
)

;; Redeem synthetic asset position
(define-public (redeem-synthetic (asset-id uint))
  (let (
    (position (unwrap! (map-get? user-positions { user: tx-sender, asset-id: asset-id }) ERR_ASSET_NOT_FOUND))
    (asset (unwrap! (map-get? assets { asset-id: asset-id }) ERR_ASSET_NOT_FOUND))
    (current-price (get underlying-price asset))
    (payout (calculate-payout position current-price))
  )
    (asserts! (>= block-height (get maturity position)) ERR_INVALID_MATURITY)
    
    ;; Burn synthetic tokens
    (try! (ft-burn? synthetic-asset (get amount position) tx-sender))
    (var-set total-synthetic-supply (- (var-get total-synthetic-supply) (get amount position)))
    
    ;; Remove position
    (map-delete user-positions { user: tx-sender, asset-id: asset-id })
    
    (ok payout)
  )
)

;; read only functions

;; Get asset details
(define-read-only (get-asset (asset-id uint))
  (map-get? assets { asset-id: asset-id })
)

;; Get yield curve rate for maturity
(define-read-only (get-yield-rate (maturity uint))
  (match (map-get? yield-curve { maturity: maturity })
    curve-point (some (get rate curve-point))
    none
  )
)

;; Get user position
(define-read-only (get-user-position (user principal) (asset-id uint))
  (map-get? user-positions { user: user, asset-id: asset-id })
)

;; Calculate current position value
(define-read-only (get-position-value (user principal) (asset-id uint))
  (match (map-get? user-positions { user: user, asset-id: asset-id })
    position (match (map-get? assets { asset-id: asset-id })
      asset (some (calculate-payout position (get underlying-price asset)))
      none
    )
    none
  )
)

;; Get total synthetic supply
(define-read-only (get-total-supply)
  (var-get total-synthetic-supply)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Get oracle address
(define-read-only (get-oracle-address)
  (var-get oracle-address)
)

;; private functions

;; Calculate synthetic amount based on yield curve
(define-private (calculate-synthetic-amount (amount uint) (price uint) (maturity uint))
  (let (
    (yield-rate (default-to (var-get base-rate) (get-yield-rate maturity)))
    (time-factor (/ (* maturity yield-rate) (* u52560 PRECISION))) ;; Annualized
    (adjusted-amount (/ (* amount (+ PRECISION time-factor)) PRECISION))
  )
    adjusted-amount
  )
)

;; Calculate payout for position at maturity
(define-private (calculate-payout (position { amount: uint, entry-price: uint, entry-block: uint, maturity: uint }) (current-price uint))
  (let (
    (price-ratio (/ (* current-price PRECISION) (get entry-price position)))
    (payout (/ (* (get amount position) price-ratio) PRECISION))
  )
    payout
  )
)

;; Calculate interpolated yield rate for arbitrary maturity
(define-private (interpolate-yield-rate (maturity uint))
  (if (<= maturity u2160)
    (default-to u45000 (get-yield-rate u2160))
    (if (<= maturity u4320)
      (default-to u50000 (get-yield-rate u4320))
      (default-to u55000 (get-yield-rate u8640))
    )
  )
)
