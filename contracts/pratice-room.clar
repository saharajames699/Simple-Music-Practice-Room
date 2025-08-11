;; Simple Music Practice Room - Shared space booking system
;; Core functionality: time slot reservations with noise level agreements

(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-invalid-time (err u101))
(define-constant err-slot-taken (err u102))
(define-constant err-not-found (err u103))
(define-constant err-past-time (err u104))

;; Data structures
(define-map bookings
  { room-id: uint, time-slot: uint }
  {
    user: principal,
    duration: uint,
    noise-level: uint,
    created-at: uint
  })

(define-map user-agreements
  principal
  { max-noise-level: uint, agreement-block: uint })

;; Book a practice room slot
(define-public (book-room (room-id uint) (time-slot uint) (duration uint) (noise-level uint))
  (let ((current-block stacks-block-height))
    (asserts! (> time-slot current-block) err-past-time)
    (asserts! (<= duration u6) err-invalid-time) ;; Max 6 hours
    (asserts! (<= noise-level u10) err-invalid-time) ;; Noise scale 1-10
    (asserts! (is-none (map-get? bookings { room-id: room-id, time-slot: time-slot })) err-slot-taken)

    (map-set bookings
      { room-id: room-id, time-slot: time-slot }
      {
        user: tx-sender,
        duration: duration,
        noise-level: noise-level,
        created-at: current-block
      })
    (ok true)))

;; Cancel booking (only by user or contract owner)
(define-public (cancel-booking (room-id uint) (time-slot uint))
  (let ((booking (map-get? bookings { room-id: room-id, time-slot: time-slot })))
    (match booking
      booking-data
        (begin
          (asserts! (or (is-eq tx-sender (get user booking-data))
                       (is-eq tx-sender contract-owner)) err-unauthorized)
          (map-delete bookings { room-id: room-id, time-slot: time-slot })
          (ok true))
      err-not-found)))

;; Set noise level agreement
(define-public (set-noise-agreement (max-noise uint))
  (begin
    (asserts! (<= max-noise u10) err-invalid-time)
    (map-set user-agreements tx-sender
      { max-noise-level: max-noise, agreement-block: stacks-block-height })
    (ok true)))

;; Read functions
(define-read-only (get-booking (room-id uint) (time-slot uint))
  (map-get? bookings { room-id: room-id, time-slot: time-slot }))

(define-read-only (get-user-agreement (user principal))
  (map-get? user-agreements user))

(define-read-only (is-slot-available (room-id uint) (time-slot uint))
  (is-none (map-get? bookings { room-id: room-id, time-slot: time-slot })))

;; Check if booking respects user's noise agreement
(define-read-only (check-noise-compliance (user principal) (requested-noise uint))
  (match (map-get? user-agreements user)
    agreement (>= (get max-noise-level agreement) requested-noise)
    true)) ;; No agreement means no restriction
