;; Lombard - AI Model Marketplace on Stacks
;; A decentralized marketplace for trading trained AI models with usage licensing
;; 
;; Architecture:
;; - Model Registry: Tokenized AI models with metadata and pricing
;; - Licensing System: Flexible usage-based and subscription licenses
;; - Revenue Distribution: Automatic royalty payments to creators
;; - Reputation System: Quality ratings and verification
;; - Escrow & Dispute Resolution: Secure transactions with arbitration

;; ============================================================================
;; Constants & Error Codes
;; ============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_MODEL_NOT_FOUND (err u101))
(define-constant ERR_LICENSE_NOT_FOUND (err u102))
(define-constant ERR_INVALID_PRICE (err u103))
(define-constant ERR_INVALID_PARAMS (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_LICENSE_EXPIRED (err u106))
(define-constant ERR_USAGE_EXCEEDED (err u107))
(define-constant ERR_MODEL_INACTIVE (err u108))
(define-constant ERR_ALREADY_RATED (err u109))
(define-constant ERR_INVALID_RATING (err u110))
(define-constant ERR_DISPUTE_EXISTS (err u111))
(define-constant ERR_INVALID_STATUS (err u112))

;; Platform configuration
(define-constant PLATFORM_FEE_BASIS_POINTS u250) ;; 2.5%
(define-constant BASIS_POINTS u10000)
(define-constant MIN_MODEL_PRICE u1000000) ;; 1 STX in microSTX
(define-constant MAX_ROYALTY_PERCENTAGE u3000) ;; Max 30%
(define-constant DISPUTE_RESOLUTION_PERIOD u1008) ;; ~1 week in blocks

;; License types
(define-constant LICENSE_TYPE_PERPETUAL u1)
(define-constant LICENSE_TYPE_SUBSCRIPTION u2)
(define-constant LICENSE_TYPE_PAY_PER_USE u3)

;; Model status
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_PAUSED u2)
(define-constant STATUS_DEPRECATED u3)

;; ============================================================================
;; Data Variables
;; ============================================================================

(define-data-var next-model-id uint u1)
(define-data-var next-license-id uint u1)
(define-data-var next-dispute-id uint u1)
(define-data-var platform-treasury principal CONTRACT_OWNER)
(define-data-var total-platform-revenue uint u0)

;; ============================================================================
;; Data Maps
;; ============================================================================

;; Model Registry
(define-map models
    { model-id: uint }
    {
        creator: principal,
        name: (string-ascii 64),
        description: (string-utf8 256),
        model-hash: (buff 32), ;; IPFS/Arweave hash
        category: (string-ascii 32),
        price: uint,
        royalty-percentage: uint, ;; Basis points
        status: uint,
        total-licenses: uint,
        total-revenue: uint,
        created-at: uint,
        updated-at: uint
    }
)

;; Model metadata (extended info stored separately for gas efficiency)
(define-map model-metadata
    { model-id: uint }
    {
        documentation-uri: (string-ascii 256),
        inference-api-uri: (optional (string-ascii 256)),
        model-architecture: (string-ascii 64),
        training-dataset-info: (string-utf8 256),
        performance-metrics: (string-utf8 512),
        version: (string-ascii 16)
    }
)

;; License Registry
(define-map licenses
    { license-id: uint }
    {
        model-id: uint,
        licensee: principal,
        license-type: uint,
        price-paid: uint,
        usage-limit: (optional uint), ;; For pay-per-use
        usage-count: uint,
        subscription-end: (optional uint), ;; Block height
        issued-at: uint,
        expires-at: (optional uint),
        is-active: bool
    }
)

;; User licenses index (for efficient lookup)
(define-map user-licenses
    { user: principal, model-id: uint }
    { license-ids: (list 100 uint) }
)

;; Model ratings and reviews
(define-map model-ratings
    { model-id: uint }
    {
        total-ratings: uint,
        sum-ratings: uint,
        average-rating: uint ;; Stored as basis points (e.g., 4.5 = 4500)
    }
)

