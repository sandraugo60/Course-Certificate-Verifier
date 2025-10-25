;; Course Certificate Verifier Smart Contract
;; A robust system for issuing, verifying, and managing course completion certificates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-cert-revoked (err u105))
(define-constant err-not-issuer (err u106))
(define-constant err-invalid-date (err u107))

;; Data Variables
(define-data-var certificate-nonce uint u0)
(define-data-var platform-fee uint u1000000) ;; 1 STX in microSTX

;; Data Maps
(define-map certificates
  { cert-id: uint }
  {
    student: principal,
    issuer: principal,
    course-name: (string-ascii 100),
    course-id: (string-ascii 50),
    issue-date: uint,
    completion-date: uint,
    grade: (string-ascii 10),
    credits: uint,
    ipfs-hash: (string-ascii 100),
    is-revoked: bool,
    revocation-reason: (optional (string-ascii 200))
  }
)

(define-map authorized-issuers
  { issuer: principal }
  {
    institution-name: (string-ascii 100),
    is-active: bool,
    total-issued: uint,
    registered-at: uint
  }
)

(define-map student-certificates
  { student: principal, index: uint }
  { cert-id: uint }
)

(define-map student-cert-count
  { student: principal }
  { count: uint }
)

(define-map course-certificates
  { course-id: (string-ascii 50), index: uint }
  { cert-id: uint }
)

(define-map course-cert-count
  { course-id: (string-ascii 50) }
  { count: uint }
)

(define-map certificate-verification-log
  { cert-id: uint, verifier: principal }
  { verified-at: uint, verification-count: uint }
)

;; Private Functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-issuer (issuer principal))
  (match (map-get? authorized-issuers { issuer: issuer })
    issuer-data (get is-active issuer-data)
    false
  )
)

;; Read-Only Functions
(define-read-only (get-certificate (cert-id uint))
  (ok (map-get? certificates { cert-id: cert-id }))
)

(define-read-only (get-issuer-info (issuer principal))
  (ok (map-get? authorized-issuers { issuer: issuer }))
)

(define-read-only (get-student-cert-count (student principal))
  (default-to u0 (get count (map-get? student-cert-count { student: student })))
)

(define-read-only (get-student-certificate-at (student principal) (index uint))
  (match (map-get? student-certificates { student: student, index: index })
    cert-data (ok (some (get cert-id cert-data)))
    (ok none)
  )
)

(define-read-only (get-course-cert-count (course-id (string-ascii 50)))
  (default-to u0 (get count (map-get? course-cert-count { course-id: course-id })))
)

(define-read-only (verify-certificate (cert-id uint))
  (match (map-get? certificates { cert-id: cert-id })
    cert (ok {
      is-valid: (not (get is-revoked cert)),
      student: (get student cert),
      issuer: (get issuer cert),
      course-name: (get course-name cert),
      issue-date: (get issue-date cert),
      is-revoked: (get is-revoked cert)
    })
    err-not-found
  )
)

(define-read-only (get-verification-log (cert-id uint) (verifier principal))
  (ok (map-get? certificate-verification-log { cert-id: cert-id, verifier: verifier }))
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee))
)

(define-read-only (get-next-cert-id)
  (ok (var-get certificate-nonce))
)

;; Public Functions - Admin
(define-public (register-issuer 
  (issuer principal) 
  (institution-name (string-ascii 100)))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> (len institution-name) u0) err-invalid-input)
    (asserts! (is-none (map-get? authorized-issuers { issuer: issuer })) err-already-exists)
    (map-set authorized-issuers
      { issuer: issuer }
      {
        institution-name: institution-name,
        is-active: true,
        total-issued: u0,
        registered-at: block-height
      }
    )
    (ok true)
  )
)

