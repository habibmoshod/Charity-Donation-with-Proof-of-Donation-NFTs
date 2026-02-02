(impl-trait .sip009-nft-trait.nft-trait)

(define-non-fungible-token donation-proof uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-charity-not-found (err u102))
(define-constant err-charity-not-active (err u103))
(define-constant err-insufficient-donation (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-donation (err u106))
(define-constant err-campaign-not-found (err u107))
(define-constant err-campaign-ended (err u108))
(define-constant err-invalid-campaign (err u109))
(define-constant err-not-charity-owner (err u110))
(define-constant err-contract-paused (err u111))

(define-constant milestone-bronze u1000000)
(define-constant milestone-silver u10000000)
(define-constant milestone-gold u100000000)
(define-constant milestone-platinum u1000000000)

(define-data-var last-token-id uint u0)
(define-data-var total-donations uint u0)
(define-data-var charity-count uint u0)
(define-data-var campaign-count uint u0)
(define-data-var paused bool false)

(define-map charities
    { charity-id: uint }
    {
        name: (string-ascii 64),
        description: (string-ascii 256),
        wallet: principal,
        total-raised: uint,
        is-active: bool,
        created-at: uint
    }
)

(define-map donations
    { donation-id: uint }
    {
        donor: principal,
        charity-id: uint,
        amount: uint,
        timestamp: uint,
        nft-id: uint,
        message: (optional (string-ascii 140))
    }
)

(define-map charity-donors
    { charity-id: uint, donor: principal }
    {
        total-donated: uint,
        donation-count: uint,
        first-donation: uint
    }
)

(define-map donor-stats
    { donor: principal }
    {
        total-donated: uint,
        charities-supported: uint,
        donations-count: uint
    }
)

(define-map token-uris { token-id: uint } { uri: (optional (string-ascii 256)) })

(define-map donor-milestones
    { donor: principal }
    {
        bronze-achieved: bool,
        silver-achieved: bool,
        gold-achieved: bool,
        platinum-achieved: bool,
        highest-milestone: (string-ascii 16)
    }
)

(define-map charity-managers
    { charity-id: uint, manager: principal }
    { active: bool }
)

(define-map campaigns
    { campaign-id: uint }
    {
        charity-id: uint,
        title: (string-ascii 64),
        description: (string-ascii 256),
        goal-amount: uint,
        deadline: uint,
        total-raised: uint,
        donor-count: uint,
        is-active: bool,
        created-at: uint
    }
)

(define-map campaign-donations
    { campaign-id: uint, donation-id: uint }
    { amount: uint, donor: principal }
)

(define-map matching-pools
    { campaign-id: uint }
    { balance: uint }
)

(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

(define-read-only (get-token-uri (token-id uint))
    (ok (get uri (default-to { uri: none } (map-get? token-uris { token-id: token-id }))))
)

(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? donation-proof token-id))
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) err-not-token-owner)
        (nft-transfer? donation-proof token-id sender recipient)
    )
)

(define-public (set-token-uri (token-id uint) (uri (optional (string-ascii 256))))
    (let
        (
            (owner (nft-get-owner? donation-proof token-id))
        )
        (asserts! (is-some owner) err-not-token-owner)
        (asserts! (is-eq tx-sender (unwrap! owner err-not-token-owner)) err-not-token-owner)
        (map-set token-uris { token-id: token-id } { uri: uri })
        (ok true)
    )
)

(define-private (check-and-update-milestones (donor principal) (new-total uint))
    (let
        (
            (current-milestones (default-to 
                { 
                    bronze-achieved: false, 
                    silver-achieved: false, 
                    gold-achieved: false, 
                    platinum-achieved: false,
                    highest-milestone: "none" 
                }
                (map-get? donor-milestones { donor: donor })
            ))
            (is-bronze (>= new-total milestone-bronze))
            (is-silver (>= new-total milestone-silver))
            (is-gold (>= new-total milestone-gold))
            (is-platinum (>= new-total milestone-platinum))
            (new-highest (if is-platinum "platinum"
                           (if is-gold "gold"
                             (if is-silver "silver"
                               (if is-bronze "bronze" "none")))))
        )
        (map-set donor-milestones
            { donor: donor }
            {
                bronze-achieved: is-bronze,
                silver-achieved: is-silver,
                gold-achieved: is-gold,
                platinum-achieved: is-platinum,
                highest-milestone: new-highest
            }
        )
        new-highest
    )
)

