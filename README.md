# Fine Art Investment Pool Smart Contract

A Clarity smart contract enabling fractional ownership and investment in fine art pieces on the Stacks blockchain.

## Overview

This contract allows art collectors and managers to create investment pools for fine art acquisitions, enabling multiple investors to own fractional shares of valuable artwork. It handles fundraising, dividend distribution, and investor management with built-in security and refund mechanisms.

## Key Features

### 🎨 Pool Creation
- Create investment pools for specific artworks
- Set custom valuation, target amount, and share prices
- Define funding deadlines with block-based timelines
- Automatic share calculation based on target amount

### 💰 Investment Management
- Fractional share purchases with exact amount calculations
- Support for up to 200 investors per pool
- Automatic tracking of invested amounts and share ownership
- Real-time funding status updates

### 📊 Dividend Distribution
- Proportional profit distribution based on share ownership
- Platform fee collection (default 2.5%, configurable)
- Per-share dividend tracking
- Individual claim mechanism for investors

### 🔒 Security & Safeguards
- Manager-only fund withdrawals
- Automatic refunds for unfunded pools past deadline
- Owner-controlled platform fee adjustments (max 10%)
- Comprehensive authorization checks

## Contract Functions

### Public Functions

#### `create-pool`
```clarity
(create-pool artwork-name artist valuation target-amount share-price funding-blocks)
```
Creates a new art investment pool. Returns the pool ID.

**Parameters:**
- `artwork-name`: Name of the artwork (max 100 chars)
- `artist`: Artist name (max 100 chars)
- `valuation`: Total artwork valuation in microSTX
- `target-amount`: Fundraising goal in microSTX
- `share-price`: Price per share in microSTX
- `funding-blocks`: Number of blocks until funding deadline

#### `invest`
```clarity
(invest pool-id amount)
```
Purchase shares in an active pool. Returns number of shares bought.

**Requirements:**
- Pool must be active and within funding deadline
- Amount must be sufficient for at least 1 share
- Cannot exceed target amount

#### `distribute-dividends`
```clarity
(distribute-dividends pool-id amount)
```
Distribute profits to investors (manager only). Platform fee is deducted automatically.

**Requirements:**
- Must be pool manager
- Pool must be fully funded
- Amount must be greater than 0

#### `claim-dividends`
```clarity
(claim-dividends pool-id)
```
Claim accumulated dividends for an investor.

**Requirements:**
- Must own shares in the pool
- Must have unclaimed dividends

#### `withdraw-funds`
```clarity
(withdraw-funds pool-id)
```
Withdraw raised funds to manager's wallet (manager only).

**Requirements:**
- Must be pool manager
- Pool must be fully funded

#### `refund-investment`
```clarity
(refund-investment pool-id)
```
Claim refund if pool failed to meet funding target.

**Requirements:**
- Pool must not be funded
- Must be past funding deadline
- Must have invested in the pool

#### `close-pool`
```clarity
(close-pool pool-id)
```
Close a pool (manager only), preventing further investments.

#### `set-platform-fee`
```clarity
(set-platform-fee new-fee)
```
Update platform fee in basis points (contract owner only). Max 10%.

### Read-Only Functions

#### `get-pool`
Returns complete pool information including artwork details, funding status, and manager.

#### `get-investor-shares`
Returns share count and invested amount for a specific investor.

#### `get-pool-dividends`
Returns total distributed dividends and per-share amount.

#### `get-unclaimed-dividends`
Calculates unclaimed dividends for an investor.

#### `calculate-share-ownership`
Returns ownership percentage in basis points (e.g., 2500 = 25%).

#### `get-platform-fee`
Returns current platform fee percentage in basis points.

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Action restricted to contract owner |
| u101 | `err-not-found` | Pool or data not found |
| u102 | `err-already-exists` | Resource already exists |
| u103 | `err-insufficient-funds` | Insufficient balance |
| u104 | `err-pool-closed` | Pool is no longer active |
| u105 | `err-pool-not-funded` | Pool hasn't met funding target |
| u106 | `err-unauthorized` | Caller not authorized |
| u107 | `err-invalid-amount` | Invalid amount provided |
| u108 | `err-pool-active` | Pool still active/funded |
| u109 | `err-no-shares` | Investor has no shares |
| u110 | `err-invalid-percentage` | Invalid percentage value |

## Usage Example

### Creating a Pool
```clarity
(contract-call? .art-pool create-pool 
  "Starry Night" 
  "Vincent van Gogh" 
  u100000000000 ;; 100,000 STX valuation
  u50000000000  ;; 50,000 STX target
  u1000000      ;; 1 STX per share
  u1440)        ;; ~10 days funding period
```

### Investing in a Pool
```clarity
(contract-call? .art-pool invest u1 u10000000) ;; Invest 10 STX
```

### Distributing Dividends
```clarity
(contract-call? .art-pool distribute-dividends u1 u5000000) ;; Distribute 5 STX
```

### Claiming Dividends
```clarity
(contract-call? .art-pool claim-dividends u1)
```

## Technical Specifications

- **Language**: Clarity (Stacks Blockchain)
- **Max Investors per Pool**: 200
- **Default Platform Fee**: 2.5% (250 basis points)
- **Max Platform Fee**: 10% (1000 basis points)
- **Currency**: STX (microSTX units)

## Security Considerations

1. **Authorization**: All sensitive operations verify caller identity
2. **Deadline Enforcement**: Automatic refunds for failed pools
3. **Amount Validation**: Prevents overfunding and invalid investments
4. **Fee Limits**: Platform fee capped at 10%
5. **No Reentrancy**: Uses Clarity's built-in protections

## Development & Testing

### Prerequisites
- Clarinet CLI
- Stacks blockchain node or testnet access

### Deployment
```bash
clarinet contract deploy art-pool
```

### Testing
```bash
clarinet test
```
