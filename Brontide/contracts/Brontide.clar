;; Brontide - Virtual Art Gallery Platform
;; A sophisticated NFT exhibition and sales platform with dynamic curation economics
;; Introduces novel DeFi mechanics: curator staking, dynamic pricing, time-locked exhibitions, and layered revenue sharing

;; ========================================
;; Constants & Error Codes
;; ========================================

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-exhibition-closed (err u106))
(define-constant err-exhibition-active (err u107))
(define-constant err-not-for-sale (err u108))
(define-constant err-insufficient-stake (err u109))
(define-constant err-artwork-sold (err u110))
(define-constant err-withdrawal-locked (err u111))
(define-constant err-invalid-price (err u112))
(define-constant err-curator-exists (err u113))
(define-constant err-exhibition-not-started (err u114))

;; Platform parameters
(define-constant min-curator-stake u1000000) ;; 1 STX minimum stake
(define-constant platform-fee-bps u250) ;; 2.5% platform fee
(define-constant curator-fee-bps u500) ;; 5% curator fee
(define-constant max-artworks-per-exhibition u50)
(define-constant exhibition-min-duration u144) ;; ~1 day in blocks
(define-constant stake-lock-period u1008) ;; ~7 days in blocks

;; ========================================
;; Data Variables
;; ========================================

(define-data-var next-exhibition-id uint u1)
(define-data-var next-artwork-id uint u1)
(define-data-var platform-treasury principal contract-owner)
(define-data-var total-platform-revenue uint u0)
(define-data-var paused bool false)

;; ========================================
;; Data Maps
;; ========================================

;; Curator registry with reputation and staking
(define-map curators
    principal
    {
        stake: uint,
        reputation-score: uint,
        total-sales: uint,
        exhibitions-curated: uint,
        stake-locked-until: uint,
        active: bool
    }
)

;; Exhibition data
(define-map exhibitions
    uint
    {
        curator: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        start-block: uint,
        end-block: uint,
        total-artworks: uint,
        total-sales: uint,
        total-revenue: uint,
        featured: bool,
        active: bool
    }
)

;; Artwork metadata and sales data
(define-map artworks
    uint
    {
        exhibition-id: uint,
        artist: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        metadata-uri: (string-ascii 256),
        base-price: uint,
        current-price: uint,
        price-multiplier: uint, ;; Dynamic pricing: 100 = 1.0x
        owner: principal,
        for-sale: bool,
        sold: bool,
        sale-count: uint,
        last-sale-block: uint
    }
)

;; Artwork sale history for provenance
(define-map artwork-sales
    { artwork-id: uint, sale-index: uint }
    {
        seller: principal,
        buyer: principal,
        price: uint,
        block-height: uint,
        exhibition-id: uint
    }
)

;; Revenue splits tracking
(define-map revenue-shares
    { exhibition-id: uint, recipient: principal }
    {
        total-earned: uint,
        withdrawn: uint,
        pending: uint
    }
)

;; Visitor engagement tracking (for reputation)
(define-map exhibition-visitors
    { exhibition-id: uint, visitor: principal }
    {
        visits: uint,
        last-visit: uint
    }
)

;; Curator withdrawal tracking
(define-map curator-earnings
    principal
    {
        total-earned: uint,
        total-withdrawn: uint,
        pending: uint
    }
)

;; ========================================
;; Private Helper Functions
;; ========================================

(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (calculate-fee (amount uint) (fee-bps uint))
    (/ (* amount fee-bps) u10000)
)

(define-private (is-exhibition-active (exhibition-id uint))
    (match (map-get? exhibitions exhibition-id)
        exhibition
        (let
            (
                (current-block stacks-block-height)
            )
            (and
                (get active exhibition)
                (>= current-block (get start-block exhibition))
                (<= current-block (get end-block exhibition))
            )
        )
        false
    )
)

(define-private (update-curator-reputation (curator principal) (sale-amount uint))
    (match (map-get? curators curator)
        curator-data
        (begin
            (map-set curators curator
                (merge curator-data {
                    reputation-score: (+ (get reputation-score curator-data) (/ sale-amount u100000)),
                    total-sales: (+ (get total-sales curator-data) u1)
                })
            )
            true
        )
        false
    )
)

(define-private (calculate-dynamic-price (base-price uint) (multiplier uint))
    (/ (* base-price multiplier) u100)
)

