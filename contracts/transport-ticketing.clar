(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-TICKET-NOT-FOUND (err u102))
(define-constant ERR-TICKET-EXPIRED (err u103))
(define-constant ERR-TICKET-ALREADY-USED (err u104))
(define-constant ERR-INVALID-ROUTE (err u105))
(define-constant ERR-INVALID-OPERATOR (err u106))
(define-constant ERR-TICKET-NOT-TRANSFERABLE (err u107))
(define-constant ERR-REFUND-NOT-ALLOWED (err u108))

(define-data-var next-ticket-id uint u1)
(define-data-var system-fee-rate uint u50)
(define-data-var max-transfer-count uint u3)
(define-data-var ticket-validity-period uint u86400)

(define-map tickets
  { ticket-id: uint }
  {
    owner: principal,
    route-id: uint,
    operator-id: uint,
    price: uint,
    purchase-time: uint,
    expiry-time: uint,
    is-used: bool,
    is-transferable: bool,
    transfer-count: uint,
    metadata: (string-ascii 256),
  }
)

(define-map routes
  { route-id: uint }
  {
    operator-id: uint,
    origin: (string-ascii 50),
    destination: (string-ascii 50),
    base-price: uint,
    is-active: bool,
    route-type: (string-ascii 20),
    distance-km: uint,
  }
)

(define-map operators
  { operator-id: uint }
  {
    name: (string-ascii 100),
    owner: principal,
    is-approved: bool,
    commission-rate: uint,
    total-revenue: uint,
    registration-time: uint,
  }
)

(define-map user-stats
  { user: principal }
  {
    total-tickets: uint,
    total-spent: uint,
    last-purchase: uint,
    loyalty-points: uint,
  }
)

(define-map ticket-validations
  {
    ticket-id: uint,
    validation-count: uint,
  }
  {
    validator: principal,
    validation-time: uint,
    location: (string-ascii 100),
  }
)

(define-map ticket-approvals
  { ticket-id: uint }
  {
    approved: principal,
    active: bool,
  }
)

(define-private (calculate-system-fee (price uint))
  (/ (* price (var-get system-fee-rate)) u10000)
)

(define-private (calculate-operator-commission
    (price uint)
    (commission-rate uint)
  )
  (/ (* price commission-rate) u10000)
)

(define-private (is-ticket-valid (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data (and
      (not (get is-used ticket-data))
      (> (get expiry-time ticket-data) stacks-block-height)
      (is-eq (get owner ticket-data) tx-sender)
    )
    false
  )
)

(define-private (update-user-stats
    (user principal)
    (amount uint)
  )
  (let (
      (current-stats (default-to {
        total-tickets: u0,
        total-spent: u0,
        last-purchase: u0,
        loyalty-points: u0,
      }
        (map-get? user-stats { user: user })
      ))
      (new-loyalty-points (+ (get loyalty-points current-stats) (/ amount u1000)))
    )
    (map-set user-stats { user: user } {
      total-tickets: (+ (get total-tickets current-stats) u1),
      total-spent: (+ (get total-spent current-stats) amount),
      last-purchase: stacks-block-height,
      loyalty-points: new-loyalty-points,
    })
  )
)

(define-private (validate-route-exists (route-id uint))
  (is-some (map-get? routes { route-id: route-id }))
)

(define-private (validate-operator-approved (operator-id uint))
  (match (map-get? operators { operator-id: operator-id })
    operator-data (get is-approved operator-data)
    false
  )
)

(define-private (is-approved-spender
    (ticket-id uint)
    (spender principal)
  )
  (match (map-get? ticket-approvals { ticket-id: ticket-id })
    approval-data (and (get active approval-data) (is-eq (get approved approval-data) spender))
    false
  )
)

(define-private (deactivate-approval (ticket-id uint))
  (match (map-get? ticket-approvals { ticket-id: ticket-id })
    approval-data (begin
      (map-set ticket-approvals { ticket-id: ticket-id }
        (merge approval-data { active: false })
      )
      true
    )
    false
  )
)

;; Public Functions

(define-public (register-operator
    (operator-id uint)
    (name (string-ascii 100))
    (commission-rate uint)
  )
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= commission-rate u2000) ERR-NOT-AUTHORIZED)
    (map-set operators { operator-id: operator-id } {
      name: name,
      owner: tx-sender,
      is-approved: true,
      commission-rate: commission-rate,
      total-revenue: u0,
      registration-time: stacks-block-height,
    })
    (ok operator-id)
  )
)

(define-public (create-route
    (route-id uint)
    (operator-id uint)
    (origin (string-ascii 50))
    (destination (string-ascii 50))
    (base-price uint)
    (route-type (string-ascii 20))
    (distance-km uint)
  )
  (begin
    (asserts! (validate-operator-approved operator-id) ERR-INVALID-OPERATOR)
    (asserts! (> base-price u0) ERR-INSUFFICIENT-FUNDS)
    (map-set routes { route-id: route-id } {
      operator-id: operator-id,
      origin: origin,
      destination: destination,
      base-price: base-price,
      is-active: true,
      route-type: route-type,
      distance-km: distance-km,
    })
    (ok route-id)
  )
)