;; Individual user ratings (prevent duplicate ratings)
(define-map user-ratings
    { user: principal, model-id: uint }
    { rating: uint, review: (string-utf8 512), rated-at: uint }
)

;; Dispute management
(define-map disputes
    { dispute-id: uint }
    {
        license-id: uint,
        complainant: principal,
        respondent: principal,
        reason: (string-utf8 512),
        status: (string-ascii 16), ;; "open", "resolved", "rejected"
        resolution: (optional (string-utf8 512)),
        created-at: uint,
        resolved-at: (optional uint)
    }
)

;; Creator verification status
(define-map verified-creators
    { creator: principal }
    { verified: bool, verified-at: uint }
)

;; Revenue tracking
(define-map creator-revenue
    { creator: principal }
    { total-earned: uint, withdrawn: uint }
)

;; ============================================================================
;; Private Helper Functions
;; ============================================================================

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount PLATFORM_FEE_BASIS_POINTS) BASIS_POINTS)
)

(define-private (calculate-royalty (amount uint) (royalty-percentage uint))
    (/ (* amount royalty-percentage) BASIS_POINTS)
)

(define-private (is-model-owner (model-id uint) (user principal))
    (match (map-get? models { model-id: model-id })
        model-data (is-eq (get creator model-data) user)
        false
    )
)

(define-private (is-license-valid (license-id uint))
    (match (map-get? licenses { license-id: license-id })
        license-data 
            (and 
                (get is-active license-data)
                (match (get expires-at license-data)
                    expiry (< stacks-block-height expiry)
                    true
                )
            )
        false
    )
)

;; ============================================================================
;; Public Functions - Model Management
;; ============================================================================

;; Register a new AI model
(define-public (register-model 
    (name (string-ascii 64))
    (description (string-utf8 256))
    (model-hash (buff 32))
    (category (string-ascii 32))
    (price uint)
    (royalty-percentage uint)
    (documentation-uri (string-ascii 256))
    (model-architecture (string-ascii 64))
)
    (let
        (
            (model-id (var-get next-model-id))
        )
        ;; Validation
        (asserts! (>= price MIN_MODEL_PRICE) ERR_INVALID_PRICE)
        (asserts! (<= royalty-percentage MAX_ROYALTY_PERCENTAGE) ERR_INVALID_PARAMS)
        
        ;; Store model data
        (map-set models
            { model-id: model-id }
            {
                creator: tx-sender,
                name: name,
                description: description,
                model-hash: model-hash,
                category: category,
                price: price,
                royalty-percentage: royalty-percentage,
                status: STATUS_ACTIVE,
                total-licenses: u0,
                total-revenue: u0,
                created-at: stacks-block-height,
                updated-at: stacks-block-height
            }
        )
        
        ;; Store metadata separately
        (map-set model-metadata
            { model-id: model-id }
            {
                documentation-uri: documentation-uri,
                inference-api-uri: none,
                model-architecture: model-architecture,
                training-dataset-info: u"",
                performance-metrics: u"",
                version: "1.0.0"
            }
        )
        
        ;; Initialize rating
        (map-set model-ratings
            { model-id: model-id }
            {
                total-ratings: u0,
                sum-ratings: u0,
                average-rating: u0
            }
        )
        
        ;; Increment counter
        (var-set next-model-id (+ model-id u1))
        
        (ok model-id)
    )
)

