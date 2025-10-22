;; Title: Peer-to-Peer Energy Marketplace Smart Contract
;; Description: A decentralized platform for trading renewable energy credits between prosumers and consumers
;; This smart contract enables users to buy, sell, and trade energy credits with built-in commission handling,
;; refund mechanisms, global energy reserve management, automated auctions, and secure escrow services.

;; Error constants - validation and authorization failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-TRANSACTION-FAILED (err u102))
(define-constant ERR-INVALID-PRICE-VALUE (err u103))
(define-constant ERR-INVALID-QUANTITY (err u104))
(define-constant ERR-INVALID-PERCENTAGE (err u105))
(define-constant ERR-REFUND-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-SELF-TRANSACTION-PROHIBITED (err u107))
(define-constant ERR-RESERVE-CAPACITY-EXCEEDED (err u108))
(define-constant ERR-INVALID-RESERVE-THRESHOLD (err u109))
(define-constant ERR-AUCTION-NOT-FOUND (err u110))
(define-constant ERR-AUCTION-NOT-ACTIVE (err u111))
(define-constant ERR-AUCTION-ENDED (err u112))
(define-constant ERR-BID-TOO-LOW (err u113))
(define-constant ERR-AUCTION-NOT-ENDED (err u114))
(define-constant ERR-ESCROW-NOT-FOUND (err u115))
(define-constant ERR-ESCROW-ALREADY-COMPLETED (err u116))
(define-constant ERR-INVALID-ESCROW-PARTY (err u117))
(define-constant ERR-ESCROW-NOT-APPROVED (err u118))
(define-constant ERR-INVALID-BLOCK-HEIGHT (err u119))
(define-constant ERR-INVALID-AUCTION-ID (err u120))
(define-constant ERR-INVALID-ESCROW-ID (err u121))

;; Contract administration constant
(define-constant contract-administrator tx-sender)

;; Auction status constants
(define-constant AUCTION-STATUS-ACTIVE u1)
(define-constant AUCTION-STATUS-ENDED u2)
(define-constant AUCTION-STATUS-CANCELLED u3)

;; Escrow status constants
(define-constant ESCROW-STATUS-PENDING u1)
(define-constant ESCROW-STATUS-BUYER-APPROVED u2)
(define-constant ESCROW-STATUS-SELLER-APPROVED u3)
(define-constant ESCROW-STATUS-COMPLETED u4)
(define-constant ESCROW-STATUS-CANCELLED u5)

;; Market pricing and limits - configurable parameters
(define-data-var price-per-kilowatt-hour uint u100)
(define-data-var maximum-energy-per-transaction uint u10000)
(define-data-var platform-commission-percentage uint u5)
(define-data-var energy-buyback-percentage uint u90)
(define-data-var global-reserve-capacity uint u1000000)
(define-data-var total-energy-in-circulation uint u0)
(define-data-var auction-counter uint u0)
(define-data-var escrow-counter uint u0)

;; User account mappings - track balances and listings
(define-map energy-holdings principal uint)
(define-map token-balances principal uint)
(define-map active-listings {seller: principal} {quantity: uint, unit-price: uint})

;; Auction system mappings - track energy auctions
(define-map energy-auctions 
  {auction-id: uint} 
  {
    seller: principal,
    energy-quantity: uint,
    starting-price: uint,
    current-bid: uint,
    highest-bidder: (optional principal),
    end-block: uint,
    status: uint
  })

;; Escrow system mappings - secure peer-to-peer transactions
(define-map energy-escrows
  {escrow-id: uint}
  {
    buyer: principal,
    seller: principal,
    energy-quantity: uint,
    agreed-price: uint,
    buyer-approved: bool,
    seller-approved: bool,
    status: uint,
    created-at-block: uint
  })

;; Helper function to compute platform commission on transactions
(define-private (compute-platform-fee (transaction-value uint))
  (/ (* transaction-value (var-get platform-commission-percentage)) u100))

;; Helper function to calculate buyback value for energy refunds
(define-private (compute-buyback-value (energy-quantity uint))
  (/ (* energy-quantity (var-get price-per-kilowatt-hour) (var-get energy-buyback-percentage)) u100))

;; Helper function to validate auction ID exists and is within valid range
(define-private (is-valid-auction-id (auction-id uint))
  (and (> auction-id u0) (<= auction-id (var-get auction-counter))))

