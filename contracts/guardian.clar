(define-constant ERR_UNAUTHORIZED u100)
(define-constant ERR_ALREADY_ADMIN u101)
(define-constant ERR_NOT_ADMIN u102)

(define-data-var paused bool false)
(define-map admins
  { who: principal }
  { enabled: bool }
)
(define-data-var admin-count uint u0)

(define-read-only (is-paused)
  (var-get paused)
)

(define-read-only (has-admin (p principal))
  (default-to false (get enabled (map-get? admins { who: p })))
)

(define-public (bootstrap)
  (begin
    (asserts! (is-eq (var-get admin-count) u0) (err ERR_UNAUTHORIZED))
    (map-set admins { who: tx-sender } { enabled: true })
    (var-set admin-count u1)
    (ok true)
  )
)

(define-public (grant-admin (p principal))
  (begin
    (asserts!
      (default-to false (get enabled (map-get? admins { who: tx-sender })))
      (err ERR_UNAUTHORIZED)
    )
    (if (default-to false (get enabled (map-get? admins { who: p })))
      (err ERR_ALREADY_ADMIN)
      (begin
        (map-set admins { who: p } { enabled: true })
        (var-set admin-count (+ (var-get admin-count) u1))
        (ok true)
      )
    )
  )
)

(define-public (revoke-admin (p principal))
  (begin
    (asserts!
      (default-to false (get enabled (map-get? admins { who: tx-sender })))
      (err ERR_UNAUTHORIZED)
    )
    (if (default-to false (get enabled (map-get? admins { who: p })))
      (begin
        (map-delete admins { who: p })
        (var-set admin-count (- (var-get admin-count) u1))
        (ok true)
      )
      (err ERR_NOT_ADMIN)
    )
  )
)

(define-public (set-paused (p bool))
  (begin
    (asserts!
      (default-to false (get enabled (map-get? admins { who: tx-sender })))
      (err ERR_UNAUTHORIZED)
    )
    (var-set paused p)
    (ok true)
  )
)
