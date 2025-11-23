;; title: BloomTrace
;; version: 1.0.0
;; summary: Tokenizes flower cultivation data with on-chain freshness metrics and verifiable sourcing proofs
;; description: A smart contract for tracking flower cultivation lifecycle, ensuring transparency and authenticity in the flower supply chain

;; traits
;;

;; token definitions
;; NFT representing unique flower batches
(define-non-fungible-token flower-batch uint)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-batch-finalized (err u105))

;; Freshness thresholds (in blocks)
(define-constant freshness-excellent u144) ;; ~24 hours
(define-constant freshness-good u288)      ;; ~48 hours
(define-constant freshness-fair u432)      ;; ~72 hours

;; data vars
;;
(define-data-var batch-id-nonce uint u0)

;; data maps
;;
;; Main batch data structure
(define-map flower-batches
    uint
    {
        grower: principal,
        flower-type: (string-ascii 50),
        variety: (string-ascii 50),
        quantity: uint,
        cultivation-start-block: uint,
        harvest-block: uint,
        location: (string-ascii 100),
        certification: (string-ascii 50),
        finalized: bool
    }
)

;; Freshness metrics tracked over time
(define-map freshness-records
    uint
    {
        harvest-timestamp: uint,
        last-checkpoint-block: uint,
        temperature-zone: (string-ascii 20), ;; cold, cool, ambient
        quality-score: uint ;; 0-100
    }
)

;; Supply chain checkpoints
(define-map supply-chain-checkpoints
    { batch-id: uint, checkpoint-index: uint }
    {
        actor: principal,
        location: (string-ascii 100),
        timestamp-block: uint,
        action: (string-ascii 50), ;; harvested, packed, shipped, received, etc.
        notes: (string-ascii 200)
    }
)

;; Track checkpoint count per batch
(define-map checkpoint-counts
    uint
    uint
)

;; Verification proofs (hashes of off-chain documents)
(define-map verification-proofs
    uint
    {
        certification-hash: (buff 32),
        lab-report-hash: (optional (buff 32)),
        photo-hash: (optional (buff 32)),
        verified-by: (optional principal)
    }
)

;; Authorized verifiers
(define-map authorized-verifiers
    principal
    bool
)

;; public functions
;;

;; Initialize a new flower batch
(define-public (create-batch
    (flower-type (string-ascii 50))
    (variety (string-ascii 50))
    (quantity uint)
    (location (string-ascii 100))
    (certification (string-ascii 50))
    (temperature-zone (string-ascii 20)))
    (let
        (
            (new-batch-id (+ (var-get batch-id-nonce) u1))
            (current-block stacks-block-height)
        )
        ;; Validation
        (asserts! (> quantity u0) err-invalid-data)
        (asserts! (> (len flower-type) u0) err-invalid-data)

        ;; Mint NFT
        (try! (nft-mint? flower-batch new-batch-id tx-sender))

        ;; Store batch data
        (map-set flower-batches new-batch-id
            {
                grower: tx-sender,
                flower-type: flower-type,
                variety: variety,
                quantity: quantity,
                cultivation-start-block: current-block,
                harvest-block: u0,
                location: location,
                certification: certification,
                finalized: false
            }
        )

        ;; Initialize freshness record
        (map-set freshness-records new-batch-id
            {
                harvest-timestamp: u0,
                last-checkpoint-block: current-block,
                temperature-zone: temperature-zone,
                quality-score: u100
            }
        )

        ;; Initialize checkpoint count
        (map-set checkpoint-counts new-batch-id u0)

        ;; Increment nonce
        (var-set batch-id-nonce new-batch-id)

        (ok new-batch-id)
    )
)

;; Record harvest and finalize cultivation phase
(define-public (record-harvest
    (batch-id uint)
    (final-quantity uint))
    (let
        (
            (batch (unwrap! (map-get? flower-batches batch-id) err-not-found))
            (freshness (unwrap! (map-get? freshness-records batch-id) err-not-found))
        )
        ;; Only grower can record harvest
        (asserts! (is-eq tx-sender (get grower batch)) err-unauthorized)
        (asserts! (is-eq (get finalized batch) false) err-batch-finalized)
        (asserts! (> final-quantity u0) err-invalid-data)

        ;; Update batch with harvest info
        (map-set flower-batches batch-id
            (merge batch {
                harvest-block: stacks-block-height,
                quantity: final-quantity,
                finalized: true
            })
        )

        ;; Update freshness record
        (map-set freshness-records batch-id
            (merge freshness {
                harvest-timestamp: stacks-block-height
            })
        )

        ;; Add harvest checkpoint
        (try! (add-checkpoint batch-id "harvested" (get location batch) "Flowers harvested and initial quality assessment completed"))

        (ok true)
    )
)