(define-private (update-revenue-share (exhibition-id uint) (recipient principal) (amount uint))
    (begin
        (let
            (
                (share-key { exhibition-id: exhibition-id, recipient: recipient })
                (current-share (default-to 
                    { total-earned: u0, withdrawn: u0, pending: u0 }
                    (map-get? revenue-shares share-key)
                ))
            )
            (map-set revenue-shares share-key
                {
                    total-earned: (+ (get total-earned current-share) amount),
                    withdrawn: (get withdrawn current-share),
                    pending: (+ (get pending current-share) amount)
                }
            )
        )
        true
    )
)

;; ========================================
;; Curator Management
;; ========================================

(define-public (register-curator (stake-amount uint))
    (let
        (
            (existing-curator (map-get? curators tx-sender))
        )
        (asserts! (is-none existing-curator) err-curator-exists)
        (asserts! (>= stake-amount min-curator-stake) err-insufficient-stake)
        (asserts! (not (var-get paused)) err-unauthorized)
        
        ;; Transfer stake to contract
        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
        
        ;; Register curator
        (map-set curators tx-sender {
            stake: stake-amount,
            reputation-score: u0,
            total-sales: u0,
            exhibitions-curated: u0,
            stake-locked-until: (+ stacks-block-height stake-lock-period),
            active: true
        })
        
        (ok true)
    )
)

(define-public (add-curator-stake (additional-stake uint))
    (let
        (
            (curator-data (unwrap! (map-get? curators tx-sender) err-not-found))
        )
        (asserts! (get active curator-data) err-unauthorized)
        (asserts! (> additional-stake u0) err-invalid-params)
        
        ;; Transfer additional stake
        (try! (stx-transfer? additional-stake tx-sender (as-contract tx-sender)))
        
        ;; Update stake
        (map-set curators tx-sender
            (merge curator-data {
                stake: (+ (get stake curator-data) additional-stake),
                stake-locked-until: (+ stacks-block-height stake-lock-period)
            })
        )
        
        (ok true)
    )
)

(define-public (withdraw-curator-stake (amount uint))
    (let
        (
            (curator-data (unwrap! (map-get? curators tx-sender) err-not-found))
            (current-block stacks-block-height)
            (curator-address tx-sender)
        )
        (asserts! (>= current-block (get stake-locked-until curator-data)) err-withdrawal-locked)
        (asserts! (<= amount (get stake curator-data)) err-insufficient-funds)
        (asserts! (>= (- (get stake curator-data) amount) min-curator-stake) err-insufficient-stake)
        
        ;; Transfer stake back
        (try! (as-contract (stx-transfer? amount tx-sender curator-address)))
        
        ;; Update stake
        (map-set curators curator-address
            (merge curator-data {
                stake: (- (get stake curator-data) amount)
            })
        )
        
        (ok true)
    )
)

;; ========================================
;; Exhibition Management
;; ========================================

(define-public (create-exhibition 
    (title (string-ascii 100))
    (description (string-utf8 500))
    (duration-blocks uint))
    (let
        (
            (exhibition-id (var-get next-exhibition-id))
            (curator-data (unwrap! (map-get? curators tx-sender) err-unauthorized))
            (start-block (+ stacks-block-height u1))
            (end-block (+ start-block duration-blocks))
        )
        (asserts! (get active curator-data) err-unauthorized)
        (asserts! (>= duration-blocks exhibition-min-duration) err-invalid-params)
        (asserts! (not (var-get paused)) err-unauthorized)
        
        ;; Create exhibition
        (map-set exhibitions exhibition-id {
            curator: tx-sender,
            title: title,
            description: description,
            start-block: start-block,
            end-block: end-block,
            total-artworks: u0,
            total-sales: u0,
            total-revenue: u0,
            featured: false,
            active: true
        })
        
        ;; Update curator stats
        (map-set curators tx-sender
            (merge curator-data {
                exhibitions-curated: (+ (get exhibitions-curated curator-data) u1)
            })
        )
        
        ;; Increment exhibition ID
        (var-set next-exhibition-id (+ exhibition-id u1))
        
        (ok exhibition-id)
    )
)

