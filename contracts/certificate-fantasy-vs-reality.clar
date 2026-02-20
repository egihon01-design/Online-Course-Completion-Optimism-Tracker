;; title: certificate-fantasy-vs-reality
;; version: 1.0.0
;; summary: Compares certificate expectations with actual completion reality
;; description: Tracks the gap between users' imagined LinkedIn certificate additions
;;              and their actual course completion records

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-EXPECTATION-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-INVALID-DAYS (err u203))
(define-constant ERR-NOT-COMPLETED (err u204))
(define-constant ERR-ALREADY-COMPLETED (err u205))
(define-constant ERR-INVALID-COURSE-ID (err u206))
(define-constant ERR-EXPECTATION-EXPIRED (err u207))

;; Maximum days allowed for expected completion (365 days)
(define-constant MAX-EXPECTED-DAYS u365)

;; Data Variables
(define-data-var total-expectations-set uint u0)
(define-data-var total-reality-achieved uint u0)
(define-data-var total-fantasies-failed uint u0)
(define-data-var global-reality-gap uint u0)

;; Data Maps

;; Track certificate expectations
(define-map certificate-expectations
  { user: principal, course-id: (string-ascii 100) }
  {
    expected-completion-days: uint,
    expectation-timestamp: uint,
    is-completed: bool,
    completion-timestamp: (optional uint),
    actual-days-taken: (optional uint),
    linkedin-bragged: bool
  }
)

;; Track user's overall fantasy vs reality metrics
(define-map user-reality-scores
  { user: principal }
  {
    total-expectations: uint,
    total-completions: uint,
    total-failures: uint,
    on-time-completions: uint,
    late-completions: uint,
    avg-expected-days: uint,
    avg-actual-days: uint,
    reality-score: uint ;; Percentage of expectations met
  }
)

;; Track per-course fantasy metrics
(define-map course-fantasy-metrics
  { course-id: (string-ascii 100) }
  {
    total-expectations: uint,
    total-completions: uint,
    avg-expected-days: uint,
    avg-actual-days: uint,
    optimism-factor: uint ;; How much people underestimate completion time
  }
)

;; Track LinkedIn brags without completion
(define-map premature-brags
  { user: principal }
  { brag-count: uint }
)

;; Public Functions

;; Set expectation for certificate completion
(define-public (set-certificate-expectation (course-id (string-ascii 100)) (expected-days uint))
  (let
    (
      (caller tx-sender)
      (existing-expectation (map-get? certificate-expectations { user: caller, course-id: course-id }))
    )
    ;; Validate inputs
    (asserts! (> (len course-id) u0) ERR-INVALID-COURSE-ID)
    (asserts! (and (> expected-days u0) (<= expected-days MAX-EXPECTED-DAYS)) ERR-INVALID-DAYS)
    (asserts! (is-none existing-expectation) ERR-ALREADY-EXISTS)
    
    ;; Create expectation record
    (map-set certificate-expectations
      { user: caller, course-id: course-id }
      {
        expected-completion-days: expected-days,
        expectation-timestamp: stacks-block-height,
        is-completed: false,
        completion-timestamp: none,
        actual-days-taken: none,
        linkedin-bragged: false
      }
    )
    
    ;; Update user reality scores
    (update-user-expectation-stats caller expected-days)
    
    ;; Update global stats
    (var-set total-expectations-set (+ (var-get total-expectations-set) u1))
    
    ;; Update course fantasy metrics
    (update-course-expectation-stats course-id expected-days)
    
    (ok true)
  )
)

;; Complete a course and update reality metrics
(define-public (complete-course (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (expectation (unwrap! (map-get? certificate-expectations { user: caller, course-id: course-id }) ERR-EXPECTATION-NOT-FOUND))
      (expected-days (get expected-completion-days expectation))
      (expectation-time (get expectation-timestamp expectation))
      (actual-days (/ (- stacks-block-height expectation-time) u144)) ;; Convert blocks to days
    )
    ;; Validate not already completed
    (asserts! (not (get is-completed expectation)) ERR-ALREADY-COMPLETED)
    
    ;; Update expectation record
    (map-set certificate-expectations
      { user: caller, course-id: course-id }
      (merge expectation
        {
          is-completed: true,
          completion-timestamp: (some stacks-block-height),
          actual-days-taken: (some actual-days)
        }
      )
    )
    
    ;; Update user reality scores
    (update-user-completion-stats caller expected-days actual-days)
    
    ;; Update global stats
    (var-set total-reality-achieved (+ (var-get total-reality-achieved) u1))
    
    ;; Update course completion stats
    (update-course-completion-stats course-id expected-days actual-days)
    
    ;; Calculate and update global reality gap
    (update-global-reality-gap expected-days actual-days)
    
    (ok true)
  )
)

