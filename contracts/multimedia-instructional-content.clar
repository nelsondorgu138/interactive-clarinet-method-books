;; multimedia-instructional-content.clar
;; Manages multimedia instructional content for clarinet method books
;; Includes video demonstrations, audio tracks, and interactive exercises

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CONTENT-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-TEMPO (err u103))
(define-constant ERR-INVALID-PITCH (err u104))
(define-constant ERR-NOT-ENROLLED (err u105))
(define-constant ERR-INVALID-RATING (err u106))

;; Data Variables
(define-data-var content-id-nonce uint u0)
(define-data-var exercise-id-nonce uint u0)

;; Data Maps

;; Store multimedia content (videos, audio)
(define-map multimedia-content
  { content-id: uint }
  {
    title: (string-ascii 100),
    content-type: (string-ascii 20),
    content-uri: (string-ascii 256),
    creator: principal,
    difficulty-level: uint,
    duration-seconds: uint,
    default-tempo: uint,
    default-pitch: uint,
    description: (string-utf8 500),
    created-at: uint,
    active: bool
  }
)

;; Store exercises
(define-map exercises
  { exercise-id: uint }
  {
    title: (string-ascii 100),
    content-id: uint,
    difficulty-level: uint,
    required-techniques: (list 5 (string-ascii 50)),
    theory-concepts: (list 5 (string-ascii 50)),
    practice-points: uint,
    created-at: uint,
    active: bool
  }
)

;; Track student enrollments
(define-map student-enrollments
  { student: principal, content-id: uint }
  {
    enrolled-at: uint,
    last-accessed: uint,
    access-count: uint,
    completed: bool
  }
)

;; Store content ratings
(define-map content-ratings
  { content-id: uint, student: principal }
  {
    rating: uint,
    comment: (string-utf8 200),
    rated-at: uint
  }
)

;; Track viewing angles for videos
(define-map viewing-angles
  { content-id: uint, angle-index: uint }
  {
    angle-name: (string-ascii 50),
    angle-uri: (string-ascii 256),
    description: (string-utf8 200)
  }
)

;; Store accompaniment track settings
(define-map accompaniment-tracks
  { content-id: uint, track-index: uint }
  {
    track-name: (string-ascii 50),
    track-uri: (string-ascii 256),
    min-tempo: uint,
    max-tempo: uint,
    supports-pitch-shift: bool
  }
)

;; Read-only functions

(define-read-only (get-content (content-id uint))
  (map-get? multimedia-content { content-id: content-id })
)

(define-read-only (get-exercise (exercise-id uint))
  (map-get? exercises { exercise-id: exercise-id })
)

(define-read-only (get-enrollment (student principal) (content-id uint))
  (map-get? student-enrollments { student: student, content-id: content-id })
)

(define-read-only (get-content-rating (content-id uint) (student principal))
  (map-get? content-ratings { content-id: content-id, student: student })
)

(define-read-only (get-viewing-angle (content-id uint) (angle-index uint))
  (map-get? viewing-angles { content-id: content-id, angle-index: angle-index })
)

(define-read-only (get-accompaniment-track (content-id uint) (track-index uint))
  (map-get? accompaniment-tracks { content-id: content-id, track-index: track-index })
)

(define-read-only (get-current-content-id)
  (var-get content-id-nonce)
)

(define-read-only (get-current-exercise-id)
  (var-get exercise-id-nonce)
)

(define-read-only (is-student-enrolled (student principal) (content-id uint))
  (is-some (map-get? student-enrollments { student: student, content-id: content-id }))
)

;; Public functions

;; Create new multimedia content
(define-public (create-content
  (title (string-ascii 100))
  (content-type (string-ascii 20))
  (content-uri (string-ascii 256))
  (difficulty-level uint)
  (duration-seconds uint)
  (default-tempo uint)
  (default-pitch uint)
  (description (string-utf8 500))
)
  (let
    (
      (new-content-id (+ (var-get content-id-nonce) u1))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= default-tempo u40) (<= default-tempo u240)) ERR-INVALID-TEMPO)
    (asserts! (and (>= default-pitch u1) (<= default-pitch u12)) ERR-INVALID-PITCH)
    
    (map-set multimedia-content
      { content-id: new-content-id }
      {
        title: title,
        content-type: content-type,
        content-uri: content-uri,
        creator: tx-sender,
        difficulty-level: difficulty-level,
        duration-seconds: duration-seconds,
        default-tempo: default-tempo,
        default-pitch: default-pitch,
        description: description,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (var-set content-id-nonce new-content-id)
    (ok new-content-id)
  )
)

