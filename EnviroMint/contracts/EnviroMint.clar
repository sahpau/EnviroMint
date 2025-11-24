;; EnviroMint - Secure Asset Locking Protocol for Stacks
;; Allows users to lock paired assets and receive custody certificates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-amount (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-vault-not-found (err u103))
(define-constant err-slippage-exceeded (err u104))
(define-constant err-invalid-token (err u105))
(define-constant err-already-initialized (err u106))
(define-constant err-not-initialized (err u107))
(define-constant err-transfer-failed (err u108))

;; Data Variables
(define-data-var custody-fee-rate uint u30) ;; 0.3% fee (30 basis points)
(define-data-var reserve-wallet principal contract-owner)
(define-data-var total-deposits uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map secure-vaults
  { vault-id: uint }
  {
    primary-asset: principal,
    secondary-asset: principal,
    primary-locked: uint,
    secondary-locked: uint,
    total-certificates: uint,
    active: bool
  }
)

(define-map holder-certificates
  { holder: principal, vault-id: uint }
  { certificates: uint }
)

(define-map vault-counter
  { counter: bool }
  { value: uint }
)

(define-map deposit-history
  { deposit-id: uint }
  {
    holder: principal,
    vault-id: uint,
    amount-deposited: uint,
    certificates-issued: uint,
    timestamp: uint
  }
)

;; Initialize vault counter
(map-set vault-counter { counter: true } { value: u0 })

;; Read-only functions
(define-read-only (get-custody-fee-rate)
  (ok (var-get custody-fee-rate))
)

(define-read-only (get-reserve-wallet)
  (ok (var-get reserve-wallet))
)

(define-read-only (get-total-deposits)
  (ok (var-get total-deposits))
)

(define-read-only (is-paused)
  (ok (var-get contract-paused))
)

(define-read-only (get-vault (vault-id uint))
  (ok (map-get? secure-vaults { vault-id: vault-id }))
)

(define-read-only (get-holder-certificates (holder principal) (vault-id uint))
  (ok (map-get? holder-certificates { holder: holder, vault-id: vault-id }))
)

(define-read-only (get-vault-count)
  (ok (default-to u0 (get value (map-get? vault-counter { counter: true }))))
)

(define-read-only (get-deposit-history (deposit-id uint))
  (ok (map-get? deposit-history { deposit-id: deposit-id }))
)

(define-read-only (calculate-certificate-amount (vault-id uint) (deposit-amount uint))
  (let (
    (vault (unwrap! (map-get? secure-vaults { vault-id: vault-id }) err-vault-not-found))
    (primary-locked (get primary-locked vault))
    (secondary-locked (get secondary-locked vault))
    (total-certs (get total-certificates vault))
    (fee (/ (* deposit-amount (var-get custody-fee-rate)) u10000))
    (amount-after-fee (- deposit-amount fee))
    (primary-portion (/ amount-after-fee u2))
    (secondary-portion (/ amount-after-fee u2))
  )
    (if (is-eq total-certs u0)
      (ok (* primary-portion secondary-portion))
      (ok (/ (* (min primary-portion secondary-portion) total-certs) (max primary-locked secondary-locked)))
    )
  )
)

;; Private functions
(define-private (min (a uint) (b uint))
  (if (< a b) a b)
)

(define-private (max (a uint) (b uint))
  (if (> a b) a b)
)

(define-private (increment-vault-counter)
  (let (
    (current-count (default-to u0 (get value (map-get? vault-counter { counter: true }))))
    (new-count (+ current-count u1))
  )
    (map-set vault-counter { counter: true } { value: new-count })
    new-count
  )
)

;; Public functions
(define-public (create-vault (primary-asset principal) (secondary-asset principal))
  (let (
    (new-vault-id (increment-vault-counter))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-not-initialized)
    (asserts! (not (is-eq primary-asset secondary-asset)) err-invalid-token)
    
    (ok (map-set secure-vaults
      { vault-id: new-vault-id }
      {
        primary-asset: primary-asset,
        secondary-asset: secondary-asset,
        primary-locked: u0,
        secondary-locked: u0,
        total-certificates: u0,
        active: true
      }
    ))
  )
)

(define-public (initialize-vault (vault-id uint) (primary-amount uint) (secondary-amount uint))
  (let (
    (vault (unwrap! (map-get? secure-vaults { vault-id: vault-id }) err-vault-not-found))
  )
    (asserts! (get active vault) err-vault-not-found)
    (asserts! (> primary-amount u0) err-invalid-amount)
    (asserts! (> secondary-amount u0) err-invalid-amount)
    (asserts! (is-eq (get total-certificates vault) u0) err-already-initialized)
    
    (let (
      (initial-certificates (* primary-amount secondary-amount))
      (holder-current-certs (default-to u0 (get certificates (map-get? holder-certificates { holder: tx-sender, vault-id: vault-id }))))
    )
      (map-set secure-vaults
        { vault-id: vault-id }
        (merge vault {
          primary-locked: primary-amount,
          secondary-locked: secondary-amount,
          total-certificates: initial-certificates
        })
      )
      
      (map-set holder-certificates
        { holder: tx-sender, vault-id: vault-id }
        { certificates: (+ holder-current-certs initial-certificates) }
      )
      
      (ok initial-certificates)
    )
  )
)

