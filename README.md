# Fractionalized NFT Protocol

A robust Clarity smart contract enabling NFT owners to fractionalize their assets into tradeable fungible tokens with built-in governance and buyout mechanisms.

## Overview

This protocol allows NFT holders to split their NFTs into multiple fraction tokens, enabling:
- Fractional ownership and trading
- Democratic governance through voting
- Buyout mechanisms for consolidation
- Operator delegation for management

## Key Features

### 🎨 NFT Fractionalization
- Convert any NFT into customizable fraction tokens
- Set total supply and price per fraction
- Attach metadata URIs for fraction information
- Original owner maintains special privileges

### 💱 Trading System
- Buy fractions directly from other holders
- Transfer fractions freely between accounts
- Automatic platform fee calculation (default 2.5%)
- Balance validation on all transactions

### 🗳️ Governance & Buyout
- **Propose Buyout**: Any fraction holder can initiate
- **Democratic Voting**: 51% approval threshold required
- **Execute Buyout**: Consolidate ownership after approval
- **Claim Proceeds**: Proportional distribution to all holders
- **Cancel Buyout**: Original owners can cancel active proposals

### 🔐 Security Features
- Input validation on all untrusted data
- Lock mechanism during active buyouts
- Double-voting prevention
- Self-transfer protection
- Comprehensive error handling (12 error codes)

## Contract Functions

### Read-Only Functions

```clarity
(get-nft-details (nft-id uint))
// Returns complete NFT fractionalization details

(get-fraction-balance (nft-id uint) (owner principal))
// Check fraction balance for any holder

(get-platform-fee)
// Current platform fee in basis points

(is-operator-approved (owner principal) (operator principal))
// Check if operator has approval

(has-voted (nft-id uint) (voter principal))
// Check if user voted on buyout

(calculate-fee (amount uint))
// Calculate platform fee for given amount
```

### Public Functions

#### Fractionalization
```clarity
(fractionalize-nft 
    (nft-contract principal)
    (nft-token-id uint)
    (total-supply uint)
    (price-per-fraction uint)
    (metadata (string-ascii 256)))
// Create fractionalized NFT with custom parameters
```

#### Trading
```clarity
(buy-fractions (nft-id uint) (amount uint) (seller principal))
// Purchase fractions from specific seller

(transfer-fractions (nft-id uint) (amount uint) (recipient principal))
// Transfer fractions to another account
```

#### Governance
```clarity
(propose-buyout (nft-id uint) (buyout-price uint))
// Initiate buyout proposal

(vote-buyout (nft-id uint) (approve bool))
// Vote on active buyout proposal

(execute-buyout (nft-id uint))
// Execute buyout after threshold met

(claim-buyout-proceeds (nft-id uint))
// Claim proportional STX after buyout

(cancel-buyout (nft-id uint))
// Cancel active buyout (owner only)
```

#### Management
```clarity
(set-operator-approval (operator principal) (approved bool))
// Delegate management to operator

(update-fraction-price (nft-id uint) (new-price uint))
// Update fraction price (owner only)

(update-platform-fee (new-fee uint))
// Update platform fee (contract owner only, max 10%)
```

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Caller is not the owner |
| u101 | `err-not-found` | NFT ID doesn't exist |
| u102 | `err-already-fractionalized` | NFT already fractionalized |
| u103 | `err-insufficient-balance` | Insufficient fraction balance |
| u104 | `err-not-authorized` | Not authorized for action |
| u105 | `err-invalid-amount` | Invalid amount provided |
| u106 | `err-already-voted` | User already voted |
| u107 | `err-buyout-not-active` | No active buyout |
| u108 | `err-buyout-active` | Buyout currently active |
| u109 | `err-threshold-not-met` | Vote threshold not reached |
| u110 | `err-transfer-failed` | Transfer failed |
| u111 | `err-invalid-principal` | Invalid principal address |
| u112 | `err-invalid-metadata` | Invalid metadata string |

## Usage Example

```clarity
;; 1. Fractionalize an NFT
(contract-call? .fractional-nft fractionalize-nft 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; NFT contract
    u1                                              ;; NFT token ID
    u1000                                           ;; Total fractions
    u10                                             ;; 10 STX per fraction
    "ipfs://QmMetadataHash")                        ;; Metadata URI

;; 2. Buy fractions from owner
(contract-call? .fractional-nft buy-fractions 
    u0                                              ;; NFT ID
    u100                                            ;; Amount
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)  ;; Seller

;; 3. Propose buyout
(contract-call? .fractional-nft propose-buyout 
    u0                                              ;; NFT ID
    u15000)                                         ;; Buyout price

;; 4. Vote on buyout
(contract-call? .fractional-nft vote-buyout 
    u0                                              ;; NFT ID
    true)                                           ;; Approve

;; 5. Execute and claim
(contract-call? .fractional-nft execute-buyout u0)
(contract-call? .fractional-nft claim-buyout-proceeds u0)
```

## Technical Specifications

- **Language**: Clarity (Stacks Blockchain)
- **Lines of Code**: 299
- **Platform Fee**: 2.5% (250 basis points, adjustable up to 10%)
- **Buyout Threshold**: 51% of total supply
- **Maximum Metadata Length**: 256 ASCII characters

## Security Considerations

1. **Input Validation**: All external inputs are validated before use
2. **Reentrancy Protection**: State changes before external calls
3. **Access Control**: Role-based permissions for sensitive operations
4. **Lock Mechanism**: Prevents trading during active buyouts
5. **No Storage APIs**: Uses in-contract state only

## Deployment

Deploy using Clarinet or Stacks CLI:

```bash
clarinet deploy
```

Or using Stacks CLI:
```bash
stx deploy_contract fractional-nft fractional-nft.clar
```

## Testing

Run comprehensive tests:
```bash
clarinet test
```
