(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_VOUCHER_NOT_FOUND (err u101))
(define-constant ERR_VOUCHER_EXPIRED (err u102))
(define-constant ERR_VOUCHER_ALREADY_REDEEMED (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_ATTENDANCE_NOT_VERIFIED (err u105))
(define-constant ERR_INVALID_SCHOOL (err u106))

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