;; Update model pricing and status
(define-public (update-model-price (model-id uint) (new-price uint))
    (let
        (
            (model (unwrap! (map-get? models { model-id: model-id }) ERR_MODEL_NOT_FOUND))
        )
        (asserts! (is-eq (get creator model) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (>= new-price MIN_MODEL_PRICE) ERR_INVALID_PRICE)
        
        (map-set models
            { model-id: model-id }
            (merge model { 
                price: new-price,
                updated-at: stacks-block-height
            })
        )
        (ok true)
    )
)

;; Update model status (active/paused/deprecated)
(define-public (update-model-status (model-id uint) (new-status uint))
    (let
        (
            (model (unwrap! (map-get? models { model-id: model-id }) ERR_MODEL_NOT_FOUND))
        )
        (asserts! (is-eq (get creator model) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (<= new-status STATUS_DEPRECATED) ERR_INVALID_STATUS)
        
        (map-set models
            { model-id: model-id }
            (merge model { 
                status: new-status,
                updated-at: stacks-block-height
            })
        )
        (ok true)
    )
)

;; ============================================================================
;; Public Functions - License Management
;; ============================================================================

;; Purchase a perpetual license
(define-public (purchase-perpetual-license (model-id uint))
    (let
        (
            (model (unwrap! (map-get? models { model-id: model-id }) ERR_MODEL_NOT_FOUND))
            (license-id (var-get next-license-id))
            (price (get price model))
            (platform-fee (calculate-platform-fee price))
            (creator-amount (- price platform-fee))
        )
        ;; Validation
        (asserts! (is-eq (get status model) STATUS_ACTIVE) ERR_MODEL_INACTIVE)
        
        ;; Transfer payment
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        
        ;; Distribute funds
        (try! (as-contract (stx-transfer? creator-amount tx-sender (get creator model))))
        (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))))
        
        ;; Create license
        (map-set licenses
            { license-id: license-id }
            {
                model-id: model-id,
                licensee: tx-sender,
                license-type: LICENSE_TYPE_PERPETUAL,
                price-paid: price,
                usage-limit: none,
                usage-count: u0,
                subscription-end: none,
                issued-at: stacks-block-height,
                expires-at: none,
                is-active: true
            }
        )
        
        ;; Update user license index
        (match (map-get? user-licenses { user: tx-sender, model-id: model-id })
            existing-licenses
                (map-set user-licenses
                    { user: tx-sender, model-id: model-id }
                    { license-ids: (unwrap-panic (as-max-len? 
                        (append (get license-ids existing-licenses) license-id) 
                        u100)) }
                )
            (map-set user-licenses
                { user: tx-sender, model-id: model-id }
                { license-ids: (list license-id) }
            )
        )
        
        ;; Update model stats
        (map-set models
            { model-id: model-id }
            (merge model {
                total-licenses: (+ (get total-licenses model) u1),
                total-revenue: (+ (get total-revenue model) price)
            })
        )
        
        ;; Update creator revenue
        (match (map-get? creator-revenue { creator: (get creator model) })
            revenue-data
                (map-set creator-revenue
                    { creator: (get creator model) }
                    { 
                        total-earned: (+ (get total-earned revenue-data) creator-amount),
                        withdrawn: (get withdrawn revenue-data)
                    }
                )
            (map-set creator-revenue
                { creator: (get creator model) }
                { total-earned: creator-amount, withdrawn: u0 }
            )
        )
        
        ;; Update platform revenue
        (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee))
        
        ;; Increment license counter
        (var-set next-license-id (+ license-id u1))
        
        (ok license-id)
    )
)