;; Helper function to validate escrow ID exists and is within valid range
(define-private (is-valid-escrow-id (escrow-id uint))
  (and (> escrow-id u0) (<= escrow-id (var-get escrow-counter))))

;; Helper function to adjust the global energy reserve tracking
;; Accepts positive values for adding energy, negative for removing energy
(define-private (adjust-reserve-tracking (reserve-delta int))
  (let (
    (current-reserve-level (var-get total-energy-in-circulation))
    (updated-reserve-level 
      (if (< reserve-delta 0)
        (if (>= current-reserve-level (to-uint (- 0 reserve-delta)))
          (- current-reserve-level (to-uint (- 0 reserve-delta)))
          u0)
        (+ current-reserve-level (to-uint reserve-delta))))
  )
    (asserts! (<= updated-reserve-level (var-get global-reserve-capacity)) ERR-RESERVE-CAPACITY-EXCEEDED)
    (var-set total-energy-in-circulation updated-reserve-level)
    (ok true)))

;; Administrative function to update the market price per kilowatt-hour
(define-public (update-market-price (new-price-value uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> new-price-value u0) ERR-INVALID-PRICE-VALUE)
    (var-set price-per-kilowatt-hour new-price-value)
    (ok true)))

;; Administrative function to modify the platform commission rate
(define-public (modify-commission-rate (new-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-percentage u100) ERR-INVALID-PERCENTAGE)
    (var-set platform-commission-percentage new-percentage)
    (ok true)))

;; Administrative function to adjust the energy buyback percentage
(define-public (adjust-buyback-rate (new-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-percentage u100) ERR-INVALID-PERCENTAGE)
    (var-set energy-buyback-percentage new-percentage)
    (ok true)))

;; Administrative function to set the maximum global energy reserve capacity
(define-public (configure-reserve-capacity (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (>= new-threshold (var-get total-energy-in-circulation)) ERR-INVALID-RESERVE-THRESHOLD)
    (var-set global-reserve-capacity new-threshold)
    (ok true)))

;; Public function to list energy for sale on the marketplace
;; Users specify quantity and their desired price per unit
(define-public (create-energy-listing (quantity-to-sell uint) (asking-price uint))
  (let (
    (seller-energy-balance (default-to u0 (map-get? energy-holdings tx-sender)))
    (existing-listing (get quantity (default-to {quantity: u0, unit-price: u0} (map-get? active-listings {seller: tx-sender}))))
    (total-listed-quantity (+ quantity-to-sell existing-listing))
  )
    (asserts! (> quantity-to-sell u0) ERR-INVALID-QUANTITY)
    (asserts! (> asking-price u0) ERR-INVALID-PRICE-VALUE)
    (asserts! (>= seller-energy-balance total-listed-quantity) ERR-INSUFFICIENT-BALANCE)
    (try! (adjust-reserve-tracking (to-int quantity-to-sell)))
    (map-set active-listings {seller: tx-sender} {quantity: total-listed-quantity, unit-price: asking-price})
    (ok true)))

;; Public function to remove energy from active marketplace listings
(define-public (cancel-energy-listing (quantity-to-remove uint))
  (let (
    (current-listing-quantity (get quantity (default-to {quantity: u0, unit-price: u0} (map-get? active-listings {seller: tx-sender}))))
  )
    (asserts! (>= current-listing-quantity quantity-to-remove) ERR-INSUFFICIENT-BALANCE)
    (try! (adjust-reserve-tracking (to-int (- quantity-to-remove))))
    (map-set active-listings {seller: tx-sender} 
      {quantity: (- current-listing-quantity quantity-to-remove), 
       unit-price: (get unit-price (default-to {quantity: u0, unit-price: u0} (map-get? active-listings {seller: tx-sender})))})
    (ok true)))

