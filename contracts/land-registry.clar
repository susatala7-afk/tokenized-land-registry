;; Tokenized Community Land Ownership Registry
;; A blockchain-based system for documenting and verifying traditional and communal land rights

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-percentage (err u104))
(define-constant err-insufficient-verifications (err u105))
(define-constant err-parcel-disputed (err u106))
(define-constant err-already-verified (err u107))
(define-constant err-invalid-coordinates (err u108))
(define-constant err-invalid-area (err u109))
(define-constant err-dispute-exists (err u110))
(define-constant err-not-owner (err u111))
(define-constant err-dispute-not-found (err u112))

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var parcel-nonce uint u0)
(define-data-var verification-threshold uint u3)
(define-data-var dispute-nonce uint u0)
(define-data-var transfer-nonce uint u0)

;; Data Maps

;; Land Parcels Map
(define-map land-parcels
  { parcel-id: uint }
  {
    parcel-name: (string-ascii 100),
    latitude: int,
    longitude: int,
    area-sqm: uint,
    land-type: (string-ascii 50),
    traditional-name: (string-ascii 100),
    registration-date: uint,
    registrar: principal,
    ipfs-document-hash: (string-ascii 100),
    status: (string-ascii 20),
    boundary-verified: bool
  }
)

;; Ownership Claims Map
(define-map ownership-claims
  { parcel-id: uint, owner: principal }
  {
    ownership-type: (string-ascii 30),
    ownership-percentage: uint,
    claim-date: uint,
    verified: bool,
    verification-count: uint,
    proof-document: (string-ascii 100),
    claim-basis: (string-ascii 50)
  }
)

;; Verification Records Map
(define-map verification-records
  { parcel-id: uint, owner: principal, verifier: principal }
  {
    verification-date: uint,
    verifier-type: (string-ascii 30),
    verification-notes: (string-ascii 200),
    endorsement-strength: uint
  }
)

;; Transfer History Map
(define-map transfer-history
  { transfer-id: uint }
  {
    parcel-id: uint,
    from-owner: principal,
    to-owner: principal,
    transfer-date: uint,
    transfer-type: (string-ascii 30),
    transfer-percentage: uint,
    documentation: (string-ascii 100)
  }
)

;; Dispute Records Map
(define-map dispute-records
  { dispute-id: uint }
  {
    parcel-id: uint,
    disputed-owner: principal,
    disputing-party: principal,
    dispute-date: uint,
    dispute-reason: (string-ascii 200),
    evidence-document: (string-ascii 100),
    status: (string-ascii 20),
    resolution-date: (optional uint),
    resolution-notes: (optional (string-ascii 200))
  }
)

;; Parcel Disputes Tracker
(define-map parcel-disputes
  { parcel-id: uint }
  { has-active-dispute: bool, dispute-count: uint }
)

;; Co-ownership Map
(define-map co-owners
  { parcel-id: uint, owner: principal }
  { is-co-owner: bool, added-date: uint }
)

;; Supporting Documents Map
(define-map supporting-documents
  { parcel-id: uint, document-index: uint }
  {
    document-hash: (string-ascii 100),
    document-type: (string-ascii 50),
    upload-date: uint,
    uploaded-by: principal
  }
)

;; Private Functions

(define-private (is-contract-admin)
  (is-eq tx-sender (var-get contract-admin))
)

(define-private (is-parcel-owner (parcel-id uint) (owner principal))
  (match (map-get? ownership-claims { parcel-id: parcel-id, owner: owner })
    claim (get verified claim)
    false
  )
)

(define-private (has-active-disputes (parcel-id uint))
  (match (map-get? parcel-disputes { parcel-id: parcel-id })
    dispute-info (get has-active-dispute dispute-info)
    false
  )
)

