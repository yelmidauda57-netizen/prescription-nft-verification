;; NFT-Based Medical Prescription Verification Smart Contract
;; Prevents counterfeit prescriptions with unique digital tokens

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-prescription-expired (err u105))
(define-constant err-prescription-filled (err u106))
(define-constant err-no-refills (err u107))
(define-constant err-not-provider (err u108))
(define-constant err-not-pharmacy (err u109))
(define-constant err-invalid-transfer (err u110))
(define-constant err-prescription-cancelled (err u111))

;; Data Variables
(define-data-var prescription-id-nonce uint u0)
(define-data-var contract-paused bool false)

;; Data Maps

;; Healthcare provider registry
(define-map healthcare-providers
  principal
  {
    license-number: (string-ascii 50),
    specialty: (string-ascii 100),
    verified: bool,
    registration-block: uint,
    total-prescriptions: uint
  }
)

;; Pharmacy registry
(define-map pharmacies
  principal
  {
    license-number: (string-ascii 50),
    location: (string-ascii 200),
    verified: bool,
    registration-block: uint,
    total-filled: uint
  }
)

;; Prescription NFT data
(define-map prescriptions
  uint
  {
    patient: principal,
    provider: principal,
    medication-hash: (buff 32),
    dosage-hash: (buff 32),
    quantity: uint,
    refills-allowed: uint,
    refills-remaining: uint,
    issued-at: uint,
    expires-at: uint,
    status: (string-ascii 20),
    filled-count: uint,
    last-filled-at: uint,
    pharmacy-filled: (optional principal)
  }
)

;; NFT ownership tracking
(define-map prescription-owners
  uint
  principal
)

;; Patient prescription history
(define-map patient-prescriptions
  principal
  (list 200 uint)
)

;; Provider prescription history
(define-map provider-prescriptions
  principal
  (list 500 uint)
)

;; Pharmacy fulfillment history
(define-map pharmacy-fulfillments
  principal
  (list 1000 uint)
)

;; Prescription metadata URI
(define-map prescription-metadata
  uint
  (string-ascii 256)
)

;; Admin roles
(define-map admins
  principal
  bool
)

;; NFT trait (SIP-009 compatible structure)
(define-non-fungible-token prescription uint)

;; Initialize contract owner as admin
(map-set admins contract-owner true)

;; Read-only functions

(define-read-only (get-prescription-owner (prescription-id uint))
  (ok (nft-get-owner? prescription prescription-id))
)

(define-read-only (get-prescription-details (prescription-id uint))
  (map-get? prescriptions prescription-id)
)

(define-read-only (is-healthcare-provider (provider principal))
  (match (map-get? healthcare-providers provider)
    provider-data (get verified provider-data)
    false
  )
)

(define-read-only (is-pharmacy (pharmacy principal))
  (match (map-get? pharmacies pharmacy)
    pharmacy-data (get verified pharmacy-data)
    false
  )
)

(define-read-only (is-admin (user principal))
  (default-to false (map-get? admins user))
)

(define-read-only (get-provider-info (provider principal))
  (map-get? healthcare-providers provider)
)

(define-read-only (get-pharmacy-info (pharmacy principal))
  (map-get? pharmacies pharmacy)
)

(define-read-only (get-patient-prescriptions (patient principal))
  (default-to (list) (map-get? patient-prescriptions patient))
)

(define-read-only (get-provider-prescriptions (provider principal))
  (default-to (list) (map-get? provider-prescriptions provider))
)

(define-read-only (get-pharmacy-fulfillments (pharmacy principal))
  (default-to (list) (map-get? pharmacy-fulfillments pharmacy))
)

(define-read-only (is-prescription-valid (prescription-id uint))
  (match (map-get? prescriptions prescription-id)
    prescription-data
    (ok (and 
      (is-eq (get status prescription-data) "active")
      (>= (get expires-at prescription-data) stacks-block-height)
      (> (get refills-remaining prescription-data) u0)
    ))
    err-not-found
  )
)