;; Public function to purchase energy from another user's listing
;; Handles payment distribution including platform commission
(define-public (purchase-listed-energy (energy-seller principal) (quantity-to-buy uint))
  (let (
    (listing-details (default-to {quantity: u0, unit-price: u0} (map-get? active-listings {seller: energy-seller})))
    (gross-transaction-cost (* quantity-to-buy (get unit-price listing-details)))
    (platform-fee (compute-platform-fee gross-transaction-cost))
    (total-buyer-cost (+ gross-transaction-cost platform-fee))
    (seller-energy-balance (default-to u0 (map-get? energy-holdings energy-seller)))
    (buyer-token-balance (default-to u0 (map-get? token-balances tx-sender)))
    (seller-token-balance (default-to u0 (map-get? token-balances energy-seller)))
    (administrator-token-balance (default-to u0 (map-get? token-balances contract-administrator)))
  )
    (asserts! (not (is-eq tx-sender energy-seller)) ERR-SELF-TRANSACTION-PROHIBITED)
    (asserts! (> quantity-to-buy u0) ERR-INVALID-QUANTITY)
    (asserts! (>= (get quantity listing-details) quantity-to-buy) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= seller-energy-balance quantity-to-buy) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= buyer-token-balance total-buyer-cost) ERR-INSUFFICIENT-BALANCE)
    
    (map-set energy-holdings energy-seller (- seller-energy-balance quantity-to-buy))
    (map-set active-listings {seller: energy-seller} 
      {quantity: (- (get quantity listing-details) quantity-to-buy), unit-price: (get unit-price listing-details)})
    
    (map-set token-balances tx-sender (- buyer-token-balance total-buyer-cost))
    (map-set energy-holdings tx-sender (+ (default-to u0 (map-get? energy-holdings tx-sender)) quantity-to-buy))
    
    (map-set token-balances energy-seller (+ seller-token-balance gross-transaction-cost))
    (map-set token-balances contract-administrator (+ administrator-token-balance platform-fee))
    
    (ok true)))

;; Public function to sell energy back to the platform at buyback rate
;; Useful for users who want to exit their energy holdings
(define-public (sell-energy-to-platform (quantity-to-sell uint))
  (let (
    (user-energy-balance (default-to u0 (map-get? energy-holdings tx-sender)))
    (buyback-payment (compute-buyback-value quantity-to-sell))
    (platform-token-reserve (default-to u0 (map-get? token-balances contract-administrator)))
  )
    (asserts! (> quantity-to-sell u0) ERR-INVALID-QUANTITY)
    (asserts! (>= user-energy-balance quantity-to-sell) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= platform-token-reserve buyback-payment) ERR-REFUND-INSUFFICIENT-FUNDS)
    
    (map-set energy-holdings tx-sender (- user-energy-balance quantity-to-sell))
    
    (map-set token-balances tx-sender (+ (default-to u0 (map-get? token-balances tx-sender)) buyback-payment))
    (map-set token-balances contract-administrator (- platform-token-reserve buyback-payment))
    
    (map-set energy-holdings contract-administrator (+ (default-to u0 (map-get? energy-holdings contract-administrator)) quantity-to-sell))
    
    (try! (adjust-reserve-tracking (to-int (- quantity-to-sell))))
    
    (ok true)))

;; AUTOMATED ENERGY AUCTION SYSTEM
;; Allows sellers to create time-bound auctions where buyers can bid competitively
;; The highest bidder at auction end wins the energy at their bid price

;; Public function to create a new energy auction
;; Seller locks energy for auction duration, specifies starting price and end block
(define-public (create-energy-auction (energy-quantity uint) (starting-price uint) (duration-blocks uint))
  (let (
    (seller-balance (default-to u0 (map-get? energy-holdings tx-sender)))
    (new-auction-id (+ (var-get auction-counter) u1))
    (end-block (+ block-height duration-blocks))
  )
    (asserts! (> energy-quantity u0) ERR-INVALID-QUANTITY)
    (asserts! (> starting-price u0) ERR-INVALID-PRICE-VALUE)
    (asserts! (> duration-blocks u0) ERR-INVALID-BLOCK-HEIGHT)
    (asserts! (>= seller-balance energy-quantity) ERR-INSUFFICIENT-BALANCE)
    
    (map-set energy-holdings tx-sender (- seller-balance energy-quantity))
    (try! (adjust-reserve-tracking (to-int energy-quantity)))
    
    (map-set energy-auctions
      {auction-id: new-auction-id}
      {
        seller: tx-sender,
        energy-quantity: energy-quantity,
        starting-price: starting-price,
        current-bid: starting-price,
        highest-bidder: none,
        end-block: end-block,
        status: AUCTION-STATUS-ACTIVE
      })
    
    (var-set auction-counter new-auction-id)
    (ok new-auction-id)))

