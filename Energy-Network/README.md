# Peer-to-Peer Energy Marketplace Smart Contract

## Overview

A decentralized platform for trading renewable energy credits between prosumers and consumers. This smart contract enables users to buy, sell, and trade energy credits with built-in commission handling, refund mechanisms, global energy reserve management, automated auctions, and secure escrow services.

## Features

### Core Functionality
- Energy credit listing and trading
- Direct peer-to-peer energy purchases
- Automated pricing and commission system
- Energy buyback and refund mechanisms
- Global energy reserve tracking

### Advanced Features
- **Auction System**: Create and participate in energy auctions with automatic bid tracking
- **Escrow Services**: Secure transactions with dual-approval mechanism
- **Dynamic Pricing**: Market-based pricing with administrative controls
- **Reserve Management**: Global capacity limits to prevent oversupply

## Contract Architecture

### Error Constants

The contract uses standardized error codes for validation and authorization failures:

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Unauthorized access attempt
- `ERR-INSUFFICIENT-BALANCE (u101)`: Insufficient balance for transaction
- `ERR-TRANSACTION-FAILED (u102)`: Transaction processing failure
- `ERR-INVALID-PRICE-VALUE (u103)`: Invalid price value provided
- `ERR-INVALID-QUANTITY (u104)`: Invalid quantity specified
- `ERR-INVALID-PERCENTAGE (u105)`: Invalid percentage value
- `ERR-REFUND-INSUFFICIENT-FUNDS (u106)`: Insufficient funds for refund
- `ERR-SELF-TRANSACTION-PROHIBITED (u107)`: Self-transaction not allowed
- `ERR-RESERVE-CAPACITY-EXCEEDED (u108)`: Global reserve capacity exceeded
- `ERR-INVALID-RESERVE-THRESHOLD (u109)`: Invalid reserve threshold
- `ERR-AUCTION-NOT-FOUND (u110)`: Auction not found
- `ERR-AUCTION-NOT-ACTIVE (u111)`: Auction not active
- `ERR-AUCTION-ENDED (u112)`: Auction has ended
- `ERR-BID-TOO-LOW (u113)`: Bid amount too low
- `ERR-AUCTION-NOT-ENDED (u114)`: Auction has not ended
- `ERR-ESCROW-NOT-FOUND (u115)`: Escrow not found
- `ERR-ESCROW-ALREADY-COMPLETED (u116)`: Escrow already completed
- `ERR-INVALID-ESCROW-PARTY (u117)`: Invalid escrow party
- `ERR-ESCROW-NOT-APPROVED (u118)`: Escrow not approved by both parties
- `ERR-INVALID-BLOCK-HEIGHT (u119)`: Invalid block height
- `ERR-INVALID-AUCTION-ID (u120)`: Invalid auction ID
- `ERR-INVALID-ESCROW-ID (u121)`: Invalid escrow ID

### Status Constants

**Auction Status**
- `AUCTION-STATUS-ACTIVE (u1)`: Auction is active
- `AUCTION-STATUS-ENDED (u2)`: Auction has ended
- `AUCTION-STATUS-CANCELLED (u3)`: Auction was cancelled

**Escrow Status**
- `ESCROW-STATUS-PENDING (u1)`: Escrow pending approval
- `ESCROW-STATUS-BUYER-APPROVED (u2)`: Buyer has approved
- `ESCROW-STATUS-SELLER-APPROVED (u3)`: Seller has approved
- `ESCROW-STATUS-COMPLETED (u4)`: Escrow completed
- `ESCROW-STATUS-CANCELLED (u5)`: Escrow cancelled

### Data Variables

- `price-per-kilowatt-hour`: Current market price per kWh (default: 100)
- `maximum-energy-per-transaction`: Maximum energy allowed per transaction (default: 10,000)
- `platform-commission-percentage`: Platform commission rate (default: 5%)
- `energy-buyback-percentage`: Energy buyback rate (default: 90%)
- `global-reserve-capacity`: Maximum total energy in circulation (default: 1,000,000)
- `total-energy-in-circulation`: Current total energy in the system
- `auction-counter`: Total number of auctions created
- `escrow-counter`: Total number of escrows created

## Public Functions

### Marketplace Functions

#### create-energy-listing
Lists energy for sale on the marketplace.

**Parameters:**
- `quantity-to-sell` (uint): Amount of energy to list
- `asking-price` (uint): Price per unit

**Returns:** `(ok true)` on success

#### cancel-energy-listing
Removes energy from active marketplace listings.

**Parameters:**
- `quantity-to-remove` (uint): Amount to remove from listing

**Returns:** `(ok true)` on success

#### purchase-listed-energy
Purchases energy directly from marketplace listings.

**Parameters:**
- `seller-address` (principal): Address of the seller
- `quantity-to-purchase` (uint): Amount to purchase

**Returns:** `(ok true)` on success

#### deposit-energy-credits
Deposits energy credits into the platform.

**Parameters:**
- `quantity` (uint): Amount of energy to deposit

**Returns:** `(ok true)` on success

#### deposit-platform-tokens
Deposits tokens into the platform balance.

**Parameters:**
- `quantity` (uint): Amount of tokens to deposit

**Returns:** `(ok true)` on success

