;; title: mute-button-engagement-faker
;; version: 1.0.0
;; summary: Generates periodic engagement signals during meetings
;; description: Tracks meeting participation and generates automated 'mmhmm' responses
;;              to maintain appearance of active participation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-meeting-not-active (err u201))
(define-constant err-meeting-already-active (err u202))
(define-constant err-invalid-interval (err u203))
(define-constant err-invalid-duration (err u204))
(define-constant err-meeting-not-found (err u205))
(define-constant err-pattern-not-found (err u206))

;; Engagement response patterns
(define-constant response-mmhmm "mmhmm")
(define-constant response-agree "I agree")
(define-constant response-interesting "interesting")
(define-constant response-makes-sense "makes sense")
(define-constant response-good-point "good point")

;; Default intervals (in blocks/minutes)
(define-constant default-response-interval u5)
(define-constant min-response-interval u3)
(define-constant max-response-interval u10)

;; Data Variables
(define-data-var total-meetings-tracked uint u0)
(define-data-var total-responses-generated uint u0)
(define-data-var active-meetings-count uint u0)
(define-data-var pattern-counter uint u0)

;; Data Maps
(define-map active-meetings
  { meeting-id: uint }
  {
    participant: principal,
    start-block: uint,
    duration-blocks: uint,
    response-interval: uint,
    last-response-block: uint,
    total-responses: uint,
    pattern-id: uint,
    is-active: bool
  }
)

(define-map engagement-patterns
  { pattern-id: uint }
  {
    name: (string-ascii 30),
    response-type: (string-ascii 20),
    frequency: uint,
    enabled: bool,
    times-used: uint
  }
)

(define-map user-engagement-history
  { user: principal }
  {
    total-meetings: uint,
    total-responses: uint,
    total-minutes-faked: uint,
    average-response-rate: uint
  }
)

(define-map meeting-responses
  { meeting-id: uint, response-number: uint }
  {
    block-height: uint,
    response-text: (string-ascii 20),
    auto-generated: bool
  }
)

;; Private Functions

(define-private (calculate-response-count (duration uint) (interval uint))
  (if (is-eq interval u0)
    u0
    (/ duration interval)
  )
)

(define-private (update-user-engagement (user principal) (responses uint) (duration uint))
  (let
    (
      (current-stats (default-to
        { total-meetings: u0, total-responses: u0, total-minutes-faked: u0, average-response-rate: u0 }
        (map-get? user-engagement-history { user: user })
      ))
      (new-total-meetings (+ (get total-meetings current-stats) u1))
      (new-total-responses (+ (get total-responses current-stats) responses))
      (new-minutes (+ (get total-minutes-faked current-stats) duration))
    )
    (map-set user-engagement-history
      { user: user }
      {
        total-meetings: new-total-meetings,
        total-responses: new-total-responses,
        total-minutes-faked: new-minutes,
        average-response-rate: (if (is-eq new-total-meetings u0) u0 (/ new-total-responses new-total-meetings))
      }
    )
    true
  )
)

(define-private (get-response-for-pattern (pattern-id uint))
  (match (map-get? engagement-patterns { pattern-id: pattern-id })
    pattern-data
      (get response-type pattern-data)
    response-mmhmm
  )
)

(define-private (increment-pattern-usage (pattern-id uint))
  (match (map-get? engagement-patterns { pattern-id: pattern-id })
    pattern-data
      (begin
        (map-set engagement-patterns
          { pattern-id: pattern-id }
          (merge pattern-data { times-used: (+ (get times-used pattern-data) u1) })
        )
        true
      )
    false
  )
)

;; Public Functions

(define-public (create-engagement-pattern (name (string-ascii 30)) (response-type (string-ascii 20)) (frequency uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= frequency min-response-interval) (<= frequency max-response-interval)) err-invalid-interval)
    
    (let
      (
        (new-id (+ (var-get pattern-counter) u1))
      )
      (map-set engagement-patterns
        { pattern-id: new-id }
        {
          name: name,
          response-type: response-type,
          frequency: frequency,
          enabled: true,
          times-used: u0
        }
      )
      (var-set pattern-counter new-id)
      (ok new-id)
    )
  )
)

(define-public (start-meeting (meeting-id uint) (duration-minutes uint) (pattern-id uint))
  (begin
    (asserts! (> duration-minutes u0) err-invalid-duration)
    (asserts! (is-none (map-get? active-meetings { meeting-id: meeting-id })) err-meeting-already-active)
    
    (let
      (
        (response-interval default-response-interval)
        (expected-responses (calculate-response-count duration-minutes response-interval))
      )
      (map-set active-meetings
        { meeting-id: meeting-id }
        {
          participant: tx-sender,
          start-block: stacks-block-height,
          duration-blocks: duration-minutes,
          response-interval: response-interval,
          last-response-block: stacks-block-height,
          total-responses: u0,
          pattern-id: pattern-id,
          is-active: true
        }
      )
      
      (var-set total-meetings-tracked (+ (var-get total-meetings-tracked) u1))
      (var-set active-meetings-count (+ (var-get active-meetings-count) u1))
      
      (increment-pattern-usage pattern-id)
      
      (ok {
        meeting-id: meeting-id,
        expected-responses: expected-responses,
        interval: response-interval
      })
    )
  )
)

