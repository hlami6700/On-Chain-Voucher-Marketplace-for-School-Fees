(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_VOUCHER_NOT_FOUND (err u101))
(define-constant ERR_VOUCHER_EXPIRED (err u102))
(define-constant ERR_VOUCHER_ALREADY_REDEEMED (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_ATTENDANCE_NOT_VERIFIED (err u105))
(define-constant ERR_INVALID_SCHOOL (err u106))

(define-constant ERR_POOL_NOT_FOUND (err u107))
(define-constant ERR_POOL_ALREADY_ACTIVATED (err u108))
(define-constant ERR_POOL_NOT_FILLED (err u109))
(define-constant ERR_POOL_DEADLINE_PASSED (err u110))
(define-constant ERR_NO_CONTRIBUTION_FOUND (err u111))

(define-constant ERR_VOUCHER_NOT_EXPIRED (err u112))
(define-constant ERR_ALREADY_REFUNDED (err u113))

(define-data-var scholarship-fund-balance uint u0)

(define-data-var next-pool-id uint u1)

(define-data-var next-voucher-id uint u1)
(define-data-var total-vouchers-created uint u0)
(define-data-var total-vouchers-redeemed uint u0)

(define-map vouchers
    { voucher-id: uint }
    {
        sponsor: principal,
        student: principal,
        school: principal,
        amount: uint,
        expiry-block: uint,
        redeemed: bool,
        attendance-verified: bool,
        created-at: uint
    }
)

(define-map schools
    { school: principal }
    {
        name: (string-ascii 100),
        verified: bool,
        total-vouchers: uint
    }
)

(define-map student-attendance
    { student: principal, school: principal }
    {
        verified: bool,
        verification-block: uint,
        verifier: principal
    }
)

(define-map sponsor-stats
    { sponsor: principal }
    {
        total-sponsored: uint,
        total-amount: uint,
        vouchers-redeemed: uint
    }
)

(define-public (register-school (name (string-ascii 100)))
    (let ((school tx-sender))
        (map-set schools { school: school }
            {
                name: name,
                verified: true,
                total-vouchers: u0
            }
        )
        (ok school)
    )
)

(define-public (create-voucher (student principal) (school principal) (amount uint) (duration-blocks uint))
    (let ((voucher-id (var-get next-voucher-id))
          (sponsor tx-sender)
          (expiry-block (+ stacks-block-height duration-blocks)))
        (asserts! (is-some (map-get? schools { school: school })) ERR_INVALID_SCHOOL)
        (asserts! (>= (stx-get-balance sponsor) amount) ERR_INSUFFICIENT_FUNDS)
        (try! (stx-transfer? amount sponsor (as-contract tx-sender)))
        (map-set vouchers { voucher-id: voucher-id }
            {
                sponsor: sponsor,
                student: student,
                school: school,
                amount: amount,
                expiry-block: expiry-block,
                redeemed: false,
                attendance-verified: false,
                created-at: stacks-block-height
            }
        )
        (var-set next-voucher-id (+ voucher-id u1))
        (var-set total-vouchers-created (+ (var-get total-vouchers-created) u1))
        (match (map-get? sponsor-stats { sponsor: sponsor })
            existing-stats (map-set sponsor-stats { sponsor: sponsor }
                {
                    total-sponsored: (+ (get total-sponsored existing-stats) u1),
                    total-amount: (+ (get total-amount existing-stats) amount),
                    vouchers-redeemed: (get vouchers-redeemed existing-stats)
                }
            )
            (map-set sponsor-stats { sponsor: sponsor }
                {
                    total-sponsored: u1,
                    total-amount: amount,
                    vouchers-redeemed: u0
                }
            )
        )
        (match (map-get? schools { school: school })
            school-data (map-set schools { school: school }
                (merge school-data { total-vouchers: (+ (get total-vouchers school-data) u1) })
            )
            false
        )
        (ok voucher-id)
    )
)

(define-public (verify-attendance (student principal) (school principal))
    (let ((verifier tx-sender))
        (asserts! (is-eq verifier school) ERR_NOT_AUTHORIZED)
        (map-set student-attendance { student: student, school: school }
            {
                verified: true,
                verification-block: stacks-block-height,
                verifier: verifier
            }
        )
        (ok true)
    )
)

(define-public (redeem-voucher (voucher-id uint))
    (let ((voucher (unwrap! (map-get? vouchers { voucher-id: voucher-id }) ERR_VOUCHER_NOT_FOUND))
          (redeemer tx-sender))
        (asserts! (is-eq redeemer (get student voucher)) ERR_NOT_AUTHORIZED)
        (asserts! (< stacks-block-height (get expiry-block voucher)) ERR_VOUCHER_EXPIRED)
        (asserts! (not (get redeemed voucher)) ERR_VOUCHER_ALREADY_REDEEMED)
        (let ((attendance (map-get? student-attendance 
                { student: (get student voucher), school: (get school voucher) })))
            (asserts! (and (is-some attendance) 
                          (get verified (unwrap-panic attendance))) ERR_ATTENDANCE_NOT_VERIFIED)
            (try! (as-contract (stx-transfer? (get amount voucher) tx-sender (get school voucher))))
            (map-set vouchers { voucher-id: voucher-id }
                (merge voucher { redeemed: true, attendance-verified: true })
            )
            (var-set total-vouchers-redeemed (+ (var-get total-vouchers-redeemed) u1))
            (match (map-get? sponsor-stats { sponsor: (get sponsor voucher) })
                existing-stats (map-set sponsor-stats { sponsor: (get sponsor voucher) }
                    (merge existing-stats { vouchers-redeemed: (+ (get vouchers-redeemed existing-stats) u1) })
                )
                false
            )
            (ok (get amount voucher))
        )
    )
)

(define-read-only (get-voucher (voucher-id uint))
    (map-get? vouchers { voucher-id: voucher-id })
)

(define-read-only (get-school-info (school principal))
    (map-get? schools { school: school })
)

(define-read-only (get-attendance-status (student principal) (school principal))
    (map-get? student-attendance { student: student, school: school })
)

(define-read-only (get-sponsor-stats (sponsor principal))
    (map-get? sponsor-stats { sponsor: sponsor })
)

(define-read-only (get-contract-stats)
    {
        total-vouchers-created: (var-get total-vouchers-created),
        total-vouchers-redeemed: (var-get total-vouchers-redeemed),
        next-voucher-id: (var-get next-voucher-id)
    }
)

(define-read-only (is-voucher-redeemable (voucher-id uint))
    (match (map-get? vouchers { voucher-id: voucher-id })
        voucher (let ((attendance (map-get? student-attendance 
                    { student: (get student voucher), school: (get school voucher) })))
                    (and (< stacks-block-height (get expiry-block voucher))
                         (not (get redeemed voucher))
                         (is-some attendance)
                         (get verified (unwrap-panic attendance))))
        false
    )
)


(define-map voucher-pools
    { pool-id: uint }
    {
        student: principal,
        school: principal,
        goal-amount: uint,
        current-amount: uint,
        deadline-block: uint,
        activated: bool,
        voucher-id: (optional uint),
        creator: principal
    }
)

(define-map pool-contributions
    { pool-id: uint, contributor: principal }
    { amount: uint }
)

(define-public (create-voucher-pool (student principal) (school principal) (goal-amount uint) (deadline-blocks uint))
    (let ((pool-id (var-get next-pool-id))
          (deadline-block (+ stacks-block-height deadline-blocks)))
        (asserts! (is-some (map-get? schools { school: school })) ERR_INVALID_SCHOOL)
        (map-set voucher-pools { pool-id: pool-id }
            {
                student: student,
                school: school,
                goal-amount: goal-amount,
                current-amount: u0,
                deadline-block: deadline-block,
                activated: false,
                voucher-id: none,
                creator: tx-sender
            }
        )
        (var-set next-pool-id (+ pool-id u1))
        (ok pool-id)
    )
)

(define-public (contribute-to-pool (pool-id uint) (contribution-amount uint))
    (let ((pool (unwrap! (map-get? voucher-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
          (contributor tx-sender))
        (asserts! (< stacks-block-height (get deadline-block pool)) ERR_POOL_DEADLINE_PASSED)
        (asserts! (not (get activated pool)) ERR_POOL_ALREADY_ACTIVATED)
        (asserts! (>= (stx-get-balance contributor) contribution-amount) ERR_INSUFFICIENT_FUNDS)
        (try! (stx-transfer? contribution-amount contributor (as-contract tx-sender)))
        (let ((new-total (+ (get current-amount pool) contribution-amount))
              (existing-contribution (default-to { amount: u0 } 
                  (map-get? pool-contributions { pool-id: pool-id, contributor: contributor }))))
            (map-set pool-contributions { pool-id: pool-id, contributor: contributor }
                { amount: (+ (get amount existing-contribution) contribution-amount) }
            )
            (map-set voucher-pools { pool-id: pool-id }
                (merge pool { current-amount: new-total })
            )
            (ok new-total)
        )
    )
)

(define-public (activate-pool (pool-id uint) (duration-blocks uint))
    (let ((pool (unwrap! (map-get? voucher-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND)))
        (asserts! (>= (get current-amount pool) (get goal-amount pool)) ERR_POOL_NOT_FILLED)
        (asserts! (not (get activated pool)) ERR_POOL_ALREADY_ACTIVATED)
        (asserts! (< stacks-block-height (get deadline-block pool)) ERR_POOL_DEADLINE_PASSED)
        (let ((voucher-id (var-get next-voucher-id))
              (expiry-block (+ stacks-block-height duration-blocks)))
            (map-set vouchers { voucher-id: voucher-id }
                {
                    sponsor: (get creator pool),
                    student: (get student pool),
                    school: (get school pool),
                    amount: (get goal-amount pool),
                    expiry-block: expiry-block,
                    redeemed: false,
                    attendance-verified: false,
                    created-at: stacks-block-height
                }
            )
            (var-set next-voucher-id (+ voucher-id u1))
            (var-set total-vouchers-created (+ (var-get total-vouchers-created) u1))
            (map-set voucher-pools { pool-id: pool-id }
                (merge pool { activated: true, voucher-id: (some voucher-id) })
            )
            (ok voucher-id)
        )
    )
)

(define-read-only (get-pool-info (pool-id uint))
    (map-get? voucher-pools { pool-id: pool-id })
)

(define-read-only (get-pool-contribution (pool-id uint) (contributor principal))
    (map-get? pool-contributions { pool-id: pool-id, contributor: contributor })
)

(define-map voucher-refunds
    { voucher-id: uint }
    { refunded: bool, refund-block: uint, beneficiary: principal }
)

(define-public (claim-expired-voucher (voucher-id uint))
    (let ((voucher (unwrap! (map-get? vouchers { voucher-id: voucher-id }) ERR_VOUCHER_NOT_FOUND))
          (claimer tx-sender))
        (asserts! (is-eq claimer (get sponsor voucher)) ERR_NOT_AUTHORIZED)
        (asserts! (>= stacks-block-height (get expiry-block voucher)) ERR_VOUCHER_NOT_EXPIRED)
        (asserts! (not (get redeemed voucher)) ERR_VOUCHER_ALREADY_REDEEMED)
        (asserts! (is-none (map-get? voucher-refunds { voucher-id: voucher-id })) ERR_ALREADY_REFUNDED)
        (try! (as-contract (stx-transfer? (get amount voucher) tx-sender claimer)))
        (map-set voucher-refunds { voucher-id: voucher-id }
            { refunded: true, refund-block: stacks-block-height, beneficiary: claimer }
        )
        (ok (get amount voucher))
    )
)

(define-public (donate-expired-voucher (voucher-id uint))
    (let ((voucher (unwrap! (map-get? vouchers { voucher-id: voucher-id }) ERR_VOUCHER_NOT_FOUND))
          (donor tx-sender))
        (asserts! (is-eq donor (get sponsor voucher)) ERR_NOT_AUTHORIZED)
        (asserts! (>= stacks-block-height (get expiry-block voucher)) ERR_VOUCHER_NOT_EXPIRED)
        (asserts! (not (get redeemed voucher)) ERR_VOUCHER_ALREADY_REDEEMED)
        (asserts! (is-none (map-get? voucher-refunds { voucher-id: voucher-id })) ERR_ALREADY_REFUNDED)
        (let ((donation-amount (get amount voucher)))
            (var-set scholarship-fund-balance (+ (var-get scholarship-fund-balance) donation-amount))
            (map-set voucher-refunds { voucher-id: voucher-id }
                { refunded: true, refund-block: stacks-block-height, beneficiary: (as-contract tx-sender) }
            )
            (ok donation-amount)
        )
    )
)

(define-public (withdraw-scholarship-funds (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (<= amount (var-get scholarship-fund-balance)) ERR_INSUFFICIENT_FUNDS)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set scholarship-fund-balance (- (var-get scholarship-fund-balance) amount))
        (ok amount)
    )
)

(define-read-only (get-scholarship-fund-balance)
    (var-get scholarship-fund-balance)
)

(define-read-only (get-refund-status (voucher-id uint))
    (map-get? voucher-refunds { voucher-id: voucher-id })
)

(define-read-only (can-claim-refund (voucher-id uint))
    (match (map-get? vouchers { voucher-id: voucher-id })
        voucher (and (>= stacks-block-height (get expiry-block voucher))
                     (not (get redeemed voucher))
                     (is-none (map-get? voucher-refunds { voucher-id: voucher-id })))
        false
    )
)