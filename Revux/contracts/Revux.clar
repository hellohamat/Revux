;; Revux Smart Contract
;; A contract for managing token velocity coefficients with steward controls

;; Constants
(define-constant protocol-founder tx-sender)
(define-constant err-founder-only (err u100))
(define-constant err-invalid-coefficient (err u101))
(define-constant err-coefficient-not-found (err u102))
(define-constant err-permission-denied (err u103))
(define-constant max-coefficient u10000) ;; 100.00 represented as basis points

;; Data Variables
(define-data-var primary-coefficient uint u500) ;; 5.00 initial coefficient
(define-data-var last-recorded-block uint u0)
(define-data-var coefficient-delta uint u100) ;; 1.00 delta
(define-data-var is-live bool true)

;; Data Maps
(define-map designated-stewards principal bool)
(define-map coefficient-timeline uint {coefficient: uint, block-height: uint, timestamp: uint})
(define-map trader-coefficients principal uint)

;; Private Functions
(define-private (is-founder-or-steward (sender principal))
    (or (is-eq sender protocol-founder)
        (default-to false (map-get? designated-stewards sender))))

(define-private (calculate-compound-velocity (token-volume uint) (coefficient uint) (rounds uint))
    (let ((coefficient-decimal (/ coefficient u10000)))
        (fold compound-velocity-calculation (list rounds) token-volume)))

(define-private (compound-velocity-calculation (round uint) (volume uint))
    (let ((coefficient-decimal (/ (var-get primary-coefficient) u10000)))
        (+ volume (/ (* volume coefficient-decimal) u100))))

;; Public Functions

;; Initialize contract
(define-public (launch)
    (begin
        (var-set last-recorded-block stacks-block-height)
        (map-set coefficient-timeline u0 {
            coefficient: (var-get primary-coefficient),
            block-height: stacks-block-height,
            timestamp: stacks-block-height
        })
        (ok true)))

;; Set primary coefficient (steward only)
(define-public (set-primary-coefficient (new-coefficient uint))
    (begin
        (asserts! (is-founder-or-steward tx-sender) err-permission-denied)
        (asserts! (<= new-coefficient max-coefficient) err-invalid-coefficient)
        (asserts! (var-get is-live) err-permission-denied)
        
        (var-set primary-coefficient new-coefficient)
        (var-set last-recorded-block stacks-block-height)
        
        (map-set coefficient-timeline stacks-block-height {
            coefficient: new-coefficient,
            block-height: stacks-block-height,
            timestamp: stacks-block-height
        })
        
        (ok true)))

;; Add designated steward
(define-public (add-steward (steward principal))
    (begin
        (asserts! (is-eq tx-sender protocol-founder) err-founder-only)
        (map-set designated-stewards steward true)
        (ok true)))

;; Remove designated steward
(define-public (remove-steward (steward principal))
    (begin
        (asserts! (is-eq tx-sender protocol-founder) err-founder-only)
        (map-delete designated-stewards steward)
        (ok true)))

;; Set trader-specific coefficient
(define-public (set-trader-coefficient (trader principal) (coefficient uint))
    (begin
        (asserts! (is-founder-or-steward tx-sender) err-permission-denied)
        (asserts! (<= coefficient max-coefficient) err-invalid-coefficient)
        (map-set trader-coefficients trader coefficient)
        (ok true)))

;; Adjust coefficient by delta
(define-public (adjust-coefficient (amplify bool))
    (begin
        (asserts! (is-founder-or-steward tx-sender) err-permission-denied)
        (asserts! (var-get is-live) err-permission-denied)
        
        (let ((current-coefficient (var-get primary-coefficient))
              (delta (var-get coefficient-delta))
              (new-coefficient (if amplify 
                           (+ current-coefficient delta)
                           (if (>= current-coefficient delta)
                               (- current-coefficient delta)
                               u0))))
            (asserts! (<= new-coefficient max-coefficient) err-invalid-coefficient)
            (var-set primary-coefficient new-coefficient)
            (var-set last-recorded-block stacks-block-height)
            
            (map-set coefficient-timeline stacks-block-height {
                coefficient: new-coefficient,
                block-height: stacks-block-height,
                timestamp: stacks-block-height
            })
            
            (ok new-coefficient))))

;; Calculate velocity
(define-public (calculate-velocity (token-volume uint) (rounds uint))
    (let ((coefficient (var-get primary-coefficient))
          (velocity (/ (* token-volume coefficient rounds) u10000)))
        (ok velocity)))

;; Calculate trader-specific velocity
(define-public (calculate-trader-velocity (trader principal) (token-volume uint) (rounds uint))
    (let ((trader-coefficient (default-to (var-get primary-coefficient) (map-get? trader-coefficients trader)))
          (velocity (/ (* token-volume trader-coefficient rounds) u10000)))
        (ok velocity)))

;; Toggle contract live status
(define-public (toggle-live)
    (begin
        (asserts! (is-eq tx-sender protocol-founder) err-founder-only)
        (var-set is-live (not (var-get is-live)))
        (ok (var-get is-live))))

;; Set coefficient delta
(define-public (set-delta (delta uint))
    (begin
        (asserts! (is-founder-or-steward tx-sender) err-permission-denied)
        (asserts! (<= delta u1000) err-invalid-coefficient) ;; Max 10% delta
        (var-set coefficient-delta delta)
        (ok true)))

;; Read-only Functions

;; Get current primary coefficient
(define-read-only (get-primary-coefficient)
    (var-get primary-coefficient))

;; Get trader coefficient
(define-read-only (get-trader-coefficient (trader principal))
    (default-to (var-get primary-coefficient) (map-get? trader-coefficients trader)))

;; Get coefficient timeline
(define-read-only (get-coefficient-timeline (target-block uint))
    (map-get? coefficient-timeline target-block))

;; Get last recorded block
(define-read-only (get-last-recorded)
    (var-get last-recorded-block))

;; Check if steward
(define-read-only (is-steward (user principal))
    (default-to false (map-get? designated-stewards user)))

;; Check if contract is live
(define-read-only (is-protocol-live)
    (var-get is-live))

;; Get delta
(define-read-only (get-delta)
    (var-get coefficient-delta))

;; Get protocol founder
(define-read-only (get-protocol-founder)
    protocol-founder)

;; Get coefficient as percentage string representation
(define-read-only (get-coefficient-percentage)
    (let ((coefficient (var-get primary-coefficient)))
        (/ coefficient u100))) ;; Convert basis points to percentage

;; Calculate effective coefficient for a trader
(define-read-only (get-effective-coefficient (trader principal))
    (let ((primary (var-get primary-coefficient))
          (trader-coefficient (map-get? trader-coefficients trader)))
        (match trader-coefficient
            coefficient coefficient
            primary)))