#### refund-energy-credits
Refunds energy credits back to tokens at the buyback rate.

**Parameters:**
- `energy-quantity` (uint): Amount of energy to refund

**Returns:** `(ok true)` on success

### Auction Functions

#### create-energy-auction
Creates a new energy auction.

**Parameters:**
- `energy-quantity` (uint): Amount of energy to auction
- `starting-price` (uint): Starting bid price
- `duration-blocks` (uint): Auction duration in blocks

**Returns:** `(ok auction-id)` with the new auction ID

#### place-auction-bid
Places a bid on an active auction.

**Parameters:**
- `auction-id` (uint): ID of the auction
- `bid-amount` (uint): Bid amount

**Returns:** `(ok true)` on success

#### finalize-energy-auction
Finalizes an auction after it has ended, transfers energy to winner.

**Parameters:**
- `auction-id` (uint): ID of the auction to finalize

**Returns:** `(ok true)` on success

#### cancel-auction
Cancels an auction (only before any bids are placed).

**Parameters:**
- `auction-id` (uint): ID of the auction to cancel

**Returns:** `(ok true)` on success

### Escrow Functions

#### create-energy-escrow
Creates a new escrow transaction for secure peer-to-peer trading.

**Parameters:**
- `seller` (principal): Seller's address
- `energy-quantity` (uint): Amount of energy
- `agreed-price` (uint): Agreed upon price

**Returns:** `(ok escrow-id)` with the new escrow ID

#### buyer-approve-escrow
Buyer approves the escrow transaction.

**Parameters:**
- `escrow-id` (uint): ID of the escrow

**Returns:** `(ok true)` on success

#### seller-approve-escrow
Seller approves the escrow transaction.

**Parameters:**
- `escrow-id` (uint): ID of the escrow

**Returns:** `(ok true)` on success

#### cancel-energy-escrow
Cancels an escrow transaction, returns locked assets.

**Parameters:**
- `escrow-id` (uint): ID of the escrow to cancel

**Returns:** `(ok true)` on success

## Administrative Functions

These functions can only be called by the contract administrator:

#### update-market-price
Updates the market price per kilowatt-hour.

**Parameters:**
- `new-price-value` (uint): New price value

**Returns:** `(ok true)` on success

#### modify-commission-rate
Modifies the platform commission rate (max 100%).

**Parameters:**
- `new-percentage` (uint): New commission percentage

**Returns:** `(ok true)` on success

#### adjust-buyback-rate
Adjusts the energy buyback percentage (max 100%).

**Parameters:**
- `new-percentage` (uint): New buyback percentage

**Returns:** `(ok true)` on success

#### configure-reserve-capacity
Sets the maximum global energy reserve capacity.

**Parameters:**
- `new-threshold` (uint): New capacity threshold

**Returns:** `(ok true)` on success

#### update-transaction-limit
Updates the maximum energy allowed per transaction.

**Parameters:**
- `new-maximum` (uint): New maximum value

**Returns:** `(ok true)` on success

## Read-Only Functions

### Market Information
- `get-current-market-price`: Returns current price per kWh
- `get-platform-commission-rate`: Returns platform commission percentage
- `get-buyback-rate`: Returns energy buyback percentage
- `get-transaction-limit`: Returns maximum energy per transaction
- `get-circulating-energy-supply`: Returns total energy in circulation
- `get-reserve-capacity-limit`: Returns global reserve capacity limit

### User Account Information
- `get-user-energy-balance`: Returns user's energy balance
- `get-user-token-balance`: Returns user's token balance
- `get-seller-listing`: Returns active listing details for a seller

### Auction Information
- `get-auction-details`: Returns auction details by ID
- `get-total-auctions`: Returns total number of auctions created

### Escrow Information
- `get-escrow-details`: Returns escrow details by ID
- `get-total-escrows`: Returns total number of escrows created

## Usage Examples

### Listing Energy for Sale

```clarity
(contract-call? .energy-marketplace create-energy-listing u100 u150)
```
Lists 100 units of energy at 150 tokens per unit.

### Purchasing Energy

```clarity
(contract-call? .energy-marketplace purchase-listed-energy 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u50)
```
Purchases 50 units from the specified seller.

### Creating an Auction

```clarity
(contract-call? .energy-marketplace create-energy-auction u200 u100 u144)
```
Creates an auction for 200 units with starting price 100, lasting 144 blocks (approximately 1 day).

### Placing a Bid

```clarity
(contract-call? .energy-marketplace place-auction-bid u1 u120)
```
Places a bid of 120 tokens on auction ID 1.

### Creating an Escrow

```clarity
(contract-call? .energy-marketplace create-energy-escrow 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u75 u1500)
```
Creates an escrow with the seller for 75 units at 1500 tokens total price.

## Security Considerations

- All transactions require sufficient balance verification
- Self-transactions are prohibited to prevent manipulation
- Escrow system requires dual approval from both parties
- Global reserve capacity prevents system oversupply
- Administrative functions restricted to contract administrator
- Auction bids are validated and tracked securely
- Commission and fees calculated automatically

## Gas Optimization

The contract uses efficient data structures and minimal storage operations:
- Map-based storage for O(1) lookups
- Private helper functions to reduce code duplication
- Optimized calculations for fees and commissions