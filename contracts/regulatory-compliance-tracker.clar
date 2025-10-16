;; Regulatory Compliance Tracker
;; Track product regulatory compliance throughout the entire lifecycle
;; Monitor certification requirements, standards, and facilitate regulatory approvals

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_INVALID_PRODUCT (err u401))
(define-constant ERR_INVALID_STANDARD (err u402))
(define-constant ERR_INVALID_CERTIFICATION (err u403))
(define-constant ERR_COMPLIANCE_EXPIRED (err u404))
(define-constant ERR_INVALID_JURISDICTION (err u405))
(define-constant ERR_INSUFFICIENT_DOCUMENTATION (err u406))
(define-constant ERR_INVALID_STATUS (err u407))
(define-constant ERR_AUDIT_IN_PROGRESS (err u408))
(define-constant MAX_STANDARDS_PER_PRODUCT u100)
(define-constant MAX_CERTIFICATIONS u500)
(define-constant MAX_JURISDICTIONS u50)
(define-constant COMPLIANCE_VALIDITY_PERIOD u525600) ;; 1 year in blocks (~10 min blocks)

;; Data Variables
(define-data-var next-product-id uint u1)
(define-data-var next-standard-id uint u1)
(define-data-var next-certification-id uint u1)
(define-data-var next-audit-id uint u1)
(define-data-var total-compliance-violations uint u0)

;; Data Maps
(define-map products
  { product-id: uint }
  {
    manufacturer: principal,
    name: (string-ascii 100),
    category: (string-ascii 50),
    description: (string-ascii 500),
    version: (string-ascii 20),
    product-hash: (buff 32),
    compliance-status: (string-ascii 20), ;; "compliant", "pending", "non-compliant", "expired"
    total-standards: uint,
    total-certifications: uint,
    last-audit-date: (optional uint),
    next-review-date: uint,
    created-at: uint,
    updated-at: uint,
    active: bool
  }
)

(define-map regulatory-standards
  { standard-id: uint }
  {
    name: (string-ascii 100),
    category: (string-ascii 50),
    jurisdiction: (string-ascii 50),
    version: (string-ascii 20),
    description: (string-ascii 500),
    requirements: (string-ascii 1000),
    validity-period: uint, ;; in blocks
    authority: (string-ascii 100),
    severity-level: uint, ;; 1-5 scale (5 = critical)
    created-by: principal,
    created-at: uint,
    updated-at: uint,
    active: bool
  }
)

(define-map product-compliance
  { product-id: uint, standard-id: uint }
  {
    compliance-status: (string-ascii 20), ;; "compliant", "pending", "non-compliant", "waived"
    certification-date: (optional uint),
    expiration-date: (optional uint),
    auditor: (optional principal),
    compliance-score: uint, ;; 0-100 scale
    documentation-hash: (buff 32),
    last-checked: uint,
    violation-count: uint,
    remediation-required: bool
  }
)

(define-map certifications
  { certification-id: uint }
  {
    product-id: uint,
    standard-id: uint,
    certifying-body: (string-ascii 100),
    certificate-number: (string-ascii 50),
    issued-date: uint,
    expiration-date: uint,
    status: (string-ascii 20), ;; "valid", "expired", "revoked", "suspended"
    certificate-hash: (buff 32),
    audit-trail-hash: (buff 32),
    renewal-required: bool,
    cost: uint,
    issued-to: principal
  }
)

(define-map compliance-audits
  { audit-id: uint }
  {
    product-id: uint,
    auditor: principal,
    audit-type: (string-ascii 30), ;; "initial", "renewal", "surveillance", "complaint"
    standards-checked: (list 20 uint),
    audit-date: uint,
    completion-date: (optional uint),
    status: (string-ascii 20), ;; "scheduled", "in-progress", "completed", "cancelled"
    findings: (string-ascii 1000),
    recommendations: (string-ascii 1000),
    overall-score: uint, ;; 0-100
    non-conformities: uint,
    corrective-actions-required: bool
  }
)

(define-map jurisdiction-requirements
  { jurisdiction: (string-ascii 50), category: (string-ascii 50) }
  {
    required-standards: (list 20 uint),
    authority-contact: (string-ascii 100),
    processing-time: uint, ;; in blocks
    fees: uint,
    renewal-period: uint, ;; in blocks
    documentation-required: (list 10 (string-ascii 50)),
    language-requirements: (string-ascii 50),
    local-representative-required: bool
  }
)

