;; Fine Art Investment Pool Smart Contract
;; Enables fractional ownership and investment in fine art pieces

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-pool-closed (err u104))
(define-constant err-pool-not-funded (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-pool-active (err u108))
(define-constant err-no-shares (err u109))
(define-constant err-invalid-percentage (err u110))

;; Data Variables
(define-data-var pool-nonce uint u0)
(define-data-var platform-fee-percent uint u250) ;; 2.5% (basis points)

;; Data Maps
(define-map art-pools
  uint
  {
    artwork-name: (string-ascii 100),
    artist: (string-ascii 100),
    valuation: uint,
    target-amount: uint,
    raised-amount: uint,
    total-shares: uint,
    share-price: uint,
    manager: principal,
    is-active: bool,
    is-funded: bool,
    creation-block: uint,
    funding-deadline: uint
  }
)

(define-map investor-shares
  {pool-id: uint, investor: principal}
  {shares: uint, invested-amount: uint}
)

(define-map pool-dividends
  uint
  {total-distributed: uint, per-share-amount: uint}
)

(define-map investor-claimed-dividends
  {pool-id: uint, investor: principal}
  uint
)

(define-map pool-investors
  uint
  (list 200 principal)
)

;; Read-Only Functions
(define-read-only (get-pool (pool-id uint))
  (ok (unwrap! (map-get? art-pools pool-id) err-not-found))
)

(define-read-only (get-investor-shares (pool-id uint) (investor principal))
  (ok (default-to {shares: u0, invested-amount: u0}
    (map-get? investor-shares {pool-id: pool-id, investor: investor})))
)

(define-read-only (get-pool-dividends (pool-id uint))
  (ok (default-to {total-distributed: u0, per-share-amount: u0}
    (map-get? pool-dividends pool-id)))
)

(define-read-only (get-unclaimed-dividends (pool-id uint) (investor principal))
  (let (
    (shares-data (unwrap! (get-investor-shares pool-id investor) err-not-found))
    (dividend-data (unwrap! (get-pool-dividends pool-id) err-not-found))
    (claimed (default-to u0 (map-get? investor-claimed-dividends {pool-id: pool-id, investor: investor})))
    (total-owed (* (get shares shares-data) (get per-share-amount dividend-data)))
  )
    (ok (- total-owed claimed))
  )
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percent))
)

(define-read-only (calculate-share-ownership (pool-id uint) (investor principal))
  (let (
    (pool (unwrap! (map-get? art-pools pool-id) err-not-found))
    (shares-data (unwrap! (get-investor-shares pool-id investor) err-not-found))
  )
    (ok (/ (* (get shares shares-data) u10000) (get total-shares pool)))
  )
)

;; Public Functions
(define-public (create-pool 
  (artwork-name (string-ascii 100))
  (artist (string-ascii 100))
  (valuation uint)
  (target-amount uint)
  (share-price uint)
  (funding-blocks uint))
  (let (
    (pool-id (+ (var-get pool-nonce) u1))
    (total-shares (/ target-amount share-price))
  )
    (asserts! (> target-amount u0) err-invalid-amount)
    (asserts! (> share-price u0) err-invalid-amount)
    (asserts! (> funding-blocks u0) err-invalid-amount)
    (asserts! (<= target-amount valuation) err-invalid-amount)
    
    (map-set art-pools pool-id {
      artwork-name: artwork-name,
      artist: artist,
      valuation: valuation,
      target-amount: target-amount,
      raised-amount: u0,
      total-shares: total-shares,
      share-price: share-price,
      manager: tx-sender,
      is-active: true,
      is-funded: false,
      creation-block: block-height,
      funding-deadline: (+ block-height funding-blocks)
    })
    
    (var-set pool-nonce pool-id)
    (ok pool-id)
  )
)

