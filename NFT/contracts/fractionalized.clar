;; Fractionalized NFT Protocol
;; Allows NFT owners to fractionalize their NFTs into fungible tokens

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-fractionalized (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-not-authorized (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-already-voted (err u106))
(define-constant err-buyout-not-active (err u107))
(define-constant err-buyout-active (err u108))
(define-constant err-threshold-not-met (err u109))
(define-constant err-transfer-failed (err u110))
(define-constant err-invalid-principal (err u111))
(define-constant err-invalid-metadata (err u112))

;; Data Variables
(define-data-var next-nft-id uint u0)
(define-data-var platform-fee-percent uint u250)

;; Data Maps
(define-map fractionalized-nfts
    uint
    {
        original-owner: principal,
        total-supply: uint,
        fraction-price: uint,
        nft-contract: principal,
        nft-id: uint,
        is-locked: bool,
        buyout-price: uint,
        buyout-proposer: (optional principal),
        buyout-votes: uint,
        metadata-uri: (string-ascii 256)
    }
)

(define-map fraction-balances
    {nft-id: uint, owner: principal}
    uint
)

(define-map buyout-votes
    {nft-id: uint, voter: principal}
    bool
)

(define-map approved-operators
    {owner: principal, operator: principal}
    bool
)

(define-map validated-principals
    principal
    bool
)

(define-map validated-metadata
    (string-ascii 256)
    bool
)

;; Read-only functions
(define-read-only (get-nft-details (nft-id uint))
    (ok (map-get? fractionalized-nfts nft-id))
)

(define-read-only (get-fraction-balance (nft-id uint) (owner principal))
    (ok (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: owner})))
)

(define-read-only (get-platform-fee)
    (ok (var-get platform-fee-percent))
)

(define-read-only (is-operator-approved (owner principal) (operator principal))
    (ok (default-to false (map-get? approved-operators {owner: owner, operator: operator})))
)

(define-read-only (has-voted (nft-id uint) (voter principal))
    (ok (default-to false (map-get? buyout-votes {nft-id: nft-id, voter: voter})))
)

(define-read-only (calculate-fee (amount uint))
    (ok (/ (* amount (var-get platform-fee-percent)) u10000))
)

(define-read-only (is-valid-principal (account principal))
    (ok (not (is-eq account contract-owner)))
)

;; Private functions
(define-private (validate-principal (account principal))
    (begin
        (asserts! (not (is-eq account (as-contract tx-sender))) err-invalid-principal)
        (map-set validated-principals account true)
        (ok true)
    )
)

(define-private (validate-metadata (metadata (string-ascii 256)))
    (begin
        (asserts! (> (len metadata) u0) err-invalid-metadata)
        (map-set validated-metadata metadata true)
        (ok true)
    )
)

(define-private (transfer-fraction-balance (from principal) (to principal) (nft-id uint) (amount uint))
    (let
        (
            (from-balance (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: from})))
            (to-balance (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: to})))
        )
        (asserts! (>= from-balance amount) err-insufficient-balance)
        (map-set fraction-balances {nft-id: nft-id, owner: from} (- from-balance amount))
        (map-set fraction-balances {nft-id: nft-id, owner: to} (+ to-balance amount))
        (ok true)
    )
)

;; Public functions
(define-public (fractionalize-nft 
    (nft-contract principal)
    (nft-token-id uint)
    (total-supply uint)
    (price-per-fraction uint)
    (metadata (string-ascii 256)))
    (let
        (
            (new-id (var-get next-nft-id))
            (validated-contract (try! (validate-principal nft-contract)))
            (validated-meta (try! (validate-metadata metadata)))
        )
        (asserts! (> total-supply u0) err-invalid-amount)
        (asserts! (> price-per-fraction u0) err-invalid-amount)
        (asserts! (> nft-token-id u0) err-invalid-amount)
        
        (map-set fractionalized-nfts new-id {
            original-owner: tx-sender,
            total-supply: total-supply,
            fraction-price: price-per-fraction,
            nft-contract: nft-contract,
            nft-id: nft-token-id,
            is-locked: false,
            buyout-price: u0,
            buyout-proposer: none,
            buyout-votes: u0,
            metadata-uri: metadata
        })
        
        (map-set fraction-balances {nft-id: new-id, owner: tx-sender} total-supply)
        (var-set next-nft-id (+ new-id u1))
        (ok new-id)
    )
)

