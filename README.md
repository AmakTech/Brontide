# Brontide - Virtual Art Gallery Platform

A sophisticated NFT exhibition and sales platform on the Stacks blockchain that introduces novel DeFi mechanics for curators, artists, and collectors. Brontide transforms traditional gallery economics into a decentralized, incentive-aligned ecosystem with dynamic pricing, curator staking, and time-locked exhibitions.

## Overview

Brontide enables curators to stake STX tokens, create virtual exhibitions, and earn revenue from artwork sales. Artists can showcase their NFTs in curated exhibitions with provable provenance, while collectors gain access to professionally curated art with transparent pricing mechanisms and on-chain sales history.

## Novel DeFi Mechanics

### 1. Curator Staking Economy
Curators must stake a minimum amount of STX to create exhibitions, aligning their incentives with platform quality. Stakes are time-locked and can only be withdrawn after the lock period expires, ensuring long-term commitment.

### 2. Dynamic Pricing System
Artworks support configurable price multipliers (0.5x to 5x of base price), allowing curators to implement dynamic pricing strategies based on demand, exhibition themes, or time-based models.

### 3. Layered Revenue Distribution
Every sale automatically splits revenue between:
- Artist (primary recipient)
- Curator (5% commission)
- Platform (2.5% fee)

### 4. Reputation-Based Curation
Curators build on-chain reputation scores based on sales volume and exhibition success, creating a merit-based curation ecosystem where successful curators gain prominence.

### 5. Time-Locked Exhibitions
Exhibitions have defined start and end blocks, creating urgency and scarcity around featured artworks while preventing indefinite listing spam.

### 6. Provenance Tracking
Complete on-chain sales history for every artwork, creating an immutable provenance record that increases with each transaction.

## Architecture

### Core Components

**Curator System**
- Stake-based registration with minimum threshold
- Reputation scoring mechanism
- Time-locked stake withdrawals
- Exhibition creation permissions

**Exhibition Management**
- Time-bounded virtual galleries
- Artwork capacity limits
- Active/inactive states
- Featured exhibition designation

**Artwork Lifecycle**
- Exhibition-linked NFT metadata
- Dynamic pricing configuration
- For-sale toggle functionality
- Ownership transfer tracking

**Revenue System**
- Automatic fee calculation
- Split distribution on purchase
- Pending balance tracking
- Withdrawal mechanisms

### Data Architecture

**Curators Map**
```clarity
{
    stake: uint,
    reputation-score: uint,
    total-sales: uint,
    exhibitions-curated: uint,
    stake-locked-until: uint,
    active: bool
}
```

**Exhibitions Map**
```clarity
{
    curator: principal,
    title: string-ascii 100,
    description: string-utf8 500,
    start-block: uint,
    end-block: uint,
    total-artworks: uint,
    total-sales: uint,
    total-revenue: uint,
    featured: bool,
    active: bool
}
```

**Artworks Map**
```clarity
{
    exhibition-id: uint,
    artist: principal,
    title: string-ascii 100,
    description: string-utf8 500,
    metadata-uri: string-ascii 256,
    base-price: uint,
    current-price: uint,
    price-multiplier: uint,
    owner: principal,
    for-sale: bool,
    sold: bool,
    sale-count: uint,
    last-sale-block: uint
}
```

## Key Features

### For Curators
- Stake STX to become a registered curator
- Create time-bounded virtual exhibitions
- Add up to 50 artworks per exhibition
- Earn 5% commission on all sales
- Build on-chain reputation through successful curation
- Withdraw earnings per exhibition

### For Artists
- Showcase work in curated exhibitions
- Set base prices with dynamic multipliers
- Retain primary sale revenue (minus fees)
- Build provenance through on-chain sales
- Toggle artwork availability

### For Collectors
- Browse professionally curated exhibitions
- View complete artwork provenance
- Purchase with transparent fee structure
- Track exhibition visits
- Access time-limited collections

### Platform Features
- Pause functionality for emergency situations
- Featured exhibition designation
- Configurable treasury address
- Comprehensive analytics tracking
- Visitor engagement metrics

## Use Cases