(define-public (lock-assets (vault-id uint) (deposit-amount uint) (min-certificates-out uint))
  (let (
    (vault (unwrap! (map-get? secure-vaults { vault-id: vault-id }) err-vault-not-found))
    (primary-locked (get primary-locked vault))
    (secondary-locked (get secondary-locked vault))
    (total-certs (get total-certificates vault))
  )
    (asserts! (not (var-get contract-paused)) err-not-initialized)
    (asserts! (get active vault) err-vault-not-found)
    (asserts! (> deposit-amount u0) err-invalid-amount)
    (asserts! (> total-certs u0) err-not-initialized)
    
    (let (
      (fee (/ (* deposit-amount (var-get custody-fee-rate)) u10000))
      (amount-after-fee (- deposit-amount fee))
      (primary-portion (/ amount-after-fee u2))
      (secondary-portion (/ amount-after-fee u2))
      (certificates-issued (/ (* (min primary-portion secondary-portion) total-certs) (max primary-locked secondary-locked)))
      (holder-current-certs (default-to u0 (get certificates (map-get? holder-certificates { holder: tx-sender, vault-id: vault-id }))))
      (current-deposit-count (var-get total-deposits))
    )
      (asserts! (>= certificates-issued min-certificates-out) err-slippage-exceeded)
      
      (map-set secure-vaults
        { vault-id: vault-id }
        (merge vault {
          primary-locked: (+ primary-locked primary-portion),
          secondary-locked: (+ secondary-locked secondary-portion),
          total-certificates: (+ total-certs certificates-issued)
        })
      )
      
      (map-set holder-certificates
        { holder: tx-sender, vault-id: vault-id }
        { certificates: (+ holder-current-certs certificates-issued) }
      )
      
      (map-set deposit-history
        { deposit-id: current-deposit-count }
        {
          holder: tx-sender,
          vault-id: vault-id,
          amount-deposited: deposit-amount,
          certificates-issued: certificates-issued,
          timestamp: stacks-block-height
        }
      )
      
      (var-set total-deposits (+ current-deposit-count u1))
      
      (ok certificates-issued)
    )
  )
)

(define-public (unlock-assets (vault-id uint) (certificates-to-redeem uint) (min-amount-out uint))
  (let (
    (vault (unwrap! (map-get? secure-vaults { vault-id: vault-id }) err-vault-not-found))
    (holder-certs-data (unwrap! (map-get? holder-certificates { holder: tx-sender, vault-id: vault-id }) err-insufficient-balance))
    (holder-certs (get certificates holder-certs-data))
    (total-certs (get total-certificates vault))
    (primary-locked (get primary-locked vault))
    (secondary-locked (get secondary-locked vault))
  )
    (asserts! (not (var-get contract-paused)) err-not-initialized)
    (asserts! (get active vault) err-vault-not-found)
    (asserts! (> certificates-to-redeem u0) err-invalid-amount)
    (asserts! (>= holder-certs certificates-to-redeem) err-insufficient-balance)
    
    (let (
      (primary-out (/ (* certificates-to-redeem primary-locked) total-certs))
      (secondary-out (/ (* certificates-to-redeem secondary-locked) total-certs))
      (total-amount-out (+ primary-out secondary-out))
    )
      (asserts! (>= total-amount-out min-amount-out) err-slippage-exceeded)
      
      (map-set secure-vaults
        { vault-id: vault-id }
        (merge vault {
          primary-locked: (- primary-locked primary-out),
          secondary-locked: (- secondary-locked secondary-out),
          total-certificates: (- total-certs certificates-to-redeem)
        })
      )
      
      (map-set holder-certificates
        { holder: tx-sender, vault-id: vault-id }
        { certificates: (- holder-certs certificates-to-redeem) }
      )
      
      (ok total-amount-out)
    )
  )
)

;; Admin functions
(define-public (set-custody-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount)
    (var-set custody-fee-rate new-fee)
    (ok true)
  )
)

(define-public (set-reserve-wallet (new-wallet principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set reserve-wallet new-wallet)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (deactivate-vault (vault-id uint))
  (let (
    (vault (unwrap! (map-get? secure-vaults { vault-id: vault-id }) err-vault-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set secure-vaults
      { vault-id: vault-id }
      (merge vault { active: false })
    ))
  )
)