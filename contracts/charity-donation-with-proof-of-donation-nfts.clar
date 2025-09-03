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

(define-constant milestone-bronze u1000000)
(define-constant milestone-silver u10000000)
(define-constant milestone-gold u100000000)
(define-constant milestone-platinum u1000000000)

(define-data-var last-token-id uint u0)
(define-data-var total-donations uint u0)
(define-data-var charity-count uint u0)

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
