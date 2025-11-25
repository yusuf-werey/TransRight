;; TransRight - Protocol for Tokenizing Literary Translation Rights
;; A decentralized platform for managing and licensing multilingual content rights

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-already-licensed (err u106))
(define-constant err-expired (err u107))
(define-constant err-invalid-params (err u108))

;; Data Variables
(define-data-var work-id-nonce uint u0)
(define-data-var license-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (in basis points: 250/10000)

;; Data Maps

;; Literary works registry
(define-map literary-works
    { work-id: uint }
    {
        creator: principal,
        title: (string-ascii 100),
        original-language: (string-ascii 20),
        content-hash: (buff 32),
        created-at: uint,
        active: bool
    }
)

;; Translation rights for each work and language pair
(define-map translation-rights
    { work-id: uint, target-language: (string-ascii 20) }
    {
        owner: principal,
        price: uint,
        available: bool,
        exclusive: bool,
        royalty-percentage: uint ;; in basis points (e.g., 1000 = 10%)
    }
)

;; Licenses issued for translation rights
(define-map licenses
    { license-id: uint }
    {
        work-id: uint,
        licensee: principal,
        target-language: (string-ascii 20),
        license-type: (string-ascii 20), ;; "exclusive" or "non-exclusive"
        price-paid: uint,
        issued-at: uint,
        expires-at: uint,
        active: bool
    }
)

;; Track licenses by work and language
(define-map work-language-licenses
    { work-id: uint, target-language: (string-ascii 20) }
    { license-ids: (list 100 uint) }
)

;; Track works by creator
(define-map creator-works
    { creator: principal }
    { work-ids: (list 100 uint) }
)

;; Earnings tracking
(define-map creator-earnings
    { creator: principal }
    { total-earned: uint }
)

;; Public Functions

;; Register a new literary work
(define-public (register-work
    (title (string-ascii 100))
    (original-language (string-ascii 20))
    (content-hash (buff 32)))
    (let
        (
            (new-work-id (+ (var-get work-id-nonce) u1))
            (creator-work-list (default-to { work-ids: (list) }
                (map-get? creator-works { creator: tx-sender })))
        )
        ;; Validate inputs
        (asserts! (> (len title) u0) err-invalid-params)
        (asserts! (> (len original-language) u0) err-invalid-params)

        ;; Store the work
        (map-set literary-works
            { work-id: new-work-id }
            {
                creator: tx-sender,
                title: title,
                original-language: original-language,
                content-hash: content-hash,
                created-at: stacks-block-height,
                active: true
            }
        )

        ;; Update creator's work list
        (map-set creator-works
            { creator: tx-sender }
            { work-ids: (unwrap-panic (as-max-len?
                (append (get work-ids creator-work-list) new-work-id) u100)) }
        )

        ;; Increment nonce
        (var-set work-id-nonce new-work-id)
        (ok new-work-id)
    )
)

;; Set translation rights for a work
(define-public (set-translation-rights
    (work-id uint)
    (target-language (string-ascii 20))
    (price uint)
    (exclusive bool)
    (royalty-percentage uint))
    (let
        (
            (work (unwrap! (map-get? literary-works { work-id: work-id }) err-not-found))
        )
        ;; Only creator can set rights
        (asserts! (is-eq tx-sender (get creator work)) err-unauthorized)
        (asserts! (get active work) err-not-found)
        (asserts! (> price u0) err-invalid-price)
        (asserts! (<= royalty-percentage u10000) err-invalid-params) ;; Max 100%

        ;; Store translation rights
        (map-set translation-rights
            { work-id: work-id, target-language: target-language }
            {
                owner: tx-sender,
                price: price,
                available: true,
                exclusive: exclusive,
                royalty-percentage: royalty-percentage
            }
        )
        (ok true)
    )
)

;; Purchase a license for translation rights
(define-public (purchase-license
    (work-id uint)
    (target-language (string-ascii 20))
    (duration-blocks uint))
    (let
        (
            (work (unwrap! (map-get? literary-works { work-id: work-id }) err-not-found))
            (rights (unwrap! (map-get? translation-rights
                { work-id: work-id, target-language: target-language }) err-not-found))
            (new-license-id (+ (var-get license-id-nonce) u1))
            (platform-fee (/ (* (get price rights) (var-get platform-fee-percentage)) u10000))
            (creator-payment (- (get price rights) platform-fee))
            (current-licenses (default-to { license-ids: (list) }
                (map-get? work-language-licenses { work-id: work-id, target-language: target-language })))
            (creator-stats (default-to { total-earned: u0 }
                (map-get? creator-earnings { creator: (get creator work) })))
        )
        ;; Validate
        (asserts! (get active work) err-not-found)
        (asserts! (get available rights) err-not-found)
        (asserts! (> duration-blocks u0) err-invalid-params)

        ;; If exclusive rights, ensure no active licenses exist
        (if (get exclusive rights)
            (asserts! (is-eq (len (get license-ids current-licenses)) u0) err-already-licensed)
            true
        )

        ;; Transfer payment to creator (minus platform fee)
        (try! (stx-transfer? creator-payment tx-sender (get creator work)))

        ;; Transfer platform fee to contract owner
        (try! (stx-transfer? platform-fee tx-sender contract-owner))

        ;; Create license
        (map-set licenses
            { license-id: new-license-id }
            {
                work-id: work-id,
                licensee: tx-sender,
                target-language: target-language,
                license-type: (if (get exclusive rights) "exclusive" "non-exclusive"),
                price-paid: (get price rights),
                issued-at: stacks-block-height,
                expires-at: (+ stacks-block-height duration-blocks),
                active: true
            }
        )

        ;; Update license tracking
        (map-set work-language-licenses
            { work-id: work-id, target-language: target-language }
            { license-ids: (unwrap-panic (as-max-len?
                (append (get license-ids current-licenses) new-license-id) u100)) }
        )

        ;; Update creator earnings
        (map-set creator-earnings
            { creator: (get creator work) }
            { total-earned: (+ (get total-earned creator-stats) creator-payment) }
        )

        ;; If exclusive, mark rights as unavailable
        (if (get exclusive rights)
            (map-set translation-rights
                { work-id: work-id, target-language: target-language }
                (merge rights { available: false })
            )
            true
        )

        ;; Increment license nonce
        (var-set license-id-nonce new-license-id)
        (ok new-license-id)
    )
)

;; Revoke a license (by creator or when expired)
(define-public (revoke-license (license-id uint))
    (let
        (
            (license (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
            (work (unwrap! (map-get? literary-works { work-id: (get work-id license) }) err-not-found))
        )
        ;; Only creator can revoke, or anyone if expired
        (asserts!
            (or
                (is-eq tx-sender (get creator work))
                (>= stacks-block-height (get expires-at license))
            )
            err-unauthorized
        )

        ;; Deactivate license
        (map-set licenses
            { license-id: license-id }
            (merge license { active: false })
        )

        ;; If was exclusive, make rights available again
        (if (is-eq (get license-type license) "exclusive")
            (let
                (
                    (rights (unwrap! (map-get? translation-rights
                        { work-id: (get work-id license),
                          target-language: (get target-language license) }) err-not-found))
                )
                (map-set translation-rights
                    { work-id: (get work-id license),
                      target-language: (get target-language license) }
                    (merge rights { available: true })
                )
            )
            true
        )
        (ok true)
    )
)

;; Update translation rights price
(define-public (update-rights-price
    (work-id uint)
    (target-language (string-ascii 20))
    (new-price uint))
    (let
        (
            (work (unwrap! (map-get? literary-works { work-id: work-id }) err-not-found))
            (rights (unwrap! (map-get? translation-rights
                { work-id: work-id, target-language: target-language }) err-not-found))
        )
        ;; Only creator can update
        (asserts! (is-eq tx-sender (get creator work)) err-unauthorized)
        (asserts! (> new-price u0) err-invalid-price)

        (map-set translation-rights
            { work-id: work-id, target-language: target-language }
            (merge rights { price: new-price })
        )
        (ok true)
    )
)

;; Deactivate a work
(define-public (deactivate-work (work-id uint))
    (let
        (
            (work (unwrap! (map-get? literary-works { work-id: work-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get creator work)) err-unauthorized)

        (map-set literary-works
            { work-id: work-id }
            (merge work { active: false })
        )
        (ok true)
    )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee-percentage uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee-percentage u1000) err-invalid-params) ;; Max 10%
        (var-set platform-fee-percentage new-fee-percentage)
        (ok true)
    )
)

;; Read-only Functions

;; Get work details
(define-read-only (get-work (work-id uint))
    (map-get? literary-works { work-id: work-id })
)

;; Get translation rights
(define-read-only (get-translation-rights (work-id uint) (target-language (string-ascii 20)))
    (map-get? translation-rights { work-id: work-id, target-language: target-language })
)

;; Get license details
(define-read-only (get-license (license-id uint))
    (map-get? licenses { license-id: license-id })
)

;; Check if license is valid (active and not expired)
(define-read-only (is-license-valid (license-id uint))
    (match (map-get? licenses { license-id: license-id })
        license (and
            (get active license)
            (< stacks-block-height (get expires-at license))
        )
        false
    )
)

;; Get works by creator
(define-read-only (get-creator-works (creator principal))
    (map-get? creator-works { creator: creator })
)

;; Get creator earnings
(define-read-only (get-creator-earnings (creator principal))
    (default-to { total-earned: u0 }
        (map-get? creator-earnings { creator: creator })
    )
)

;; Get current platform fee
(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

;; Get current work nonce
(define-read-only (get-work-count)
    (var-get work-id-nonce)
)

;; Get current license nonce
(define-read-only (get-license-count)
    (var-get license-id-nonce)
)

;; Get licenses for a work and language
(define-read-only (get-work-language-licenses (work-id uint) (target-language (string-ascii 20)))
    (map-get? work-language-licenses { work-id: work-id, target-language: target-language })
)
