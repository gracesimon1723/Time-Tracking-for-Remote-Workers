(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_WORKER_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_CLOCKED_IN (err u102))
(define-constant ERR_NOT_CLOCKED_IN (err u103))
(define-constant ERR_INVALID_HOURLY_RATE (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))
(define-constant ERR_WORKER_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_PROJECT (err u107))
(define-constant ERR_TRANSFER_FAILED (err u108))
(define-constant ERR_PAYROLL_NOT_DUE (err u109))
(define-constant ERR_NO_WORKERS_TO_PAY (err u110))
(define-constant ERR_MILESTONE_NOT_FOUND (err u111))
(define-constant ERR_MILESTONE_ALREADY_EXISTS (err u112))
(define-constant ERR_INVALID_MILESTONE_TARGET (err u113))

(define-data-var payroll-frequency uint u1008)
(define-data-var last-payroll-block uint u0)

(define-data-var next-worker-id uint u1)
(define-data-var next-project-id uint u1)
(define-data-var contract-balance uint u0)
(define-data-var next-milestone-id uint u1)

(define-map workers
    { worker-id: uint }
    {
        address: principal,
        hourly-rate: uint,
        total-hours-worked: uint,
        total-earnings: uint,
        is-active: bool,
        current-session-start: (optional uint),
        current-project-id: (optional uint),
    }
)

(define-map worker-addresses
    { address: principal }
    { worker-id: uint }
)

(define-map projects
    { project-id: uint }
    {
        name: (string-ascii 50),
        client: (string-ascii 50),
        is-active: bool,
        total-hours: uint,
        created-at: uint,
    }
)

(define-map work-sessions
    { session-id: uint }
    {
        worker-id: uint,
        project-id: uint,
        start-time: uint,
        end-time: (optional uint),
        hours-worked: uint,
        amount-earned: uint,
        description: (string-ascii 200),
    }
)

(define-data-var next-session-id uint u1)

(define-map worker-milestones
    {
        worker-id: uint,
        milestone-id: uint,
    }
    {
        target-hours: uint,
        target-sessions: uint,
        bonus-amount: uint,
        deadline-block: uint,
        is-achieved: bool,
        achieved-at: (optional uint),
        description: (string-ascii 100),
    }
)

(define-map worker-performance
    { worker-id: uint }
    {
        sessions-completed: uint,
        average-session-length: uint,
        total-bonuses-earned: uint,
        milestones-achieved: uint,
        productivity-score: uint,
        last-activity-block: uint,
    }
)

(define-read-only (get-worker (worker-id uint))
    (map-get? workers { worker-id: worker-id })
)

(define-read-only (get-worker-by-address (address principal))
    (match (map-get? worker-addresses { address: address })
        worker-data (get-worker (get worker-id worker-data))
        none
    )
)

(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

(define-read-only (get-work-session (session-id uint))
    (map-get? work-sessions { session-id: session-id })
)

(define-read-only (get-contract-balance)
    (var-get contract-balance)
)

(define-read-only (get-payroll-info)
    {
        frequency: (var-get payroll-frequency),
        last-payroll: (var-get last-payroll-block),
        next-payroll: (+ (var-get last-payroll-block) (var-get payroll-frequency)),
        blocks-until-next: (- (+ (var-get last-payroll-block) (var-get payroll-frequency))
            burn-block-height
        ),
    }
)

(define-read-only (is-payroll-due)
    (>= burn-block-height
        (+ (var-get last-payroll-block) (var-get payroll-frequency))
    )
)

(define-read-only (calculate-hours
        (start-block uint)
        (end-block uint)
    )
    (let ((block-diff (- end-block start-block)))
        (/ block-diff u10)
    )
)

(define-read-only (calculate-earnings
        (hours uint)
        (hourly-rate uint)
    )
    (* hours hourly-rate)
)

(define-read-only (get-worker-milestone
        (worker-id uint)
        (milestone-id uint)
    )
    (map-get? worker-milestones {
        worker-id: worker-id,
        milestone-id: milestone-id,
    })
)

(define-read-only (get-worker-performance (worker-id uint))
    (map-get? worker-performance { worker-id: worker-id })
)

(define-read-only (calculate-productivity-score (worker-id uint))
    (match (get-worker-performance worker-id)
        performance-data (let (
                (sessions (get sessions-completed performance-data))
                (avg-session (get average-session-length performance-data))
                (milestones (get milestones-achieved performance-data))
            )
            (if (> sessions u0)
                (+ (* sessions u10) (* avg-session u5) (* milestones u50))
                u0
            )
        )
        u0
    )
)

(define-public (create-worker-milestone
        (worker-id uint)
        (target-hours uint)
        (target-sessions uint)
        (bonus-amount uint)
        (deadline-blocks uint)
        (description (string-ascii 100))
    )
    (let (
            (milestone-id (var-get next-milestone-id))
            (current-block burn-block-height)
            (deadline-block (+ current-block deadline-blocks))
            (worker-data-opt (get-worker worker-id))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-some worker-data-opt) ERR_WORKER_NOT_FOUND)
        (asserts! (or (> target-hours u0) (> target-sessions u0))
            ERR_INVALID_MILESTONE_TARGET
        )
        (asserts! (> bonus-amount u0) ERR_INVALID_HOURLY_RATE)
        (asserts! (is-none (get-worker-milestone worker-id milestone-id))
            ERR_MILESTONE_ALREADY_EXISTS
        )

        (map-set worker-milestones {
            worker-id: worker-id,
            milestone-id: milestone-id,
        } {
            target-hours: target-hours,
            target-sessions: target-sessions,
            bonus-amount: bonus-amount,
            deadline-block: deadline-block,
            is-achieved: false,
            achieved-at: none,
            description: description,
        })

        (var-set next-milestone-id (+ milestone-id u1))
        (ok milestone-id)
    )
)