(define-public (deactivate-issuer (issuer principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (match (map-get? authorized-issuers { issuer: issuer })
      issuer-data (begin
        (map-set authorized-issuers
          { issuer: issuer }
          (merge issuer-data { is-active: false })
        )
        (ok true)
      )
      err-not-found
    )
  )
)

(define-public (reactivate-issuer (issuer principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (match (map-get? authorized-issuers { issuer: issuer })
      issuer-data (begin
        (map-set authorized-issuers
          { issuer: issuer }
          (merge issuer-data { is-active: true })
        )
        (ok true)
      )
      err-not-found
    )
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set platform-fee new-fee)
    (ok true)
  )
)

;; Public Functions - Certificate Management
(define-public (issue-certificate
  (student principal)
  (course-name (string-ascii 100))
  (course-id (string-ascii 50))
  (completion-date uint)
  (grade (string-ascii 10))
  (credits uint)
  (ipfs-hash (string-ascii 100)))
  (let
    (
      (cert-id (var-get certificate-nonce))
      (student-count (get-student-cert-count student))
      (course-count (get-course-cert-count course-id))
      (issuer-info (unwrap! (map-get? authorized-issuers { issuer: tx-sender }) err-unauthorized))
    )
    (asserts! (get is-active issuer-info) err-unauthorized)
    (asserts! (> (len course-name) u0) err-invalid-input)
    (asserts! (> (len course-id) u0) err-invalid-input)
    (asserts! (<= completion-date block-height) err-invalid-date)
    
    ;; Create certificate
    (map-set certificates
      { cert-id: cert-id }
      {
        student: student,
        issuer: tx-sender,
        course-name: course-name,
        course-id: course-id,
        issue-date: block-height,
        completion-date: completion-date,
        grade: grade,
        credits: credits,
        ipfs-hash: ipfs-hash,
        is-revoked: false,
        revocation-reason: none
      }
    )
    
    ;; Update student certificates
    (map-set student-certificates
      { student: student, index: student-count }
      { cert-id: cert-id }
    )
    (map-set student-cert-count
      { student: student }
      { count: (+ student-count u1) }
    )
    
    ;; Update course certificates
    (map-set course-certificates
      { course-id: course-id, index: course-count }
      { cert-id: cert-id }
    )
    (map-set course-cert-count
      { course-id: course-id }
      { count: (+ course-count u1) }
    )
    
    ;; Update issuer stats
    (map-set authorized-issuers
      { issuer: tx-sender }
      (merge issuer-info { total-issued: (+ (get total-issued issuer-info) u1) })
    )
    
    ;; Increment nonce
    (var-set certificate-nonce (+ cert-id u1))
    (ok cert-id)
  )
)

(define-public (revoke-certificate (cert-id uint) (reason (string-ascii 200)))
  (let
    (
      (cert (unwrap! (map-get? certificates { cert-id: cert-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get issuer cert)) err-not-issuer)
    (asserts! (not (get is-revoked cert)) err-cert-revoked)
    (map-set certificates
      { cert-id: cert-id }
      (merge cert {
        is-revoked: true,
        revocation-reason: (some reason)
      })
    )
    (ok true)
  )
)

(define-public (log-verification (cert-id uint))
  (let
    (
      (cert (unwrap! (map-get? certificates { cert-id: cert-id }) err-not-found))
      (existing-log (map-get? certificate-verification-log 
        { cert-id: cert-id, verifier: tx-sender }))
    )
    (match existing-log
      log-data (begin
        (map-set certificate-verification-log
          { cert-id: cert-id, verifier: tx-sender }
          {
            verified-at: block-height,
            verification-count: (+ (get verification-count log-data) u1)
          }
        )
        (ok true)
      )
      (begin
        (map-set certificate-verification-log
          { cert-id: cert-id, verifier: tx-sender }
          {
            verified-at: block-height,
            verification-count: u1
          }
        )
        (ok true)
      )
    )
  )
)

;; Batch verification helper
(define-read-only (batch-verify-certificates (cert-ids (list 10 uint)))
  (map verify-certificate cert-ids)
)