(define-read-only (get-prescription-status (prescription-id uint))
  (match (map-get? prescriptions prescription-id)
    prescription-data (ok (get status prescription-data))
    err-not-found
  )
)

(define-read-only (get-prescription-metadata (prescription-id uint))
  (map-get? prescription-metadata prescription-id)
)

(define-read-only (get-next-prescription-id)
  (ok (var-get prescription-id-nonce))
)

(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Private functions

(define-private (add-to-patient-prescriptions (patient principal) (prescription-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? patient-prescriptions patient)))
    )
    (map-set patient-prescriptions patient (unwrap-panic (as-max-len? (append current-list prescription-id) u200)))
  )
)

(define-private (add-to-provider-prescriptions (provider principal) (prescription-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? provider-prescriptions provider)))
    )
    (map-set provider-prescriptions provider (unwrap-panic (as-max-len? (append current-list prescription-id) u500)))
  )
)

(define-private (add-to-pharmacy-fulfillments (pharmacy principal) (prescription-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? pharmacy-fulfillments pharmacy)))
    )
    (map-set pharmacy-fulfillments pharmacy (unwrap-panic (as-max-len? (append current-list prescription-id) u1000)))
  )
)

;; Public functions - Admin

(define-public (set-admin (admin principal) (status bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set admins admin status))
  )
)

(define-public (pause-contract (paused bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-paused paused))
  )
)

;; Public functions - Provider Management

(define-public (register-healthcare-provider
  (provider principal)
  (license-number (string-ascii 50))
  (specialty (string-ascii 100))
  )
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (asserts! (is-none (map-get? healthcare-providers provider)) err-already-exists)
    (ok (map-set healthcare-providers provider {
      license-number: license-number,
      specialty: specialty,
      verified: true,
      registration-block: stacks-block-height,
      total-prescriptions: u0
    }))
  )
)

(define-public (revoke-healthcare-provider (provider principal))
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (match (map-get? healthcare-providers provider)
      provider-data
      (ok (map-set healthcare-providers provider (merge provider-data { verified: false })))
      err-not-found
    )
  )
)

(define-public (reinstate-healthcare-provider (provider principal))
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (match (map-get? healthcare-providers provider)
      provider-data
      (ok (map-set healthcare-providers provider (merge provider-data { verified: true })))
      err-not-found
    )
  )
)

;; Public functions - Pharmacy Management

(define-public (register-pharmacy
  (pharmacy principal)
  (license-number (string-ascii 50))
  (location (string-ascii 200))
  )
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (asserts! (is-none (map-get? pharmacies pharmacy)) err-already-exists)
    (ok (map-set pharmacies pharmacy {
      license-number: license-number,
      location: location,
      verified: true,
      registration-block: stacks-block-height,
      total-filled: u0
    }))
  )
)

(define-public (revoke-pharmacy (pharmacy principal))
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (match (map-get? pharmacies pharmacy)
      pharmacy-data
      (ok (map-set pharmacies pharmacy (merge pharmacy-data { verified: false })))
      err-not-found
    )
  )
)

;; Public functions - Prescription Management

(define-public (issue-prescription
  (patient principal)
  (medication-hash (buff 32))
  (dosage-hash (buff 32))
  (quantity uint)
  (refills-allowed uint)
  (validity-blocks uint)
  (metadata-uri (string-ascii 256))
  )
  (let
    (
      (prescription-id (var-get prescription-id-nonce))
      (expires-at (+ stacks-block-height validity-blocks))
    )
    (asserts! (not (is-contract-paused)) err-not-authorized)
    (asserts! (is-healthcare-provider tx-sender) err-not-provider)
    (asserts! (> quantity u0) err-invalid-input)
    (asserts! (> validity-blocks u0) err-invalid-input)
    
    ;; Mint NFT to patient
    (try! (nft-mint? prescription prescription-id patient))
    
    ;; Store prescription data
    (map-set prescriptions prescription-id {
      patient: patient,
      provider: tx-sender,
      medication-hash: medication-hash,
      dosage-hash: dosage-hash,
      quantity: quantity,
      refills-allowed: refills-allowed,
      refills-remaining: refills-allowed,
      issued-at: stacks-block-height,
      expires-at: expires-at,
      status: "active",
      filled-count: u0,
      last-filled-at: u0,
      pharmacy-filled: none
    })
    
    ;; Store metadata
    (map-set prescription-metadata prescription-id metadata-uri)
    
    ;; Update tracking lists
    (add-to-patient-prescriptions patient prescription-id)
    (add-to-provider-prescriptions tx-sender prescription-id)
    
    ;; Update provider stats
    (match (map-get? healthcare-providers tx-sender)
      provider-data
      (map-set healthcare-providers tx-sender 
        (merge provider-data { total-prescriptions: (+ (get total-prescriptions provider-data) u1) })
      )
      false
    )
    
    ;; Increment nonce
    (var-set prescription-id-nonce (+ prescription-id u1))
    
    (ok prescription-id)
  )
)