;; Mark expectation as failed (abandoned)
(define-public (mark-expectation-failed (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (expectation (unwrap! (map-get? certificate-expectations { user: caller, course-id: course-id }) ERR-EXPECTATION-NOT-FOUND))
    )
    ;; Validate not already completed
    (asserts! (not (get is-completed expectation)) ERR-ALREADY-COMPLETED)
    
    ;; Update user failure stats
    (update-user-failure-stats caller)
    
    ;; Update global stats
    (var-set total-fantasies-failed (+ (var-get total-fantasies-failed) u1))
    
    (ok true)
  )
)

;; Record a LinkedIn brag (with or without completion)
(define-public (record-linkedin-brag (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (expectation (map-get? certificate-expectations { user: caller, course-id: course-id }))
    )
    ;; If expectation exists, update it
    (match expectation
      exp (begin
        (map-set certificate-expectations
          { user: caller, course-id: course-id }
          (merge exp { linkedin-bragged: true })
        )
        ;; If not completed, it's a premature brag
        (if (not (get is-completed exp))
          (update-premature-brag-count caller)
          true
        )
      )
      ;; No expectation set but bragging anyway - definitely premature
      (update-premature-brag-count caller)
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get expectation details for a specific user and course
(define-read-only (get-expectation (user principal) (course-id (string-ascii 100)))
  (map-get? certificate-expectations { user: user, course-id: course-id })
)

;; Get user's reality score
(define-read-only (get-user-reality-score (user principal))
  (default-to 
    {
      total-expectations: u0,
      total-completions: u0,
      total-failures: u0,
      on-time-completions: u0,
      late-completions: u0,
      avg-expected-days: u0,
      avg-actual-days: u0,
      reality-score: u0
    }
    (map-get? user-reality-scores { user: user })
  )
)

;; Get reality gap for a user (difference between fantasy and reality)
(define-read-only (get-reality-gap (user principal))
  (let
    (
      (scores (get-user-reality-score user))
      (expected (get avg-expected-days scores))
      (actual (get avg-actual-days scores))
    )
    (ok {
      user: user,
      avg-expected-days: expected,
      avg-actual-days: actual,
      reality-gap: (if (> actual expected) (- actual expected) u0),
      optimism-ratio: (if (> expected u0) (/ (* actual u100) expected) u0),
      reality-score: (get reality-score scores)
    })
  )
)

;; Get completion rate for a user
(define-read-only (get-completion-rate (user principal))
  (let
    (
      (scores (get-user-reality-score user))
      (expectations (get total-expectations scores))
      (completions (get total-completions scores))
    )
    (ok {
      total-expectations: expectations,
      total-completions: completions,
      completion-rate: (if (> expectations u0) (/ (* completions u100) expectations) u0),
      reality-score: (get reality-score scores)
    })
  )
)

;; Get course fantasy metrics
(define-read-only (get-course-fantasy-metrics (course-id (string-ascii 100)))
  (map-get? course-fantasy-metrics { course-id: course-id })
)

;; Get global fantasy vs reality statistics
(define-read-only (get-global-stats)
  (ok {
    total-expectations: (var-get total-expectations-set),
    total-completions: (var-get total-reality-achieved),
    total-failures: (var-get total-fantasies-failed),
    global-reality-gap: (var-get global-reality-gap),
    global-completion-rate: (calculate-global-completion-rate)
  })
)

;; Get premature brag count for user
(define-read-only (get-premature-brag-count (user principal))
  (default-to { brag-count: u0 } (map-get? premature-brags { user: user }))
)

;; Check if user met their expectation
(define-read-only (check-expectation-met (user principal) (course-id (string-ascii 100)))
  (match (map-get? certificate-expectations { user: user, course-id: course-id })
    exp (ok {
      is-completed: (get is-completed exp),
      expected-days: (get expected-completion-days exp),
      actual-days: (get actual-days-taken exp),
      met-expectation: (match (get actual-days-taken exp)
        actual (<= actual (get expected-completion-days exp))
        false
      )
    })
    ERR-EXPECTATION-NOT-FOUND
  )
)

;; Private Functions

;; Update user expectation statistics
(define-private (update-user-expectation-stats (user principal) (expected-days uint))
  (match (map-get? user-reality-scores { user: user })
    scores (let
      (
        (new-total (+ (get total-expectations scores) u1))
        (current-avg (get avg-expected-days scores))
        (new-avg (/ (+ (* current-avg (get total-expectations scores)) expected-days) new-total))
      )
      (map-set user-reality-scores
        { user: user }
        (merge scores
          {
            total-expectations: new-total,
            avg-expected-days: new-avg
          }
        )
      )
    )
    (map-set user-reality-scores
      { user: user }
      {
        total-expectations: u1,
        total-completions: u0,
        total-failures: u0,
        on-time-completions: u0,
        late-completions: u0,
        avg-expected-days: expected-days,
        avg-actual-days: u0,
        reality-score: u0
      }
    )
  )
)

;; Update user completion statistics
(define-private (update-user-completion-stats (user principal) (expected-days uint) (actual-days uint))
  (match (map-get? user-reality-scores { user: user })
    scores (let
      (
        (new-completions (+ (get total-completions scores) u1))
        (on-time (if (<= actual-days expected-days) (+ (get on-time-completions scores) u1) (get on-time-completions scores)))
        (late (if (> actual-days expected-days) (+ (get late-completions scores) u1) (get late-completions scores)))
        (current-avg-actual (get avg-actual-days scores))
        (new-avg-actual (/ (+ (* current-avg-actual (get total-completions scores)) actual-days) new-completions))
        (new-reality-score (/ (* new-completions u100) (get total-expectations scores)))
      )
      (map-set user-reality-scores
        { user: user }
        (merge scores
          {
            total-completions: new-completions,
            on-time-completions: on-time,
            late-completions: late,
            avg-actual-days: new-avg-actual,
            reality-score: new-reality-score
          }
        )
      )
    )
    true
  )
)

;; Update user failure statistics
(define-private (update-user-failure-stats (user principal))
  (match (map-get? user-reality-scores { user: user })
    scores (map-set user-reality-scores
            { user: user }
            (merge scores { total-failures: (+ (get total-failures scores) u1) }))
    true
  )
)

;; Update course expectation statistics
(define-private (update-course-expectation-stats (course-id (string-ascii 100)) (expected-days uint))
  (match (map-get? course-fantasy-metrics { course-id: course-id })
    metrics (let
      (
        (new-total (+ (get total-expectations metrics) u1))
        (current-avg (get avg-expected-days metrics))
        (new-avg (/ (+ (* current-avg (get total-expectations metrics)) expected-days) new-total))
      )
      (map-set course-fantasy-metrics
        { course-id: course-id }
        (merge metrics
          {
            total-expectations: new-total,
            avg-expected-days: new-avg
          }
        )
      )
    )
    (map-set course-fantasy-metrics
      { course-id: course-id }
      {
        total-expectations: u1,
        total-completions: u0,
        avg-expected-days: expected-days,
        avg-actual-days: u0,
        optimism-factor: u0
      }
    )
  )
)

;; Update course completion statistics
(define-private (update-course-completion-stats (course-id (string-ascii 100)) (expected-days uint) (actual-days uint))
  (match (map-get? course-fantasy-metrics { course-id: course-id })
    metrics (let
      (
        (new-completions (+ (get total-completions metrics) u1))
        (current-avg-actual (get avg-actual-days metrics))
        (new-avg-actual (/ (+ (* current-avg-actual (get total-completions metrics)) actual-days) new-completions))
        (avg-expected (get avg-expected-days metrics))
        (new-optimism (if (> avg-expected u0) (/ (* new-avg-actual u100) avg-expected) u100))
      )
      (map-set course-fantasy-metrics
        { course-id: course-id }
        (merge metrics
          {
            total-completions: new-completions,
            avg-actual-days: new-avg-actual,
            optimism-factor: new-optimism
          }
        )
      )
    )
    true
  )
)

;; Update premature brag count
(define-private (update-premature-brag-count (user principal))
  (match (map-get? premature-brags { user: user })
    brags (map-set premature-brags
            { user: user }
            { brag-count: (+ (get brag-count brags) u1) })
    (map-set premature-brags { user: user } { brag-count: u1 })
  )
)

;; Update global reality gap
(define-private (update-global-reality-gap (expected uint) (actual uint))
  (if (> actual expected)
    (var-set global-reality-gap (+ (var-get global-reality-gap) (- actual expected)))
    true
  )
)

;; Calculate global completion rate
(define-private (calculate-global-completion-rate)
  (let
    (
      (expectations (var-get total-expectations-set))
      (completions (var-get total-reality-achieved))
    )
    (if (> expectations u0)
      (/ (* completions u100) expectations)
      u0
    )
  )
)

