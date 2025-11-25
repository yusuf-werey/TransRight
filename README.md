# TransRight

TransRight is a decentralized protocol for tokenizing literary translation rights and managing multilingual content licensing on the Stacks blockchain. The platform enables creators to register their literary works, set translation rights for different languages, and manage licensing in a transparent, decentralized manner.

## Overview

TransRight solves the complex problem of managing translation rights in the publishing industry by providing a blockchain-based registry and licensing system. Authors and content creators can register their works, define translation rights for specific language pairs, and automatically manage licensing agreements with translators and publishers worldwide.

## Features

- **Literary Work Registration**: Register original literary works with content hashing for authenticity verification
- **Translation Rights Management**: Define and manage translation rights for specific target languages
- **Flexible Licensing Models**: Support for both exclusive and non-exclusive translation licenses
- **Automated Royalty Distribution**: Built-in royalty payments with configurable percentages
- **Platform Fee System**: Transparent fee structure (default 2.5%) with owner-controlled adjustments
- **Time-Based Licensing**: Block-height-based license expiration for precise temporal control
- **Earnings Tracking**: Comprehensive tracking of creator earnings and license history
- **Rights Availability Control**: Automatic management of rights availability based on exclusive licenses

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity (Version 3)
- **Network Support**: Mainnet, Testnet, Devnet

### Core Data Structures

#### Literary Works
- Work ID (auto-incremented)
- Creator principal
- Title (max 100 ASCII characters)
- Original language (max 20 ASCII characters)
- Content hash (32-byte buffer for IPFS or similar)
- Creation timestamp (block height)
- Active status

#### Translation Rights
- Work ID and target language composite key
- Rights owner principal
- Price in microSTX
- Availability status
- Exclusivity flag
- Royalty percentage (basis points)

#### Licenses
- Unique license ID
- Work ID and target language
- Licensee principal
- License type (exclusive/non-exclusive)
- Price paid
- Issue and expiration timestamps
- Active status

### Constants and Limits

- Platform fee: 250 basis points (2.5%), maximum 10%
- Royalty percentage: Maximum 100% (10,000 basis points)
- Maximum works per creator: 100
- Maximum licenses per work-language pair: 100
- Title length: 100 ASCII characters
- Language code length: 20 ASCII characters

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0.0 or higher
- Node.js v16 or higher
- npm or yarn package manager

### Setup Instructions

1. Clone the repository:
```bash
git clone <repository-url>
cd TransRight
```

2. Navigate to the contract directory:
```bash
cd TransRight_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Registering a Literary Work

```clarity
;; Register a new literary work
(contract-call? .TransRight register-work
    "The Great Novel"           ;; title
    "English"                   ;; original-language
    0x1234...                   ;; content-hash (32 bytes)
)
;; Returns: (ok u1) - work ID
```

### Setting Translation Rights

```clarity
;; Set translation rights for Spanish translation
(contract-call? .TransRight set-translation-rights
    u1                          ;; work-id
    "Spanish"                   ;; target-language
    u1000000                    ;; price (1 STX = 1,000,000 microSTX)
    false                       ;; exclusive (non-exclusive license)
    u1000                       ;; royalty-percentage (10% = 1000 basis points)
)
;; Returns: (ok true)
```

### Purchasing a Translation License

```clarity
;; Purchase a license for Spanish translation
(contract-call? .TransRight purchase-license
    u1                          ;; work-id
    "Spanish"                   ;; target-language
    u144000                     ;; duration-blocks (~1 year at ~10 min/block)
)
;; Returns: (ok u1) - license ID
;; Automatically transfers payment to creator and platform fee to owner
```

### Updating Translation Rights Price

```clarity
;; Update the price for existing translation rights
(contract-call? .TransRight update-rights-price
    u1                          ;; work-id
    "Spanish"                   ;; target-language
    u2000000                    ;; new-price (2 STX)
)
;; Returns: (ok true)
```

### Revoking a License

```clarity
;; Revoke a license (by creator or when expired)
(contract-call? .TransRight revoke-license
    u1                          ;; license-id
)
;; Returns: (ok true)
;; Automatically makes exclusive rights available again
```

### Querying Work Information

```clarity
;; Get work details
(contract-call? .TransRight get-work u1)

