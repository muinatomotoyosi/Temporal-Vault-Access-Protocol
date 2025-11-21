;; Temporal Vault Access Protocol Smart Contract
;; A decentralized time-based resource allocation system with reimbursement capabilities

;; Constants
(define-constant protocol-administrator tx-sender)
(define-constant err-administrator-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-engaged (err u102))
(define-constant err-insufficient-payment (err u103))
(define-constant err-allocation-terminated (err u104))
(define-constant err-invalid-timespan (err u105))
(define-constant err-no-reimbursement (err u106))
(define-constant err-transfer-failed (err u107))

;; Data Variables
(define-data-var tariff-per-cycle uint u1000000) ;; 1 STX per cycle in microSTX
(define-data-var minimum-timespan uint u1) ;; Minimum 1 cycle
(define-data-var maximum-timespan uint u24) ;; Maximum 24 cycles
(define-data-var cumulative-proceeds uint u0)
(define-data-var cumulative-allocations uint u0)

;; Data Maps
(define-map vault-allocations
    { accessor: principal }
    {
        chamber-id: uint,
        initiation-time: uint,
        expiration-time: uint,
        remitted-amount: uint,
        is-engaged: bool
    }
)

(define-map vault-chambers
    { chamber-id: uint }
    {
        is-reserved: bool,
        reserved-by: (optional principal)
    }
)

(define-map reimbursement-ledger
    { accessor: principal, allocation-id: uint }
    {
        reimbursement-amount: uint,
        reimbursement-time: uint,
        original-remittance: uint
    }
)

;; Read-only functions
(define-read-only (get-tariff-per-cycle)
    (ok (var-get tariff-per-cycle))
)

(define-read-only (get-allocation (accessor principal))
    (ok (map-get? vault-allocations { accessor: accessor }))
)

(define-read-only (get-chamber-status (chamber-id uint))
    (ok (map-get? vault-chambers { chamber-id: chamber-id }))
)

(define-read-only (get-cumulative-proceeds)
    (ok (var-get cumulative-proceeds))
)

(define-read-only (get-cumulative-allocations)
    (ok (var-get cumulative-allocations))
)

(define-read-only (calculate-expenditure (timespan uint))
    (let ((tariff (var-get tariff-per-cycle)))
        (ok (* tariff timespan))
    )
)

(define-read-only (calculate-reimbursement (accessor principal))
    (let ((allocation (unwrap! (map-get? vault-allocations { accessor: accessor }) err-not-found)))
        (let (
            (present-time block-height)
            (initiation-time (get initiation-time allocation))
            (expiration-time (get expiration-time allocation))
            (remitted-amount (get remitted-amount allocation))
            (is-engaged (get is-engaged allocation))
        )
            (if (and is-engaged (< present-time expiration-time))
                (let (
                    (elapsed-time (- present-time initiation-time))
                    (total-timespan (- expiration-time initiation-time))
                    (remaining-timespan (- expiration-time present-time))
                    (expenditure-per-block (/ remitted-amount total-timespan))
                    (reimbursement-amount (* expenditure-per-block remaining-timespan))
                )
                    (ok reimbursement-amount)
                )
                (ok u0)
            )
        )
    )
)

(define-read-only (get-reimbursement-ledger (accessor principal) (allocation-id uint))
    (ok (map-get? reimbursement-ledger { accessor: accessor, allocation-id: allocation-id }))
)

;; Admin functions
(define-public (set-tariff (new-tariff uint))
    (begin
        (asserts! (is-eq tx-sender protocol-administrator) err-administrator-only)
        (var-set tariff-per-cycle new-tariff)
        (ok true)
    )
)

(define-public (set-timespan-boundaries (minimum uint) (maximum uint))
    (begin
        (asserts! (is-eq tx-sender protocol-administrator) err-administrator-only)
        (asserts! (< minimum maximum) err-invalid-timespan)
        (var-set minimum-timespan minimum)
        (var-set maximum-timespan maximum)
        (ok true)
    )
)

(define-public (initialize-chamber (chamber-id uint))
    (begin
        (asserts! (is-eq tx-sender protocol-administrator) err-administrator-only)
        (ok (map-set vault-chambers
            { chamber-id: chamber-id }
            { is-reserved: false, reserved-by: none }
        ))
    )
)