(define-public (close-exhibition (exhibition-id uint))
    (let
        (
            (exhibition (unwrap! (map-get? exhibitions exhibition-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get curator exhibition)) err-unauthorized)
        (asserts! (get active exhibition) err-exhibition-closed)
        
        ;; Close exhibition
        (map-set exhibitions exhibition-id
            (merge exhibition { active: false })
        )
        
        (ok true)
    )
)

;; ========================================
;; Artwork Management
;; ========================================

(define-public (add-artwork-to-exhibition
    (exhibition-id uint)
    (title (string-ascii 100))
    (description (string-utf8 500))
    (metadata-uri (string-ascii 256))
    (base-price uint))
    (let
        (
            (artwork-id (var-get next-artwork-id))
            (exhibition (unwrap! (map-get? exhibitions exhibition-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get curator exhibition)) err-unauthorized)
        (asserts! (get active exhibition) err-exhibition-closed)
        (asserts! (< (get total-artworks exhibition) max-artworks-per-exhibition) err-invalid-params)
        (asserts! (> base-price u0) err-invalid-price)
        (asserts! (not (var-get paused)) err-unauthorized)
        
        ;; Create artwork
        (map-set artworks artwork-id {
            exhibition-id: exhibition-id,
            artist: tx-sender,
            title: title,
            description: description,
            metadata-uri: metadata-uri,
            base-price: base-price,
            current-price: base-price,
            price-multiplier: u100,
            owner: tx-sender,
            for-sale: true,
            sold: false,
            sale-count: u0,
            last-sale-block: u0
        })
        
        ;; Update exhibition stats
        (map-set exhibitions exhibition-id
            (merge exhibition {
                total-artworks: (+ (get total-artworks exhibition) u1)
            })
        )
        
        ;; Increment artwork ID
        (var-set next-artwork-id (+ artwork-id u1))
        
        (ok artwork-id)
    )
)

(define-public (set-artwork-price (artwork-id uint) (new-price uint) (multiplier uint))
    (let
        (
            (artwork (unwrap! (map-get? artworks artwork-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner artwork)) err-unauthorized)
        (asserts! (> new-price u0) err-invalid-price)
        (asserts! (and (>= multiplier u50) (<= multiplier u500)) err-invalid-params)
        
        ;; Update pricing
        (map-set artworks artwork-id
            (merge artwork {
                base-price: new-price,
                current-price: (calculate-dynamic-price new-price multiplier),
                price-multiplier: multiplier
            })
        )
        
        (ok true)
    )
)

(define-public (toggle-artwork-sale (artwork-id uint))
    (let
        (
            (artwork (unwrap! (map-get? artworks artwork-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner artwork)) err-unauthorized)
        (asserts! (not (get sold artwork)) err-artwork-sold)
        
        ;; Toggle sale status
        (map-set artworks artwork-id
            (merge artwork {
                for-sale: (not (get for-sale artwork))
            })
        )
        
        (ok true)
    )
)

;; ========================================
;; Purchase & Sales Logic
;; ========================================

(define-public (purchase-artwork (artwork-id uint))
    (let
        (
            (artwork (unwrap! (map-get? artworks artwork-id) err-not-found))
            (exhibition (unwrap! (map-get? exhibitions (get exhibition-id artwork)) err-not-found))
            (purchase-price (get current-price artwork))
            (platform-fee (calculate-fee purchase-price platform-fee-bps))
            (curator-fee (calculate-fee purchase-price curator-fee-bps))
            (artist-payment (- purchase-price (+ platform-fee curator-fee)))
            (seller (get owner artwork))
        )
        (asserts! (not (is-eq tx-sender seller)) err-unauthorized)
        (asserts! (get for-sale artwork) err-not-for-sale)
        (asserts! (not (get sold artwork)) err-artwork-sold)
        (asserts! (is-exhibition-active (get exhibition-id artwork)) err-exhibition-closed)
        (asserts! (not (var-get paused)) err-unauthorized)
        
        ;; Transfer payment from buyer
        (try! (stx-transfer? purchase-price tx-sender (as-contract tx-sender)))
        
        ;; Distribute payments
        (try! (as-contract (stx-transfer? artist-payment tx-sender seller)))
        (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))))
        
        ;; Update revenue shares
        (update-revenue-share (get exhibition-id artwork) (get curator exhibition) curator-fee)
        
        ;; Record sale in history
        (map-set artwork-sales 
            { artwork-id: artwork-id, sale-index: (get sale-count artwork) }
            {
                seller: seller,
                buyer: tx-sender,
                price: purchase-price,
                block-height: stacks-block-height,
                exhibition-id: (get exhibition-id artwork)
            }
        )
        
        ;; Update artwork ownership and stats
        (map-set artworks artwork-id
            (merge artwork {
                owner: tx-sender,
                sold: true,
                for-sale: false,
                sale-count: (+ (get sale-count artwork) u1),
                last-sale-block: stacks-block-height
            })
        )
        
        ;; Update exhibition stats
        (map-set exhibitions (get exhibition-id artwork)
            (merge exhibition {
                total-sales: (+ (get total-sales exhibition) u1),
                total-revenue: (+ (get total-revenue exhibition) purchase-price)
            })
        )
        
        ;; Update curator reputation
        (update-curator-reputation (get curator exhibition) purchase-price)
        
        ;; Update platform revenue
        (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee))
        
        (ok true)
    )
)

