;; loyalty-rewards
;; Advanced loyalty and rewards system for public transport users
;; Manages user tiers, reward redemption, and promotional campaigns

;; Constants
(define-constant CONTRACT-ADMIN tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-INSUFFICIENT-POINTS (err u301))
(define-constant ERR-REWARD-NOT-FOUND (err u302))
(define-constant ERR-REWARD-UNAVAILABLE (err u303))
(define-constant ERR-CAMPAIGN-EXPIRED (err u304))
(define-constant ERR-INVALID-TIER (err u305))
(define-constant ERR-ALREADY-REDEEMED (err u306))

;; Loyalty tiers
(define-constant TIER-BRONZE u1)
(define-constant TIER-SILVER u2)
(define-constant TIER-GOLD u3)
(define-constant TIER-PLATINUM u4)

;; Points required for each tier
(define-constant BRONZE-THRESHOLD u0)
(define-constant SILVER-THRESHOLD u1000)
(define-constant GOLD-THRESHOLD u5000)
(define-constant PLATINUM-THRESHOLD u15000)

;; Data Variables
(define-data-var next-reward-id uint u1)
(define-data-var next-campaign-id uint u1)
(define-data-var points-to-stx-rate uint u100) ;; 100 points = 1 STX

;; Data Maps
(define-map user-loyalty-profile
  { user: principal }
  {
    total-lifetime-points: uint,
    current-points: uint,
    tier: uint,
    tier-upgrade-time: uint,
    referrals-made: uint,
    special-badges: (list 10 (string-ascii 50)),
  }
)

(define-map reward-catalog
  { reward-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 200),
    points-cost: uint,
    stx-value: uint,
    category: (string-ascii 50), ;; "discount", "freeride", "cashback", "merchandise"
    min-tier-required: uint,
    quantity-available: uint,
    is-active: bool,
    expiry-block: uint,
  }
)

(define-map promotional-campaigns
  { campaign-id: uint }
  {
    name: (string-ascii 100),
    bonus-multiplier: uint, ;; 200 = 2x points
    target-tier: uint,
    start-block: uint,
    end-block: uint,
    max-participants: uint,
    current-participants: uint,
    is-active: bool,
  }
)

(define-map user-redemptions
  {
    user: principal,
    reward-id: uint,
  }
  {
    redemption-time: uint,
    quantity-redeemed: uint,
    status: (string-ascii 20), ;; "pending", "completed", "expired"
  }
)

(define-map tier-benefits
  { tier: uint }
  {
    points-multiplier: uint, ;; 150 = 1.5x points on purchases
    monthly-bonus-points: uint,
    discount-percentage: uint, ;; 10 = 10% discount
    priority-booking: bool,
    exclusive-rewards-access: bool,
  }
)

(define-map referral-rewards
  {
    referrer: principal,
    referred: principal,
  }
  {
    reward-points: uint,
    bonus-tier: uint,
    redemption-time: uint,
    is-claimed: bool,
  }
)

;; Private Functions

(define-private (calculate-user-tier (total-points uint))
  (if (>= total-points PLATINUM-THRESHOLD)
    TIER-PLATINUM
    (if (>= total-points GOLD-THRESHOLD)
      TIER-GOLD
      (if (>= total-points SILVER-THRESHOLD)
        TIER-SILVER
        TIER-BRONZE
      )
    )
  )
)

(define-private (apply-tier-multiplier
    (base-points uint)
    (tier uint)
  )
  (let ((tier-data (map-get? tier-benefits { tier: tier })))
    (match tier-data
      benefits (/ (* base-points (get points-multiplier benefits)) u100)
      base-points
    )
  )
)

(define-private (validate-reward-eligibility
    (user principal)
    (reward-id uint)
  )
  (let (
      (user-profile (map-get? user-loyalty-profile { user: user }))
      (reward-data (map-get? reward-catalog { reward-id: reward-id }))
    )
    (match user-profile
      profile (match reward-data
        reward (let (
            (user-tier (get tier profile))
            (required-tier (get min-tier-required reward))
            (user-points (get current-points profile))
            (required-points (get points-cost reward))
          )
          (and
            (>= user-tier required-tier)
            (>= user-points required-points)
            (get is-active reward)
            (> (get quantity-available reward) u0)
          )
        )
        false
      )
      false
    )
  )
)

;; Public Functions