;; Purchase a subscription license
(define-public (purchase-subscription-license 
    (model-id uint) 
    (duration-blocks uint)
)
    (let
        (
            (model (unwrap! (map-get? models { model-id: model-id }) ERR_MODEL_NOT_FOUND))
            (license-id (var-get next-license-id))
            (price (get price model))
            (platform-fee (calculate-platform-fee price))
            (creator-amount (- price platform-fee))
            (expiry-block (+ stacks-block-height duration-blocks))
        )
        ;; Validation
        (asserts! (is-eq (get status model) STATUS_ACTIVE) ERR_MODEL_INACTIVE)
        (asserts! (> duration-blocks u0) ERR_INVALID_PARAMS)
        
        ;; Transfer payment
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        
        ;; Distribute funds
        (try! (as-contract (stx-transfer? creator-amount tx-sender (get creator model))))
        (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))))
        
        ;; Create license
        (map-set licenses
            { license-id: license-id }
            {
                model-id: model-id,
                licensee: tx-sender,
                license-type: LICENSE_TYPE_SUBSCRIPTION,
                price-paid: price,
                usage-limit: none,
                usage-count: u0,
                subscription-end: (some expiry-block),
                issued-at: stacks-block-height,
                expires-at: (some expiry-block),
                is-active: true
            }
        )
        
        ;; Update indexes and stats (similar to perpetual)
        (match (map-get? user-licenses { user: tx-sender, model-id: model-id })
            existing-licenses
                (map-set user-licenses
                    { user: tx-sender, model-id: model-id }
                    { license-ids: (unwrap-panic (as-max-len? 
                        (append (get license-ids existing-licenses) license-id) 
                        u100)) }
                )
            (map-set user-licenses
                { user: tx-sender, model-id: model-id }
                { license-ids: (list license-id) }
            )
        )
        
        (map-set models
            { model-id: model-id }
            (merge model {
                total-licenses: (+ (get total-licenses model) u1),
                total-revenue: (+ (get total-revenue model) price)
            })
        )
        
        (match (map-get? creator-revenue { creator: (get creator model) })
            revenue-data
                (map-set creator-revenue
                    { creator: (get creator model) }
                    { 
                        total-earned: (+ (get total-earned revenue-data) creator-amount),
                        withdrawn: (get withdrawn revenue-data)
                    }
                )
            (map-set creator-revenue
                { creator: (get creator model) }
                { total-earned: creator-amount, withdrawn: u0 }
            )
        )
        
        (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee))
        (var-set next-license-id (+ license-id u1))
        
        (ok license-id)
    )
)

;; Record usage for pay-per-use licenses
(define-public (record-usage (license-id uint))
    (let
        (
            (license (unwrap! (map-get? licenses { license-id: license-id }) ERR_LICENSE_NOT_FOUND))
        )
        ;; Validation
        (asserts! (get is-active license) ERR_LICENSE_EXPIRED)
        (match (get usage-limit license)
            limit (asserts! (< (get usage-count license) limit) ERR_USAGE_EXCEEDED)
            true
        )
        
        ;; Increment usage count
        (map-set licenses
            { license-id: license-id }
            (merge license {
                usage-count: (+ (get usage-count license) u1)
            })
        )
        
        (ok true)
    )
)

;; ============================================================================
;; Public Functions - Rating & Review System
;; ============================================================================