;; Public function to place a bid on an active energy auction
;; Bid must exceed current highest bid and buyer must have sufficient tokens
(define-public (place-auction-bid (auction-id uint) (bid-amount uint))
  (let (
    (auction-data (unwrap! (map-get? energy-auctions {auction-id: auction-id}) ERR-AUCTION-NOT-FOUND))
    (bidder-balance (default-to u0 (map-get? token-balances tx-sender)))
    (previous-bidder (get highest-bidder auction-data))
    (previous-bid (get current-bid auction-data))
  )
    (asserts! (is-valid-auction-id auction-id) ERR-INVALID-AUCTION-ID)
    (asserts! (is-eq (get status auction-data) AUCTION-STATUS-ACTIVE) ERR-AUCTION-NOT-ACTIVE)
    (asserts! (< block-height (get end-block auction-data)) ERR-AUCTION-ENDED)
    (asserts! (not (is-eq tx-sender (get seller auction-data))) ERR-SELF-TRANSACTION-PROHIBITED)
    (asserts! (> bid-amount previous-bid) ERR-BID-TOO-LOW)
    (asserts! (>= bidder-balance bid-amount) ERR-INSUFFICIENT-BALANCE)
    
    (map-set token-balances tx-sender (- bidder-balance bid-amount))
    
    (match previous-bidder
      prev-bidder (map-set token-balances prev-bidder (+ (default-to u0 (map-get? token-balances prev-bidder)) previous-bid))
      true)
    
    (map-set energy-auctions
      {auction-id: auction-id}
      (merge auction-data {current-bid: bid-amount, highest-bidder: (some tx-sender)}))
    
    (ok true)))

;; Public function to finalize an auction after the end block has passed
;; Transfers energy to winner and payment to seller, or returns energy if no bids
(define-public (finalize-energy-auction (auction-id uint))
  (let (
    (auction-data (unwrap! (map-get? energy-auctions {auction-id: auction-id}) ERR-AUCTION-NOT-FOUND))
    (seller (get seller auction-data))
    (energy-quantity (get energy-quantity auction-data))
    (final-bid (get current-bid auction-data))
    (winner (get highest-bidder auction-data))
    (platform-fee (compute-platform-fee final-bid))
    (seller-payment (- final-bid platform-fee))
  )
    (asserts! (is-valid-auction-id auction-id) ERR-INVALID-AUCTION-ID)
    (asserts! (is-eq (get status auction-data) AUCTION-STATUS-ACTIVE) ERR-AUCTION-NOT-ACTIVE)
    (asserts! (>= block-height (get end-block auction-data)) ERR-AUCTION-NOT-ENDED)
    
    (match winner
      winning-bidder
        (begin
          (map-set energy-holdings winning-bidder (+ (default-to u0 (map-get? energy-holdings winning-bidder)) energy-quantity))
          (map-set token-balances seller (+ (default-to u0 (map-get? token-balances seller)) seller-payment))
          (map-set token-balances contract-administrator (+ (default-to u0 (map-get? token-balances contract-administrator)) platform-fee)))
        (begin
          (map-set energy-holdings seller (+ (default-to u0 (map-get? energy-holdings seller)) energy-quantity))
          (try! (adjust-reserve-tracking (to-int (- energy-quantity))))))
    
    (map-set energy-auctions
      {auction-id: auction-id}
      (merge auction-data {status: AUCTION-STATUS-ENDED}))
    
    (ok true)))

;; Public function to cancel an active auction before any bids are placed
;; Returns locked energy to seller
(define-public (cancel-energy-auction (auction-id uint))
  (let (
    (auction-data (unwrap! (map-get? energy-auctions {auction-id: auction-id}) ERR-AUCTION-NOT-FOUND))
    (energy-quantity (get energy-quantity auction-data))
  )
    (asserts! (is-valid-auction-id auction-id) ERR-INVALID-AUCTION-ID)
    (asserts! (is-eq tx-sender (get seller auction-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status auction-data) AUCTION-STATUS-ACTIVE) ERR-AUCTION-NOT-ACTIVE)
    (asserts! (is-none (get highest-bidder auction-data)) ERR-AUCTION-NOT-ACTIVE)
    
    (map-set energy-holdings tx-sender (+ (default-to u0 (map-get? energy-holdings tx-sender)) energy-quantity))
    (try! (adjust-reserve-tracking (to-int (- energy-quantity))))
    
    (map-set energy-auctions
      {auction-id: auction-id}
      (merge auction-data {status: AUCTION-STATUS-CANCELLED}))
    
    (ok true)))