(define-public (fill-prescription (prescription-id uint))
  (let
    (
      (prescription-data (unwrap! (map-get? prescriptions prescription-id) err-not-found))
    )
    (asserts! (not (is-contract-paused)) err-not-authorized)
    (asserts! (is-pharmacy tx-sender) err-not-pharmacy)
    (asserts! (is-eq (get status prescription-data) "active") err-prescription-filled)
    (asserts! (>= (get expires-at prescription-data) stacks-block-height) err-prescription-expired)
    (asserts! (> (get refills-remaining prescription-data) u0) err-no-refills)
    
    ;; Update prescription data
    (map-set prescriptions prescription-id
      (merge prescription-data {
        refills-remaining: (- (get refills-remaining prescription-data) u1),
        filled-count: (+ (get filled-count prescription-data) u1),
        last-filled-at: stacks-block-height,
        pharmacy-filled: (some tx-sender),
        status: (if (is-eq (- (get refills-remaining prescription-data) u1) u0) "completed" "active")
      })
    )
    
    ;; Update pharmacy stats
    (match (map-get? pharmacies tx-sender)
      pharmacy-data
      (map-set pharmacies tx-sender
        (merge pharmacy-data { total-filled: (+ (get total-filled pharmacy-data) u1) })
      )
      false
    )
    
    ;; Add to pharmacy fulfillment history
    (add-to-pharmacy-fulfillments tx-sender prescription-id)
    
    (ok true)
  )
)

(define-public (cancel-prescription (prescription-id uint))
  (let
    (
      (prescription-data (unwrap! (map-get? prescriptions prescription-id) err-not-found))
    )
    (asserts! (not (is-contract-paused)) err-not-authorized)
    (asserts! (or 
      (is-eq tx-sender (get provider prescription-data))
      (is-admin tx-sender)
    ) err-not-authorized)
    (asserts! (is-eq (get status prescription-data) "active") err-prescription-cancelled)
    
    (ok (map-set prescriptions prescription-id
      (merge prescription-data { status: "cancelled" })
    ))
  )
)

(define-public (transfer-prescription (prescription-id uint) (recipient principal))
  (let
    (
      (prescription-data (unwrap! (map-get? prescriptions prescription-id) err-not-found))
      (current-owner (unwrap! (nft-get-owner? prescription prescription-id) err-not-found))
    )
    (asserts! (is-eq tx-sender current-owner) err-not-authorized)
    (asserts! (is-eq (get patient prescription-data) tx-sender) err-invalid-transfer)
    
    ;; Transfer NFT
    (try! (nft-transfer? prescription prescription-id tx-sender recipient))
    
    ;; Update prescription patient
    (ok (map-set prescriptions prescription-id
      (merge prescription-data { patient: recipient })
    ))
  )
)

(define-public (mark-prescription-expired (prescription-id uint))
  (let
    (
      (prescription-data (unwrap! (map-get? prescriptions prescription-id) err-not-found))
    )
    (asserts! (< (get expires-at prescription-data) stacks-block-height) err-invalid-input)
    
    (ok (map-set prescriptions prescription-id
      (merge prescription-data { status: "expired" })
    ))
  )
)

;; title: prescription-verification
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