(define-public (buy-fractions (nft-id uint) (amount uint) (seller principal))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
            (seller-balance (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: seller})))
            (total-cost (* amount (get fraction-price nft-data)))
            (fee (unwrap! (calculate-fee total-cost) err-invalid-amount))
            (seller-amount (- total-cost fee))
            (validated-seller (try! (validate-principal seller)))
        )
        (asserts! (not (get is-locked nft-data)) err-buyout-active)
        (asserts! (>= seller-balance amount) err-insufficient-balance)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (not (is-eq seller tx-sender)) err-invalid-principal)
        
        (try! (stx-transfer? total-cost tx-sender seller))
        (try! (transfer-fraction-balance seller tx-sender nft-id amount))
        (ok true)
    )
)

(define-public (transfer-fractions (nft-id uint) (amount uint) (recipient principal))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
            (validated-recipient (try! (validate-principal recipient)))
        )
        (asserts! (not (get is-locked nft-data)) err-buyout-active)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (not (is-eq recipient tx-sender)) err-invalid-principal)
        (try! (transfer-fraction-balance tx-sender recipient nft-id amount))
        (ok true)
    )
)

(define-public (propose-buyout (nft-id uint) (buyout-price uint))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
            (proposer-balance (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: tx-sender})))
        )
        (asserts! (not (get is-locked nft-data)) err-buyout-active)
        (asserts! (> proposer-balance u0) err-not-authorized)
        (asserts! (> buyout-price u0) err-invalid-amount)
        
        (map-set fractionalized-nfts nft-id (merge nft-data {
            is-locked: true,
            buyout-price: buyout-price,
            buyout-proposer: (some tx-sender),
            buyout-votes: proposer-balance
        }))
        (map-set buyout-votes {nft-id: nft-id, voter: tx-sender} true)
        (ok true)
    )
)

(define-public (vote-buyout (nft-id uint) (approve bool))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
            (voter-balance (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: tx-sender})))
            (has-voted-already (default-to false (map-get? buyout-votes {nft-id: nft-id, voter: tx-sender})))
        )
        (asserts! (get is-locked nft-data) err-buyout-not-active)
        (asserts! (not has-voted-already) err-already-voted)
        (asserts! (> voter-balance u0) err-not-authorized)
        
        (if approve
            (map-set fractionalized-nfts nft-id (merge nft-data {
                buyout-votes: (+ (get buyout-votes nft-data) voter-balance)
            }))
            true
        )
        (map-set buyout-votes {nft-id: nft-id, voter: tx-sender} true)
        (ok true)
    )
)

(define-public (execute-buyout (nft-id uint))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
            (total-supply (get total-supply nft-data))
            (votes (get buyout-votes nft-data))
            (threshold (/ (* total-supply u51) u100))
        )
        (asserts! (get is-locked nft-data) err-buyout-not-active)
        (asserts! (>= votes threshold) err-threshold-not-met)
        
        (map-set fractionalized-nfts nft-id (merge nft-data {
            is-locked: true
        }))
        (ok true)
    )
)

(define-public (claim-buyout-proceeds (nft-id uint))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
            (user-balance (default-to u0 (map-get? fraction-balances {nft-id: nft-id, owner: tx-sender})))
            (total-supply (get total-supply nft-data))
            (buyout-price (get buyout-price nft-data))
            (user-share (/ (* buyout-price user-balance) total-supply))
        )
        (asserts! (get is-locked nft-data) err-buyout-not-active)
        (asserts! (> user-balance u0) err-insufficient-balance)
        
        (try! (as-contract (stx-transfer? user-share tx-sender tx-sender)))
        (map-set fraction-balances {nft-id: nft-id, owner: tx-sender} u0)
        (ok user-share)
    )
)

(define-public (set-operator-approval (operator principal) (approved bool))
    (let
        (
            (validated-operator (try! (validate-principal operator)))
            (is-approved (if approved true false))
        )
        (asserts! (not (is-eq operator tx-sender)) err-invalid-principal)
        (map-set approved-operators {owner: tx-sender, operator: operator} is-approved)
        (ok true)
    )
)

(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u1000) err-invalid-amount)
        (var-set platform-fee-percent new-fee)
        (ok true)
    )
)

(define-public (update-fraction-price (nft-id uint) (new-price uint))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get original-owner nft-data)) err-owner-only)
        (asserts! (> new-price u0) err-invalid-amount)
        (asserts! (not (get is-locked nft-data)) err-buyout-active)
        
        (map-set fractionalized-nfts nft-id (merge nft-data {fraction-price: new-price}))
        (ok true)
    )
)

(define-public (cancel-buyout (nft-id uint))
    (let
        (
            (nft-data (unwrap! (map-get? fractionalized-nfts nft-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get original-owner nft-data)) err-owner-only)
        (asserts! (get is-locked nft-data) err-buyout-not-active)
        
        (map-set fractionalized-nfts nft-id (merge nft-data {
            is-locked: false,
            buyout-price: u0,
            buyout-proposer: none,
            buyout-votes: u0
        }))
        (ok true)
    )
)