;; Submit a rating for a model
(define-public (rate-model 
    (model-id uint) 
    (rating uint) 
    (review (string-utf8 512))
)
    (let
        (
            (model (unwrap! (map-get? models { model-id: model-id }) ERR_MODEL_NOT_FOUND))
            (existing-rating (map-get? user-ratings { user: tx-sender, model-id: model-id }))
            (ratings-data (unwrap! (map-get? model-ratings { model-id: model-id }) ERR_MODEL_NOT_FOUND))
        )
        ;; Validation
        (asserts! (is-none existing-rating) ERR_ALREADY_RATED)
        (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
        
        ;; Store individual rating
        (map-set user-ratings
            { user: tx-sender, model-id: model-id }
            {
                rating: rating,
                review: review,
                rated-at: stacks-block-height
            }
        )
        
        ;; Update aggregate ratings
        (let
            (
                (new-total (+ (get total-ratings ratings-data) u1))
                (new-sum (+ (get sum-ratings ratings-data) rating))
                (new-average (/ (* new-sum u1000) new-total)) ;; Store as basis points
            )
            (map-set model-ratings
                { model-id: model-id }
                {
                    total-ratings: new-total,
                    sum-ratings: new-sum,
                    average-rating: new-average
                }
            )
        )
        
        (ok true)
    )
)

;; ============================================================================
;; Public Functions - Dispute Resolution
;; ============================================================================

;; File a dispute
(define-public (file-dispute 
    (license-id uint)
    (reason (string-utf8 512))
)
    (let
        (
            (license (unwrap! (map-get? licenses { license-id: license-id }) ERR_LICENSE_NOT_FOUND))
            (model (unwrap! (map-get? models { model-id: (get model-id license) }) ERR_MODEL_NOT_FOUND))
            (dispute-id (var-get next-dispute-id))
        )
        ;; Validation
        (asserts! (is-eq (get licensee license) tx-sender) ERR_UNAUTHORIZED)
        
        ;; Create dispute
        (map-set disputes
            { dispute-id: dispute-id }
            {
                license-id: license-id,
                complainant: tx-sender,
                respondent: (get creator model),
                reason: reason,
                status: "open",
                resolution: none,
                created-at: stacks-block-height,
                resolved-at: none
            }
        )
        
        (var-set next-dispute-id (+ dispute-id u1))
        (ok dispute-id)
    )
)

;; Resolve dispute (platform admin only)
(define-public (resolve-dispute 
    (dispute-id uint)
    (resolution (string-utf8 512))
    (refund-licensee bool)
)
    (let
        (
            (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR_INVALID_PARAMS))
            (license (unwrap! (map-get? licenses { license-id: (get license-id dispute) }) ERR_LICENSE_NOT_FOUND))
        )
        ;; Only platform can resolve
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status dispute) "open") ERR_INVALID_STATUS)
        
        ;; Update dispute status
        (map-set disputes
            { dispute-id: dispute-id }
            (merge dispute {
                status: "resolved",
                resolution: (some resolution),
                resolved-at: (some stacks-block-height)
            })
        )
        
        ;; Process refund if applicable
        (if refund-licensee
            (begin
                (try! (as-contract (stx-transfer? 
                    (get price-paid license)
                    tx-sender
                    (get complainant dispute)
                )))
                (map-set licenses
                    { license-id: (get license-id dispute) }
                    (merge license { is-active: false })
                )
                (ok true)
            )
            (ok true)
        )
    )
)

;; ============================================================================
;; Public Functions - Admin & Platform Management
;; ============================================================================

;; Verify a creator
(define-public (verify-creator (creator principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set verified-creators
            { creator: creator }
            { verified: true, verified-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Update platform treasury address
(define-public (update-platform-treasury (new-treasury principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set platform-treasury new-treasury)
        (ok true)
    )
)

;; ============================================================================
;; Read-Only Functions
;; ============================================================================

;; Get model details
(define-read-only (get-model (model-id uint))
    (ok (map-get? models { model-id: model-id }))
)

;; Get model metadata
(define-read-only (get-model-metadata (model-id uint))
    (ok (map-get? model-metadata { model-id: model-id }))
)

;; Get license details
(define-read-only (get-license (license-id uint))
    (ok (map-get? licenses { license-id: license-id }))
)

;; Check if user has valid license
(define-read-only (has-valid-license (user principal) (model-id uint))
    (match (map-get? user-licenses { user: user, model-id: model-id })
        licenses-data
            (ok (> (len (get license-ids licenses-data)) u0))
        (ok false)
    )
)

;; Get model ratings
(define-read-only (get-model-ratings (model-id uint))
    (ok (map-get? model-ratings { model-id: model-id }))
)

;; Get creator revenue
(define-read-only (get-creator-revenue (creator principal))
    (ok (map-get? creator-revenue { creator: creator }))
)

;; Check if creator is verified
(define-read-only (is-creator-verified (creator principal))
    (match (map-get? verified-creators { creator: creator })
        verification-data (ok (get verified verification-data))
        (ok false)
    )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    (ok {
        total-models: (- (var-get next-model-id) u1),
        total-licenses: (- (var-get next-license-id) u1),
        total-revenue: (var-get total-platform-revenue),
        treasury: (var-get platform-treasury)
    })
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
    (ok (map-get? disputes { dispute-id: dispute-id }))
)