### Professional Curation Model
Art professionals stake reputation and capital to curate exhibitions, earning revenue from successful sales while building on-chain credibility.

### Artist Launch Platforms
Emerging artists partner with established curators to reach collectors, with curators incentivized to promote quality work through commission structures.

### Thematic Collections
Time-locked exhibitions enable thematic or seasonal collections that create urgency and scarcity around specific art movements or styles.

### Gallery DAO Integration
DAOs can collectively stake and curate exhibitions, with revenue distributed to members based on governance participation.

### Secondary Market Curation
Collectors can restake and become curators, creating curated secondary market exhibitions with transparent pricing mechanisms.

### Educational Exhibitions
Art institutions can create educational exhibitions with time-locked access, building engagement metrics while showcasing historical or contemporary works.

## Technical Implementation

### Curator Registration Flow
1. Curator stakes minimum STX amount
2. Contract locks stake for defined period
3. Curator gains exhibition creation permissions
4. Reputation tracking begins

### Exhibition Creation Flow
1. Registered curator calls `create-exhibition`
2. Contract validates curator status and parameters
3. Exhibition created with time boundaries
4. Curator can add artworks immediately

### Artwork Addition Flow
1. Curator adds artwork to active exhibition
2. Contract validates exhibition status and limits
3. Artwork linked to exhibition with initial pricing
4. Artwork becomes available for sale

### Purchase Flow
1. Buyer calls `purchase-artwork` with artwork ID
2. Contract validates sale conditions and pricing
3. Payment transferred from buyer to contract
4. Fees automatically distributed:
   - Artist receives 92.5%
   - Curator earns 5%
   - Platform receives 2.5%
5. Ownership transferred to buyer
6. Sale recorded in provenance history
7. Curator reputation updated

### Revenue Withdrawal Flow
1. Curator calls `withdraw-curator-earnings`
2. Contract validates pending balance
3. Accumulated fees transferred to curator
4. Revenue share updated to mark withdrawal

## Security Features

### Access Control
- Owner-only administrative functions
- Curator-only exhibition management
- Owner-only artwork modification
- Time-based stake withdrawal restrictions

### Financial Security
- Atomic payment distribution
- Reentrancy-safe design patterns
- Balance validation before transfers
- Minimum stake requirements

### State Validation
- Exhibition time boundary checks
- Active status verification
- Ownership validation
- Price sanity checks (multiplier bounds)

### Emergency Controls
- Platform pause functionality
- Treasury address updating
- Exhibition closure by curator

## Economic Model

### Fee Structure
- Platform Fee: 2.5% of sale price
- Curator Commission: 5% of sale price
- Artist Revenue: 92.5% of sale price

### Curator Staking
- Minimum Stake: 1 STX (1,000,000 micro-STX)
- Lock Period: ~7 days (1,008 blocks)
- Additional Stake: Resets lock period
- Withdrawal: After lock expiry, maintaining minimum

### Reputation System
- Score increases with sale volume
- Sale count tracked per curator
- Total revenue tracked per exhibition
- Exhibition count tracked per curator

### Dynamic Pricing
- Base Price: Set by artwork owner
- Multiplier Range: 0.5x to 5x
- Current Price: Base * Multiplier / 100
- Configurable by owner anytime

## Integration Guide

### Becoming a Curator

```clarity
;; Stake 5 STX to register as curator
(contract-call? .brontide register-curator u5000000)

;; Add more stake later (resets lock)
(contract-call? .brontide add-curator-stake u2000000)

;; Withdraw stake after lock period
(contract-call? .brontide withdraw-curator-stake u1000000)
```

### Creating an Exhibition

```clarity
;; Create 30-day exhibition (~4320 blocks)
(contract-call? .brontide create-exhibition
    "Digital Dreams 2025"
    "A curated collection of generative art exploring AI and consciousness"
    u4320
)
```

### Adding Artwork

```clarity
;; Add artwork with 2 STX base price and 1.5x multiplier
(contract-call? .brontide add-artwork-to-exhibition
    u1 ;; exhibition-id
    "Fractal Consciousness"
    "Generative artwork exploring recursive patterns in neural networks"
    "ipfs://QmX7y8...metadata.json"
    u2000000 ;; 2 STX base price
)

;; Set dynamic pricing (1.5x multiplier)
(contract-call? .brontide set-artwork-price
    u1 ;; artwork-id
    u2000000 ;; base price
    u150 ;; 1.5x multiplier
)
```

