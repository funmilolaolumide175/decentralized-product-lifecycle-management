;; Design Collaboration Coordinator
;; Coordinate product design collaboration and version control across distributed teams
;; Manages design iterations, contributor access, and intellectual property protection

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_INVALID_PROJECT (err u301))
(define-constant ERR_INVALID_DESIGN (err u302))
(define-constant ERR_INVALID_CONTRIBUTOR (err u303))
(define-constant ERR_ACCESS_DENIED (err u304))
(define-constant ERR_INVALID_MILESTONE (err u305))
(define-constant ERR_INVALID_VERSION (err u306))
(define-constant ERR_PROJECT_LOCKED (err u307))
(define-constant ERR_INVALID_PERMISSION (err u308))
(define-constant MAX_CONTRIBUTORS u50)
(define-constant MAX_DESIGN_ITERATIONS u1000)
(define-constant MAX_MILESTONES u100)

;; Data Variables
(define-data-var next-project-id uint u1)
(define-data-var next-design-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var platform-fee-rate uint u100) ;; 1%

;; Data Maps
(define-map projects
  { project-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 50),
    status: (string-ascii 20), ;; "active", "completed", "paused", "cancelled"
    total-designs: uint,
    total-milestones: uint,
    contributor-count: uint,
    ip-hash: (buff 32),
    created-at: uint,
    updated-at: uint,
    is-public: bool,
    locked: bool
  }
)

(define-map designs
  { design-id: uint }
  {
    project-id: uint,
    designer: principal,
    version: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    design-hash: (buff 32),
    parent-design-id: (optional uint),
    status: (string-ascii 20), ;; "draft", "review", "approved", "rejected"
    approval-count: uint,
    rejection-count: uint,
    milestone-id: (optional uint),
    created-at: uint,
    approved-at: (optional uint),
    is-final: bool
  }
)

(define-map contributors
  { project-id: uint, contributor: principal }
  {
    role: (string-ascii 30), ;; "owner", "lead-designer", "designer", "reviewer", "viewer"
    permissions: (list 10 (string-ascii 20)),
    contribution-count: uint,
    reputation-score: uint,
    joined-at: uint,
    active: bool
  }
)

(define-map milestones
  { milestone-id: uint }
  {
    project-id: uint,
    name: (string-ascii 100),
    description: (string-ascii 300),
    target-date: uint,
    completion-date: (optional uint),
    status: (string-ascii 20), ;; "pending", "in-progress", "completed", "overdue"
    design-count: uint,
    progress-percentage: uint,
    created-by: principal,
    created-at: uint
  }
)

(define-map design-reviews
  { design-id: uint, reviewer: principal }
  {
    review-type: (string-ascii 20), ;; "approve", "reject", "request-changes"
    comments: (string-ascii 500),
    rating: uint, ;; 1-5 scale
    reviewed-at: uint
  }
)

(define-map design-versions
  { project-id: uint, version: uint }
  {
    design-id: uint,
    version-hash: (buff 32),
    created-by: principal,
    created-at: uint,
    is-stable: bool
  }
)

(define-map collaboration-metrics
  { project-id: uint, contributor: principal }
  {
    designs-created: uint,
    reviews-completed: uint,
    approvals-given: uint,
    avg-response-time: uint,
    quality-score: uint,
    last-activity: uint
  }
)

;; Private Functions
(define-private (has-permission (project-id uint) (user principal) (permission (string-ascii 20)))
  (let (
    (contributor-info (map-get? contributors { project-id: project-id, contributor: user }))
  )
    (match contributor-info
      contributor-data
      (let (
        (permissions (get permissions contributor-data))
        (is-active (get active contributor-data))
      )
        (and is-active (is-some (index-of permissions permission)))
      )
      false
    )
  )
)

(define-private (calculate-reputation-score (project-id uint) (contributor principal))
  (let (
    (metrics (default-to 
      {
        designs-created: u0,
        reviews-completed: u0,
        approvals-given: u0,
        avg-response-time: u0,
        quality-score: u75,
        last-activity: u0
      }
      (map-get? collaboration-metrics { project-id: project-id, contributor: contributor })
    ))
    (designs-weight (* (get designs-created metrics) u30))
    (reviews-weight (* (get reviews-completed metrics) u20))
    (quality-weight (* (get quality-score metrics) u50))
  )
    (/ (+ designs-weight reviews-weight quality-weight) u100)
  )
)

(define-private (update-project-timestamp (project-id uint))
  (let (
    (project (unwrap-panic (map-get? projects { project-id: project-id })))
  )
    (map-set projects
      { project-id: project-id }
      (merge project { updated-at: block-height })
    )
  )
)