;; ========================================
;; Revenue Withdrawal
;; ========================================

(define-public (withdraw-curator-earnings (exhibition-id uint))
    (let
        (
            (exhibition (unwrap! (map-get? exhibitions exhibition-id) err-not-found))
            (curator-address tx-sender)
            (share-key { exhibition-id: exhibition-id, recipient: curator-address })
            (share-data (unwrap! (map-get? revenue-shares share-key) err-not-found))
            (pending-amount (get pending share-data))
        )
        (asserts! (is-eq curator-address (get curator exhibition)) err-unauthorized)
        (asserts! (> pending-amount u0) err-insufficient-funds)
        
        ;; Transfer earnings
        (try! (as-contract (stx-transfer? pending-amount tx-sender curator-address)))
        
        ;; Update share data
        (map-set revenue-shares share-key
            {
                total-earned: (get total-earned share-data),
                withdrawn: (+ (get withdrawn share-data) pending-amount),
                pending: u0
            }
        )
        
        (ok pending-amount)
    )
)

;; ========================================
;; Engagement & Analytics
;; ========================================

(define-public (visit-exhibition (exhibition-id uint))
    (let
        (
            (exhibition (unwrap! (map-get? exhibitions exhibition-id) err-not-found))
            (visitor-key { exhibition-id: exhibition-id, visitor: tx-sender })
            (current-visits (default-to 
                { visits: u0, last-visit: u0 }
                (map-get? exhibition-visitors visitor-key)
            ))
        )
        (asserts! (is-exhibition-active exhibition-id) err-exhibition-not-started)
        
        ;; Record visit
        (map-set exhibition-visitors visitor-key
            {
                visits: (+ (get visits current-visits) u1),
                last-visit: stacks-block-height
            }
        )
        
        (ok true)
    )
)

;; ========================================
;; Admin Functions
;; ========================================

(define-public (set-platform-treasury (new-treasury principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (var-set platform-treasury new-treasury)
        (ok true)
    )
)

(define-public (toggle-pause)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (var-set paused (not (var-get paused)))
        (ok (var-get paused))
    )
)

(define-public (feature-exhibition (exhibition-id uint) (featured bool))
    (let
        (
            (exhibition (unwrap! (map-get? exhibitions exhibition-id) err-not-found))
        )
        (asserts! (is-contract-owner) err-owner-only)
        
        (map-set exhibitions exhibition-id
            (merge exhibition { featured: featured })
        )
        
        (ok true)
    )
)

;; ========================================
;; Read-Only Functions
;; ========================================

(define-read-only (get-curator (curator principal))
    (ok (map-get? curators curator))
)

(define-read-only (get-exhibition (exhibition-id uint))
    (ok (map-get? exhibitions exhibition-id))
)

(define-read-only (get-artwork (artwork-id uint))
    (ok (map-get? artworks artwork-id))
)

(define-read-only (get-artwork-sale (artwork-id uint) (sale-index uint))
    (ok (map-get? artwork-sales { artwork-id: artwork-id, sale-index: sale-index }))
)

(define-read-only (get-revenue-share (exhibition-id uint) (recipient principal))
    (ok (map-get? revenue-shares { exhibition-id: exhibition-id, recipient: recipient }))
)

(define-read-only (get-visitor-stats (exhibition-id uint) (visitor principal))
    (ok (map-get? exhibition-visitors { exhibition-id: exhibition-id, visitor: visitor }))
)

(define-read-only (get-platform-stats)
    (ok {
        total-revenue: (var-get total-platform-revenue),
        treasury: (var-get platform-treasury),
        paused: (var-get paused),
        next-exhibition-id: (var-get next-exhibition-id),
        next-artwork-id: (var-get next-artwork-id)
    })
)

(define-read-only (is-exhibition-live (exhibition-id uint))
    (ok (is-exhibition-active exhibition-id))
)

(define-read-only (get-artwork-current-price (artwork-id uint))
    (match (map-get? artworks artwork-id)
        artwork (ok (get current-price artwork))
        err-not-found
    )
)