;; Public functions
(define-public (commence-allocation (chamber-id uint) (timespan uint))
    (let (
        (tariff (var-get tariff-per-cycle))
        (expenditure (* tariff timespan))
        (present-time block-height)
        (expiration-time (+ present-time timespan))
        (chamber (unwrap! (map-get? vault-chambers { chamber-id: chamber-id }) err-not-found))
        (existing-allocation (map-get? vault-allocations { accessor: tx-sender }))
    )
        (asserts! (>= timespan (var-get minimum-timespan)) err-invalid-timespan)
        (asserts! (<= timespan (var-get maximum-timespan)) err-invalid-timespan)
        (asserts! (not (get is-reserved chamber)) err-already-engaged)
        (asserts! (is-none existing-allocation) err-already-engaged)
        
        (try! (stx-transfer? expenditure tx-sender (as-contract tx-sender)))
        
        (map-set vault-allocations
            { accessor: tx-sender }
            {
                chamber-id: chamber-id,
                initiation-time: present-time,
                expiration-time: expiration-time,
                remitted-amount: expenditure,
                is-engaged: true
            }
        )
        
        (map-set vault-chambers
            { chamber-id: chamber-id }
            { is-reserved: true, reserved-by: (some tx-sender) }
        )
        
        (var-set cumulative-proceeds (+ (var-get cumulative-proceeds) expenditure))
        (var-set cumulative-allocations (+ (var-get cumulative-allocations) u1))
        
        (ok { allocation-id: (var-get cumulative-allocations), expenditure: expenditure, expiration-time: expiration-time })
    )
)

(define-public (terminate-allocation)
    (let (
        (allocation (unwrap! (map-get? vault-allocations { accessor: tx-sender }) err-not-found))
        (chamber-id (get chamber-id allocation))
    )
        (asserts! (get is-engaged allocation) err-allocation-terminated)
        
        (map-set vault-allocations
            { accessor: tx-sender }
            (merge allocation { is-engaged: false })
        )
        
        (map-set vault-chambers
            { chamber-id: chamber-id }
            { is-reserved: false, reserved-by: none }
        )
        
        (ok true)
    )
)

(define-public (request-reimbursement)
    (let (
        (allocation (unwrap! (map-get? vault-allocations { accessor: tx-sender }) err-not-found))
        (present-time block-height)
        (initiation-time (get initiation-time allocation))
        (expiration-time (get expiration-time allocation))
        (remitted-amount (get remitted-amount allocation))
        (is-engaged (get is-engaged allocation))
        (chamber-id (get chamber-id allocation))
        (allocation-id (var-get cumulative-allocations))
    )
        (asserts! is-engaged err-allocation-terminated)
        (asserts! (< present-time expiration-time) err-no-reimbursement)
        
        (let (
            (elapsed-time (- present-time initiation-time))
            (total-timespan (- expiration-time initiation-time))
            (remaining-timespan (- expiration-time present-time))
            (expenditure-per-block (/ remitted-amount total-timespan))
            (consumed-expenditure (* expenditure-per-block elapsed-time))
            (reimbursement-amount (- remitted-amount consumed-expenditure))
        )
            (asserts! (> reimbursement-amount u0) err-no-reimbursement)
            
            (try! (as-contract (stx-transfer? reimbursement-amount tx-sender (unwrap-panic (get reserved-by (unwrap! (map-get? vault-chambers { chamber-id: chamber-id }) err-not-found))))))
            
            (map-set vault-allocations
                { accessor: tx-sender }
                (merge allocation { is-engaged: false })
            )
            
            (map-set vault-chambers
                { chamber-id: chamber-id }
                { is-reserved: false, reserved-by: none }
            )
            
            (map-set reimbursement-ledger
                { accessor: tx-sender, allocation-id: allocation-id }
                {
                    reimbursement-amount: reimbursement-amount,
                    reimbursement-time: present-time,
                    original-remittance: remitted-amount
                }
            )
            
            (var-set cumulative-proceeds (- (var-get cumulative-proceeds) reimbursement-amount))
            
            (ok { reimbursement-amount: reimbursement-amount, elapsed-time: elapsed-time })
        )
    )
)

(define-public (prolong-allocation (supplementary-timespan uint))
    (let (
        (allocation (unwrap! (map-get? vault-allocations { accessor: tx-sender }) err-not-found))
        (tariff (var-get tariff-per-cycle))
        (supplementary-expenditure (* tariff supplementary-timespan))
        (current-expiration-time (get expiration-time allocation))
        (new-expiration-time (+ current-expiration-time supplementary-timespan))
    )
        (asserts! (get is-engaged allocation) err-allocation-terminated)
        (asserts! (>= supplementary-timespan (var-get minimum-timespan)) err-invalid-timespan)
        
        (try! (stx-transfer? supplementary-expenditure tx-sender (as-contract tx-sender)))
        
        (map-set vault-allocations
            { accessor: tx-sender }
            (merge allocation {
                expiration-time: new-expiration-time,
                remitted-amount: (+ (get remitted-amount allocation) supplementary-expenditure)
            })
        )
        
        (var-set cumulative-proceeds (+ (var-get cumulative-proceeds) supplementary-expenditure))
        
        (ok { new-expiration-time: new-expiration-time, supplementary-expenditure: supplementary-expenditure })
    )
)

(define-public (extract-proceeds (amount uint))
    (begin
        (asserts! (is-eq tx-sender protocol-administrator) err-administrator-only)
        (try! (as-contract (stx-transfer? amount tx-sender protocol-administrator)))
        (ok true)
    )
)