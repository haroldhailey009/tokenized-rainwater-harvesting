;; Community Rewards System
;; A decentralized reward system for rainwater harvesting community participation

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_USER_NOT_FOUND (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_REWARD_LEVEL_NOT_FOUND (err u104))
(define-constant ERR_ALREADY_CLAIMED (err u105))
(define-constant ERR_INVALID_STREAK (err u106))

;; Data Variables
(define-data-var total-rewards-distributed uint u0)
(define-data-var reward-multiplier uint u100) ;; Base multiplier (1.0x = 100)
(define-data-var min-activity-threshold uint u5)

;; Data Maps
(define-map user-profiles
  principal
  {
    total-points: uint,
    activity-streak: uint,
    last-activity: uint,
    reward-tier: uint,
    total-claimed: uint,
    registration-block: uint,
  }
)

(define-map user-balances
  principal
  {
    available-rewards: uint,
    locked-rewards: uint,
  }
)

(define-map reward-tiers
  uint
  {
    name: (string-ascii 32),
    min-points: uint,
    multiplier: uint,
    bonus-percentage: uint,
  }
)

(define-map daily-activities
  {
    user: principal,
    day: uint,
  }
  {
    water-collection: uint,
    community-participation: uint,
    data-reporting: uint,
    points-earned: uint,
    claimed: bool,
  }
)

(define-map leaderboard-entries
  uint ;; rank
  {
    user: principal,
    points: uint,
    updated-at: uint,
  }
)

;; Initialize reward tiers
(map-set reward-tiers u1 {
  name: "Bronze Collector",
  min-points: u0,
  multiplier: u100,
  bonus-percentage: u0,
})
(map-set reward-tiers u2 {
  name: "Silver Harvester",
  min-points: u100,
  multiplier: u110,
  bonus-percentage: u5,
})
(map-set reward-tiers u3 {
  name: "Gold Conservator",
  min-points: u500,
  multiplier: u125,
  bonus-percentage: u10,
})
(map-set reward-tiers u4 {
  name: "Platinum Guardian",
  min-points: u1000,
  multiplier: u150,
  bonus-percentage: u20,
})
(map-set reward-tiers u5 {
  name: "Diamond Steward",
  min-points: u2500,
  multiplier: u200,
  bonus-percentage: u35,
})

;; Helper Functions
(define-private (get-current-day)
  (/ block-height u144)
  ;; Approximately 1 day = 144 blocks
)

(define-private (calculate-base-points
    (water-amount uint)
    (participation-score uint)
    (reporting-accuracy uint)
  )
  (+ (/ (* water-amount u10) u1000) ;; 10 points per 1000L collected
    (* participation-score u2) ;; 2 points per participation unit
    (* reporting-accuracy u5) ;; 5 points per accuracy unit
  )
)

(define-private (get-user-tier (points uint))
  (if (>= points u2500)
    u5
    (if (>= points u1000)
      u4
      (if (>= points u500)
        u3
        (if (>= points u100)
          u2
          u1
        )
      )
    )
  )
)

(define-private (apply-streak-bonus
    (base-points uint)
    (streak uint)
  )
  (let ((streak-bonus (if (>= streak u30)
      u50
      (if (>= streak u14)
        u25
        (if (>= streak u7)
          u10
          u0
        )
      )
    )))
    (+ base-points (/ (* base-points streak-bonus) u100))
  )
)

;; Public Functions

;; Register a new user in the rewards system
(define-public (register-user)
  (let ((user tx-sender))
    (if (is-none (map-get? user-profiles user))
      (begin
        (map-set user-profiles user {
          total-points: u0,
          activity-streak: u0,
          last-activity: u0,
          reward-tier: u1,
          total-claimed: u0,
          registration-block: block-height,
        })
        (map-set user-balances user {
          available-rewards: u0,
          locked-rewards: u0,
        })
        (ok "User registered successfully")
      )
      (ok "User already registered")
    )
  )
)

