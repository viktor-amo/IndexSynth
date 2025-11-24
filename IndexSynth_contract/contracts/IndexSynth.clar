;; title: IndexSynth
;; version: 1.0.0
;; summary: AMM pool for trading tokenized Bitcoin index derivatives
;; description: Offers synthetic exposure to market baskets through an automated market maker

;; traits
;;

;; token definitions
;; LP token for liquidity providers
(define-fungible-token lp-token)

;; Synthetic index token representing the Bitcoin index
(define-fungible-token synth-btc-index)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-POOL-EMPTY (err u103))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u104))
(define-constant ERR-ZERO-LIQUIDITY (err u105))
(define-constant ERR-INVALID-PRICE (err u106))
(define-constant ERR-POOL-NOT-INITIALIZED (err u107))
(define-constant ERR-ALREADY-INITIALIZED (err u108))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u109))

;; Fee constants (in basis points, 100 = 1%)
(define-constant SWAP-FEE u30) ;; 0.3% swap fee
(define-constant PROTOCOL-FEE u5) ;; 0.05% protocol fee
(define-constant BASIS-POINTS u10000)

;; Collateral ratio for minting synthetics (150%)
(define-constant COLLATERAL-RATIO u15000)

;; data vars
;; Pool reserves
(define-data-var stx-reserve uint u0)
(define-data-var synth-reserve uint u0)

;; Total LP tokens minted
(define-data-var total-lp-supply uint u0)

;; Index price (scaled by 1e8)
(define-data-var index-price uint u0)

;; Pool initialization status
(define-data-var pool-initialized bool false)

;; Protocol fee accumulator
(define-data-var accumulated-fees uint u0)

;; Price oracle - authorized updater
(define-data-var price-oracle principal CONTRACT-OWNER)

;; data maps
;; Track user collateral deposits for minting synthetics
(define-map user-collateral principal uint)

;; Track user minted synthetic amounts
(define-map user-minted-synth principal uint)

;; LP positions
(define-map lp-positions principal uint)

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (stx-amount uint) (synth-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (var-get pool-initialized)) ERR-ALREADY-INITIALIZED)
    (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> synth-amount u0) ERR-INVALID-AMOUNT)

    ;; Transfer STX to contract
    (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

    ;; Mint initial synth tokens to contract
    (try! (ft-mint? synth-btc-index synth-amount (as-contract tx-sender)))

    ;; Calculate initial LP tokens (geometric mean)
    (let ((initial-lp (sqrti (* stx-amount synth-amount))))
      ;; Update reserves
      (var-set stx-reserve stx-amount)
      (var-set synth-reserve synth-amount)
      (var-set total-lp-supply initial-lp)
      (var-set pool-initialized true)

      ;; Mint LP tokens to sender
      (try! (ft-mint? lp-token initial-lp tx-sender))
      (map-set lp-positions tx-sender initial-lp)

      (ok initial-lp))))

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint) (min-lp-tokens uint))
  (let (
    (current-stx (var-get stx-reserve))
    (current-synth (var-get synth-reserve))
    (current-lp-supply (var-get total-lp-supply))
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> current-stx u0) ERR-POOL-EMPTY)

    ;; Calculate proportional synth amount needed
    (let (
      (synth-amount (/ (* stx-amount current-synth) current-stx))
      (lp-tokens (/ (* stx-amount current-lp-supply) current-stx))
    )
      (asserts! (>= lp-tokens min-lp-tokens) ERR-SLIPPAGE-TOO-HIGH)

      ;; Transfer STX from user
      (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

      ;; Transfer synth tokens from user
      (try! (ft-transfer? synth-btc-index synth-amount tx-sender (as-contract tx-sender)))

      ;; Update reserves
      (var-set stx-reserve (+ current-stx stx-amount))
      (var-set synth-reserve (+ current-synth synth-amount))
      (var-set total-lp-supply (+ current-lp-supply lp-tokens))

      ;; Mint LP tokens
      (try! (ft-mint? lp-token lp-tokens tx-sender))
      (map-set lp-positions tx-sender
        (+ (default-to u0 (map-get? lp-positions tx-sender)) lp-tokens))

      (ok lp-tokens))))

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-amount uint) (min-stx uint) (min-synth uint))
  (let (
    (current-stx (var-get stx-reserve))
    (current-synth (var-get synth-reserve))
    (current-lp-supply (var-get total-lp-supply))
    (user-lp-balance (default-to u0 (map-get? lp-positions tx-sender)))
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> lp-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= user-lp-balance lp-amount) ERR-INSUFFICIENT-BALANCE)

    ;; Calculate proportional amounts to return
    (let (
      (stx-out (/ (* lp-amount current-stx) current-lp-supply))
      (synth-out (/ (* lp-amount current-synth) current-lp-supply))
    )
      (asserts! (>= stx-out min-stx) ERR-SLIPPAGE-TOO-HIGH)
      (asserts! (>= synth-out min-synth) ERR-SLIPPAGE-TOO-HIGH)

      ;; Burn LP tokens
      (try! (ft-burn? lp-token lp-amount tx-sender))

      ;; Update reserves
      (var-set stx-reserve (- current-stx stx-out))
      (var-set synth-reserve (- current-synth synth-out))
      (var-set total-lp-supply (- current-lp-supply lp-amount))

      ;; Update user position
      (map-set lp-positions tx-sender (- user-lp-balance lp-amount))

      ;; Transfer tokens back to user
      (try! (as-contract (stx-transfer? stx-out tx-sender tx-sender)))
      (try! (as-contract (ft-transfer? synth-btc-index synth-out tx-sender tx-sender)))

      (ok {stx-amount: stx-out, synth-amount: synth-out}))))