(define-map compliance-violations
  { product-id: uint, standard-id: uint, violation-id: uint }
  {
    violation-type: (string-ascii 50),
    severity: uint, ;; 1-5 scale
    description: (string-ascii 500),
    detected-date: uint,
    reported-by: principal,
    status: (string-ascii 20), ;; "open", "investigating", "resolved", "closed"
    corrective-action: (string-ascii 500),
    resolution-date: (optional uint),
    fine-amount: uint
  }
)

(define-map auditor-credentials
  { auditor: principal }
  {
    name: (string-ascii 100),
    credentials: (string-ascii 200),
    specializations: (list 10 (string-ascii 50)),
    jurisdiction-authorizations: (list 10 (string-ascii 50)),
    audit-count: uint,
    rating: uint, ;; 0-100 scale
    active: bool,
    certification-expiry: uint
  }
)

;; Private Functions
(define-private (is-authorized-auditor (auditor principal) (jurisdiction (string-ascii 50)))
  (let (
    (auditor-info (map-get? auditor-credentials { auditor: auditor }))
  )
    (match auditor-info
      credentials
      (let (
        (authorizations (get jurisdiction-authorizations credentials))
        (is-active (get active credentials))
        (not-expired (> (get certification-expiry credentials) block-height))
      )
        (and 
          is-active 
          not-expired
          (is-some (index-of authorizations jurisdiction))
        )
      )
      false
    )
  )
)

(define-private (calculate-compliance-score (product-id uint))
  (let (
    (product (unwrap-panic (map-get? products { product-id: product-id })))
    (total-standards (get total-standards product))
  )
    (if (> total-standards u0)
      ;; This is a simplified calculation - in reality would iterate through all standards
      u85 ;; Placeholder score
      u0
    )
  )
)

(define-private (update-product-compliance-status (product-id uint))
  (let (
    (product (unwrap-panic (map-get? products { product-id: product-id })))
    (compliance-score (calculate-compliance-score product-id))
    (new-status (if (>= compliance-score u90)
      "compliant"
      (if (>= compliance-score u70)
        "pending"
        "non-compliant"
      )
    ))
  )
    (map-set products
      { product-id: product-id }
      (merge product {
        compliance-status: new-status,
        updated-at: block-height
      })
    )
  )
)

(define-private (is-compliance-expired (certification-date uint) (validity-period uint))
  (> block-height (+ certification-date validity-period))
)

;; Public Functions

;; Register a new product for compliance tracking
(define-public (register-product 
  (name (string-ascii 100)) 
  (category (string-ascii 50)) 
  (description (string-ascii 500)) 
  (version (string-ascii 20)) 
  (product-hash (buff 32))
)
  (let (
    (product-id (var-get next-product-id))
  )
    (map-set products
      { product-id: product-id }
      {
        manufacturer: tx-sender,
        name: name,
        category: category,
        description: description,
        version: version,
        product-hash: product-hash,
        compliance-status: "pending",
        total-standards: u0,
        total-certifications: u0,
        last-audit-date: none,
        next-review-date: (+ block-height COMPLIANCE_VALIDITY_PERIOD),
        created-at: block-height,
        updated-at: block-height,
        active: true
      }
    )
    
    (var-set next-product-id (+ product-id u1))
    (ok product-id)
  )
)

;; Create a new regulatory standard
(define-public (create-regulatory-standard 
  (name (string-ascii 100)) 
  (category (string-ascii 50)) 
  (jurisdiction (string-ascii 50)) 
  (version (string-ascii 20)) 
  (description (string-ascii 500)) 
  (requirements (string-ascii 1000)) 
  (validity-period uint) 
  (authority (string-ascii 100)) 
  (severity-level uint)
)
  (let (
    (standard-id (var-get next-standard-id))
  )
    (asserts! (and (>= severity-level u1) (<= severity-level u5)) ERR_INVALID_STANDARD)
    
    (map-set regulatory-standards
      { standard-id: standard-id }
      {
        name: name,
        category: category,
        jurisdiction: jurisdiction,
        version: version,
        description: description,
        requirements: requirements,
        validity-period: validity-period,
        authority: authority,
        severity-level: severity-level,
        created-by: tx-sender,
        created-at: block-height,
        updated-at: block-height,
        active: true
      }
    )
    
    (var-set next-standard-id (+ standard-id u1))
    (ok standard-id)
  )
)

