;; title: intro-video-to-abandonment-duration
;; version: 1.0.0
;; summary: Tracks course enrollment and abandonment patterns
;; description: Measures typical dropout point after initial enthusiasm by tracking
;;              enrollment timestamps, activity updates, and abandonment events

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-COURSE-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-ENROLLED (err u102))
(define-constant ERR-NOT-ENROLLED (err u103))
(define-constant ERR-ALREADY-ABANDONED (err u104))
(define-constant ERR-INVALID-TIMESTAMP (err u105))
(define-constant ERR-COURSE-ALREADY-COMPLETED (err u106))
(define-constant ERR-INVALID-COURSE-ID (err u107))

;; Minimum seconds before a course can be marked as abandoned (24 hours)
(define-constant MIN-ABANDONMENT-DURATION u86400)

;; Data Variables
(define-data-var total-enrollments uint u0)
(define-data-var total-abandonments uint u0)
(define-data-var total-completions uint u0)
(define-data-var average-abandonment-time uint u0)

;; Data Maps

;; Track enrollment details for each user-course combination
(define-map enrollments
  { user: principal, course-id: (string-ascii 100) }
  {
    enrollment-time: uint,
    last-activity: uint,
    is-abandoned: bool,
    is-completed: bool,
    abandonment-time: (optional uint),
    completion-time: (optional uint)
  }
)

;; Track all courses a user has enrolled in
(define-map user-courses
  { user: principal }
  { course-count: uint }
)

;; Track global course statistics
(define-map course-stats
  { course-id: (string-ascii 100) }
  {
    total-enrollments: uint,
    total-abandonments: uint,
    total-completions: uint,
    avg-time-to-abandonment: uint
  }
)

;; Track abandonment time buckets for analytics
(define-map abandonment-buckets
  { days-range: uint } ;; 0=0-7days, 1=8-30days, 2=31-90days, 3=90+days
  { count: uint }
)

;; Public Functions

;; Enroll in a new course
(define-public (enroll-in-course (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (existing-enrollment (map-get? enrollments { user: caller, course-id: course-id }))
    )
    ;; Validate course ID is not empty
    (asserts! (> (len course-id) u0) ERR-INVALID-COURSE-ID)
    ;; Check if already enrolled
    (asserts! (is-none existing-enrollment) ERR-ALREADY-ENROLLED)
    
    ;; Create enrollment record
    (map-set enrollments
      { user: caller, course-id: course-id }
      {
        enrollment-time: stacks-block-height,
        last-activity: stacks-block-height,
        is-abandoned: false,
        is-completed: false,
        abandonment-time: none,
        completion-time: none
      }
    )
    
    ;; Update user course count
    (match (map-get? user-courses { user: caller })
      user-data (map-set user-courses 
                  { user: caller } 
                  { course-count: (+ (get course-count user-data) u1) })
      (map-set user-courses { user: caller } { course-count: u1 })
    )
    
    ;; Update global enrollment count
    (var-set total-enrollments (+ (var-get total-enrollments) u1))
    
    ;; Update course statistics
    (update-course-enrollment-stats course-id)
    
    (ok true)
  )
)

;; Update last activity timestamp for a course
(define-public (update-activity (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (enrollment (unwrap! (map-get? enrollments { user: caller, course-id: course-id }) ERR-NOT-ENROLLED))
    )
    ;; Check if course is not abandoned or completed
    (asserts! (not (get is-abandoned enrollment)) ERR-ALREADY-ABANDONED)
    (asserts! (not (get is-completed enrollment)) ERR-COURSE-ALREADY-COMPLETED)
    
    ;; Update last activity time
    (map-set enrollments
      { user: caller, course-id: course-id }
      (merge enrollment { last-activity: stacks-block-height })
    )
    
    (ok true)
  )
)

;; Mark a course as abandoned
(define-public (mark-abandoned (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (enrollment (unwrap! (map-get? enrollments { user: caller, course-id: course-id }) ERR-NOT-ENROLLED))
      (enrollment-time (get enrollment-time enrollment))
      (time-elapsed (- stacks-block-height enrollment-time))
    )
    ;; Validate not already abandoned or completed
    (asserts! (not (get is-abandoned enrollment)) ERR-ALREADY-ABANDONED)
    (asserts! (not (get is-completed enrollment)) ERR-COURSE-ALREADY-COMPLETED)
    
    ;; Update enrollment record
    (map-set enrollments
      { user: caller, course-id: course-id }
      (merge enrollment 
        { 
          is-abandoned: true,
          abandonment-time: (some stacks-block-height)
        }
      )
    )
    
    ;; Update global abandonment statistics
    (var-set total-abandonments (+ (var-get total-abandonments) u1))
    (update-average-abandonment-time time-elapsed)
    (update-abandonment-bucket time-elapsed)
    
    ;; Update course-specific statistics
    (update-course-abandonment-stats course-id time-elapsed)
    
    (ok true)
  )
)