;; ESCROW SERVICE FOR SECURE TRANSACTIONS
;; Enables buyers and sellers to use an escrow system for added security
;; Both parties must approve before transaction completes

;; Public function to initiate an escrow transaction
;; Buyer creates escrow and locks payment, seller must have energy available
(define-public (create-energy-escrow (seller principal) (energy-quantity uint) (agreed-price uint))
  (let (
    (buyer-balance (default-to u0 (map-get? token-balances tx-sender)))
    (seller-balance (default-to u0 (map-get? energy-holdings seller)))
    (new-escrow-id (+ (var-get escrow-counter) u1))
    (platform-fee (compute-platform-fee agreed-price))
    (total-cost (+ agreed-price platform-fee))
  )
    (asserts! (not (is-eq tx-sender seller)) ERR-SELF-TRANSACTION-PROHIBITED)
    (asserts! (> energy-quantity u0) ERR-INVALID-QUANTITY)
    (asserts! (> agreed-price u0) ERR-INVALID-PRICE-VALUE)
    (asserts! (>= buyer-balance total-cost) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= seller-balance energy-quantity) ERR-INSUFFICIENT-BALANCE)
    
    (map-set token-balances tx-sender (- buyer-balance total-cost))
    (map-set energy-holdings seller (- seller-balance energy-quantity))
    
    (map-set energy-escrows
      {escrow-id: new-escrow-id}
      {
        buyer: tx-sender,
        seller: seller,
        energy-quantity: energy-quantity,
        agreed-price: agreed-price,
        buyer-approved: false,
        seller-approved: false,
        status: ESCROW-STATUS-PENDING,
        created-at-block: block-height
      })
    
    (var-set escrow-counter new-escrow-id)
    (ok new-escrow-id)))

;; Public function for buyer to approve escrow completion
;; Buyer confirms they are satisfied with the arrangement
(define-public (buyer-approve-escrow (escrow-id uint))
  (let (
    (escrow-data (unwrap! (map-get? energy-escrows {escrow-id: escrow-id}) ERR-ESCROW-NOT-FOUND))
  )
    (asserts! (is-valid-escrow-id escrow-id) ERR-INVALID-ESCROW-ID)
    (asserts! (is-eq tx-sender (get buyer escrow-data)) ERR-INVALID-ESCROW-PARTY)
    (asserts! (is-eq (get status escrow-data) ESCROW-STATUS-PENDING) ERR-ESCROW-ALREADY-COMPLETED)
    
    (map-set energy-escrows
      {escrow-id: escrow-id}
      (merge escrow-data {buyer-approved: true}))
    
    (if (get seller-approved escrow-data)
      (complete-escrow-transaction escrow-id)
      (ok true))))

;; Public function for seller to approve escrow completion
;; Seller confirms they are ready to transfer energy
(define-public (seller-approve-escrow (escrow-id uint))
  (let (
    (escrow-data (unwrap! (map-get? energy-escrows {escrow-id: escrow-id}) ERR-ESCROW-NOT-FOUND))
  )
    (asserts! (is-valid-escrow-id escrow-id) ERR-INVALID-ESCROW-ID)
    (asserts! (is-eq tx-sender (get seller escrow-data)) ERR-INVALID-ESCROW-PARTY)
    (asserts! (is-eq (get status escrow-data) ESCROW-STATUS-PENDING) ERR-ESCROW-ALREADY-COMPLETED)
    
    (map-set energy-escrows
      {escrow-id: escrow-id}
      (merge escrow-data {seller-approved: true}))
    
    (if (get buyer-approved escrow-data)
      (complete-escrow-transaction escrow-id)
      (ok true))))

;; Private helper function to complete escrow transaction
;; Called when both parties have approved, finalizes the energy transfer and payment
(define-private (complete-escrow-transaction (escrow-id uint))
  (let (
    (escrow-data (unwrap! (map-get? energy-escrows {escrow-id: escrow-id}) ERR-ESCROW-NOT-FOUND))
    (buyer (get buyer escrow-data))
    (seller (get seller escrow-data))
    (energy-quantity (get energy-quantity escrow-data))
    (agreed-price (get agreed-price escrow-data))
    (platform-fee (compute-platform-fee agreed-price))
  )
    (asserts! (get buyer-approved escrow-data) ERR-ESCROW-NOT-APPROVED)
    (asserts! (get seller-approved escrow-data) ERR-ESCROW-NOT-APPROVED)
    
    (map-set energy-holdings buyer (+ (default-to u0 (map-get? energy-holdings buyer)) energy-quantity))
    (map-set token-balances seller (+ (default-to u0 (map-get? token-balances seller)) agreed-price))
    (map-set token-balances contract-administrator (+ (default-to u0 (map-get? token-balances contract-administrator)) platform-fee))
    
    (map-set energy-escrows
      {escrow-id: escrow-id}
      (merge escrow-data {status: ESCROW-STATUS-COMPLETED}))
    
    (ok true)))