;; Swap STX for synthetic index tokens
(define-public (swap-stx-for-synth (stx-in uint) (min-synth-out uint))
  (let (
    (current-stx (var-get stx-reserve))
    (current-synth (var-get synth-reserve))
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> stx-in u0) ERR-INVALID-AMOUNT)

    ;; Calculate output with fee
    (let (
      (fee (/ (* stx-in SWAP-FEE) BASIS-POINTS))
      (protocol-fee (/ (* stx-in PROTOCOL-FEE) BASIS-POINTS))
      (stx-in-after-fee (- stx-in (+ fee protocol-fee)))
      (synth-out (/ (* stx-in-after-fee current-synth) (+ current-stx stx-in-after-fee)))
    )
      (asserts! (>= synth-out min-synth-out) ERR-SLIPPAGE-TOO-HIGH)
      (asserts! (< synth-out current-synth) ERR-INSUFFICIENT-BALANCE)

      ;; Transfer STX from user
      (try! (stx-transfer? stx-in tx-sender (as-contract tx-sender)))

      ;; Update reserves and fees
      (var-set stx-reserve (+ current-stx stx-in))
      (var-set synth-reserve (- current-synth synth-out))
      (var-set accumulated-fees (+ (var-get accumulated-fees) protocol-fee))

      ;; Transfer synth tokens to user
      (try! (as-contract (ft-transfer? synth-btc-index synth-out tx-sender tx-sender)))

      (ok synth-out))))

;; Swap synthetic index tokens for STX
(define-public (swap-synth-for-stx (synth-in uint) (min-stx-out uint))
  (let (
    (current-stx (var-get stx-reserve))
    (current-synth (var-get synth-reserve))
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> synth-in u0) ERR-INVALID-AMOUNT)

    ;; Calculate output with fee
    (let (
      (fee (/ (* synth-in SWAP-FEE) BASIS-POINTS))
      (synth-in-after-fee (- synth-in fee))
      (stx-out (/ (* synth-in-after-fee current-stx) (+ current-synth synth-in-after-fee)))
      (protocol-fee-stx (/ (* stx-out PROTOCOL-FEE) BASIS-POINTS))
      (stx-out-final (- stx-out protocol-fee-stx))
    )
      (asserts! (>= stx-out-final min-stx-out) ERR-SLIPPAGE-TOO-HIGH)
      (asserts! (< stx-out current-stx) ERR-INSUFFICIENT-BALANCE)

      ;; Transfer synth from user
      (try! (ft-transfer? synth-btc-index synth-in tx-sender (as-contract tx-sender)))

      ;; Update reserves and fees
      (var-set stx-reserve (- current-stx stx-out))
      (var-set synth-reserve (+ current-synth synth-in))
      (var-set accumulated-fees (+ (var-get accumulated-fees) protocol-fee-stx))

      ;; Transfer STX to user
      (try! (as-contract (stx-transfer? stx-out-final tx-sender tx-sender)))

      (ok stx-out-final))))

;; Mint synthetic tokens by depositing collateral
(define-public (mint-synth (collateral-amount uint))
  (let (
    (current-price (var-get index-price))
  )
    (asserts! (> current-price u0) ERR-INVALID-PRICE)
    (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)

    ;; Calculate synth amount based on collateral ratio
    ;; synth = (collateral * price * BASIS-POINTS) / COLLATERAL-RATIO
    (let (
      (synth-amount (/ (* (/ (* collateral-amount current-price) u100000000) BASIS-POINTS) COLLATERAL-RATIO))
    )
      (asserts! (> synth-amount u0) ERR-INVALID-AMOUNT)

      ;; Transfer collateral STX
      (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))

      ;; Update user collateral and minted amount
      (map-set user-collateral tx-sender
        (+ (default-to u0 (map-get? user-collateral tx-sender)) collateral-amount))
      (map-set user-minted-synth tx-sender
        (+ (default-to u0 (map-get? user-minted-synth tx-sender)) synth-amount))

      ;; Mint synth tokens to user
      (try! (ft-mint? synth-btc-index synth-amount tx-sender))

      (ok synth-amount))))