(define-private (increment-design-counter (project-id uint))
  (let (
    (project (unwrap-panic (map-get? projects { project-id: project-id })))
  )
    (map-set projects
      { project-id: project-id }
      (merge project { total-designs: (+ (get total-designs project) u1) })
    )
  )
)

;; Public Functions

;; Create a new design project
(define-public (create-project 
  (name (string-ascii 100)) 
  (description (string-ascii 500)) 
  (category (string-ascii 50)) 
  (ip-hash (buff 32)) 
  (is-public bool)
)
  (let (
    (project-id (var-get next-project-id))
  )
    (map-set projects
      { project-id: project-id }
      {
        owner: tx-sender,
        name: name,
        description: description,
        category: category,
        status: "active",
        total-designs: u0,
        total-milestones: u0,
        contributor-count: u1,
        ip-hash: ip-hash,
        created-at: block-height,
        updated-at: block-height,
        is-public: is-public,
        locked: false
      }
    )
    
    ;; Add project owner as lead contributor
    (map-set contributors
      { project-id: project-id, contributor: tx-sender }
      {
        role: "owner",
        permissions: (list "create" "edit" "delete" "approve" "manage" "invite"),
        contribution-count: u0,
        reputation-score: u100,
        joined-at: block-height,
        active: true
      }
    )
    
    (var-set next-project-id (+ project-id u1))
    (ok project-id)
  )
)

;; Add a contributor to a project
(define-public (add-contributor 
  (project-id uint) 
  (contributor principal) 
  (role (string-ascii 30)) 
  (permissions (list 10 (string-ascii 20)))
)
  (let (
    (project (unwrap! (map-get? projects { project-id: project-id }) ERR_INVALID_PROJECT))
  )
    (asserts! (has-permission project-id tx-sender "manage") ERR_UNAUTHORIZED)
    (asserts! (not (get locked project)) ERR_PROJECT_LOCKED)
    (asserts! (< (get contributor-count project) MAX_CONTRIBUTORS) ERR_INVALID_CONTRIBUTOR)
    
    (map-set contributors
      { project-id: project-id, contributor: contributor }
      {
        role: role,
        permissions: permissions,
        contribution-count: u0,
        reputation-score: u75, ;; Starting reputation
        joined-at: block-height,
        active: true
      }
    )
    
    ;; Update project contributor count
    (map-set projects
      { project-id: project-id }
      (merge project { 
        contributor-count: (+ (get contributor-count project) u1),
        updated-at: block-height 
      })
    )
    
    (ok true)
  )
)

;; Create a new design iteration
(define-public (create-design 
  (project-id uint) 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (design-hash (buff 32)) 
  (parent-design-id (optional uint)) 
  (milestone-id (optional uint))
)
  (let (
    (design-id (var-get next-design-id))
    (project (unwrap! (map-get? projects { project-id: project-id }) ERR_INVALID_PROJECT))
    (contributor (unwrap! (map-get? contributors { project-id: project-id, contributor: tx-sender }) ERR_UNAUTHORIZED))
  )
    (asserts! (has-permission project-id tx-sender "create") ERR_UNAUTHORIZED)
    (asserts! (not (get locked project)) ERR_PROJECT_LOCKED)
    (asserts! (< (get total-designs project) MAX_DESIGN_ITERATIONS) ERR_INVALID_DESIGN)
    
    ;; Get version number
    (let (
      (version (+ (get total-designs project) u1))
    )
      (map-set designs
        { design-id: design-id }
        {
          project-id: project-id,
          designer: tx-sender,
          version: version,
          title: title,
          description: description,
          design-hash: design-hash,
          parent-design-id: parent-design-id,
          status: "draft",
          approval-count: u0,
          rejection-count: u0,
          milestone-id: milestone-id,
          created-at: block-height,
          approved-at: none,
          is-final: false
        }
      )
      
      ;; Create version record
      (map-set design-versions
        { project-id: project-id, version: version }
        {
          design-id: design-id,
          version-hash: design-hash,
          created-by: tx-sender,
          created-at: block-height,
          is-stable: false
        }
      )
      
      ;; Update project and contributor metrics
      (increment-design-counter project-id)
      (update-project-timestamp project-id)
      
      ;; Update contributor metrics
      (let (
        (current-metrics (default-to
          {
            designs-created: u0,
            reviews-completed: u0,
            approvals-given: u0,
            avg-response-time: u0,
            quality-score: u75,
            last-activity: block-height
          }
          (map-get? collaboration-metrics { project-id: project-id, contributor: tx-sender })
        ))
      )
        (map-set collaboration-metrics
          { project-id: project-id, contributor: tx-sender }
          (merge current-metrics {
            designs-created: (+ (get designs-created current-metrics) u1),
            last-activity: block-height
          })
        )
      )
      
      (var-set next-design-id (+ design-id u1))
      (ok design-id)
    )
  )
)

