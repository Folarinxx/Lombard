# Lombard - AI Model Marketplace

A decentralized marketplace for trading trained AI models with usage licensing on the Stacks blockchain. Lombard enables AI model creators to tokenize and monetize their work while providing developers with transparent, on-chain licensing and usage tracking.

## Overview

Lombard introduces a novel DeFi/Web3 use case by bringing AI model commerce on-chain. The platform solves key problems in AI model distribution:

- **Transparent Licensing**: All licenses are recorded on-chain with immutable terms
- **Automated Royalties**: Creators receive payments automatically with each sale
- **Usage Verification**: On-chain tracking prevents unauthorized usage
- **Quality Assurance**: Community ratings and verified creator status build trust
- **Dispute Resolution**: Built-in arbitration system protects both parties

## Core Features

### Model Registry

Creators can register their trained AI models with comprehensive metadata:

- Model name, description, and category
- IPFS/Arweave hash for model files
- Pricing and royalty configuration
- Documentation and API endpoints
- Architecture details and performance metrics

### Flexible Licensing System

Three licensing models to suit different use cases:

**Perpetual License**
- One-time payment for unlimited usage
- No expiration date
- Full access to model capabilities

**Subscription License**
- Time-based access (defined in blocks)
- Renewable upon expiration
- Lower upfront cost

**Pay-Per-Use License**
- Usage-limited access
- On-chain usage tracking
- Pay only for what you use

### Revenue Distribution

Automated payment splitting ensures fair compensation:

- **Platform Fee**: 2.5% of each transaction
- **Creator Royalty**: Customizable up to 30%
- **Remaining Amount**: Goes to model creator
- Instant settlement with no intermediaries

### Rating & Review System

Community-driven quality assessment:

- 5-star rating system
- Written reviews up to 512 characters
- Aggregate ratings with average calculation
- One rating per user per model
- Influences model discoverability

### Creator Verification

Trust layer for the marketplace:

- Platform-verified creator badges
- Enhanced visibility for verified creators
- Builds buyer confidence
- Reduces fraud risk

### Dispute Resolution

Protect buyers and sellers:

- File disputes with detailed reasons
- Platform-mediated resolution
- Refund capability for valid claims
- Permanent on-chain record

## Smart Contract Architecture

### Data Structures

**Models**
- Core model information and metadata
- Pricing and royalty configuration
- Status tracking (active/paused/deprecated)
- Revenue and license statistics

**Licenses**
- License type and terms
- Usage tracking and limits
- Expiration management
- Active status monitoring

**Ratings**
- Individual user ratings
- Aggregate statistics
- Average rating calculation

**Disputes**
- Complaint details
- Status tracking
- Resolution records

### Key Functions

#### Model Management

```clarity
(register-model name description model-hash category price royalty-percentage documentation-uri model-architecture)
```
Register a new AI model on the marketplace.

```clarity
(update-model-price model-id new-price)
```
Update the price of your model.

```clarity
(update-model-status model-id new-status)
```
Change model status (active/paused/deprecated).

#### License Purchase

```clarity
(purchase-perpetual-license model-id)
```
Buy a perpetual license for unlimited usage.

```clarity
(purchase-subscription-license model-id duration-blocks)
```
Purchase a time-limited subscription license.

```clarity
(record-usage license-id)
```
Record usage for pay-per-use licenses.

#### Rating System

```clarity
(rate-model model-id rating review)
```
Submit a rating (1-5 stars) and review for a model.

#### Dispute Management

```clarity
(file-dispute license-id reason)
```
File a dispute against a model or license.

```clarity
(resolve-dispute dispute-id resolution refund-licensee)
```
Platform admin resolves disputes with optional refunds.

#### Read-Only Functions

```clarity
(get-model model-id)
```
Retrieve full model details.

```clarity
(get-license license-id)
```
Retrieve license information.

```clarity
(has-valid-license user model-id)
```
Check if a user has a valid license.

```clarity
(get-model-ratings model-id)
```
Get aggregate rating statistics.

```clarity
(is-creator-verified creator)
```
Check if a creator is verified.

```clarity
(get-platform-stats)
```
Retrieve marketplace-wide statistics.

## Security Features

### Authorization Controls

- Creator-only model management
- Licensee-only dispute filing
- Platform-only dispute resolution
- Owner-only verification

### Payment Security

- Escrow pattern for all transactions
- Atomic payment distribution
- No intermediary custody
- Automatic fee calculation