(define-public (add-worker
        (worker-address principal)
        (hourly-rate uint)
    )
    (let ((worker-id (var-get next-worker-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> hourly-rate u0) ERR_INVALID_HOURLY_RATE)
        (asserts!
            (is-none (map-get? worker-addresses { address: worker-address }))
            ERR_WORKER_ALREADY_EXISTS
        )

        (map-set workers { worker-id: worker-id } {
            address: worker-address,
            hourly-rate: hourly-rate,
            total-hours-worked: u0,
            total-earnings: u0,
            is-active: true,
            current-session-start: none,
            current-project-id: none,
        })

        (map-set worker-addresses { address: worker-address } { worker-id: worker-id })

        (map-set worker-performance { worker-id: worker-id } {
            sessions-completed: u0,
            average-session-length: u0,
            total-bonuses-earned: u0,
            milestones-achieved: u0,
            productivity-score: u0,
            last-activity-block: burn-block-height,
        })

        (var-set next-worker-id (+ worker-id u1))
        (ok worker-id)
    )
)

(define-public (create-project
        (name (string-ascii 50))
        (client (string-ascii 50))
    )
    (let (
            (project-id (var-get next-project-id))
            (current-block burn-block-height)
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)

        (map-set projects { project-id: project-id } {
            name: name,
            client: client,
            is-active: true,
            total-hours: u0,
            created-at: current-block,
        })

        (var-set next-project-id (+ project-id u1))
        (ok project-id)
    )
)

(define-public (clock-in (project-id uint))
    (let (
            (worker-data-opt (get-worker-by-address tx-sender))
            (project-data-opt (get-project project-id))
            (current-block burn-block-height)
        )
        (asserts! (is-some worker-data-opt) ERR_WORKER_NOT_FOUND)
        (asserts! (is-some project-data-opt) ERR_INVALID_PROJECT)

        (let (
                (worker-data (unwrap! worker-data-opt ERR_WORKER_NOT_FOUND))
                (project-data (unwrap! project-data-opt ERR_INVALID_PROJECT))
                (worker-id-data (unwrap! (map-get? worker-addresses { address: tx-sender })
                    ERR_WORKER_NOT_FOUND
                ))
                (worker-id (get worker-id worker-id-data))
            )
            (asserts! (get is-active worker-data) ERR_UNAUTHORIZED)
            (asserts! (get is-active project-data) ERR_INVALID_PROJECT)
            (asserts! (is-none (get current-session-start worker-data))
                ERR_ALREADY_CLOCKED_IN
            )

            (map-set workers { worker-id: worker-id }
                (merge worker-data {
                    current-session-start: (some current-block),
                    current-project-id: (some project-id),
                })
            )

            (ok current-block)
        )
    )
)

(define-public (clock-out (description (string-ascii 200)))
    (let (
            (worker-data-opt (get-worker-by-address tx-sender))
            (current-block burn-block-height)
        )
        (asserts! (is-some worker-data-opt) ERR_WORKER_NOT_FOUND)

        (let (
                (worker-data (unwrap! worker-data-opt ERR_WORKER_NOT_FOUND))
                (worker-id-data (unwrap! (map-get? worker-addresses { address: tx-sender })
                    ERR_WORKER_NOT_FOUND
                ))
                (worker-id (get worker-id worker-id-data))
                (start-block (unwrap! (get current-session-start worker-data)
                    ERR_NOT_CLOCKED_IN
                ))
                (project-id (unwrap! (get current-project-id worker-data) ERR_NOT_CLOCKED_IN))
                (session-id (var-get next-session-id))
            )
            (let (
                    (hours-worked (calculate-hours start-block current-block))
                    (amount-earned (calculate-earnings hours-worked
                        (get hourly-rate worker-data)
                    ))
                    (new-total-hours (+ (get total-hours-worked worker-data) hours-worked))
                    (new-total-earnings (+ (get total-earnings worker-data) amount-earned))
                )
                (map-set work-sessions { session-id: session-id } {
                    worker-id: worker-id,
                    project-id: project-id,
                    start-time: start-block,
                    end-time: (some current-block),
                    hours-worked: hours-worked,
                    amount-earned: amount-earned,
                    description: description,
                })

                (map-set workers { worker-id: worker-id }
                    (merge worker-data {
                        total-hours-worked: new-total-hours,
                        total-earnings: new-total-earnings,
                        current-session-start: none,
                        current-project-id: none,
                    })
                )

                (let ((project-data (unwrap! (get-project project-id) ERR_INVALID_PROJECT)))
                    (map-set projects { project-id: project-id }
                        (merge project-data { total-hours: (+ (get total-hours project-data) hours-worked) })
                    )
                )

                (unwrap! (update-worker-performance worker-id hours-worked)
                    (err u999)
                )
                (unwrap! (check-milestone-achievement worker-id u1) (err u999))
                (unwrap! (check-milestone-achievement worker-id u2) (err u999))
                (unwrap! (check-milestone-achievement worker-id u3) (err u999))

                (var-set next-session-id (+ session-id u1))
                (ok {
                    session-id: session-id,
                    hours-worked: hours-worked,
                    amount-earned: amount-earned,
                })
            )
        )
    )
)

(define-public (deposit-funds)
    (let ((amount (stx-get-balance tx-sender)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INSUFFICIENT_BALANCE)

        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set contract-balance (+ (var-get contract-balance) amount))
        (ok amount)
    )
)

(define-public (pay-worker (worker-id uint))
    (let ((worker-data-opt (get-worker worker-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-some worker-data-opt) ERR_WORKER_NOT_FOUND)

        (let (
                (worker-data (unwrap! worker-data-opt ERR_WORKER_NOT_FOUND))
                (amount-to-pay (get total-earnings worker-data))
            )
            (asserts! (> amount-to-pay u0) ERR_INSUFFICIENT_BALANCE)
            (asserts! (>= (var-get contract-balance) amount-to-pay)
                ERR_INSUFFICIENT_BALANCE
            )

            (try! (as-contract (stx-transfer? amount-to-pay tx-sender (get address worker-data))))

            (map-set workers { worker-id: worker-id }
                (merge worker-data { total-earnings: u0 })
            )

            (var-set contract-balance
                (- (var-get contract-balance) amount-to-pay)
            )
            (ok amount-to-pay)
        )
    )
)

(define-public (deactivate-worker (worker-id uint))
    (let ((worker-data-opt (get-worker worker-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-some worker-data-opt) ERR_WORKER_NOT_FOUND)

        (let ((worker-data (unwrap! worker-data-opt ERR_WORKER_NOT_FOUND)))
            (map-set workers { worker-id: worker-id }
                (merge worker-data {
                    is-active: false,
                    current-session-start: none,
                    current-project-id: none,
                })
            )
            (ok true)
        )
    )
)

(define-public (update-hourly-rate
        (worker-id uint)
        (new-rate uint)
    )
    (let ((worker-data-opt (get-worker worker-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-some worker-data-opt) ERR_WORKER_NOT_FOUND)
        (asserts! (> new-rate u0) ERR_INVALID_HOURLY_RATE)

        (let ((worker-data (unwrap! worker-data-opt ERR_WORKER_NOT_FOUND)))
            (map-set workers { worker-id: worker-id }
                (merge worker-data { hourly-rate: new-rate })
            )
            (ok new-rate)
        )
    )
)

(define-public (deactivate-project (project-id uint))
    (let ((project-data-opt (get-project project-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-some project-data-opt) ERR_INVALID_PROJECT)

        (let ((project-data (unwrap! project-data-opt ERR_INVALID_PROJECT)))
            (map-set projects { project-id: project-id }
                (merge project-data { is-active: false })
            )
            (ok true)
        )
    )
)

(define-private (check-milestone-achievement
        (worker-id uint)
        (milestone-id uint)
    )
    (let (
            (milestone-data-opt (get-worker-milestone worker-id milestone-id))
            (worker-data-opt (get-worker worker-id))
            (performance-data-opt (get-worker-performance worker-id))
            (current-block burn-block-height)
        )
        (match milestone-data-opt
            milestone-data (match worker-data-opt
                worker-data (match performance-data-opt
                    performance-data (let (
                            (is-time-target-met (>= (get total-hours-worked worker-data)
                                (get target-hours milestone-data)
                            ))
                            (is-session-target-met (>= (get sessions-completed performance-data)
                                (get target-sessions milestone-data)
                            ))
                            (is-within-deadline (<= current-block (get deadline-block milestone-data)))
                            (is-already-achieved (get is-achieved milestone-data))
                        )
                        (if (and
                                (not is-already-achieved)
                                is-within-deadline
                                (or
                                    (and (> (get target-hours milestone-data) u0) is-time-target-met)
                                    (and (> (get target-sessions milestone-data) u0) is-session-target-met)
                                    (and
                                        (> (get target-hours milestone-data) u0)
                                        (> (get target-sessions milestone-data)
                                            u0
                                        )
                                        is-time-target-met
                                        is-session-target-met
                                    )
                                )
                            )
                            (begin
                                (map-set worker-milestones {
                                    worker-id: worker-id,
                                    milestone-id: milestone-id,
                                }
                                    (merge milestone-data {
                                        is-achieved: true,
                                        achieved-at: (some current-block),
                                    })
                                )
                                (map-set worker-performance { worker-id: worker-id }
                                    (merge performance-data {
                                        milestones-achieved: (+
                                            (get milestones-achieved
                                                performance-data
                                            )
                                            u1
                                        ),
                                        total-bonuses-earned: (+
                                            (get total-bonuses-earned
                                                performance-data
                                            )
                                            (get bonus-amount milestone-data)
                                        ),
                                    })
                                )
                                (map-set workers { worker-id: worker-id }
                                    (merge worker-data { total-earnings: (+ (get total-earnings worker-data)
                                        (get bonus-amount milestone-data)
                                    ) }
                                    ))
                                (ok (get bonus-amount milestone-data))
                            )
                            (ok u0)
                        )
                    )
                    (ok u0)
                )
                (ok u0)
            )
            (ok u0)
        )
    )
)

(define-private (update-worker-performance
        (worker-id uint)
        (session-length uint)
    )
    (let (
            (performance-data-opt (get-worker-performance worker-id))
            (current-block burn-block-height)
        )
        (match performance-data-opt
            performance-data (let (
                    (new-sessions (+ (get sessions-completed performance-data) u1))
                    (total-session-time (+
                        (* (get sessions-completed performance-data)
                            (get average-session-length performance-data)
                        )
                        session-length
                    ))
                    (new-average (if (> new-sessions u0)
                        (/ total-session-time new-sessions)
                        u0
                    ))
                )
                (map-set worker-performance { worker-id: worker-id }
                    (merge performance-data {
                        sessions-completed: new-sessions,
                        average-session-length: new-average,
                        productivity-score: (calculate-productivity-score worker-id),
                        last-activity-block: current-block,
                    })
                )
                (ok true)
            )
            (ok false)
        )
    )
)

(define-private (pay-worker-earnings (worker-id uint))
    (let ((worker-data-opt (get-worker worker-id)))
        (match worker-data-opt
            worker-data (let ((amount-to-pay (get total-earnings worker-data)))
                (if (and (> amount-to-pay u0) (>= (var-get contract-balance) amount-to-pay))
                    (begin
                        (try! (as-contract (stx-transfer? amount-to-pay tx-sender
                            (get address worker-data)
                        )))
                        (map-set workers { worker-id: worker-id }
                            (merge worker-data { total-earnings: u0 })
                        )
                        (var-set contract-balance
                            (- (var-get contract-balance) amount-to-pay)
                        )
                        (ok amount-to-pay)
                    )
                    (ok u0)
                )
            )
            (ok u0)
        )
    )
)

(define-public (run-weekly-payroll)
    (let (
            (current-block burn-block-height)
            (total-workers (var-get next-worker-id))
        )
        (asserts! (is-payroll-due) ERR_PAYROLL_NOT_DUE)
        (asserts! (> total-workers u1) ERR_NO_WORKERS_TO_PAY)

        (let ((result (fold pay-worker-range (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) (ok u0))))
            (var-set last-payroll-block current-block)
            result
        )
    )
)

(define-private (pay-worker-range
        (worker-id uint)
        (acc (response uint uint))
    )
    (let ((total-workers (- (var-get next-worker-id) u1)))
        (if (and (is-ok acc) (<= worker-id total-workers))
            (match (pay-worker-earnings worker-id)
                success (ok (+ (unwrap-panic acc) success))
                error
                acc
            )
            acc
        )
    )
)

(define-public (set-payroll-frequency (new-frequency uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-frequency u0) ERR_INVALID_HOURLY_RATE)
        (var-set payroll-frequency new-frequency)
        (ok new-frequency)
    )
)