;; Mark a course as completed
(define-public (complete-course (course-id (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (enrollment (unwrap! (map-get? enrollments { user: caller, course-id: course-id }) ERR-NOT-ENROLLED))
    )
    ;; Validate not already completed or abandoned
    (asserts! (not (get is-completed enrollment)) ERR-COURSE-ALREADY-COMPLETED)
    (asserts! (not (get is-abandoned enrollment)) ERR-ALREADY-ABANDONED)
    
    ;; Update enrollment record
    (map-set enrollments
      { user: caller, course-id: course-id }
      (merge enrollment 
        { 
          is-completed: true,
          completion-time: (some stacks-block-height)
        }
      )
    )
    
    ;; Update global completion count
    (var-set total-completions (+ (var-get total-completions) u1))
    
    ;; Update course completion stats
    (update-course-completion-stats course-id)
    
    (ok true)
  )
)

;; Read-only Functions

;; Get enrollment details for a specific user and course
(define-read-only (get-enrollment-details (user principal) (course-id (string-ascii 100)))
  (map-get? enrollments { user: user, course-id: course-id })
)

;; Get user's total course count
(define-read-only (get-user-course-count (user principal))
  (default-to { course-count: u0 } (map-get? user-courses { user: user }))
)

;; Get global abandonment statistics
(define-read-only (get-abandonment-stats)
  (ok {
    total-enrollments: (var-get total-enrollments),
    total-abandonments: (var-get total-abandonments),
    total-completions: (var-get total-completions),
    average-abandonment-time: (var-get average-abandonment-time),
    abandonment-rate: (calculate-abandonment-rate)
  })
)

;; Get course-specific statistics
(define-read-only (get-course-stats (course-id (string-ascii 100)))
  (map-get? course-stats { course-id: course-id })
)

;; Get abandonment bucket data
(define-read-only (get-abandonment-bucket (days-range uint))
  (default-to { count: u0 } (map-get? abandonment-buckets { days-range: days-range }))
)

;; Check if user is enrolled in a course
(define-read-only (is-enrolled (user principal) (course-id (string-ascii 100)))
  (is-some (map-get? enrollments { user: user, course-id: course-id }))
)

;; Get time since enrollment
(define-read-only (get-time-since-enrollment (user principal) (course-id (string-ascii 100)))
  (match (map-get? enrollments { user: user, course-id: course-id })
    enrollment (ok (- stacks-block-height (get enrollment-time enrollment)))
    ERR-NOT-ENROLLED
  )
)

;; Private Functions

;; Update course enrollment statistics
(define-private (update-course-enrollment-stats (course-id (string-ascii 100)))
  (match (map-get? course-stats { course-id: course-id })
    stats (map-set course-stats
            { course-id: course-id }
            (merge stats { total-enrollments: (+ (get total-enrollments stats) u1) }))
    (map-set course-stats
      { course-id: course-id }
      {
        total-enrollments: u1,
        total-abandonments: u0,
        total-completions: u0,
        avg-time-to-abandonment: u0
      }
    )
  )
)

;; Update course abandonment statistics
(define-private (update-course-abandonment-stats (course-id (string-ascii 100)) (time-elapsed uint))
  (match (map-get? course-stats { course-id: course-id })
    stats (let
      (
        (new-abandonment-count (+ (get total-abandonments stats) u1))
        (current-avg (get avg-time-to-abandonment stats))
        (new-avg (/ (+ (* current-avg (get total-abandonments stats)) time-elapsed) new-abandonment-count))
      )
      (map-set course-stats
        { course-id: course-id }
        (merge stats 
          { 
            total-abandonments: new-abandonment-count,
            avg-time-to-abandonment: new-avg
          }
        )
      )
    )
    true
  )
)

;; Update course completion statistics
(define-private (update-course-completion-stats (course-id (string-ascii 100)))
  (match (map-get? course-stats { course-id: course-id })
    stats (map-set course-stats
            { course-id: course-id }
            (merge stats { total-completions: (+ (get total-completions stats) u1) }))
    true
  )
)

;; Update average abandonment time
(define-private (update-average-abandonment-time (time-elapsed uint))
  (let
    (
      (current-avg (var-get average-abandonment-time))
      (total-abandoned (var-get total-abandonments))
      (new-avg (if (is-eq total-abandoned u0)
                 time-elapsed
                 (/ (+ (* current-avg total-abandoned) time-elapsed) (+ total-abandoned u1))))
    )
    (var-set average-abandonment-time new-avg)
  )
)

;; Update abandonment bucket based on time elapsed
(define-private (update-abandonment-bucket (time-elapsed uint))
  (let
    (
      ;; Convert stacks-block-height to approximate days (assuming ~10 min blocks, 144 blocks/day)
      (days-elapsed (/ time-elapsed u144))
      (bucket-id (if (<= days-elapsed u7) u0
                   (if (<= days-elapsed u30) u1
                     (if (<= days-elapsed u90) u2 u3))))
      (current-bucket (get-abandonment-bucket bucket-id))
    )
    (map-set abandonment-buckets
      { days-range: bucket-id }
      { count: (+ (get count current-bucket) u1) }
    )
  )
)

;; Calculate abandonment rate as percentage
(define-private (calculate-abandonment-rate)
  (let
    (
      (total-enrolled (var-get total-enrollments))
      (total-abandoned (var-get total-abandonments))
    )
    (if (is-eq total-enrolled u0)
      u0
      (/ (* total-abandoned u100) total-enrolled)
    )
  )
)