### Validation Layer

- Price minimums and maximums
- Royalty percentage caps
- License expiration checks
- Usage limit enforcement

### Anti-Fraud Measures

- One rating per user per model
- License validation before usage
- Status checks on all operations
- Dispute tracking and resolution

## Gas Optimization

The contract employs several strategies to minimize gas costs:

**Separate Metadata Storage**
Extended model information stored in separate maps to reduce read costs.

**Indexed Lookups**
User license indices enable O(1) license checks without scanning.

**Minimal On-Chain Data**
Large files referenced by hash (IPFS/Arweave) rather than stored on-chain.

**Efficient Data Types**
String limits and buffer sizes optimized for typical use cases.

## Economic Model

### Platform Economics

- **Platform Fee**: 2.5% (250 basis points) of each transaction
- **Min Model Price**: 1 STX (1,000,000 microSTX)
- **Max Creator Royalty**: 30% (3,000 basis points)

### Revenue Streams

**For Platform**
- Transaction fees on all license purchases
- Accumulated in platform treasury
- Used for maintenance and development

**For Creators**
- Sale proceeds minus platform fee
- Secondary sale royalties
- Tracked in creator revenue map

**For Licensees**
- Access to AI models
- Commercial usage rights
- Support and updates

## Use Cases

### AI Model Creators

- Monetize trained models without building infrastructure
- Set custom pricing and royalty terms
- Track usage and revenue transparently
- Build reputation through ratings

### Developers & Businesses

- Access curated AI models
- Choose flexible licensing options
- Verify model quality through ratings
- Track usage on-chain for compliance

### Enterprises

- Audit AI model usage across organization
- Ensure license compliance
- Verify model provenance
- Manage subscriptions efficiently

### Researchers

- Share academic models with proper attribution
- Receive funding through model sales
- Track model adoption and impact
- Collaborate with industry

## Integration Guide

### Deploying the Contract

Deploy to Stacks blockchain using Clarinet or Stacks CLI:

```bash
clarinet contract publish lombard.clar
```

### Registering a Model

```clarity
(contract-call? .lombard register-model
  "GPT-Style-Transformer"
  u"Advanced language model for text generation"
  0x1234... ;; IPFS hash
  "nlp"
  u5000000 ;; 5 STX
  u1500 ;; 15% royalty
  "https://docs.example.com/model"
  "transformer"
)
```

### Purchasing a License

```clarity
(contract-call? .lombard purchase-perpetual-license u1)
```

### Checking License Validity

```clarity
(contract-call? .lombard has-valid-license 'SP2... u1)
```

## Future Enhancements

### Planned Features

- **Multi-model Bundles**: Package related models together
- **Fractional Ownership**: Split model ownership among creators
- **Automated Testing**: On-chain performance benchmarks
- **Oracle Integration**: Real-time usage metering
- **Cross-chain Bridges**: Support for other blockchain networks
- **DAO Governance**: Community-driven platform decisions

### Potential Upgrades

- **Dynamic Pricing**: AI-powered price optimization
- **Staking Mechanism**: Stake STX for premium features
- **NFT Integration**: Model licenses as transferable NFTs
- **Batch Operations**: Purchase multiple licenses at once
- **Advanced Analytics**: On-chain usage patterns and insights


## Platform Constants

```clarity
PLATFORM_FEE_BASIS_POINTS: 250 (2.5%)
MIN_MODEL_PRICE: 1,000,000 microSTX (1 STX)
MAX_ROYALTY_PERCENTAGE: 3,000 (30%)
DISPUTE_RESOLUTION_PERIOD: 1,008 blocks (~1 week)
```

## Status Codes

**Model Status**
- `1`: Active - Available for purchase
- `2`: Paused - Temporarily unavailable
- `3`: Deprecated - No longer supported

**License Types**
- `1`: Perpetual
- `2`: Subscription
- `3`: Pay-Per-Use

**Dispute Status**
- "open": Awaiting resolution
- "resolved": Completed with resolution
- "rejected": Dismissed without action


## Support

For questions, issues, or feature requests related to the Lombard smart contract, please refer to the contract documentation and read-only functions for detailed information about current platform state.

## Acknowledgments

Built on Stacks blockchain with Clarity smart contracts. Inspired by the need for transparent, decentralized AI model commerce.

---

**Contract Name**: Lombard  
**Blockchain**: Stacks  
**Language**: Clarity  
**Version**: 1.0.0  
**License**: MIT