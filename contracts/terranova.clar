;; TerraNova: Virtual World Economics & Land Registry Engine
;; A metaverse economy layer providing:
;; 1. Land owners to register parcels with resource metadata
;; 2. Prospectors to bid on resource extraction rights
;; 3. Automated royalty distribution to parcel holders
;; 4. World authority governance over economic parameters

(define-constant world-authority tx-sender)

;; Fault codes
(define-constant err-access-denied (err u800))
(define-constant err-parcel-claimed (err u801))
(define-constant err-parcel-unregistered (err u802))
(define-constant err-extraction-complete (err u803))
(define-constant err-extraction-in-progress (err u804))
(define-constant err-bid-insufficient (err u805))
(define-constant err-not-prospector (err u806))
(define-constant err-not-land-owner (err u807))
(define-constant err-bid-already-placed (err u808))
(define-constant err-auction-expired (err u809))
(define-constant err-reserve-not-met (err u810))
(define-constant err-authority-action (err u811))
(define-constant err-auction-sealed (err u812))
(define-constant err-blank-parcel-name (err u813))
(define-constant err-blank-resource-map (err u814))
(define-constant err-blank-terrain-data (err u815))

;; Land registry
(define-map land-parcels
  { parcel-id: uint }
  {
    land-owner: principal,
    parcel-name: (string-ascii 64),
    resource-map: (string-ascii 256),
    terrain-data: (string-ascii 256),
    registered-block: uint,
    auction-closes: uint,
    reserve-price: uint,
    leading-bid: uint,
    leading-prospector: (optional principal),
    auction-active: bool,
    extraction-granted: bool
  }
)

(define-map prospector-bids
  { parcel-id: uint, prospector: principal }
  { bid-value: uint, bid-block: uint }
)

;; Registry index
(define-data-var parcel-index uint u1)

;; Royalty rate (1% = 100 basis points)
(define-data-var royalty-rate-bps uint u100)

;; Lookups

(define-read-only (get-parcel (parcel-id uint))
  (map-get? land-parcels { parcel-id: parcel-id })
)

(define-read-only (get-prospector-bid (parcel-id uint) (prospector principal))
  (map-get? prospector-bids { parcel-id: parcel-id, prospector: prospector })
)

(define-read-only (parcel-claimed (parcel-id uint))
  (is-some (get-parcel parcel-id))
)

(define-read-only (is-auction-live (parcel-id uint))
  (match (get-parcel parcel-id)
    parcel-info (and
                  (get auction-active parcel-info)
                  (< block-height (get auction-closes parcel-info))
                )
    false
  )
)

(define-read-only (is-extraction-granted (parcel-id uint))
  (match (get-parcel parcel-id)
    parcel-info (>= block-height (get auction-closes parcel-info))
    false
  )
)

(define-read-only (get-next-parcel-id)
  (var-get parcel-index)
)

(define-read-only (get-royalty-rate-bps)
  (var-get royalty-rate-bps)
)

(define-read-only (compute-royalty (sale-value uint))
  (/ (* sale-value (var-get royalty-rate-bps)) u10000)
)

;; Internal computations

(define-private (compute-owner-proceeds (sale-value uint))
  (- sale-value (compute-royalty sale-value))
)

(define-private (valid-parcel-name (name (string-ascii 64)))
  (> (len name) u0)
)

(define-private (valid-resource-map (rmap (string-ascii 256)))
  (> (len rmap) u0)
)

(define-private (valid-terrain-data (terrain (string-ascii 256)))
  (> (len terrain) u0)
)

;; World operations

(define-public (register-parcel
                (parcel-name (string-ascii 64))
                (resource-map (string-ascii 256))
                (terrain-data (string-ascii 256))
                (auction-duration uint)
                (reserve-price uint))
  (let ((parcel-id (var-get parcel-index))
        (registered-block block-height)
        (auction-closes (+ block-height auction-duration)))
    (begin
      (asserts! (valid-parcel-name parcel-name) err-blank-parcel-name)
      (asserts! (valid-resource-map resource-map) err-blank-resource-map)
      (asserts! (valid-terrain-data terrain-data) err-blank-terrain-data)
      (asserts! (> auction-duration u0) err-auction-expired)
      (asserts! (> reserve-price u0) err-reserve-not-met)

      (map-set land-parcels
        { parcel-id: parcel-id }
        {
          land-owner: tx-sender,
          parcel-name: parcel-name,
          resource-map: resource-map,
          terrain-data: terrain-data,
          registered-block: registered-block,
          auction-closes: auction-closes,
          reserve-price: reserve-price,
          leading-bid: u0,
          leading-prospector: none,
          auction-active: true,
          extraction-granted: false
        }
      )

      (var-set parcel-index (+ parcel-id u1))

      (ok parcel-id)
    )
  )
)

(define-public (place-bid (parcel-id uint) (bid-value uint))
  (let ((parcel-info (unwrap! (get-parcel parcel-id) err-parcel-unregistered)))
    (begin
      (asserts! (get auction-active parcel-info) err-auction-sealed)
      (asserts! (< block-height (get auction-closes parcel-info)) err-extraction-complete)

      (asserts! (if (is-some (get leading-prospector parcel-info))
                   (> bid-value (get leading-bid parcel-info))
                   (>= bid-value (get reserve-price parcel-info)))
               err-bid-insufficient)

      (map-set prospector-bids
        { parcel-id: parcel-id, prospector: tx-sender }
        { bid-value: bid-value, bid-block: block-height }
      )

      (map-set land-parcels
        { parcel-id: parcel-id }
        (merge parcel-info {
          leading-bid: bid-value,
          leading-prospector: (some tx-sender)
        })
      )

      (ok true)
    )
  )
)

(define-public (close-auction (parcel-id uint))
  (let ((parcel-info (unwrap! (get-parcel parcel-id) err-parcel-unregistered)))
    (begin
      (asserts! (is-eq tx-sender (get land-owner parcel-info)) err-not-land-owner)
      (asserts! (get auction-active parcel-info) err-auction-sealed)
      (asserts! (< block-height (get auction-closes parcel-info)) err-extraction-complete)

      (map-set land-parcels
        { parcel-id: parcel-id }
        (merge parcel-info {
          auction-active: false,
          auction-closes: block-height
        })
      )

      (ok true)
    )
  )
)

(define-public (delist-parcel (parcel-id uint))
  (let ((parcel-info (unwrap! (get-parcel parcel-id) err-parcel-unregistered)))
    (begin
      (asserts! (is-eq tx-sender (get land-owner parcel-info)) err-not-land-owner)
      (asserts! (get auction-active parcel-info) err-auction-sealed)
      (asserts! (is-eq (get leading-bid parcel-info) u0) err-bid-insufficient)

      (map-set land-parcels
        { parcel-id: parcel-id }
        (merge parcel-info { auction-active: false })
      )

      (ok true)
    )
  )
)

;; Economic governance

(define-public (modify-royalty-rate (new-rate-bps uint))
  (begin
    (asserts! (is-eq tx-sender world-authority) err-authority-action)
    (asserts! (<= new-rate-bps u1000) err-access-denied)
    (ok (var-set royalty-rate-bps new-rate-bps))
  )
)