;; Create new exercise
(define-public (create-exercise
  (title (string-ascii 100))
  (content-id uint)
  (difficulty-level uint)
  (required-techniques (list 5 (string-ascii 50)))
  (theory-concepts (list 5 (string-ascii 50)))
  (practice-points uint)
)
  (let
    (
      (new-exercise-id (+ (var-get exercise-id-nonce) u1))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? multimedia-content { content-id: content-id })) ERR-CONTENT-NOT-FOUND)
    
    (map-set exercises
      { exercise-id: new-exercise-id }
      {
        title: title,
        content-id: content-id,
        difficulty-level: difficulty-level,
        required-techniques: required-techniques,
        theory-concepts: theory-concepts,
        practice-points: practice-points,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (var-set exercise-id-nonce new-exercise-id)
    (ok new-exercise-id)
  )
)

;; Enroll student in content
(define-public (enroll-student (content-id uint))
  (let
    (
      (content (unwrap! (map-get? multimedia-content { content-id: content-id }) ERR-CONTENT-NOT-FOUND))
    )
    (asserts! (get active content) ERR-CONTENT-NOT-FOUND)
    (asserts! (is-none (map-get? student-enrollments { student: tx-sender, content-id: content-id })) ERR-ALREADY-EXISTS)
    
    (map-set student-enrollments
      { student: tx-sender, content-id: content-id }
      {
        enrolled-at: stacks-block-height,
        last-accessed: stacks-block-height,
        access-count: u1,
        completed: false
      }
    )
    (ok true)
  )
)

;; Record content access
(define-public (access-content (content-id uint))
  (let
    (
      (enrollment (unwrap! (map-get? student-enrollments { student: tx-sender, content-id: content-id }) ERR-NOT-ENROLLED))
    )
    (map-set student-enrollments
      { student: tx-sender, content-id: content-id }
      {
        enrolled-at: (get enrolled-at enrollment),
        last-accessed: stacks-block-height,
        access-count: (+ (get access-count enrollment) u1),
        completed: (get completed enrollment)
      }
    )
    (ok (get access-count enrollment))
  )
)

;; Mark content as completed
(define-public (complete-content (content-id uint))
  (let
    (
      (enrollment (unwrap! (map-get? student-enrollments { student: tx-sender, content-id: content-id }) ERR-NOT-ENROLLED))
    )
    (map-set student-enrollments
      { student: tx-sender, content-id: content-id }
      {
        enrolled-at: (get enrolled-at enrollment),
        last-accessed: stacks-block-height,
        access-count: (get access-count enrollment),
        completed: true
      }
    )
    (ok true)
  )
)

;; Rate content
(define-public (rate-content (content-id uint) (rating uint) (comment (string-utf8 200)))
  (begin
    (asserts! (is-some (map-get? student-enrollments { student: tx-sender, content-id: content-id })) ERR-NOT-ENROLLED)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
    
    (map-set content-ratings
      { content-id: content-id, student: tx-sender }
      {
        rating: rating,
        comment: comment,
        rated-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Add viewing angle to content
(define-public (add-viewing-angle
  (content-id uint)
  (angle-index uint)
  (angle-name (string-ascii 50))
  (angle-uri (string-ascii 256))
  (description (string-utf8 200))
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? multimedia-content { content-id: content-id })) ERR-CONTENT-NOT-FOUND)
    
    (map-set viewing-angles
      { content-id: content-id, angle-index: angle-index }
      {
        angle-name: angle-name,
        angle-uri: angle-uri,
        description: description
      }
    )
    (ok true)
  )
)

;; Add accompaniment track
(define-public (add-accompaniment-track
  (content-id uint)
  (track-index uint)
  (track-name (string-ascii 50))
  (track-uri (string-ascii 256))
  (min-tempo uint)
  (max-tempo uint)
  (supports-pitch-shift bool)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? multimedia-content { content-id: content-id })) ERR-CONTENT-NOT-FOUND)
    (asserts! (and (>= min-tempo u40) (<= max-tempo u240)) ERR-INVALID-TEMPO)
    (asserts! (<= min-tempo max-tempo) ERR-INVALID-TEMPO)
    
    (map-set accompaniment-tracks
      { content-id: content-id, track-index: track-index }
      {
        track-name: track-name,
        track-uri: track-uri,
        min-tempo: min-tempo,
        max-tempo: max-tempo,
        supports-pitch-shift: supports-pitch-shift
      }
    )
    (ok true)
  )
)

;; Deactivate content
(define-public (deactivate-content (content-id uint))
  (let
    (
      (content (unwrap! (map-get? multimedia-content { content-id: content-id }) ERR-CONTENT-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (map-set multimedia-content
      { content-id: content-id }
      (merge content { active: false })
    )
    (ok true)
  )
)


;; title: multimedia-instructional-content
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

