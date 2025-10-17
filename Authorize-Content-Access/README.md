# Digital Rights Management Platform Smart Contract

## Overview

A blockchain-based Digital Rights Management (DRM) system built on the Stacks blockchain using Clarity smart contracts. This platform enables creators to register digital content, manage licensing agreements, distribute royalties automatically, and resolve disputes through transparent governance.

## Features

### Content Management
- Register digital content with cryptographic hash verification
- Set custom licensing prices and royalty percentages
- Toggle content availability for licensing
- Update pricing dynamically
- Track cumulative revenue and license issuance

### User Profiles
- Create and manage user profiles with display names
- Email verification hash storage
- Track published content count and accumulated earnings
- Reputation scoring system
- Account verification status

### Licensing System
- Multiple license types: commercial, personal, and educational
- Configurable license duration with minimum and maximum constraints
- Automatic price calculation based on license type
- Active license tracking per user
- License revocation capabilities

### Revenue Distribution
- Automatic royalty distribution between platform and creators
- Configurable platform fees (in basis points)
- Support for revenue sharing with multiple recipients
- Transparent payment tracking

### Dispute Resolution
- File disputes for copyright, plagiarism, or misuse
- Moderator-based resolution system
- Track dispute status and resolution history
- Role-based access control for dispute management

### Platform Governance
- Owner-controlled administrative functions
- Moderator privilege system
- Configurable platform parameters
- Fee adjustment capabilities

## Contract Constants

### Error Codes
- `ERR-OWNER-ONLY (u100)`: Operation restricted to contract owner
- `ERR-NOT-FOUND (u101)`: Requested resource does not exist
- `ERR-UNAUTHORIZED-ACCESS (u102)`: Caller lacks required permissions
- `ERR-ALREADY-EXISTS (u103)`: Resource already registered
- `ERR-INVALID-AMOUNT (u104)`: Invalid payment or price amount
- `ERR-INSUFFICIENT-BALANCE (u105)`: Insufficient funds for operation
- `ERR-INVALID-LICENSE-TYPE (u106)`: Unsupported license category
- `ERR-CONTENT-NOT-ACTIVE (u107)`: Content unavailable for licensing
- `ERR-LICENSE-EXPIRED (u108)`: License is no longer valid
- `ERR-INVALID-DISPUTE-STATUS (u109)`: Invalid dispute state transition
- `ERR-INVALID-PERCENTAGE (u110)`: Percentage value out of range
- `ERR-INVALID-DURATION (u111)`: License duration outside constraints
- `ERR-TRANSFER-FAILED (u112)`: Token transfer unsuccessful
- `ERR-INVALID-INPUT (u113)`: Input validation failed

### Default Configuration
- Platform fee: 250 basis points (2.5%)
- Minimum license duration: 86,400 blocks
- Maximum license duration: 52,560 blocks

## Core Functions

### User Management

#### register-new-user-profile
Creates a new user profile with display name and email verification hash.

**Parameters:**
- `display-name`: UTF-8 string (max 64 characters)
- `email-hash`: ASCII string (max 64 characters)

**Returns:** `(response bool uint)`

#### modify-user-profile-information
Updates existing user profile information.

**Parameters:**
- `display-name`: UTF-8 string (max 64 characters)
- `email-hash`: ASCII string (max 64 characters)

**Returns:** `(response bool uint)`

### Content Registration

#### publish-digital-content
Registers new digital content on the platform.

**Parameters:**
- `title`: ASCII string (max 256 characters)
- `description`: UTF-8 string (max 1024 characters)
- `content-hash`: ASCII string (64 characters) - cryptographic hash
- `license-price`: uint - base price in microSTX
- `royalty-percentage`: uint - in basis points (0-10000)

**Returns:** `(response uint uint)` - content identifier on success

#### toggle-content-availability-status
Activates or deactivates content for licensing.

**Parameters:**
- `content-id`: uint
- `new-active-status`: bool

**Returns:** `(response bool uint)`

#### modify-content-license-price
Updates the base license price for content.

**Parameters:**
- `content-id`: uint
- `updated-price`: uint

**Returns:** `(response bool uint)`

### Licensing

#### acquire-content-license
Purchases a license for specified content.

**Parameters:**
- `content-id`: uint
- `license-category`: ASCII string ("commercial", "personal", or "educational")
- `license-duration-blocks`: uint

**Returns:** `(response uint uint)` - license identifier on success

**Pricing:**
- Commercial licenses: 2x base price
- Personal licenses: 1x base price
- Educational licenses: 0.5x base price

#### terminate-content-license
Revokes an active license.

**Parameters:**
- `license-id`: uint

**Returns:** `(response bool uint)`

### Revenue Sharing

#### configure-royalty-recipient
Adds a revenue sharing recipient for content.

**Parameters:**
- `content-id`: uint
- `recipient-address`: principal
- `split-percentage`: uint - in basis points (1-10000)

