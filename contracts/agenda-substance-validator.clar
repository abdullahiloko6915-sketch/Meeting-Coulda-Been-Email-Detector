;; title: agenda-substance-validator
;; version: 1.0.0
;; summary: Analyzes meeting agendas and flags time-wasting patterns
;; description: Scans meeting invites for keywords like 'sync', 'touch base', 'circle back'
;;              to identify meetings that could have been emails

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-duration (err u101))
(define-constant err-invalid-score (err u102))
(define-constant err-meeting-not-found (err u103))
(define-constant err-keyword-not-found (err u104))
(define-constant err-keyword-exists (err u105))

;; Waste score thresholds
(define-constant low-waste-threshold u20)
(define-constant medium-waste-threshold u50)
(define-constant high-waste-threshold u75)

;; Data Variables
(define-data-var total-meetings-analyzed uint u0)
(define-data-var total-hours-flagged uint u0)
(define-data-var keyword-counter uint u0)

;; Data Maps
(define-map flagged-keywords 
  { keyword-id: uint } 
  { 
    keyword: (string-ascii 50),
    weight: uint,
    times-detected: uint,
    active: bool
  }
)

(define-map meeting-analysis
  { meeting-id: uint }
  {
    organizer: principal,
    waste-score: uint,
    duration-minutes: uint,
    keywords-found: uint,
    timestamp: uint,
    flagged: bool
  }
)

(define-map user-statistics
  { user: principal }
  {
    meetings-organized: uint,
    total-waste-score: uint,
    hours-potentially-wasted: uint,
    meetings-flagged: uint
  }
)

(define-map keyword-lookup
  { keyword: (string-ascii 50) }
  { keyword-id: uint }
)

;; Private Functions

(define-private (calculate-waste-score (keywords-found uint) (duration uint))
  (let
    (
      (base-score (* keywords-found u10))
      (duration-multiplier (if (> duration u60) u2 u1))
    )
    (if (> (* base-score duration-multiplier) u100)
      u100
      (* base-score duration-multiplier)
    )
  )
)

(define-private (update-user-stats (user principal) (waste-score uint) (duration uint) (flagged bool))
  (let
    (
      (current-stats (default-to 
        { meetings-organized: u0, total-waste-score: u0, hours-potentially-wasted: u0, meetings-flagged: u0 }
        (map-get? user-statistics { user: user })
      ))
      (hours-wasted (if flagged (/ duration u60) u0))
    )
    (map-set user-statistics
      { user: user }
      {
        meetings-organized: (+ (get meetings-organized current-stats) u1),
        total-waste-score: (+ (get total-waste-score current-stats) waste-score),
        hours-potentially-wasted: (+ (get hours-potentially-wasted current-stats) hours-wasted),
        meetings-flagged: (+ (get meetings-flagged current-stats) (if flagged u1 u0))
      }
    )
    true
  )
)

(define-private (increment-keyword-detection (keyword-id uint))
  (match (map-get? flagged-keywords { keyword-id: keyword-id })
    keyword-data
      (begin
        (map-set flagged-keywords
          { keyword-id: keyword-id }
          (merge keyword-data { times-detected: (+ (get times-detected keyword-data) u1) })
        )
        true
      )
    false
  )
)

;; Public Functions

(define-public (add-flagged-keyword (keyword (string-ascii 50)) (weight uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (> weight u0) (<= weight u20)) err-invalid-score)
    (asserts! (is-none (map-get? keyword-lookup { keyword: keyword })) err-keyword-exists)
    
    (let
      (
        (new-id (+ (var-get keyword-counter) u1))
      )
      (map-set flagged-keywords
        { keyword-id: new-id }
        {
          keyword: keyword,
          weight: weight,
          times-detected: u0,
          active: true
        }
      )
      (map-set keyword-lookup { keyword: keyword } { keyword-id: new-id })
      (var-set keyword-counter new-id)
      (ok new-id)
    )
  )
)