;; Assign a standard to a product for compliance tracking
(define-public (assign-standard-to-product (product-id uint) (standard-id uint) (documentation-hash (buff 32)))
  (let (
    (product (unwrap! (map-get? products { product-id: product-id }) ERR_INVALID_PRODUCT))
    (standard (unwrap! (map-get? regulatory-standards { standard-id: standard-id }) ERR_INVALID_STANDARD))
  )
    (asserts! (is-eq tx-sender (get manufacturer product)) ERR_UNAUTHORIZED)
    (asserts! (< (get total-standards product) MAX_STANDARDS_PER_PRODUCT) ERR_INVALID_STANDARD)
    
    (map-set product-compliance
      { product-id: product-id, standard-id: standard-id }
      {
        compliance-status: "pending",
        certification-date: none,
        expiration-date: none,
        auditor: none,
        compliance-score: u0,
        documentation-hash: documentation-hash,
        last-checked: block-height,
        violation-count: u0,
        remediation-required: false
      }
    )
    
    ;; Update product standard count
    (map-set products
      { product-id: product-id }
      (merge product { 
        total-standards: (+ (get total-standards product) u1),
        updated-at: block-height 
      })
    )
    
    (ok true)
  )
)

;; Issue a compliance certification
(define-public (issue-certification 
  (product-id uint) 
  (standard-id uint) 
  (certifying-body (string-ascii 100)) 
  (certificate-number (string-ascii 50)) 
  (expiration-date uint) 
  (certificate-hash (buff 32)) 
  (audit-trail-hash (buff 32)) 
  (cost uint)
)
  (let (
    (certification-id (var-get next-certification-id))
    (product (unwrap! (map-get? products { product-id: product-id }) ERR_INVALID_PRODUCT))
    (standard (unwrap! (map-get? regulatory-standards { standard-id: standard-id }) ERR_INVALID_STANDARD))
    (compliance (unwrap! (map-get? product-compliance { product-id: product-id, standard-id: standard-id }) ERR_INVALID_STANDARD))
  )
    (asserts! (is-eq tx-sender (get manufacturer product)) ERR_UNAUTHORIZED)
    (asserts! (> expiration-date block-height) ERR_INVALID_CERTIFICATION)
    
    (map-set certifications
      { certification-id: certification-id }
      {
        product-id: product-id,
        standard-id: standard-id,
        certifying-body: certifying-body,
        certificate-number: certificate-number,
        issued-date: block-height,
        expiration-date: expiration-date,
        status: "valid",
        certificate-hash: certificate-hash,
        audit-trail-hash: audit-trail-hash,
        renewal-required: false,
        cost: cost,
        issued-to: tx-sender
      }
    )
    
    ;; Update product compliance
    (map-set product-compliance
      { product-id: product-id, standard-id: standard-id }
      (merge compliance {
        compliance-status: "compliant",
        certification-date: (some block-height),
        expiration-date: (some expiration-date),
        compliance-score: u100,
        last-checked: block-height
      })
    )
    
    ;; Update product certification count
    (map-set products
      { product-id: product-id }
      (merge product { 
        total-certifications: (+ (get total-certifications product) u1),
        updated-at: block-height 
      })
    )
    
    ;; Recalculate overall compliance status
    (update-product-compliance-status product-id)
    
    (var-set next-certification-id (+ certification-id u1))
    (ok certification-id)
  )
)

;; Schedule a compliance audit
(define-public (schedule-audit 
  (product-id uint) 
  (auditor principal) 
  (audit-type (string-ascii 30)) 
  (standards-to-check (list 20 uint)) 
  (audit-date uint)
)
  (let (
    (audit-id (var-get next-audit-id))
    (product (unwrap! (map-get? products { product-id: product-id }) ERR_INVALID_PRODUCT))
  )
    (asserts! (is-eq tx-sender (get manufacturer product)) ERR_UNAUTHORIZED)
    (asserts! (> audit-date block-height) ERR_INVALID_STATUS)
    
    (map-set compliance-audits
      { audit-id: audit-id }
      {
        product-id: product-id,
        auditor: auditor,
        audit-type: audit-type,
        standards-checked: standards-to-check,
        audit-date: audit-date,
        completion-date: none,
        status: "scheduled",
        findings: "",
        recommendations: "",
        overall-score: u0,
        non-conformities: u0,
        corrective-actions-required: false
      }
    )
    
    (var-set next-audit-id (+ audit-id u1))
    (ok audit-id)
  )
)