;; Burn synthetic tokens to retrieve collateral
(define-public (burn-synth (synth-amount uint))
  (let (
    (user-synth-minted (default-to u0 (map-get? user-minted-synth tx-sender)))
    (user-collateral-amount (default-to u0 (map-get? user-collateral tx-sender)))
  )
    (asserts! (> synth-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= user-synth-minted synth-amount) ERR-INSUFFICIENT-BALANCE)

    ;; Calculate proportional collateral to return
    (let (
      (collateral-return (/ (* synth-amount user-collateral-amount) user-synth-minted))
    )
      ;; Burn synth tokens
      (try! (ft-burn? synth-btc-index synth-amount tx-sender))

      ;; Update user records
      (map-set user-minted-synth tx-sender (- user-synth-minted synth-amount))
      (map-set user-collateral tx-sender (- user-collateral-amount collateral-return))

      ;; Return collateral
      (try! (as-contract (stx-transfer? collateral-return tx-sender tx-sender)))

      (ok collateral-return))))

;; Update index price (oracle function)
(define-public (update-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender (var-get price-oracle)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-PRICE)
    (var-set index-price new-price)
    (ok new-price)))

;; Set new price oracle
(define-public (set-price-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set price-oracle new-oracle)
    (ok new-oracle)))

;; Withdraw accumulated protocol fees
(define-public (withdraw-fees)
  (let ((fees (var-get accumulated-fees)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> fees u0) ERR-INVALID-AMOUNT)
    (var-set accumulated-fees u0)
    (try! (as-contract (stx-transfer? fees tx-sender CONTRACT-OWNER)))
    (ok fees)))

;; read only functions

;; Get pool reserves
(define-read-only (get-pool-reserves)
  {
    stx-reserve: (var-get stx-reserve),
    synth-reserve: (var-get synth-reserve),
    total-lp-supply: (var-get total-lp-supply)
  })

;; Get current spot price of synth in STX
(define-read-only (get-spot-price)
  (let (
    (stx-res (var-get stx-reserve))
    (synth-res (var-get synth-reserve))
  )
    (if (> synth-res u0)
      (ok (/ (* stx-res u100000000) synth-res))
      ERR-POOL-EMPTY)))

;; Calculate output amount for STX to synth swap
(define-read-only (get-synth-output (stx-in uint))
  (let (
    (current-stx (var-get stx-reserve))
    (current-synth (var-get synth-reserve))
    (fee (/ (* stx-in SWAP-FEE) BASIS-POINTS))
    (protocol-fee (/ (* stx-in PROTOCOL-FEE) BASIS-POINTS))
    (stx-in-after-fee (- stx-in (+ fee protocol-fee)))
  )
    (/ (* stx-in-after-fee current-synth) (+ current-stx stx-in-after-fee))))

;; Calculate output amount for synth to STX swap
(define-read-only (get-stx-output (synth-in uint))
  (let (
    (current-stx (var-get stx-reserve))
    (current-synth (var-get synth-reserve))
    (fee (/ (* synth-in SWAP-FEE) BASIS-POINTS))
    (synth-in-after-fee (- synth-in fee))
    (stx-out (/ (* synth-in-after-fee current-stx) (+ current-synth synth-in-after-fee)))
    (protocol-fee-stx (/ (* stx-out PROTOCOL-FEE) BASIS-POINTS))
  )
    (- stx-out protocol-fee-stx)))

;; Get user LP position
(define-read-only (get-lp-position (user principal))
  (default-to u0 (map-get? lp-positions user)))

;; Get user collateral info
(define-read-only (get-user-collateral-info (user principal))
  {
    collateral: (default-to u0 (map-get? user-collateral user)),
    minted-synth: (default-to u0 (map-get? user-minted-synth user))
  })

;; Get current index price
(define-read-only (get-index-price)
  (var-get index-price))

;; Get accumulated protocol fees
(define-read-only (get-accumulated-fees)
  (var-get accumulated-fees))

;; Check if pool is initialized
(define-read-only (is-pool-initialized)
  (var-get pool-initialized))

;; Calculate required collateral for minting synth amount
(define-read-only (get-required-collateral (synth-amount uint))
  (let ((current-price (var-get index-price)))
    (if (> current-price u0)
      (ok (/ (* synth-amount COLLATERAL-RATIO u100000000) (* current-price BASIS-POINTS)))
      ERR-INVALID-PRICE)))

;; private functions
;; Note: Using built-in sqrti function for integer square root