;; Public function to cancel an escrow transaction
;; Can be called by either party if escrow is not yet completed, returns locked assets
(define-public (cancel-energy-escrow (escrow-id uint))
  (let (
    (escrow-data (unwrap! (map-get? energy-escrows {escrow-id: escrow-id}) ERR-ESCROW-NOT-FOUND))
    (buyer (get buyer escrow-data))
    (seller (get seller escrow-data))
    (energy-quantity (get energy-quantity escrow-data))
    (agreed-price (get agreed-price escrow-data))
    (platform-fee (compute-platform-fee agreed-price))
    (total-refund (+ agreed-price platform-fee))
  )
    (asserts! (is-valid-escrow-id escrow-id) ERR-INVALID-ESCROW-ID)
    (asserts! (or (is-eq tx-sender buyer) (is-eq tx-sender seller)) ERR-INVALID-ESCROW-PARTY)
    (asserts! (is-eq (get status escrow-data) ESCROW-STATUS-PENDING) ERR-ESCROW-ALREADY-COMPLETED)
    
    (map-set token-balances buyer (+ (default-to u0 (map-get? token-balances buyer)) total-refund))
    (map-set energy-holdings seller (+ (default-to u0 (map-get? energy-holdings seller)) energy-quantity))
    
    (map-set energy-escrows
      {escrow-id: escrow-id}
      (merge escrow-data {status: ESCROW-STATUS-CANCELLED}))
    
    (ok true)))

;; Read-only function to retrieve current market price per kilowatt-hour
(define-read-only (get-current-market-price)
  (ok (var-get price-per-kilowatt-hour)))

;; Read-only function to retrieve current platform commission rate
(define-read-only (get-platform-commission-rate)
  (ok (var-get platform-commission-percentage)))

;; Read-only function to retrieve current energy buyback rate
(define-read-only (get-buyback-rate)
  (ok (var-get energy-buyback-percentage)))

;; Read-only function to query a user's energy balance
(define-read-only (get-user-energy-balance (account-address principal))
  (ok (default-to u0 (map-get? energy-holdings account-address))))

;; Read-only function to query a user's token balance
(define-read-only (get-user-token-balance (account-address principal))
  (ok (default-to u0 (map-get? token-balances account-address))))

;; Read-only function to retrieve active listing details for a seller
(define-read-only (get-seller-listing (seller-address principal))
  (ok (default-to {quantity: u0, unit-price: u0} (map-get? active-listings {seller: seller-address}))))

;; Read-only function to get the maximum energy allowed per transaction
(define-read-only (get-transaction-limit)
  (ok (var-get maximum-energy-per-transaction)))

;; Read-only function to get the current total energy in circulation
(define-read-only (get-circulating-energy-supply)
  (ok (var-get total-energy-in-circulation)))

;; Read-only function to get the global energy reserve capacity limit
(define-read-only (get-reserve-capacity-limit)
  (ok (var-get global-reserve-capacity)))

;; Read-only function to retrieve auction details by auction ID
(define-read-only (get-auction-details (auction-id uint))
  (ok (map-get? energy-auctions {auction-id: auction-id})))

;; Read-only function to retrieve escrow details by escrow ID
(define-read-only (get-escrow-details (escrow-id uint))
  (ok (map-get? energy-escrows {escrow-id: escrow-id})))

;; Read-only function to get the total number of auctions created
(define-read-only (get-total-auctions)
  (ok (var-get auction-counter)))

;; Read-only function to get the total number of escrows created
(define-read-only (get-total-escrows)
  (ok (var-get escrow-counter)))

;; Administrative function to update the maximum energy per transaction
(define-public (update-transaction-limit (new-maximum uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> new-maximum u0) ERR-INVALID-QUANTITY)
    (var-set maximum-energy-per-transaction new-maximum)
    (ok true)))