(define-public (purchase-ticket
    (route-id uint)
    (is-transferable bool)
    (metadata (string-ascii 256))
  )
  (let (
      (route-data (unwrap! (map-get? routes { route-id: route-id }) ERR-INVALID-ROUTE))
      (ticket-price (get base-price route-data))
      (system-fee (calculate-system-fee ticket-price))
      (total-cost (+ ticket-price system-fee))
      (ticket-id (var-get next-ticket-id))
      (expiry-time (+ stacks-block-height (var-get ticket-validity-period)))
    )
    (asserts! (get is-active route-data) ERR-INVALID-ROUTE)
    (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR-INSUFFICIENT-FUNDS)
    (try! (stx-transfer? total-cost tx-sender CONTRACT-OWNER))
    (map-set tickets { ticket-id: ticket-id } {
      owner: tx-sender,
      route-id: route-id,
      operator-id: (get operator-id route-data),
      price: ticket-price,
      purchase-time: stacks-block-height,
      expiry-time: expiry-time,
      is-used: false,
      is-transferable: is-transferable,
      transfer-count: u0,
      metadata: metadata,
    })
    (var-set next-ticket-id (+ ticket-id u1))
    (update-user-stats tx-sender total-cost)
    (ok ticket-id)
  )
)

(define-public (validate-ticket
    (ticket-id uint)
    (location (string-ascii 100))
  )
  (let (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) ERR-TICKET-NOT-FOUND))
      (validation-count u0)
    )
    (asserts! (is-ticket-valid ticket-id) ERR-TICKET-EXPIRED)
    (asserts! (not (get is-used ticket-data)) ERR-TICKET-ALREADY-USED)
    (map-set ticket-validations {
      ticket-id: ticket-id,
      validation-count: validation-count,
    } {
      validator: tx-sender,
      validation-time: stacks-block-height,
      location: location,
    })
    (map-set tickets { ticket-id: ticket-id }
      (merge ticket-data { is-used: true })
    )
    (ok true)
  )
)

(define-public (approve-ticket
    (ticket-id uint)
    (spender principal)
  )
  (let ((ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) ERR-TICKET-NOT-FOUND)))
    (asserts! (is-eq (get owner ticket-data) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-used ticket-data)) ERR-TICKET-ALREADY-USED)
    (asserts! (> (get expiry-time ticket-data) stacks-block-height)
      ERR-TICKET-EXPIRED
    )
    (asserts! (get is-transferable ticket-data) ERR-TICKET-NOT-TRANSFERABLE)
    (map-set ticket-approvals { ticket-id: ticket-id } {
      approved: spender,
      active: true,
    })
    (ok true)
  )
)

(define-public (revoke-approval (ticket-id uint))
  (let ((ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) ERR-TICKET-NOT-FOUND)))
    (asserts! (is-eq (get owner ticket-data) tx-sender) ERR-NOT-AUTHORIZED)
    (deactivate-approval ticket-id)
    (ok true)
  )
)

(define-public (transfer-ticket
    (ticket-id uint)
    (new-owner principal)
  )
  (let ((ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) ERR-TICKET-NOT-FOUND)))
    (asserts!
      (or (is-eq (get owner ticket-data) tx-sender) (is-approved-spender ticket-id tx-sender))
      ERR-NOT-AUTHORIZED
    )
    (asserts! (get is-transferable ticket-data) ERR-TICKET-NOT-TRANSFERABLE)
    (asserts! (not (get is-used ticket-data)) ERR-TICKET-ALREADY-USED)
    (asserts! (< (get transfer-count ticket-data) (var-get max-transfer-count))
      ERR-TICKET-NOT-TRANSFERABLE
    )
    (asserts! (> (get expiry-time ticket-data) stacks-block-height)
      ERR-TICKET-EXPIRED
    )
    (map-set tickets { ticket-id: ticket-id }
      (merge ticket-data {
        owner: new-owner,
        transfer-count: (+ (get transfer-count ticket-data) u1),
      })
    )
    (deactivate-approval ticket-id)
    (ok true)
  )
)

(define-public (refund-ticket (ticket-id uint))
  (let (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) ERR-TICKET-NOT-FOUND))
      (refund-amount (/ (* (get price ticket-data) u90) u100))
    )
    (asserts! (is-eq (get owner ticket-data) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-used ticket-data)) ERR-TICKET-ALREADY-USED)
    (asserts! (> (get expiry-time ticket-data) stacks-block-height)
      ERR-TICKET-EXPIRED
    )
    (asserts! (< (get transfer-count ticket-data) u1) ERR-REFUND-NOT-ALLOWED)
    (try! (stx-transfer? refund-amount CONTRACT-OWNER tx-sender))
    (map-set tickets { ticket-id: ticket-id }
      (merge ticket-data { is-used: true })
    )
    (ok refund-amount)
  )
)

(define-read-only (get-ticket-info (ticket-id uint))
  (map-get? tickets { ticket-id: ticket-id })
)

(define-read-only (get-route-info (route-id uint))
  (map-get? routes { route-id: route-id })
)

(define-read-only (get-operator-info (operator-id uint))
  (map-get? operators { operator-id: operator-id })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

(define-read-only (get-next-ticket-id)
  (var-get next-ticket-id)
)

(define-read-only (check-ticket-validity (ticket-id uint))
  (is-ticket-valid ticket-id)
)