;; Get translation rights for a specific language
(contract-call? .TransRight get-translation-rights u1 "Spanish")

;; Get license details
(contract-call? .TransRight get-license u1)

;; Check if license is valid (active and not expired)
(contract-call? .TransRight is-license-valid u1)

;; Get all works by a creator
(contract-call? .TransRight get-creator-works 'ST1CREATOR...)

;; Get creator earnings
(contract-call? .TransRight get-creator-earnings 'ST1CREATOR...)
```

## Contract Functions Documentation

### Public Functions

#### register-work
```clarity
(define-public (register-work
    (title (string-ascii 100))
    (original-language (string-ascii 20))
    (content-hash (buff 32)))
)
```
Registers a new literary work in the system.

**Parameters:**
- `title`: Title of the work (1-100 ASCII characters)
- `original-language`: ISO language code or language name
- `content-hash`: 32-byte hash of the content (e.g., IPFS hash)

**Returns:** `(ok uint)` - The new work ID

**Errors:**
- `err-invalid-params` (u108): Title or language is empty

#### set-translation-rights
```clarity
(define-public (set-translation-rights
    (work-id uint)
    (target-language (string-ascii 20))
    (price uint)
    (exclusive bool)
    (royalty-percentage uint))
)
```
Sets or updates translation rights for a specific language.

**Parameters:**
- `work-id`: ID of the registered work
- `target-language`: Target language for translation
- `price`: License price in microSTX
- `exclusive`: Whether rights are exclusive
- `royalty-percentage`: Royalty in basis points (e.g., 1000 = 10%)

**Returns:** `(ok bool)`

**Errors:**
- `err-not-found` (u101): Work does not exist or is inactive
- `err-unauthorized` (u102): Caller is not the work creator
- `err-invalid-price` (u104): Price is zero
- `err-invalid-params` (u108): Royalty percentage exceeds 100%

#### purchase-license
```clarity
(define-public (purchase-license
    (work-id uint)
    (target-language (string-ascii 20))
    (duration-blocks uint))
)
```
Purchases a translation license for a specific work and language.

**Parameters:**
- `work-id`: ID of the work
- `target-language`: Target language for the license
- `duration-blocks`: License duration in Stacks blocks

**Returns:** `(ok uint)` - The new license ID

**Payment Distribution:**
- Creator receives: price - platform fee
- Platform receives: price * platform fee percentage

**Errors:**
- `err-not-found` (u101): Work or rights do not exist or are unavailable
- `err-already-licensed` (u106): Exclusive license already exists
- `err-invalid-params` (u108): Invalid duration

#### revoke-license
```clarity
(define-public (revoke-license (license-id uint))
)
```
Revokes an active license. Can be called by the creator or anyone if the license has expired.

**Parameters:**
- `license-id`: ID of the license to revoke

**Returns:** `(ok bool)`

**Effects:**
- Sets license to inactive
- If exclusive, makes translation rights available again

**Errors:**
- `err-not-found` (u101): License does not exist
- `err-unauthorized` (u102): Caller is not authorized and license has not expired

#### update-rights-price
```clarity
(define-public (update-rights-price
    (work-id uint)
    (target-language (string-ascii 20))
    (new-price uint))
)
```
Updates the price for existing translation rights.

**Parameters:**
- `work-id`: ID of the work
- `target-language`: Target language
- `new-price`: New price in microSTX

**Returns:** `(ok bool)`

**Errors:**
- `err-not-found` (u101): Work or rights do not exist
- `err-unauthorized` (u102): Caller is not the creator
- `err-invalid-price` (u104): New price is zero

#### deactivate-work
```clarity
(define-public (deactivate-work (work-id uint))
)
```
Deactivates a literary work, preventing new licenses.

**Parameters:**
- `work-id`: ID of the work to deactivate

**Returns:** `(ok bool)`

**Errors:**
- `err-not-found` (u101): Work does not exist
- `err-unauthorized` (u102): Caller is not the creator

#### update-platform-fee
```clarity
(define-public (update-platform-fee (new-fee-percentage uint))
)
```
Updates the platform fee percentage. Owner only.

**Parameters:**
- `new-fee-percentage`: New fee in basis points (max 1000 = 10%)

**Returns:** `(ok bool)`

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner
- `err-invalid-params` (u108): Fee exceeds maximum

### Read-Only Functions

#### get-work
Returns work details for a given work ID.

#### get-translation-rights
Returns translation rights for a work and target language.

#### get-license
Returns license details for a given license ID.

#### is-license-valid
Checks if a license is active and not expired.

#### get-creator-works
Returns list of work IDs created by a principal.

#### get-creator-earnings
Returns total earnings for a creator.

#### get-platform-fee
Returns the current platform fee percentage.

#### get-work-count
Returns the total number of registered works.

#### get-license-count
Returns the total number of issued licenses.

#### get-work-language-licenses
Returns all license IDs for a work and target language.

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `TransRight_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Update `TransRight_contract/settings/Mainnet.toml` with production parameters

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify deployment:
```bash
clarinet deployments verify --mainnet
```

### Post-Deployment Configuration

After deployment, the contract owner may want to:
- Verify the platform fee percentage is appropriate
- Test core functions on testnet before mainnet deployment
- Set up monitoring for contract events
- Document the deployed contract address

## Development and Testing

### Running Tests

Execute the test suite:
```bash
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

### Local Development

Start a local Clarinet console:
```bash
clarinet console
```

Check contract for errors:
```bash
clarinet check
```

## Security Considerations

### Access Control
- **Creator Rights**: Only work creators can set translation rights, update prices, and deactivate works
- **Owner Rights**: Only contract owner can update platform fees (max 10% enforced)
- **License Revocation**: Only creator or anyone after expiration can revoke licenses

### Economic Security
- **Payment Atomicity**: License purchases use native STX transfers within the same transaction
- **Fee Limits**: Platform fee capped at 10% to prevent excessive charges
- **Royalty Limits**: Royalty percentages capped at 100%
- **Price Validation**: All prices must be greater than zero

### Data Integrity
- **Content Hashing**: Works include content hash for verification
- **Block Height Timestamps**: Uses block height for deterministic time tracking
- **Immutable Work IDs**: Auto-incremented IDs prevent collisions

### Known Limitations
- **List Caps**: Maximum 100 works per creator and 100 licenses per work-language pair
- **No License Transfers**: Licenses are non-transferable in current implementation
- **No Partial Refunds**: License revocation does not refund payments
- **String Lengths**: Title limited to 100 characters, language codes to 20 characters

### Best Practices

1. **Content Hash Verification**: Always verify content hash matches the registered work before purchasing licenses

2. **License Duration**: Consider appropriate duration based on translation project timeline (1 year ≈ 144,000 blocks)

3. **Price Discovery**: Research market rates before setting translation rights prices

4. **Exclusive Licenses**: Use exclusive licenses only when necessary, as they block other potential licensees

5. **Regular Monitoring**: Check license expiration and renew as needed

6. **Creator Due Diligence**: Verify creator authenticity and work ownership before purchasing licenses

## Error Codes

- `u100` - `err-owner-only`: Operation restricted to contract owner
- `u101` - `err-not-found`: Requested resource does not exist or is inactive
- `u102` - `err-unauthorized`: Caller lacks permission for this operation
- `u103` - `err-already-exists`: Resource already exists (currently unused)
- `u104` - `err-invalid-price`: Price must be greater than zero
- `u105` - `err-insufficient-payment`: Payment amount is insufficient (currently unused)
- `u106` - `err-already-licensed`: Exclusive license already exists for this work-language pair
- `u107` - `err-expired`: License has expired (currently unused)
- `u108` - `err-invalid-params`: Invalid parameter values

## License

This project is licensed under the ISC License.

## Contributing

Contributions are welcome. Please ensure all tests pass before submitting pull requests.

## Support

For issues, questions, or contributions, please open an issue in the project repository.