(define-public (invest (pool-id uint) (amount uint))
  (let (
    (pool (unwrap! (map-get? art-pools pool-id) err-not-found))
    (shares-to-buy (/ amount (get share-price pool)))
    (exact-amount (* shares-to-buy (get share-price pool)))
    (current-shares (default-to {shares: u0, invested-amount: u0}
      (map-get? investor-shares {pool-id: pool-id, investor: tx-sender})))
    (new-raised (+ (get raised-amount pool) exact-amount))
    (investors-list (default-to (list) (map-get? pool-investors pool-id)))
  )
    (asserts! (get is-active pool) err-pool-closed)
    (asserts! (<= block-height (get funding-deadline pool)) err-pool-closed)
    (asserts! (> shares-to-buy u0) err-invalid-amount)
    (asserts! (<= new-raised (get target-amount pool)) err-invalid-amount)
    
    (try! (stx-transfer? exact-amount tx-sender (as-contract tx-sender)))
    
    (map-set investor-shares
      {pool-id: pool-id, investor: tx-sender}
      {
        shares: (+ (get shares current-shares) shares-to-buy),
        invested-amount: (+ (get invested-amount current-shares) exact-amount)
      }
    )
    
    (if (is-none (index-of investors-list tx-sender))
      (map-set pool-investors pool-id (unwrap-panic (as-max-len? (append investors-list tx-sender) u200)))
      true
    )
    
    (map-set art-pools pool-id (merge pool {
      raised-amount: new-raised,
      is-funded: (>= new-raised (get target-amount pool))
    }))
    
    (ok shares-to-buy)
  )
)

(define-public (distribute-dividends (pool-id uint) (amount uint))
  (let (
    (pool (unwrap! (map-get? art-pools pool-id) err-not-found))
    (dividend-data (default-to {total-distributed: u0, per-share-amount: u0}
      (map-get? pool-dividends pool-id)))
    (fee-amount (/ (* amount (var-get platform-fee-percent)) u10000))
    (net-amount (- amount fee-amount))
    (per-share (/ net-amount (get total-shares pool)))
  )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    (asserts! (get is-funded pool) err-pool-not-funded)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (try! (as-contract (stx-transfer? fee-amount tx-sender contract-owner)))
    
    (map-set pool-dividends pool-id {
      total-distributed: (+ (get total-distributed dividend-data) net-amount),
      per-share-amount: (+ (get per-share-amount dividend-data) per-share)
    })
    
    (ok net-amount)
  )
)

(define-public (claim-dividends (pool-id uint))
  (let (
    (shares-data (unwrap! (get-investor-shares pool-id tx-sender) err-not-found))
    (unclaimed (unwrap! (get-unclaimed-dividends pool-id tx-sender) err-not-found))
    (claimed (default-to u0 (map-get? investor-claimed-dividends {pool-id: pool-id, investor: tx-sender})))
  )
    (asserts! (> (get shares shares-data) u0) err-no-shares)
    (asserts! (> unclaimed u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? unclaimed tx-sender tx-sender)))
    
    (map-set investor-claimed-dividends
      {pool-id: pool-id, investor: tx-sender}
      (+ claimed unclaimed)
    )
    
    (ok unclaimed)
  )
)

(define-public (close-pool (pool-id uint))
  (let (
    (pool (unwrap! (map-get? art-pools pool-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    (asserts! (get is-active pool) err-pool-closed)
    (asserts! (or (> block-height (get funding-deadline pool))
                  (get is-funded pool)) err-pool-active)
    
    (map-set art-pools pool-id (merge pool {is-active: false}))
    (ok true)
  )
)

(define-public (withdraw-funds (pool-id uint))
  (let (
    (pool (unwrap! (map-get? art-pools pool-id) err-not-found))
    (amount (get raised-amount pool))
  )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    (asserts! (get is-funded pool) err-pool-not-funded)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? amount tx-sender (get manager pool))))
    (ok amount)
  )
)

(define-public (refund-investment (pool-id uint))
  (let (
    (pool (unwrap! (map-get? art-pools pool-id) err-not-found))
    (shares-data (unwrap! (get-investor-shares pool-id tx-sender) err-not-found))
    (refund-amount (get invested-amount shares-data))
  )
    (asserts! (not (get is-funded pool)) err-pool-active)
    (asserts! (> block-height (get funding-deadline pool)) err-pool-active)
    (asserts! (> refund-amount u0) err-no-shares)
    
    (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
    
    (map-delete investor-shares {pool-id: pool-id, investor: tx-sender})
    (ok refund-amount)
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-percentage)
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)