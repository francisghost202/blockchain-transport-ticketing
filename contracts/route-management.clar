;; route-management
;; Advanced route and schedule management for public transport ticketing system

;; Constants
(define-constant CONTRACT-ADMIN tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ROUTE-NOT-FOUND (err u201))
(define-constant ERR-INVALID-PRICING (err u204))

;; Data Variables
(define-data-var next-route-id uint u1)
(define-data-var base-pricing-multiplier uint u100)

;; Data Maps
(define-map route-details
  { route-id: uint }
  {
    operator-id: uint,
    route-name: (string-ascii 100),
    origin-station: (string-ascii 60),
    destination-station: (string-ascii 60),
    total-distance: uint,
    estimated-duration: uint,
    vehicle-type: (string-ascii 30),
    is-active: bool,
    creation-time: uint
  }
)

(define-map route-pricing
  { route-id: uint }
  {
    base-fare: uint,
    distance-rate: uint,
    senior-discount: uint,
    student-discount: uint
  }
)

(define-map operator-metrics
  { operator-id: uint }
  {
    total-routes: uint,
    active-routes: uint,
    on-time-performance: uint,
    customer-satisfaction: uint
  }
)

;; Private Functions

(define-private (update-operator-metrics (operator-id uint))
  (let (
    (current-metrics (default-to
      { total-routes: u0, active-routes: u0, on-time-performance: u100, customer-satisfaction: u80 }
      (map-get? operator-metrics { operator-id: operator-id })
    ))
  )
    (map-set operator-metrics { operator-id: operator-id }
      (merge current-metrics { total-routes: (+ (get total-routes current-metrics) u1) })
    )
  )
)

;; Public Functions

(define-public (create-detailed-route
  (operator-id uint)
  (route-name (string-ascii 100))
  (origin (string-ascii 60))
  (destination (string-ascii 60))
  (distance uint)
  (duration uint)
  (vehicle-type (string-ascii 30))
)
  (let (
    (route-id (var-get next-route-id))
  )
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (> distance u0) ERR-INVALID-PRICING)
    
    (map-set route-details { route-id: route-id }
      {
        operator-id: operator-id,
        route-name: route-name,
        origin-station: origin,
        destination-station: destination,
        total-distance: distance,
        estimated-duration: duration,
        vehicle-type: vehicle-type,
        is-active: true,
        creation-time: u0
      }
    )
    
    (var-set next-route-id (+ route-id u1))
    (update-operator-metrics operator-id)
    
    (ok route-id)
  )
)

(define-public (set-route-pricing
  (route-id uint)
  (base-fare uint)
  (distance-rate uint)
  (senior-discount uint)
  (student-discount uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? route-details { route-id: route-id })) ERR-ROUTE-NOT-FOUND)
    (asserts! (> base-fare u0) ERR-INVALID-PRICING)
    
    (map-set route-pricing { route-id: route-id }
      {
        base-fare: base-fare,
        distance-rate: distance-rate,
        senior-discount: senior-discount,
        student-discount: student-discount
      }
    )
    
    (ok true)
  )
)

(define-public (update-route-status (route-id uint) (is-active bool))
  (match (map-get? route-details { route-id: route-id })
    route-data 
      (begin
        (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
        (map-set route-details { route-id: route-id }
          (merge route-data { is-active: is-active })
        )
        (ok true)
      )
    ERR-ROUTE-NOT-FOUND
  )
)

;; Read-only functions

(define-read-only (get-route-details (route-id uint))
  (map-get? route-details { route-id: route-id })
)

(define-read-only (get-route-pricing (route-id uint))
  (map-get? route-pricing { route-id: route-id })
)

(define-read-only (get-operator-metrics (operator-id uint))
  (map-get? operator-metrics { operator-id: operator-id })
)

(define-read-only (get-next-route-id)
  (var-get next-route-id)
)

(define-read-only (is-route-active (route-id uint))
  (match (map-get? route-details { route-id: route-id })
    route-data (get is-active route-data)
    false
  )
)