;; Add supply chain checkpoint
(define-public (add-checkpoint
    (batch-id uint)
    (action (string-ascii 50))
    (location (string-ascii 100))
    (notes (string-ascii 200)))
    (let
        (
            (batch (unwrap! (map-get? flower-batches batch-id) err-not-found))
            (current-count (default-to u0 (map-get? checkpoint-counts batch-id)))
            (new-count (+ current-count u1))
        )
        ;; Only batch owner or contract owner can add checkpoints
        (asserts! (or
            (is-eq tx-sender (get grower batch))
            (is-eq tx-sender contract-owner)
        ) err-unauthorized)

        ;; Store checkpoint
        (map-set supply-chain-checkpoints
            { batch-id: batch-id, checkpoint-index: new-count }
            {
                actor: tx-sender,
                location: location,
                timestamp-block: stacks-block-height,
                action: action,
                notes: notes
            }
        )

        ;; Update checkpoint count
        (map-set checkpoint-counts batch-id new-count)

        ;; Update freshness last checkpoint
        (match (map-get? freshness-records batch-id)
            freshness (map-set freshness-records batch-id
                (merge freshness { last-checkpoint-block: stacks-block-height }))
            false
        )

        (ok new-count)
    )
)

;; Update freshness metrics
(define-public (update-freshness
    (batch-id uint)
    (temperature-zone (string-ascii 20))
    (quality-score uint))
    (let
        (
            (batch (unwrap! (map-get? flower-batches batch-id) err-not-found))
            (freshness (unwrap! (map-get? freshness-records batch-id) err-not-found))
        )
        ;; Only batch owner can update freshness
        (asserts! (is-eq tx-sender (get grower batch)) err-unauthorized)
        (asserts! (<= quality-score u100) err-invalid-data)

        ;; Update freshness data
        (map-set freshness-records batch-id
            (merge freshness {
                last-checkpoint-block: stacks-block-height,
                temperature-zone: temperature-zone,
                quality-score: quality-score
            })
        )

        (ok true)
    )
)

;; Add verification proof
(define-public (add-verification-proof
    (batch-id uint)
    (certification-hash (buff 32))
    (lab-report-hash (optional (buff 32)))
    (photo-hash (optional (buff 32))))
    (let
        (
            (batch (unwrap! (map-get? flower-batches batch-id) err-not-found))
        )
        ;; Only batch owner or authorized verifiers
        (asserts! (or
            (is-eq tx-sender (get grower batch))
            (default-to false (map-get? authorized-verifiers tx-sender))
        ) err-unauthorized)

        (map-set verification-proofs batch-id
            {
                certification-hash: certification-hash,
                lab-report-hash: lab-report-hash,
                photo-hash: photo-hash,
                verified-by: (if (default-to false (map-get? authorized-verifiers tx-sender))
                    (some tx-sender)
                    none
                )
            }
        )

        (ok true)
    )
)

;; Transfer batch ownership
(define-public (transfer-batch
    (batch-id uint)
    (new-owner principal))
    (let
        (
            (batch (unwrap! (map-get? flower-batches batch-id) err-not-found))
        )
        ;; Only current owner can transfer
        (asserts! (is-eq tx-sender (get grower batch)) err-unauthorized)

        ;; Transfer NFT
        (try! (nft-transfer? flower-batch batch-id tx-sender new-owner))

        ;; Update grower in batch data
        (map-set flower-batches batch-id
            (merge batch { grower: new-owner })
        )

        ;; Add transfer checkpoint
        (try! (add-checkpoint batch-id "ownership-transferred" "blockchain" "Batch ownership transferred"))

        (ok true)
    )
)

;; Admin: authorize verifier
(define-public (authorize-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-verifiers verifier true))
    )
)

;; Admin: revoke verifier
(define-public (revoke-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-delete authorized-verifiers verifier))
    )
)

;; read only functions
;;

;; Get batch details
(define-read-only (get-batch (batch-id uint))
    (ok (map-get? flower-batches batch-id))
)

;; Get freshness record
(define-read-only (get-freshness (batch-id uint))
    (ok (map-get? freshness-records batch-id))
)

;; Get verification proof
(define-read-only (get-verification-proof (batch-id uint))
    (ok (map-get? verification-proofs batch-id))
)

;; Get specific checkpoint
(define-read-only (get-checkpoint (batch-id uint) (checkpoint-index uint))
    (ok (map-get? supply-chain-checkpoints { batch-id: batch-id, checkpoint-index: checkpoint-index }))
)

;; Get checkpoint count for batch
(define-read-only (get-checkpoint-count (batch-id uint))
    (ok (default-to u0 (map-get? checkpoint-counts batch-id)))
)

;; Calculate freshness status
(define-read-only (get-freshness-status (batch-id uint))
    (match (map-get? freshness-records batch-id)
        freshness
            (let
                (
                    (harvest-block (get harvest-timestamp freshness))
                    (blocks-since-harvest (if (> harvest-block u0)
                        (- stacks-block-height harvest-block)
                        u0
                    ))
                )
                (ok {
                    blocks-since-harvest: blocks-since-harvest,
                    status: (if (<= blocks-since-harvest freshness-excellent)
                        "excellent"
                        (if (<= blocks-since-harvest freshness-good)
                            "good"
                            (if (<= blocks-since-harvest freshness-fair)
                                "fair"
                                "expired"
                            )
                        )
                    ),
                    quality-score: (get quality-score freshness)
                })
            )
        err-not-found
    )
)

;; Get batch owner
(define-read-only (get-batch-owner (batch-id uint))
    (ok (nft-get-owner? flower-batch batch-id))
)

;; Check if verifier is authorized
(define-read-only (is-authorized-verifier (verifier principal))
    (ok (default-to false (map-get? authorized-verifiers verifier)))
)

;; Get current batch ID nonce
(define-read-only (get-current-batch-id)
    (ok (var-get batch-id-nonce))
)

;; private functions
;;
