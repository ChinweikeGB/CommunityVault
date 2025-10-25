;; CommunityVault - Democratic Resource Distribution Protocol
;; A quadratic voting mechanism for fair allocation of collective funds

;; Constants
(define-constant protocol-admin tx-sender)
(define-constant err-admin-required (err u100))
(define-constant err-record-missing (err u101))
(define-constant err-duplicate-record (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-cycle-inactive (err u104))
(define-constant err-cycle-complete (err u105))
(define-constant err-pledge-duplicate (err u106))
(define-constant err-access-denied (err u107))

;; Data Variables
(define-data-var cycle-counter uint u0)
(define-data-var protocol-fee-bps uint u200) ;; 2% (in basis points)

;; Data Maps
(define-map distribution-cycles
  uint
  {
    cycle-label: (string-ascii 50),
    cycle-description: (string-ascii 500),
    cycle-manager: principal,
    reserve-balance: uint,
    pledge-aggregate: uint,
    launch-block: uint,
    expiry-block: uint,
    pledges-open: bool,
    cycle-settled: bool
  }
)

(define-map initiatives
  { cycle-num: uint, initiative-num: uint }
  {
    originator: principal,
    initiative-label: (string-ascii 50),
    initiative-description: (string-ascii 500),
    pledges-accumulated: uint,
    pledger-tally: uint,
    initiative-open: bool
  }
)

(define-map initiative-counter
  uint
  uint
)

(define-map pledges
  { cycle-num: uint, initiative-num: uint, pledger: principal }
  {
    pledge-value: uint,
    pledge-timestamp: uint
  }
)

(define-map initiative-pledgers
  { cycle-num: uint, initiative-num: uint }
  (list 1000 principal)
)

;; Read-only functions
(define-read-only (fetch-distribution-cycle (cycle-num uint))
  (map-get? distribution-cycles cycle-num)
)

(define-read-only (fetch-initiative (cycle-num uint) (initiative-num uint))
  (map-get? initiatives { cycle-num: cycle-num, initiative-num: initiative-num })
)

(define-read-only (fetch-pledge (cycle-num uint) (initiative-num uint) (pledger principal))
  (map-get? pledges { cycle-num: cycle-num, initiative-num: initiative-num, pledger: pledger })
)

(define-read-only (fetch-cycle-counter)
  (var-get cycle-counter)
)

(define-read-only (fetch-initiative-count (cycle-num uint))
  (default-to u0 (map-get? initiative-counter cycle-num))
)

;; Helper function for square root using lookup table approach
;; This calculates sqrt for common pledger tally values
(define-read-only (calculate-root (n uint))
  (if (<= n u1)
    n
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      (if (<= n u144)
                        u12
                        (if (<= n u196)
                          u14
                          (if (<= n u256)
                            u16
                            (if (<= n u400)
                              u20
                              (if (<= n u625)
                                u25
                                (if (<= n u900)
                                  u30
                                  (if (<= n u1600)
                                    u40
                                    (if (<= n u2500)
                                      u50
                                      (if (<= n u10000)
                                        u100
                                        (if (<= n u40000)
                                          u200
                                          (if (<= n u90000)
                                            u300
                                            (if (<= n u160000)
                                              u400
                                              (if (<= n u1000000)
                                                u1000
                                                u1000
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Calculate reserve distribution for an initiative using quadratic formula
(define-read-only (calculate-reserve-share (cycle-num uint) (initiative-num uint))
  (let
    (
      (cycle-data (unwrap! (fetch-distribution-cycle cycle-num) u0))
      (initiative-data (unwrap! (fetch-initiative cycle-num initiative-num) u0))
      (reserve-funds (get reserve-balance cycle-data))
      (total-pledgers (get pledger-tally initiative-data))
    )
    ;; Quadratic funding formula: sqrt(pledger-tally) * base-amount
    ;; In production, calculate sum of sqrt of individual pledges
    (if (> total-pledgers u0)
      (* (calculate-root total-pledgers) u1000000) ;; 1 STX per sqrt of pledgers
      u0
    )
  )
)

;; Public functions

;; Initialize a new distribution cycle
(define-public (create-cycle 
  (cycle-label (string-ascii 50))
  (cycle-description (string-ascii 500))
  (duration-blocks uint))
  (let
    (
      (new-cycle-num (+ (var-get cycle-counter) u1))
      (launch-block stacks-block-height)
      (expiry-block (+ stacks-block-height duration-blocks))
    )
    (map-set distribution-cycles new-cycle-num {
      cycle-label: cycle-label,
      cycle-description: cycle-description,
      cycle-manager: tx-sender,
      reserve-balance: u0,
      pledge-aggregate: u0,
      launch-block: launch-block,
      expiry-block: expiry-block,
      pledges-open: true,
      cycle-settled: false
    })
    (var-set cycle-counter new-cycle-num)
    (map-set initiative-counter new-cycle-num u0)
    (ok new-cycle-num)
  )
)

;; Contribute to reserve balance
(define-public (deposit-reserve (cycle-num uint) (amount uint))
  (let
    (
      (cycle-data (unwrap! (fetch-distribution-cycle cycle-num) err-record-missing))
    )
    (asserts! (> amount u0) err-invalid-params)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set distribution-cycles cycle-num
      (merge cycle-data { reserve-balance: (+ (get reserve-balance cycle-data) amount) })
    )
    (ok true)
  )
)

;; Submit an initiative to a distribution cycle
(define-public (register-initiative
  (cycle-num uint)
  (initiative-label (string-ascii 50))
  (initiative-description (string-ascii 500)))
  (let
    (
      (cycle-data (unwrap! (fetch-distribution-cycle cycle-num) err-record-missing))
      (current-initiative-count (fetch-initiative-count cycle-num))
      (new-initiative-num (+ current-initiative-count u1))
    )
    (asserts! (get pledges-open cycle-data) err-cycle-inactive)
    (asserts! (< stacks-block-height (get expiry-block cycle-data)) err-cycle-complete)
    
    (map-set initiatives 
      { cycle-num: cycle-num, initiative-num: new-initiative-num }
      {
        originator: tx-sender,
        initiative-label: initiative-label,
        initiative-description: initiative-description,
        pledges-accumulated: u0,
        pledger-tally: u0,
        initiative-open: true
      }
    )
    (map-set initiative-counter cycle-num new-initiative-num)
    (ok new-initiative-num)
  )
)

;; Pledge to an initiative
(define-public (commit-pledge (cycle-num uint) (initiative-num uint) (amount uint))
  (let
    (
      (cycle-data (unwrap! (fetch-distribution-cycle cycle-num) err-record-missing))
      (initiative-data (unwrap! (fetch-initiative cycle-num initiative-num) err-record-missing))
      (prior-pledge (fetch-pledge cycle-num initiative-num tx-sender))
    )
    (asserts! (get pledges-open cycle-data) err-cycle-inactive)
    (asserts! (>= stacks-block-height (get launch-block cycle-data)) err-cycle-inactive)
    (asserts! (< stacks-block-height (get expiry-block cycle-data)) err-cycle-complete)
    (asserts! (> amount u0) err-invalid-params)
    (asserts! (is-none prior-pledge) err-pledge-duplicate)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record pledge
    (map-set pledges
      { cycle-num: cycle-num, initiative-num: initiative-num, pledger: tx-sender }
      { pledge-value: amount, pledge-timestamp: stacks-block-height }
    )
    
    ;; Update initiative stats
    (map-set initiatives
      { cycle-num: cycle-num, initiative-num: initiative-num }
      (merge initiative-data {
        pledges-accumulated: (+ (get pledges-accumulated initiative-data) amount),
        pledger-tally: (+ (get pledger-tally initiative-data) u1)
      })
    )
    
    ;; Update cycle stats
    (map-set distribution-cycles cycle-num
      (merge cycle-data {
        pledge-aggregate: (+ (get pledge-aggregate cycle-data) amount)
      })
    )
    
    (ok true)
  )
)

;; Finalize distribution cycle and enable payouts
(define-public (settle-cycle (cycle-num uint))
  (let
    (
      (cycle-data (unwrap! (fetch-distribution-cycle cycle-num) err-record-missing))
    )
    (asserts! (is-eq tx-sender (get cycle-manager cycle-data)) err-access-denied)
    (asserts! (>= stacks-block-height (get expiry-block cycle-data)) err-cycle-inactive)
    (asserts! (not (get cycle-settled cycle-data)) err-duplicate-record)
    
    (map-set distribution-cycles cycle-num
      (merge cycle-data { cycle-settled: true, pledges-open: false })
    )
    (ok true)
  )
)

;; Claim distributed funds (for initiative originators after cycle settles)
(define-public (claim-distribution (cycle-num uint) (initiative-num uint))
  (let
    (
      (cycle-data (unwrap! (fetch-distribution-cycle cycle-num) err-record-missing))
      (initiative-data (unwrap! (fetch-initiative cycle-num initiative-num) err-record-missing))
      (reserve-share (calculate-reserve-share cycle-num initiative-num))
      (total-distribution (+ (get pledges-accumulated initiative-data) reserve-share))
    )
    (asserts! (is-eq tx-sender (get originator initiative-data)) err-access-denied)
    (asserts! (get cycle-settled cycle-data) err-cycle-inactive)
    
    ;; Transfer funds from contract to initiative originator
    (try! (as-contract (stx-transfer? total-distribution tx-sender (get originator initiative-data))))
    
    ;; Mark initiative as finalized
    (map-set initiatives
      { cycle-num: cycle-num, initiative-num: initiative-num }
      (merge initiative-data { initiative-open: false })
    )
    
    (ok total-distribution)
  )
)

;; Admin function to modify protocol fee
(define-public (adjust-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender protocol-admin) err-admin-required)
    (asserts! (<= new-fee u1000) err-invalid-params) ;; Max 10%
    (var-set protocol-fee-bps new-fee)
    (ok true)
  )
)