### Purchasing Artwork

```clarity
;; Purchase artwork (pays current price)
(contract-call? .brontide purchase-artwork u1)
```

### Managing Revenue

```clarity
;; Withdraw curator earnings from exhibition
(contract-call? .brontide withdraw-curator-earnings u1)
```

### Querying Data

```clarity
;; Get curator information
(contract-call? .brontide get-curator 'SP...)

;; Get exhibition details
(contract-call? .brontide get-exhibition u1)

;; Get artwork information
(contract-call? .brontide get-artwork u1)

;; Get sale history
(contract-call? .brontide get-artwork-sale u1 u0)

;; Check if exhibition is live
(contract-call? .brontide is-exhibition-live u1)

;; Get current artwork price
(contract-call? .brontide get-artwork-current-price u1)

;; Get platform statistics
(contract-call? .brontide get-platform-stats)
```

## Gas Optimization

### Efficient Data Structures
- Minimal nested map lookups
- Indexed access patterns
- Consolidated state updates

### Batch Operations
- Single exhibition can hold 50 artworks
- Multiple artworks added in sequence
- Bulk visitor tracking

### Lazy Evaluation
- Revenue calculations on-demand
- Reputation updates on sale only
- Time-based checks only when needed

## Error Handling

### Comprehensive Error Codes
```clarity
err-owner-only (u100)           - Owner-restricted function
err-not-found (u101)            - Resource doesn't exist
err-unauthorized (u102)         - Permission denied
err-already-exists (u103)       - Duplicate registration
err-invalid-params (u104)       - Invalid parameters
err-insufficient-funds (u105)   - Insufficient balance
err-exhibition-closed (u106)    - Exhibition inactive/ended
err-exhibition-active (u107)    - Exhibition still active
err-not-for-sale (u108)         - Artwork not available
err-insufficient-stake (u109)   - Below minimum stake
err-artwork-sold (u110)         - Artwork already sold
err-withdrawal-locked (u111)    - Stake still locked
err-invalid-price (u112)        - Invalid price value
err-curator-exists (u113)       - Curator already registered
err-exhibition-not-started (u114) - Exhibition not yet active
```

### Validation Patterns
- Pre-condition checks with `asserts!`
- Optional unwrapping with error propagation
- State consistency verification
- Balance validation before transfers

## Testing Considerations

### Unit Tests
- Curator registration and staking
- Exhibition lifecycle management
- Artwork addition and pricing
- Purchase flow and fee distribution
- Revenue withdrawal mechanics
- Time-based lock validation

### Integration Tests
- End-to-end curator workflow
- Multi-artwork exhibition scenarios
- Multiple sales and provenance
- Concurrent exhibition management
- Emergency pause functionality

### Edge Cases
- Minimum stake boundary
- Maximum artwork capacity
- Exhibition time boundaries
- Price multiplier limits
- Concurrent purchase attempts
- Stake withdrawal timing

## Future Enhancements

### Potential Extensions
- Auction mechanisms for artworks
- Fractional ownership support
- Collector reputation system
- Cross-exhibition artwork transfers
- Curator coalitions and profit sharing
- Advanced analytics dashboard
- NFT trait-based curation
- Time-weighted pricing algorithms
- Exhibition collaboration tools
- Automated royalty distribution

### Governance Opportunities
- Platform fee adjustment voting
- Featured exhibition selection
- Curator dispute resolution
- Minimum stake parameter updates
- Treasury allocation decisions

## Deployment Checklist

1. Review and audit all contract code
2. Set appropriate platform parameters
3. Configure treasury address
4. Deploy to testnet
5. Execute comprehensive testing
6. Conduct security audit
7. Deploy to mainnet
8. Initialize platform treasury
9. Register initial curators
10. Create flagship exhibition

## Support

For technical implementation questions, integration support, or feature requests, refer to the Stacks documentation and Clarity language reference.

---

**Brontide** - Curating the future of digital art, one exhibition at a time.