;; Complete a compliance audit
(define-public (complete-audit 
  (audit-id uint) 
  (findings (string-ascii 1000)) 
  (recommendations (string-ascii 1000)) 
  (overall-score uint) 
  (non-conformities uint) 
  (corrective-actions-required bool)
)
  (let (
    (audit (unwrap! (map-get? compliance-audits { audit-id: audit-id }) ERR_INVALID_STANDARD))
  )
    (asserts! (is-eq tx-sender (get auditor audit)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status audit) "in-progress") ERR_INVALID_STATUS)
    (asserts! (<= overall-score u100) ERR_INVALID_STATUS)
    
    (map-set compliance-audits
      { audit-id: audit-id }
      (merge audit {
        completion-date: (some block-height),
        status: "completed",
        findings: findings,
        recommendations: recommendations,
        overall-score: overall-score,
        non-conformities: non-conformities,
        corrective-actions-required: corrective-actions-required
      })
    )
    
    ;; Update product last audit date
    (let (
      (product (unwrap-panic (map-get? products { product-id: (get product-id audit) })))
    )
      (map-set products
        { product-id: (get product-id audit) }
        (merge product { 
          last-audit-date: (some block-height),
          updated-at: block-height 
        })
      )
    )
    
    ;; Recalculate compliance status
    (update-product-compliance-status (get product-id audit))
    
    (ok true)
  )
)

;; Register as an authorized auditor
(define-public (register-auditor 
  (name (string-ascii 100)) 
  (credentials (string-ascii 200)) 
  (specializations (list 10 (string-ascii 50))) 
  (jurisdiction-authorizations (list 10 (string-ascii 50))) 
  (certification-expiry uint)
)
  (begin
    (asserts! (> certification-expiry block-height) ERR_INVALID_CERTIFICATION)
    
    (map-set auditor-credentials
      { auditor: tx-sender }
      {
        name: name,
        credentials: credentials,
        specializations: specializations,
        jurisdiction-authorizations: jurisdiction-authorizations,
        audit-count: u0,
        rating: u100, ;; Starting rating
        active: true,
        certification-expiry: certification-expiry
      }
    )
    (ok true)
  )
)

;; Report a compliance violation
(define-public (report-violation 
  (product-id uint) 
  (standard-id uint) 
  (violation-type (string-ascii 50)) 
  (severity uint) 
  (description (string-ascii 500))
)
  (let (
    (violation-id (+ (var-get total-compliance-violations) u1))
    (product (unwrap! (map-get? products { product-id: product-id }) ERR_INVALID_PRODUCT))
    (standard (unwrap! (map-get? regulatory-standards { standard-id: standard-id }) ERR_INVALID_STANDARD))
  )
    (asserts! (and (>= severity u1) (<= severity u5)) ERR_INVALID_STATUS)
    
    (map-set compliance-violations
      { product-id: product-id, standard-id: standard-id, violation-id: violation-id }
      {
        violation-type: violation-type,
        severity: severity,
        description: description,
        detected-date: block-height,
        reported-by: tx-sender,
        status: "open",
        corrective-action: "",
        resolution-date: none,
        fine-amount: u0
      }
    )
    
    ;; Update violation count
    (let (
      (compliance (unwrap-panic (map-get? product-compliance { product-id: product-id, standard-id: standard-id })))
    )
      (map-set product-compliance
        { product-id: product-id, standard-id: standard-id }
        (merge compliance {
          violation-count: (+ (get violation-count compliance) u1),
          remediation-required: true,
          compliance-status: "non-compliant"
        })
      )
    )
    
    (var-set total-compliance-violations violation-id)
    (update-product-compliance-status product-id)
    
    (ok violation-id)
  )
)

;; Read-only Functions

(define-read-only (get-product (product-id uint))
  (map-get? products { product-id: product-id })
)

(define-read-only (get-regulatory-standard (standard-id uint))
  (map-get? regulatory-standards { standard-id: standard-id })
)

(define-read-only (get-product-compliance (product-id uint) (standard-id uint))
  (map-get? product-compliance { product-id: product-id, standard-id: standard-id })
)

(define-read-only (get-certification (certification-id uint))
  (map-get? certifications { certification-id: certification-id })
)

(define-read-only (get-audit (audit-id uint))
  (map-get? compliance-audits { audit-id: audit-id })
)

(define-read-only (get-auditor-credentials (auditor principal))
  (map-get? auditor-credentials { auditor: auditor })
)

(define-read-only (get-jurisdiction-requirements (jurisdiction (string-ascii 50)) (category (string-ascii 50)))
  (map-get? jurisdiction-requirements { jurisdiction: jurisdiction, category: category })
)

(define-read-only (get-violation (product-id uint) (standard-id uint) (violation-id uint))
  (map-get? compliance-violations { product-id: product-id, standard-id: standard-id, violation-id: violation-id })
)

(define-read-only (get-platform-compliance-stats)
  {
    total-products: (- (var-get next-product-id) u1),
    total-standards: (- (var-get next-standard-id) u1),
    total-certifications: (- (var-get next-certification-id) u1),
    total-audits: (- (var-get next-audit-id) u1),
    total-violations: (var-get total-compliance-violations)
  }
)