;; Initialize tier benefits (called once by admin)
(define-public (initialize-tier-benefits)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)

    ;; Bronze tier
    (map-set tier-benefits { tier: TIER-BRONZE } {
      points-multiplier: u100,
      monthly-bonus-points: u50,
      discount-percentage: u0,
      priority-booking: false,
      exclusive-rewards-access: false,
    })

    ;; Silver tier  
    (map-set tier-benefits { tier: TIER-SILVER } {
      points-multiplier: u120,
      monthly-bonus-points: u100,
      discount-percentage: u5,
      priority-booking: false,
      exclusive-rewards-access: false,
    })

    ;; Gold tier
    (map-set tier-benefits { tier: TIER-GOLD } {
      points-multiplier: u150,
      monthly-bonus-points: u200,
      discount-percentage: u10,
      priority-booking: true,
      exclusive-rewards-access: true,
    })

    ;; Platinum tier
    (map-set tier-benefits { tier: TIER-PLATINUM } {
      points-multiplier: u200,
      monthly-bonus-points: u500,
      discount-percentage: u15,
      priority-booking: true,
      exclusive-rewards-access: true,
    })

    (ok true)
  )
)

;; Award points to user (can be called by transport-ticketing contract)
(define-public (award-points
    (user principal)
    (base-points uint)
  )
  (let (
      (current-profile (default-to {
        total-lifetime-points: u0,
        current-points: u0,
        tier: TIER-BRONZE,
        tier-upgrade-time: u0,
        referrals-made: u0,
        special-badges: (list),
      }
        (map-get? user-loyalty-profile { user: user })
      ))
      (current-tier (get tier current-profile))
      (multiplied-points (apply-tier-multiplier base-points current-tier))
      (new-lifetime-total (+ (get total-lifetime-points current-profile) multiplied-points))
      (new-current-points (+ (get current-points current-profile) multiplied-points))
      (new-tier (calculate-user-tier new-lifetime-total))
    )
    (map-set user-loyalty-profile { user: user }
      (merge current-profile {
        total-lifetime-points: new-lifetime-total,
        current-points: new-current-points,
        tier: new-tier,
        tier-upgrade-time: (if (> new-tier current-tier)
          stacks-block-height
          (get tier-upgrade-time current-profile)
        ),
      })
    )
    (ok multiplied-points)
  )
)

;; Add reward to catalog
(define-public (add-reward
    (name (string-ascii 100))
    (description (string-ascii 200))
    (points-cost uint)
    (stx-value uint)
    (category (string-ascii 50))
    (min-tier uint)
    (quantity uint)
    (expiry-blocks uint)
  )
  (let (
      (reward-id (var-get next-reward-id))
      (expiry-block (+ stacks-block-height expiry-blocks))
    )
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= min-tier TIER-BRONZE) (<= min-tier TIER-PLATINUM))
      ERR-INVALID-TIER
    )

    (map-set reward-catalog { reward-id: reward-id } {
      name: name,
      description: description,
      points-cost: points-cost,
      stx-value: stx-value,
      category: category,
      min-tier-required: min-tier,
      quantity-available: quantity,
      is-active: true,
      expiry-block: expiry-block,
    })

    (var-set next-reward-id (+ reward-id u1))
    (ok reward-id)
  )
)

;; Redeem reward with points
(define-public (redeem-reward
    (reward-id uint)
    (quantity uint)
  )
  (let (
      (reward-data (unwrap! (map-get? reward-catalog { reward-id: reward-id })
        ERR-REWARD-NOT-FOUND
      ))
      (user-profile (unwrap! (map-get? user-loyalty-profile { user: tx-sender })
        ERR-INSUFFICIENT-POINTS
      ))
      (total-cost (* (get points-cost reward-data) quantity))
      (existing-redemption (map-get? user-redemptions {
        user: tx-sender,
        reward-id: reward-id,
      }))
    )
    (asserts! (is-none existing-redemption) ERR-ALREADY-REDEEMED)
    (asserts! (validate-reward-eligibility tx-sender reward-id)
      ERR-REWARD-UNAVAILABLE
    )
    (asserts! (>= (get current-points user-profile) total-cost)
      ERR-INSUFFICIENT-POINTS
    )
    (asserts! (>= (get quantity-available reward-data) quantity)
      ERR-REWARD-UNAVAILABLE
    )
    (asserts! (> (get expiry-block reward-data) stacks-block-height)
      ERR-CAMPAIGN-EXPIRED
    )

    ;; Deduct points from user
    (map-set user-loyalty-profile { user: tx-sender }
      (merge user-profile { current-points: (- (get current-points user-profile) total-cost) })
    )

    ;; Update reward quantity
    (map-set reward-catalog { reward-id: reward-id }
      (merge reward-data { quantity-available: (- (get quantity-available reward-data) quantity) })
    )

    ;; Record redemption
    (map-set user-redemptions {
      user: tx-sender,
      reward-id: reward-id,
    } {
      redemption-time: stacks-block-height,
      quantity-redeemed: quantity,
      status: "completed",
    })

    (ok true)
  )
)