;; Review a design
(define-public (review-design 
  (design-id uint) 
  (review-type (string-ascii 20)) 
  (comments (string-ascii 500)) 
  (rating uint)
)
  (let (
    (design (unwrap! (map-get? designs { design-id: design-id }) ERR_INVALID_DESIGN))
    (project-id (get project-id design))
  )
    (asserts! (has-permission project-id tx-sender "approve") ERR_UNAUTHORIZED)
    (asserts! (not (is-eq tx-sender (get designer design))) ERR_UNAUTHORIZED) ;; Can't review own design
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_DESIGN)
    
    ;; Record the review
    (map-set design-reviews
      { design-id: design-id, reviewer: tx-sender }
      {
        review-type: review-type,
        comments: comments,
        rating: rating,
        reviewed-at: block-height
      }
    )
    
    ;; Update design approval/rejection counts
    (let (
      (new-design-data (if (is-eq review-type "approve")
        (merge design { 
          approval-count: (+ (get approval-count design) u1),
          status: (if (>= (+ (get approval-count design) u1) u2) "approved" "review")
        })
        (merge design { 
          rejection-count: (+ (get rejection-count design) u1),
          status: (if (>= (+ (get rejection-count design) u1) u2) "rejected" "review")
        })
      ))
    )
      (map-set designs { design-id: design-id } new-design-data)
      
      ;; Update reviewer metrics
      (let (
        (current-metrics (default-to
          {
            designs-created: u0,
            reviews-completed: u0,
            approvals-given: u0,
            avg-response-time: u0,
            quality-score: u75,
            last-activity: block-height
          }
          (map-get? collaboration-metrics { project-id: project-id, contributor: tx-sender })
        ))
      )
        (map-set collaboration-metrics
          { project-id: project-id, contributor: tx-sender }
          (merge current-metrics {
            reviews-completed: (+ (get reviews-completed current-metrics) u1),
            approvals-given: (if (is-eq review-type "approve") 
              (+ (get approvals-given current-metrics) u1) 
              (get approvals-given current-metrics)
            ),
            last-activity: block-height
          })
        )
      )
      
      (update-project-timestamp project-id)
      (ok true)
    )
  )
)

;; Create a project milestone
(define-public (create-milestone 
  (project-id uint) 
  (name (string-ascii 100)) 
  (description (string-ascii 300)) 
  (target-date uint)
)
  (let (
    (milestone-id (var-get next-milestone-id))
    (project (unwrap! (map-get? projects { project-id: project-id }) ERR_INVALID_PROJECT))
  )
    (asserts! (has-permission project-id tx-sender "manage") ERR_UNAUTHORIZED)
    (asserts! (< (get total-milestones project) MAX_MILESTONES) ERR_INVALID_MILESTONE)
    
    (map-set milestones
      { milestone-id: milestone-id }
      {
        project-id: project-id,
        name: name,
        description: description,
        target-date: target-date,
        completion-date: none,
        status: "pending",
        design-count: u0,
        progress-percentage: u0,
        created-by: tx-sender,
        created-at: block-height
      }
    )
    
    ;; Update project milestone count
    (map-set projects
      { project-id: project-id }
      (merge project { 
        total-milestones: (+ (get total-milestones project) u1),
        updated-at: block-height 
      })
    )
    
    (var-set next-milestone-id (+ milestone-id u1))
    (ok milestone-id)
  )
)

;; Lock/unlock a project
(define-public (set-project-lock (project-id uint) (locked bool))
  (let (
    (project (unwrap! (map-get? projects { project-id: project-id }) ERR_INVALID_PROJECT))
  )
    (asserts! (is-eq tx-sender (get owner project)) ERR_UNAUTHORIZED)
    
    (map-set projects
      { project-id: project-id }
      (merge project { 
        locked: locked,
        updated-at: block-height 
      })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-design (design-id uint))
  (map-get? designs { design-id: design-id })
)

(define-read-only (get-contributor (project-id uint) (contributor principal))
  (map-get? contributors { project-id: project-id, contributor: contributor })
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones { milestone-id: milestone-id })
)

(define-read-only (get-design-review (design-id uint) (reviewer principal))
  (map-get? design-reviews { design-id: design-id, reviewer: reviewer })
)

(define-read-only (get-design-version (project-id uint) (version uint))
  (map-get? design-versions { project-id: project-id, version: version })
)

(define-read-only (get-collaboration-metrics (project-id uint) (contributor principal))
  (map-get? collaboration-metrics { project-id: project-id, contributor: contributor })
)

(define-read-only (get-platform-stats)
  {
    total-projects: (- (var-get next-project-id) u1),
    total-designs: (- (var-get next-design-id) u1),
    total-milestones: (- (var-get next-milestone-id) u1),
    platform-fee-rate: (var-get platform-fee-rate)
  }
)