**Returns:** `(response bool uint)`

#### remove-royalty-recipient
Removes revenue sharing configuration.

**Parameters:**
- `content-id`: uint
- `recipient-address`: principal

**Returns:** `(response bool uint)`

### Dispute Management

#### submit-content-dispute
Files a new dispute against content or user.

**Parameters:**
- `content-id`: uint
- `respondent-address`: principal
- `dispute-category`: ASCII string ("copyright", "plagiarism", or "misuse")
- `dispute-details`: UTF-8 string (max 512 characters)

**Returns:** `(response uint uint)` - dispute identifier on success

#### finalize-dispute-resolution
Resolves an open dispute (requires moderator or owner privileges).

**Parameters:**
- `dispute-id`: uint
- `resolution-decision`: ASCII string ("resolved" or "dismissed")

**Returns:** `(response bool uint)`

### Administrative Functions

#### grant-moderator-privileges
Grants moderator status to an address (owner only).

**Parameters:**
- `moderator-address`: principal

**Returns:** `(response bool uint)`

#### revoke-moderator-privileges
Removes moderator privileges (owner only).

**Parameters:**
- `moderator-address`: principal

**Returns:** `(response bool uint)`

#### adjust-platform-fee-percentage
Updates platform fee percentage (owner only).

**Parameters:**
- `new-fee-basis-points`: uint (max 1000, or 10%)

**Returns:** `(response bool uint)`

#### certify-user-account
Marks user account as verified (requires moderator or owner privileges).

**Parameters:**
- `user-address`: principal

**Returns:** `(response bool uint)`

#### configure-license-duration-constraints
Updates minimum and maximum license duration limits (owner only).

**Parameters:**
- `min-blocks`: uint
- `max-blocks`: uint

**Returns:** `(response bool uint)`

## Read-Only Functions

### retrieve-content-details
Returns complete content information.

**Parameters:** `content-id`: uint

**Returns:** Optional content record

### retrieve-license-agreement-details
Returns license agreement details.

**Parameters:** `license-id`: uint

**Returns:** Optional license record

### retrieve-user-profile-data
Returns user profile information.

**Parameters:** `user-address`: principal

**Returns:** Optional user profile record

### retrieve-dispute-record-details
Returns dispute record details.

**Parameters:** `dispute-id`: uint

**Returns:** Optional dispute record

### check-user-has-active-content-license
Verifies if user has valid active license for content.

**Parameters:**
- `content-id`: uint
- `user-address`: principal

**Returns:** `bool`

### calculate-total-license-fee
Calculates license fee based on content and license type.

**Parameters:**
- `content-id`: uint
- `license-category`: ASCII string

**Returns:** `(response uint uint)`

### get-current-platform-fee-percentage
Returns current platform fee in basis points.

**Returns:** `uint`

### get-contract-owner-address
Returns the contract owner's principal address.

**Returns:** `principal`

## Data Structures

### Content Registry
Stores comprehensive content metadata including creator, title, description, hash, pricing, and revenue tracking.

### License Registry
Tracks all issued licenses with holder information, duration, payment details, and active status.

### User Profiles
Maintains user account data with verification status, content count, earnings, and reputation.

### Dispute Records
Records dispute information including parties, category, description, status, and resolution details.

### Revenue Splits
Configures percentage-based revenue sharing between multiple recipients.

## Security Features

- Principal address validation to prevent null/burn address usage
- Creator-only access control for content management
- Owner-only administrative functions
- Moderator privilege system for dispute resolution
- Input validation for all parameters
- Automatic royalty distribution with balance checks
- License expiration enforcement

## Usage Examples

### Registering Content
```clarity
(contract-call? .drm-platform publish-digital-content
  "My Digital Art"
  u"High-resolution digital artwork"
  "a1b2c3d4e5f6..."
  u1000000  ;; 1 STX base price
  u7500)    ;; 75% creator royalty
```

### Acquiring a License
```clarity
(contract-call? .drm-platform acquire-content-license
  u1              ;; content-id
  "personal"      ;; license type
  u144000)        ;; duration in blocks
```

### Filing a Dispute
```clarity
(contract-call? .drm-platform submit-content-dispute
  u1                    ;; content-id
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "copyright"           ;; dispute category
  u"Unauthorized use of my original work")
```

## License Duration Reference

The platform uses block heights for duration. On the Stacks blockchain, blocks are produced approximately every 10 minutes.

- 1 day ≈ 144 blocks
- 1 week ≈ 1,008 blocks
- 1 month ≈ 4,320 blocks
- 1 year ≈ 52,560 blocks

## Basis Points Reference

Percentages are expressed in basis points where 10,000 basis points = 100%.

- 100 basis points = 1%
- 250 basis points = 2.5%
- 1,000 basis points = 10%
- 7,500 basis points = 75%