(define-public (generate-response (meeting-id uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (begin
        (asserts! (get is-active meeting-data) err-meeting-not-active)
        (asserts! (is-eq (get participant meeting-data) tx-sender) err-owner-only)
        
        (let
          (
            (new-response-count (+ (get total-responses meeting-data) u1))
            (response-text (get-response-for-pattern (get pattern-id meeting-data)))
          )
          ;; Update meeting data
          (map-set active-meetings
            { meeting-id: meeting-id }
            (merge meeting-data {
              last-response-block: stacks-block-height,
              total-responses: new-response-count
            })
          )
          
          ;; Record the response
          (map-set meeting-responses
            { meeting-id: meeting-id, response-number: new-response-count }
            {
              block-height: stacks-block-height,
              response-text: response-text,
              auto-generated: true
            }
          )
          
          ;; Update global counter
          (var-set total-responses-generated (+ (var-get total-responses-generated) u1))
          
          (ok {
            response: response-text,
            response-number: new-response-count
          })
        )
      )
    err-meeting-not-found
  )
)

(define-public (end-meeting (meeting-id uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (begin
        (asserts! (is-eq (get participant meeting-data) tx-sender) err-owner-only)
        (asserts! (get is-active meeting-data) err-meeting-not-active)
        
        (let
          (
            (total-responses (get total-responses meeting-data))
            (duration (get duration-blocks meeting-data))
          )
          ;; Mark meeting as inactive
          (map-set active-meetings
            { meeting-id: meeting-id }
            (merge meeting-data { is-active: false })
          )
          
          ;; Update user stats
          (update-user-engagement tx-sender total-responses duration)
          
          ;; Decrement active meetings count
          (var-set active-meetings-count (- (var-get active-meetings-count) u1))
          
          (ok {
            total-responses: total-responses,
            duration: duration
          })
        )
      )
    err-meeting-not-found
  )
)

(define-public (update-response-interval (meeting-id uint) (new-interval uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (begin
        (asserts! (is-eq (get participant meeting-data) tx-sender) err-owner-only)
        (asserts! (and (>= new-interval min-response-interval) (<= new-interval max-response-interval)) err-invalid-interval)
        
        (map-set active-meetings
          { meeting-id: meeting-id }
          (merge meeting-data { response-interval: new-interval })
        )
        (ok true)
      )
    err-meeting-not-found
  )
)

(define-public (toggle-pattern (pattern-id uint) (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? engagement-patterns { pattern-id: pattern-id })
      pattern-data
        (begin
          (map-set engagement-patterns
            { pattern-id: pattern-id }
            (merge pattern-data { enabled: enabled })
          )
          (ok true)
        )
      err-pattern-not-found
    )
  )
)

;; Read-Only Functions

(define-read-only (get-meeting-info (meeting-id uint))
  (ok (map-get? active-meetings { meeting-id: meeting-id }))
)

(define-read-only (get-user-engagement (user principal))
  (ok (map-get? user-engagement-history { user: user }))
)

(define-read-only (get-pattern-info (pattern-id uint))
  (ok (map-get? engagement-patterns { pattern-id: pattern-id }))
)

(define-read-only (get-meeting-response (meeting-id uint) (response-number uint))
  (ok (map-get? meeting-responses { meeting-id: meeting-id, response-number: response-number }))
)

(define-read-only (is-meeting-active (meeting-id uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (ok (get is-active meeting-data))
    (ok false)
  )
)

(define-read-only (get-global-stats)
  (ok {
    total-meetings: (var-get total-meetings-tracked),
    total-responses: (var-get total-responses-generated),
    active-meetings: (var-get active-meetings-count),
    total-patterns: (var-get pattern-counter)
  })
)

(define-read-only (calculate-engagement-rate (meeting-id uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (let
        (
          (duration (get duration-blocks meeting-data))
          (responses (get total-responses meeting-data))
        )
        (if (is-eq duration u0)
          (ok u0)
          (ok (/ (* responses u100) duration))
        )
      )
    (ok u0)
  )
)

(define-read-only (time-since-last-response (meeting-id uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (ok (- stacks-block-height (get last-response-block meeting-data)))
    (ok u0)
  )
)

(define-read-only (should-generate-response (meeting-id uint))
  (match (map-get? active-meetings { meeting-id: meeting-id })
    meeting-data
      (let
        (
          (time-since-last (- stacks-block-height (get last-response-block meeting-data)))
          (interval (get response-interval meeting-data))
        )
        (ok (>= time-since-last interval))
      )
    (ok false)
  )
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