(define-public (deactivate-keyword (keyword-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? flagged-keywords { keyword-id: keyword-id })
      keyword-data
        (begin
          (map-set flagged-keywords
            { keyword-id: keyword-id }
            (merge keyword-data { active: false })
          )
          (ok true)
        )
      err-keyword-not-found
    )
  )
)

(define-public (validate-meeting (meeting-id uint) (duration-minutes uint) (keywords-detected uint))
  (begin
    (asserts! (> duration-minutes u0) err-invalid-duration)
    (asserts! (<= keywords-detected u10) err-invalid-score)
    
    (let
      (
        (waste-score (calculate-waste-score keywords-detected duration-minutes))
        (is-flagged (>= waste-score medium-waste-threshold))
        (meeting-count (+ (var-get total-meetings-analyzed) u1))
      )
      (map-set meeting-analysis
        { meeting-id: meeting-id }
        {
          organizer: tx-sender,
          waste-score: waste-score,
          duration-minutes: duration-minutes,
          keywords-found: keywords-detected,
          timestamp: stacks-block-height,
          flagged: is-flagged
        }
      )
      
      (var-set total-meetings-analyzed meeting-count)
      (if is-flagged
        (var-set total-hours-flagged (+ (var-get total-hours-flagged) (/ duration-minutes u60)))
        true
      )
      
      (update-user-stats tx-sender waste-score duration-minutes is-flagged)
      
      (ok { 
        waste-score: waste-score, 
        flagged: is-flagged,
        meeting-id: meeting-id
      })
    )
  )
)

(define-public (update-meeting-score (meeting-id uint) (additional-keywords uint))
  (match (map-get? meeting-analysis { meeting-id: meeting-id })
    meeting-data
      (begin
        (asserts! (is-eq (get organizer meeting-data) tx-sender) err-owner-only)
        (let
          (
            (new-keywords (+ (get keywords-found meeting-data) additional-keywords))
            (new-score (calculate-waste-score new-keywords (get duration-minutes meeting-data)))
            (is-flagged (>= new-score medium-waste-threshold))
          )
          (map-set meeting-analysis
            { meeting-id: meeting-id }
            (merge meeting-data {
              keywords-found: new-keywords,
              waste-score: new-score,
              flagged: is-flagged
            })
          )
          (ok { waste-score: new-score, flagged: is-flagged })
        )
      )
    err-meeting-not-found
  )
)

;; Read-Only Functions

(define-read-only (get-meeting-analysis (meeting-id uint))
  (ok (map-get? meeting-analysis { meeting-id: meeting-id }))
)

(define-read-only (get-user-statistics (user principal))
  (ok (map-get? user-statistics { user: user }))
)

(define-read-only (get-keyword-info (keyword-id uint))
  (ok (map-get? flagged-keywords { keyword-id: keyword-id }))
)

(define-read-only (get-keyword-by-name (keyword (string-ascii 50)))
  (match (map-get? keyword-lookup { keyword: keyword })
    lookup-data
      (ok (map-get? flagged-keywords { keyword-id: (get keyword-id lookup-data) }))
    (ok none)
  )
)

(define-read-only (get-global-statistics)
  (ok {
    total-meetings: (var-get total-meetings-analyzed),
    total-hours-flagged: (var-get total-hours-flagged),
    total-keywords: (var-get keyword-counter)
  })
)

(define-read-only (is-meeting-flagged (meeting-id uint))
  (match (map-get? meeting-analysis { meeting-id: meeting-id })
    meeting-data
      (ok (get flagged meeting-data))
    (ok false)
  )
)

(define-read-only (get-waste-level (waste-score uint))
  (ok
    (if (< waste-score low-waste-threshold)
      "low"
      (if (< waste-score medium-waste-threshold)
        "medium"
        (if (< waste-score high-waste-threshold)
          "high"
          "critical"
        )
      )
    )
  )
)

(define-read-only (calculate-potential-savings (meeting-id uint))
  (match (map-get? meeting-analysis { meeting-id: meeting-id })
    meeting-data
      (if (get flagged meeting-data)
        (ok (some (/ (get duration-minutes meeting-data) u60)))
        (ok none)
      )
    (ok none)
  )
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