(define-private (increment-parcel-nonce)
  (let ((current-nonce (var-get parcel-nonce)))
    (var-set parcel-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-dispute-nonce)
  (let ((current-nonce (var-get dispute-nonce)))
    (var-set dispute-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-transfer-nonce)
  (let ((current-nonce (var-get transfer-nonce)))
    (var-set transfer-nonce (+ current-nonce u1))
    current-nonce
  )
)

;; Public Functions

;; Initialize contract with admin
(define-public (initialize-contract (admin principal) (threshold uint))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (var-set contract-admin admin)
    (var-set verification-threshold threshold)
    (ok true)
  )
)

;; Update contract admin
(define-public (update-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; Set verification threshold
(define-public (set-verification-threshold (threshold uint))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (var-set verification-threshold threshold)
    (ok true)
  )
)

;; Register a new land parcel
(define-public (register-land-parcel
  (parcel-name (string-ascii 100))
  (latitude int)
  (longitude int)
  (area-sqm uint)
  (land-type (string-ascii 50))
  (traditional-name (string-ascii 100))
  (ipfs-document-hash (string-ascii 100))
)
  (let
    (
      (new-parcel-id (+ (var-get parcel-nonce) u1))
    )
    (asserts! (> area-sqm u0) err-invalid-area)
    (asserts! (not (is-eq latitude 0)) err-invalid-coordinates)
    (asserts! (not (is-eq longitude 0)) err-invalid-coordinates)
    (map-set land-parcels
      { parcel-id: new-parcel-id }
      {
        parcel-name: parcel-name,
        latitude: latitude,
        longitude: longitude,
        area-sqm: area-sqm,
        land-type: land-type,
        traditional-name: traditional-name,
        registration-date: stacks-block-height,
        registrar: tx-sender,
        ipfs-document-hash: ipfs-document-hash,
        status: "registered",
        boundary-verified: false
      }
    )
    (increment-parcel-nonce)
    (ok new-parcel-id)
  )
)

;; Update parcel details
(define-public (update-parcel-details
  (parcel-id uint)
  (parcel-name (string-ascii 100))
  (land-type (string-ascii 50))
  (traditional-name (string-ascii 100))
)
  (let
    (
      (parcel (unwrap! (map-get? land-parcels { parcel-id: parcel-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get registrar parcel)) (is-contract-admin)) err-unauthorized)
    (map-set land-parcels
      { parcel-id: parcel-id }
      (merge parcel {
        parcel-name: parcel-name,
        land-type: land-type,
        traditional-name: traditional-name
      })
    )
    (ok true)
  )
)

;; Add supporting documents
(define-public (add-supporting-documents
  (parcel-id uint)
  (document-hash (string-ascii 100))
  (document-type (string-ascii 50))
  (document-index uint)
)
  (begin
    (asserts! (is-some (map-get? land-parcels { parcel-id: parcel-id })) err-not-found)
    (map-set supporting-documents
      { parcel-id: parcel-id, document-index: document-index }
      {
        document-hash: document-hash,
        document-type: document-type,
        upload-date: stacks-block-height,
        uploaded-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Claim ownership of a parcel
(define-public (claim-ownership
  (parcel-id uint)
  (ownership-type (string-ascii 30))
  (ownership-percentage uint)
  (proof-document (string-ascii 100))
  (claim-basis (string-ascii 50))
)
  (begin
    (asserts! (is-some (map-get? land-parcels { parcel-id: parcel-id })) err-not-found)
    (asserts! (<= ownership-percentage u100) err-invalid-percentage)
    (asserts! (> ownership-percentage u0) err-invalid-percentage)
    (asserts! (is-none (map-get? ownership-claims { parcel-id: parcel-id, owner: tx-sender })) err-already-exists)
    (map-set ownership-claims
      { parcel-id: parcel-id, owner: tx-sender }
      {
        ownership-type: ownership-type,
        ownership-percentage: ownership-percentage,
        claim-date: stacks-block-height,
        verified: false,
        verification-count: u0,
        proof-document: proof-document,
        claim-basis: claim-basis
      }
    )
    (ok true)
  )
)

;; Add co-owner to a parcel
(define-public (add-co-owner (parcel-id uint) (co-owner principal))
  (begin
    (asserts! (is-parcel-owner parcel-id tx-sender) err-not-owner)
    (asserts! (not (is-eq tx-sender co-owner)) err-unauthorized)
    (map-set co-owners
      { parcel-id: parcel-id, owner: co-owner }
      { is-co-owner: true, added-date: stacks-block-height }
    )
    (ok true)
  )
)

;; Verify ownership claim
(define-public (verify-ownership-claim
  (parcel-id uint)
  (owner principal)
  (verifier-type (string-ascii 30))
  (verification-notes (string-ascii 200))
  (endorsement-strength uint)
)
  (let
    (
      (claim (unwrap! (map-get? ownership-claims { parcel-id: parcel-id, owner: owner }) err-not-found))
      (current-verification-count (get verification-count claim))
      (new-verification-count (+ current-verification-count u1))
      (threshold (var-get verification-threshold))
    )
    (asserts! (not (is-eq tx-sender owner)) err-unauthorized)
    (asserts! (is-none (map-get? verification-records { parcel-id: parcel-id, owner: owner, verifier: tx-sender })) err-already-verified)
    (map-set verification-records
      { parcel-id: parcel-id, owner: owner, verifier: tx-sender }
      {
        verification-date: stacks-block-height,
        verifier-type: verifier-type,
        verification-notes: verification-notes,
        endorsement-strength: endorsement-strength
      }
    )
    (map-set ownership-claims
      { parcel-id: parcel-id, owner: owner }
      (merge claim {
        verification-count: new-verification-count,
        verified: (>= new-verification-count threshold)
      })
    )
    (ok true)
  )
)

;; Transfer ownership
(define-public (transfer-ownership
  (parcel-id uint)
  (to-owner principal)
  (transfer-percentage uint)
  (transfer-type (string-ascii 30))
  (documentation (string-ascii 100))
)
  (let
    (
      (transfer-id (+ (var-get transfer-nonce) u1))
      (claim (unwrap! (map-get? ownership-claims { parcel-id: parcel-id, owner: tx-sender }) err-not-owner))
    )
    (asserts! (get verified claim) err-insufficient-verifications)
    (asserts! (not (has-active-disputes parcel-id)) err-parcel-disputed)
    (asserts! (<= transfer-percentage u100) err-invalid-percentage)
    (asserts! (> transfer-percentage u0) err-invalid-percentage)
    (map-set transfer-history
      { transfer-id: transfer-id }
      {
        parcel-id: parcel-id,
        from-owner: tx-sender,
        to-owner: to-owner,
        transfer-date: stacks-block-height,
        transfer-type: transfer-type,
        transfer-percentage: transfer-percentage,
        documentation: documentation
      }
    )
    (map-set ownership-claims
      { parcel-id: parcel-id, owner: to-owner }
      {
        ownership-type: transfer-type,
        ownership-percentage: transfer-percentage,
        claim-date: stacks-block-height,
        verified: true,
        verification-count: (var-get verification-threshold),
        proof-document: documentation,
        claim-basis: "transfer"
      }
    )
    (increment-transfer-nonce)
    (ok transfer-id)
  )
)

;; Record inheritance
(define-public (record-inheritance
  (parcel-id uint)
  (heir principal)
  (inheritance-percentage uint)
  (documentation (string-ascii 100))
)
  (let
    (
      (transfer-id (+ (var-get transfer-nonce) u1))
    )
    (asserts! (is-parcel-owner parcel-id tx-sender) err-not-owner)
    (asserts! (<= inheritance-percentage u100) err-invalid-percentage)
    (map-set transfer-history
      { transfer-id: transfer-id }
      {
        parcel-id: parcel-id,
        from-owner: tx-sender,
        to-owner: heir,
        transfer-date: stacks-block-height,
        transfer-type: "inheritance",
        transfer-percentage: inheritance-percentage,
        documentation: documentation
      }
    )
    (increment-transfer-nonce)
    (ok transfer-id)
  )
)

;; Raise a dispute
(define-public (raise-dispute
  (parcel-id uint)
  (disputed-owner principal)
  (dispute-reason (string-ascii 200))
  (evidence-document (string-ascii 100))
)
  (let
    (
      (dispute-id (+ (var-get dispute-nonce) u1))
    )
    (asserts! (is-some (map-get? land-parcels { parcel-id: parcel-id })) err-not-found)
    (asserts! (is-some (map-get? ownership-claims { parcel-id: parcel-id, owner: disputed-owner })) err-not-found)
    (map-set dispute-records
      { dispute-id: dispute-id }
      {
        parcel-id: parcel-id,
        disputed-owner: disputed-owner,
        disputing-party: tx-sender,
        dispute-date: stacks-block-height,
        dispute-reason: dispute-reason,
        evidence-document: evidence-document,
        status: "open",
        resolution-date: none,
        resolution-notes: none
      }
    )
    (match (map-get? parcel-disputes { parcel-id: parcel-id })
      existing-disputes
        (map-set parcel-disputes
          { parcel-id: parcel-id }
          {
            has-active-dispute: true,
            dispute-count: (+ (get dispute-count existing-disputes) u1)
          }
        )
      (map-set parcel-disputes
        { parcel-id: parcel-id }
        { has-active-dispute: true, dispute-count: u1 }
      )
    )
    (increment-dispute-nonce)
    (ok dispute-id)
  )
)

;; Submit dispute evidence
(define-public (submit-dispute-evidence
  (dispute-id uint)
  (additional-evidence (string-ascii 100))
)
  (let
    (
      (dispute (unwrap! (map-get? dispute-records { dispute-id: dispute-id }) err-dispute-not-found))
    )
    (asserts! (or (is-eq tx-sender (get disputing-party dispute)) (is-eq tx-sender (get disputed-owner dispute))) err-unauthorized)
    (map-set dispute-records
      { dispute-id: dispute-id }
      (merge dispute { evidence-document: additional-evidence })
    )
    (ok true)
  )
)

;; Resolve dispute
(define-public (resolve-dispute
  (dispute-id uint)
  (resolution-notes (string-ascii 200))
  (resolution-outcome (string-ascii 20))
)
  (let
    (
      (dispute (unwrap! (map-get? dispute-records { dispute-id: dispute-id }) err-dispute-not-found))
    )
    (asserts! (is-contract-admin) err-owner-only)
    (map-set dispute-records
      { dispute-id: dispute-id }
      (merge dispute {
        status: resolution-outcome,
        resolution-date: (some stacks-block-height),
        resolution-notes: (some resolution-notes)
      })
    )
    (map-set parcel-disputes
      { parcel-id: (get parcel-id dispute) }
      { has-active-dispute: false, dispute-count: u0 }
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get parcel information
(define-read-only (get-parcel-info (parcel-id uint))
  (map-get? land-parcels { parcel-id: parcel-id })
)

;; Get ownership information
(define-read-only (get-ownership-info (parcel-id uint) (owner principal))
  (map-get? ownership-claims { parcel-id: parcel-id, owner: owner })
)

;; Get verification status
(define-read-only (get-verification-status (parcel-id uint) (owner principal) (verifier principal))
  (map-get? verification-records { parcel-id: parcel-id, owner: owner, verifier: verifier })
)

;; Get transfer history
(define-read-only (get-transfer-history (transfer-id uint))
  (map-get? transfer-history { transfer-id: transfer-id })
)

;; Get dispute information
(define-read-only (get-dispute-info (dispute-id uint))
  (map-get? dispute-records { dispute-id: dispute-id })
)

;; Get parcel dispute status
(define-read-only (get-parcel-dispute-status (parcel-id uint))
  (map-get? parcel-disputes { parcel-id: parcel-id })
)

;; Get supporting document
(define-read-only (get-supporting-document (parcel-id uint) (document-index uint))
  (map-get? supporting-documents { parcel-id: parcel-id, document-index: document-index })
)

;; Check if address is co-owner
(define-read-only (is-co-owner (parcel-id uint) (owner principal))
  (map-get? co-owners { parcel-id: parcel-id, owner: owner })
)

;; Get contract admin
(define-read-only (get-contract-admin)
  (ok (var-get contract-admin))
)

;; Get verification threshold
(define-read-only (get-verification-threshold)
  (ok (var-get verification-threshold))
)

;; Get current parcel count
(define-read-only (get-parcel-count)
  (ok (var-get parcel-nonce))
)

;; Get current dispute count
(define-read-only (get-dispute-count)
  (ok (var-get dispute-nonce))
)

;; Get current transfer count
(define-read-only (get-transfer-count)
  (ok (var-get transfer-nonce))
)

;; title: land-registry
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