;; Create promotional campaign
(define-public (create-campaign
    (name (string-ascii 100))
    (bonus-multiplier uint)
    (target-tier uint)
    (duration-blocks uint)
    (max-participants uint)
  )
  (let ((campaign-id (var-get next-campaign-id)))
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= target-tier TIER-BRONZE) (<= target-tier TIER-PLATINUM))
      ERR-INVALID-TIER
    )

    (map-set promotional-campaigns { campaign-id: campaign-id } {
      name: name,
      bonus-multiplier: bonus-multiplier,
      target-tier: target-tier,
      start-block: stacks-block-height,
      end-block: (+ stacks-block-height duration-blocks),
      max-participants: max-participants,
      current-participants: u0,
      is-active: true,
    })

    (var-set next-campaign-id (+ campaign-id u1))
    (ok campaign-id)
  )
)

;; Refer a friend and earn points
(define-public (process-referral (referred-user principal))
  (let (
      (referrer-profile (unwrap! (map-get? user-loyalty-profile { user: tx-sender })
        ERR-NOT-AUTHORIZED
      ))
      (referrer-tier (get tier referrer-profile))
      (bonus-points (* referrer-tier u100)) ;; Higher tier = more referral points
      (current-points (get current-points referrer-profile))
      (new-points (+ current-points bonus-points))
      (new-lifetime-total (+ (get total-lifetime-points referrer-profile) bonus-points))
      (new-tier (calculate-user-tier new-lifetime-total))
    )
    (asserts! (not (is-eq tx-sender referred-user)) ERR-NOT-AUTHORIZED)

    ;; Update referrer's profile with bonus points
    (map-set user-loyalty-profile { user: tx-sender }
      (merge referrer-profile {
        current-points: new-points,
        total-lifetime-points: new-lifetime-total,
        tier: new-tier,
        referrals-made: (+ (get referrals-made referrer-profile) u1),
        tier-upgrade-time: (if (> new-tier referrer-tier)
          stacks-block-height
          (get tier-upgrade-time referrer-profile)
        ),
      })
    )

    ;; Create/update new user profile with welcome points
    (let ((new-user-profile (default-to {
        total-lifetime-points: u0,
        current-points: u0,
        tier: TIER-BRONZE,
        tier-upgrade-time: u0,
        referrals-made: u0,
        special-badges: (list),
      }
        (map-get? user-loyalty-profile { user: referred-user })
      )))
      (map-set user-loyalty-profile { user: referred-user }
        (merge new-user-profile {
          current-points: (+ (get current-points new-user-profile) u200),
          total-lifetime-points: (+ (get total-lifetime-points new-user-profile) u200),
          tier: (calculate-user-tier (+ (get total-lifetime-points new-user-profile) u200)),
        })
      )
    )

    ;; Record referral
    (map-set referral-rewards {
      referrer: tx-sender,
      referred: referred-user,
    } {
      reward-points: bonus-points,
      bonus-tier: referrer-tier,
      redemption-time: stacks-block-height,
      is-claimed: true,
    })

    (ok bonus-points)
  )
)

;; Read-only functions

(define-read-only (get-user-profile (user principal))
  (map-get? user-loyalty-profile { user: user })
)

(define-read-only (get-reward-details (reward-id uint))
  (map-get? reward-catalog { reward-id: reward-id })
)

(define-read-only (get-tier-benefits-info (tier uint))
  (map-get? tier-benefits { tier: tier })
)

(define-read-only (get-campaign-info (campaign-id uint))
  (map-get? promotional-campaigns { campaign-id: campaign-id })
)

(define-read-only (get-user-redemption
    (user principal)
    (reward-id uint)
  )
  (map-get? user-redemptions {
    user: user,
    reward-id: reward-id,
  })
)

(define-read-only (calculate-tier-from-points (points uint))
  (calculate-user-tier points)
)

(define-read-only (get-points-to-next-tier (user principal))
  (match (map-get? user-loyalty-profile { user: user })
    profile (let (
        (current-points (get total-lifetime-points profile))
        (current-tier (get tier profile))
      )
      (if (is-eq current-tier TIER-PLATINUM)
        u0 ;; Already at max tier
        (if (is-eq current-tier TIER-GOLD)
          (- PLATINUM-THRESHOLD current-points)
          (if (is-eq current-tier TIER-SILVER)
            (- GOLD-THRESHOLD current-points)
            (- SILVER-THRESHOLD current-points)
          )
        )
      )
    )
    u0
  )
)

(define-read-only (check-reward-eligibility
    (user principal)
    (reward-id uint)
  )
  (validate-reward-eligibility user reward-id)
)