(define-read-only (is-charity-manager (charity-id uint) (manager principal))
    (match (map-get? charity-managers { charity-id: charity-id, manager: manager })
        entry (get active entry)
        false
    )
)

(define-private (get-milestone-nft-uri (milestone-tier (string-ascii 16)))
    (if (is-eq milestone-tier "platinum")
        "donation-proof-platinum"
        (if (is-eq milestone-tier "gold")
            "donation-proof-gold"
            (if (is-eq milestone-tier "silver")
                "donation-proof-silver"
                (if (is-eq milestone-tier "bronze")
                    "donation-proof-bronze"
                    "donation-proof-nft")))))

(define-public (register-charity 
    (name (string-ascii 64))
    (description (string-ascii 256))
    (wallet principal)
)
    (let
        (
            (charity-id (+ (var-get charity-count) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (map-get? charities { charity-id: charity-id })) err-already-exists)
        
        (map-set charities
            { charity-id: charity-id }
            {
                name: name,
                description: description,
                wallet: wallet,
                total-raised: u0,
                is-active: true,
                created-at: stacks-block-height
            }
        )
        
        (var-set charity-count charity-id)
        (ok charity-id)
    )
)

(define-public (set-charity-manager (charity-id uint) (manager principal) (active bool))
    (let
        (
            (charity (unwrap! (map-get? charities { charity-id: charity-id }) err-charity-not-found))
        )
        (asserts! (is-eq tx-sender (get wallet charity)) err-not-charity-owner)
        (map-set charity-managers
            { charity-id: charity-id, manager: manager }
            { active: active }
        )
        (ok true)
    )
)

(define-public (update-charity-status (charity-id uint) (active bool))
    (let
        (
            (charity (unwrap! (map-get? charities { charity-id: charity-id }) err-charity-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set charities
            { charity-id: charity-id }
            (merge charity { is-active: active })
        )
        (ok true)
    )
)

(define-public (create-campaign
    (charity-id uint)
    (title (string-ascii 64))
    (description (string-ascii 256))
    (goal-amount uint)
    (duration-blocks uint)
)
    (let
        (
            (charity (unwrap! (map-get? charities { charity-id: charity-id }) err-charity-not-found))
            (campaign-id (+ (var-get campaign-count) u1))
            (deadline (+ stacks-block-height duration-blocks))
        )
        (asserts! (not (var-get paused)) err-contract-paused)
        (asserts! (or (is-eq tx-sender (get wallet charity)) (is-charity-manager charity-id tx-sender)) err-not-charity-owner)
        (asserts! (> goal-amount u0) err-invalid-campaign)
        (asserts! (> duration-blocks u0) err-invalid-campaign)
        
        (map-set campaigns
            { campaign-id: campaign-id }
            {
                charity-id: charity-id,
                title: title,
                description: description,
                goal-amount: goal-amount,
                deadline: deadline,
                total-raised: u0,
                donor-count: u0,
                is-active: true,
                created-at: stacks-block-height
            }
        )
        
        (var-set campaign-count campaign-id)
        (ok campaign-id)
    )
)

(define-public (end-campaign (campaign-id uint))
    (let
        (
            (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
            (charity (unwrap! (map-get? charities { charity-id: (get charity-id campaign) }) err-charity-not-found))
        )
        (asserts! (or (is-eq tx-sender (get wallet charity)) (is-charity-manager (get charity-id campaign) tx-sender)) err-not-charity-owner)
        
        (map-set campaigns
            { campaign-id: campaign-id }
            (merge campaign { is-active: false })
        )
        (ok true)
    )
)

(define-public (add-matching-funds (campaign-id uint) (amount uint))
    (let
        (
            (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
            (current-balance (get balance (default-to { balance: u0 } (map-get? matching-pools { campaign-id: campaign-id }))))
        )
        (asserts! (not (var-get paused)) err-contract-paused)
        (asserts! (get is-active campaign) err-campaign-ended)
        (asserts! (> amount u0) err-invalid-donation)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (map-set matching-pools
            { campaign-id: campaign-id }
            { balance: (+ current-balance amount) }
        )
        (ok true)
    )
)

(define-read-only (get-matching-pool-balance (campaign-id uint))
    (default-to u0 (get balance (map-get? matching-pools { campaign-id: campaign-id })))
)

(define-public (donate-to-campaign
    (campaign-id uint)
    (amount uint)
    (message (optional (string-ascii 140)))
)
    (let
        (
            (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
            (charity-id (get charity-id campaign))
            (charity (unwrap! (map-get? charities { charity-id: charity-id }) err-charity-not-found))
            (donation-id (+ (var-get total-donations) u1))
            (new-token-id (+ (var-get last-token-id) u1))
            (charity-wallet (get wallet charity))
            (donor-history (default-to 
                { total-donated: u0, donation-count: u0, first-donation: stacks-block-height }
                (map-get? charity-donors { charity-id: charity-id, donor: tx-sender })
            ))
            (donor-overall (default-to
                { total-donated: u0, charities-supported: u0, donations-count: u0 }
                (map-get? donor-stats { donor: tx-sender })
            ))
            (is-first-campaign-donor (is-none (map-get? campaign-donations { campaign-id: campaign-id, donation-id: donation-id })))
            (match-balance (get balance (default-to { balance: u0 } (map-get? matching-pools { campaign-id: campaign-id }))))
            (match-amount (if (>= match-balance amount) amount match-balance))
            (total-campaign-credit (+ amount match-amount))
        )
        (asserts! (not (var-get paused)) err-contract-paused)
        (asserts! (get is-active campaign) err-campaign-ended)
        (asserts! (<= stacks-block-height (get deadline campaign)) err-campaign-ended)
        (asserts! (> amount u0) err-invalid-donation)
        
        (try! (stx-transfer? amount tx-sender charity-wallet))
        
        (if (> match-amount u0)
            (begin
                (try! (as-contract (stx-transfer? match-amount tx-sender charity-wallet)))
                (map-set matching-pools
                    { campaign-id: campaign-id }
                    { balance: (- match-balance match-amount) }
                )
            )
            false
        )
        
        (try! (nft-mint? donation-proof new-token-id tx-sender))
        
        (map-set donations
            { donation-id: donation-id }
            {
                donor: tx-sender,
                charity-id: charity-id,
                amount: amount,
                timestamp: stacks-block-height,
                nft-id: new-token-id,
                message: message
            }
        )
        
        (map-set campaign-donations
            { campaign-id: campaign-id, donation-id: donation-id }
            { amount: amount, donor: tx-sender }
        )
        
        (map-set campaigns
            { campaign-id: campaign-id }
            (merge campaign { 
                total-raised: (+ (get total-raised campaign) total-campaign-credit),
                donor-count: (if is-first-campaign-donor (+ (get donor-count campaign) u1) (get donor-count campaign))
            })
        )
        
        (map-set charities
            { charity-id: charity-id }
            (merge charity { total-raised: (+ (get total-raised charity) total-campaign-credit) })
        )
        
        (map-set charity-donors
            { charity-id: charity-id, donor: tx-sender }
            {
                total-donated: (+ (get total-donated donor-history) amount),
                donation-count: (+ (get donation-count donor-history) u1),
                first-donation: (get first-donation donor-history)
            }
        )
        
        (map-set donor-stats
            { donor: tx-sender }
            {
                total-donated: (+ (get total-donated donor-overall) amount),
                charities-supported: (if (is-eq (get donation-count donor-history) u0) 
                    (+ (get charities-supported donor-overall) u1)
                    (get charities-supported donor-overall)
                ),
                donations-count: (+ (get donations-count donor-overall) u1)
            }
        )
        
        (let
            (
                (new-total (+ (get total-donated donor-overall) amount))
                (milestone-tier (check-and-update-milestones tx-sender new-total))
                (nft-uri (get-milestone-nft-uri milestone-tier))
            )
            (map-set token-uris
                { token-id: new-token-id }
                { uri: (some nft-uri) }
            )
        )
        
        (var-set last-token-id new-token-id)
        (var-set total-donations donation-id)
        
        (ok new-token-id)
    )
)

(define-public (donate 
    (charity-id uint) 
    (amount uint) 
    (message (optional (string-ascii 140)))
)
    (let
        (
            (charity (unwrap! (map-get? charities { charity-id: charity-id }) err-charity-not-found))
            (donation-id (+ (var-get total-donations) u1))
            (new-token-id (+ (var-get last-token-id) u1))
            (charity-wallet (get wallet charity))
            (donor-history (default-to 
                { total-donated: u0, donation-count: u0, first-donation: stacks-block-height }
                (map-get? charity-donors { charity-id: charity-id, donor: tx-sender })
            ))
            (donor-overall (default-to
                { total-donated: u0, charities-supported: u0, donations-count: u0 }
                (map-get? donor-stats { donor: tx-sender })
            ))
        )
        (asserts! (not (var-get paused)) err-contract-paused)
        
        (asserts! (get is-active charity) err-charity-not-active)
        (asserts! (> amount u0) err-invalid-donation)
        
        (try! (stx-transfer? amount tx-sender charity-wallet))
        
        (try! (nft-mint? donation-proof new-token-id tx-sender))
        
        (map-set donations
            { donation-id: donation-id }
            {
                donor: tx-sender,
                charity-id: charity-id,
                amount: amount,
                timestamp: stacks-block-height,
                nft-id: new-token-id,
                message: message
            }
        )
        
        (map-set charities
            { charity-id: charity-id }
            (merge charity { total-raised: (+ (get total-raised charity) amount) })
        )
        
        (map-set charity-donors
            { charity-id: charity-id, donor: tx-sender }
            {
                total-donated: (+ (get total-donated donor-history) amount),
                donation-count: (+ (get donation-count donor-history) u1),
                first-donation: (get first-donation donor-history)
            }
        )
        
        (map-set donor-stats
            { donor: tx-sender }
            {
                total-donated: (+ (get total-donated donor-overall) amount),
                charities-supported: (if (is-eq (get donation-count donor-history) u0) 
                    (+ (get charities-supported donor-overall) u1)
                    (get charities-supported donor-overall)
                ),
                donations-count: (+ (get donations-count donor-overall) u1)
            }
        )
        
        (let
            (
                (new-total (+ (get total-donated donor-overall) amount))
                (milestone-tier (check-and-update-milestones tx-sender new-total))
                (nft-uri (get-milestone-nft-uri milestone-tier))
            )
            (map-set token-uris
                { token-id: new-token-id }
                { uri: (some nft-uri) }
            )
        )
        
        (var-set last-token-id new-token-id)
        (var-set total-donations donation-id)
        
        (ok new-token-id)
    )
)

(define-read-only (get-charity (charity-id uint))
    (map-get? charities { charity-id: charity-id })
)

(define-read-only (get-donation (donation-id uint))
    (map-get? donations { donation-id: donation-id })
)

(define-read-only (get-charity-donor-stats (charity-id uint) (donor principal))
    (map-get? charity-donors { charity-id: charity-id, donor: donor })
)

(define-read-only (get-donor-stats (donor principal))
    (map-get? donor-stats { donor: donor })
)

(define-read-only (get-total-donations)
    (var-get total-donations)
)

(define-read-only (get-charity-count)
    (var-get charity-count)
)

(define-read-only (get-contract-stats)
    {
        total-donations: (var-get total-donations),
        charity-count: (var-get charity-count),
        total-nfts-minted: (var-get last-token-id)
    }
)

(define-read-only (get-donor-milestones (donor principal))
    (map-get? donor-milestones { donor: donor })
)

(define-read-only (get-milestone-requirements)
    {
        bronze: milestone-bronze,
        silver: milestone-silver,
        gold: milestone-gold,
        platinum: milestone-platinum
    }
)

(define-read-only (get-campaign (campaign-id uint))
    (map-get? campaigns { campaign-id: campaign-id })
)

(define-read-only (get-campaign-progress (campaign-id uint))
    (match (map-get? campaigns { campaign-id: campaign-id })
        campaign (ok {
            goal-amount: (get goal-amount campaign),
            total-raised: (get total-raised campaign),
            percentage: (/ (* (get total-raised campaign) u100) (get goal-amount campaign)),
            donor-count: (get donor-count campaign),
            is-active: (get is-active campaign),
            deadline: (get deadline campaign),
            blocks-remaining: (if (> (get deadline campaign) stacks-block-height)
                (- (get deadline campaign) stacks-block-height)
                u0),
            goal-reached: (>= (get total-raised campaign) (get goal-amount campaign))
        })
        err-campaign-not-found
    )
)

(define-read-only (get-campaign-count)
    (var-get campaign-count)
)

(define-read-only (is-campaign-successful (campaign-id uint))
    (match (map-get? campaigns { campaign-id: campaign-id })
        campaign (ok (>= (get total-raised campaign) (get goal-amount campaign)))
        err-campaign-not-found
    )
)

(define-read-only (get-paused)
    (var-get paused)
)

(define-public (set-pause (new-state bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set paused new-state)
        (ok new-state)
    )
)