;; Record daily activity and award points
(define-public (record-activity
    (water-collected uint)
    (participation-score uint)
    (reporting-accuracy uint)
  )
  (let (
      (user tx-sender)
      (current-day (get-current-day))
      (existing-activity (map-get? daily-activities {
        user: user,
        day: current-day,
      }))
      (user-profile (unwrap! (map-get? user-profiles user) ERR_USER_NOT_FOUND))
    )
    (if (is-some existing-activity)
      ERR_ALREADY_CLAIMED
      (let (
          (base-points (calculate-base-points water-collected participation-score
            reporting-accuracy
          ))
          (current-streak (get activity-streak user-profile))
          (new-streak (if (is-eq (+ (get last-activity user-profile) u1) current-day)
            (+ current-streak u1)
            u1
          ))
          (final-points (apply-streak-bonus base-points new-streak))
          (new-total-points (+ (get total-points user-profile) final-points))
          (new-tier (get-user-tier new-total-points))
          (tier-info (unwrap! (map-get? reward-tiers new-tier) ERR_REWARD_LEVEL_NOT_FOUND))
          (reward-amount (/ (* final-points (get multiplier tier-info)) u100))
          (user-balance (default-to {
            available-rewards: u0,
            locked-rewards: u0,
          }
            (map-get? user-balances user)
          ))
        )
        ;; Record daily activity
        (map-set daily-activities {
          user: user,
          day: current-day,
        } {
          water-collection: water-collected,
          community-participation: participation-score,
          data-reporting: reporting-accuracy,
          points-earned: final-points,
          claimed: false,
        })

        ;; Update user profile
        (map-set user-profiles user
          (merge user-profile {
            total-points: new-total-points,
            activity-streak: new-streak,
            last-activity: current-day,
            reward-tier: new-tier,
          })
        )

        ;; Update user balance
        (map-set user-balances user
          (merge user-balance { available-rewards: (+ (get available-rewards user-balance) reward-amount) })
        )

        ;; Update total rewards distributed
        (var-set total-rewards-distributed
          (+ (var-get total-rewards-distributed) reward-amount)
        )

        (ok {
          points-earned: final-points,
          reward-amount: reward-amount,
          new-tier: new-tier,
        })
      )
    )
  )
)

;; Claim available rewards
(define-public (claim-rewards)
  (let (
      (user tx-sender)
      (user-balance (unwrap! (map-get? user-balances user) ERR_USER_NOT_FOUND))
      (available-amount (get available-rewards user-balance))
    )
    (if (> available-amount u0)
      (begin
        ;; Update user balance
        (map-set user-balances user
          (merge user-balance { available-rewards: u0 })
        )

        ;; Update user profile
        (let ((user-profile (unwrap! (map-get? user-profiles user) ERR_USER_NOT_FOUND)))
          (map-set user-profiles user
            (merge user-profile { total-claimed: (+ (get total-claimed user-profile) available-amount) })
          )
        )

        (ok available-amount)
      )
      ERR_INSUFFICIENT_BALANCE
    )
  )
)

;; Transfer rewards between users (for gifting or trading)
(define-public (transfer-rewards
    (recipient principal)
    (amount uint)
  )
  (let (
      (sender tx-sender)
      (sender-balance (unwrap! (map-get? user-balances sender) ERR_USER_NOT_FOUND))
      (recipient-balance (default-to {
        available-rewards: u0,
        locked-rewards: u0,
      }
        (map-get? user-balances recipient)
      ))
      (sender-available (get available-rewards sender-balance))
    )
    (if (and (> amount u0) (<= amount sender-available))
      (begin
        ;; Update sender balance
        (map-set user-balances sender
          (merge sender-balance { available-rewards: (- sender-available amount) })
        )

        ;; Update recipient balance
        (map-set user-balances recipient
          (merge recipient-balance { available-rewards: (+ (get available-rewards recipient-balance) amount) })
        )

        ;; Ensure recipient is registered
        (if (is-none (map-get? user-profiles recipient))
          (map-set user-profiles recipient {
            total-points: u0,
            activity-streak: u0,
            last-activity: u0,
            reward-tier: u1,
            total-claimed: u0,
            registration-block: block-height,
          })
          true
        )

        (ok "Transfer successful")
      )
      (if (<= amount u0)
        ERR_INVALID_AMOUNT
        ERR_INSUFFICIENT_BALANCE
      )
    )
  )
)

;; Admin function to update reward multiplier
(define-public (update-reward-multiplier (new-multiplier uint))
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set reward-multiplier new-multiplier)
      (ok "Multiplier updated")
    )
    ERR_UNAUTHORIZED
  )
)

;; Read-only functions

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-user-balance (user principal))
  (map-get? user-balances user)
)

(define-read-only (get-user-activity
    (user principal)
    (day uint)
  )
  (map-get? daily-activities {
    user: user,
    day: day,
  })
)

(define-read-only (get-reward-tier (tier uint))
  (map-get? reward-tiers tier)
)

(define-read-only (get-total-rewards-distributed)
  (var-get total-rewards-distributed)
)

(define-read-only (get-current-reward-multiplier)
  (var-get reward-multiplier)
)

(define-read-only (calculate-potential-rewards
    (water uint)
    (participation uint)
    (accuracy uint)
  )
  (let (
      (base-points (calculate-base-points water participation accuracy))
      (multiplier (var-get reward-multiplier))
    )
    (/ (* base-points multiplier) u100)
  )
)

(define-read-only (get-user-rank (user principal))
  (match (get-user-profile user)
    profile (get total-points profile)
    u0
  )
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (let (
      (profile (map-get? user-profiles user))
      (balance (map-get? user-balances user))
    )
    (match profile
      user-data (some {
        profile: user-data,
        balance: balance,
        current-day: (get-current-day),
        days-since-registration: (- block-height (get registration-block user-data)),
      })
      none
    )
  )
)
