# IndexSynth

An AMM pool for trading tokenized Bitcoin index derivatives, offering synthetic exposure to market baskets on the Stacks blockchain.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment](#deployment)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

IndexSynth is a decentralized finance (DeFi) protocol built on the Stacks blockchain that enables users to gain synthetic exposure to Bitcoin index derivatives. The protocol combines an Automated Market Maker (AMM) for token swaps with a collateralized minting system for creating synthetic assets.

The protocol allows users to:
- Trade synthetic Bitcoin index tokens against STX
- Provide liquidity and earn fees
- Mint synthetic tokens using STX as collateral
- Participate in decentralized price discovery

## Features

### Automated Market Maker (AMM)
- Constant product market maker (x * y = k) for efficient price discovery
- Dual-direction swaps between STX and synthetic index tokens
- Configurable swap fees (0.3% default) with protocol fee allocation (0.05%)

### Liquidity Provision
- Add and remove liquidity with slippage protection
- LP tokens represent proportional pool ownership
- Automatic LP token minting based on geometric mean calculation

### Synthetic Asset Minting
- Mint synthetic Bitcoin index tokens using STX collateral
- 150% collateralization ratio for system stability
- Burn synthetics to retrieve collateral proportionally

### Oracle Integration
- Configurable price oracle for index price updates
- Owner-controlled oracle address management
- Price-based collateral calculations for minting

### Fee Management
- Protocol fee accumulation for sustainable development
- Owner-controlled fee withdrawal mechanism
- Transparent fee tracking via read-only functions

## Technical Specifications

### Blockchain
- **Network**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0

### Token Definitions
- **lp-token**: Fungible token representing liquidity provider shares
- **synth-btc-index**: Fungible token representing the synthetic Bitcoin index

### Fee Structure
- **Swap Fee**: 30 basis points (0.3%)
- **Protocol Fee**: 5 basis points (0.05%)
- **Basis Points**: 10,000 (100 = 1%)

### Collateral Requirements
- **Collateralization Ratio**: 150% (15,000 basis points)
- **Price Scaling**: 1e8 (100,000,000)

### Error Codes
| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized |
| u101 | ERR-INVALID-AMOUNT | Invalid amount provided |
| u102 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |
| u103 | ERR-POOL-EMPTY | Pool has no liquidity |
| u104 | ERR-SLIPPAGE-TOO-HIGH | Slippage exceeds tolerance |
| u105 | ERR-ZERO-LIQUIDITY | Zero liquidity operation |
| u106 | ERR-INVALID-PRICE | Invalid price value |
| u107 | ERR-POOL-NOT-INITIALIZED | Pool not yet initialized |
| u108 | ERR-ALREADY-INITIALIZED | Pool already initialized |
| u109 | ERR-INSUFFICIENT-COLLATERAL | Not enough collateral |

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/IndexSynth.git
cd IndexSynth
```

2. Install dependencies:
```bash
cd IndexSynth_contract
npm install
```

3. Verify Clarinet configuration:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
# or
clarinet test
```

## Usage

### Initialize the Pool

Before any trading can occur, the pool must be initialized by the contract owner with initial liquidity:

```clarity
(contract-call? .IndexSynth initialize-pool u1000000000 u1000000000)
```

### Adding Liquidity

Provide liquidity to earn LP tokens and trading fees:

```clarity
;; Add 100 STX worth of liquidity, expecting at least 95 LP tokens
(contract-call? .IndexSynth add-liquidity u100000000 u95000000)
```

### Removing Liquidity

Withdraw your liquidity position:

```clarity
;; Remove 50 LP tokens, expecting minimum returns
(contract-call? .IndexSynth remove-liquidity u50000000 u45000000 u45000000)
```

### Swapping Tokens

#### STX to Synthetic Index:
```clarity
;; Swap 10 STX for synth tokens, expecting at least 9.5 synth
(contract-call? .IndexSynth swap-stx-for-synth u10000000 u9500000)
```

#### Synthetic Index to STX:
```clarity
;; Swap 10 synth tokens for STX, expecting at least 9.5 STX
(contract-call? .IndexSynth swap-synth-for-stx u10000000 u9500000)
```

### Minting Synthetic Tokens

Create new synthetic tokens by depositing STX collateral:

```clarity
;; Deposit 150 STX as collateral to mint synth tokens
(contract-call? .IndexSynth mint-synth u150000000)
```

### Burning Synthetic Tokens

Burn synthetics to retrieve your collateral:

```clarity
;; Burn 100 synth tokens to retrieve collateral
(contract-call? .IndexSynth burn-synth u100000000)
```

### Querying Pool State

```clarity
;; Get pool reserves
(contract-call? .IndexSynth get-pool-reserves)

;; Get current spot price
(contract-call? .IndexSynth get-spot-price)

;; Get expected output for a swap
(contract-call? .IndexSynth get-synth-output u10000000)
(contract-call? .IndexSynth get-stx-output u10000000)

;; Get user's LP position
(contract-call? .IndexSynth get-lp-position 'SP123...)

;; Get user's collateral info
(contract-call? .IndexSynth get-user-collateral-info 'SP123...)
```

## Contract Functions

### Public Functions

#### Pool Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `initialize-pool` | `stx-amount`, `synth-amount` | Initialize pool with initial liquidity (owner only) |
| `add-liquidity` | `stx-amount`, `min-lp-tokens` | Add liquidity and receive LP tokens |
| `remove-liquidity` | `lp-amount`, `min-stx`, `min-synth` | Remove liquidity by burning LP tokens |

#### Trading

| Function | Parameters | Description |
|----------|------------|-------------|
| `swap-stx-for-synth` | `stx-in`, `min-synth-out` | Swap STX for synthetic index tokens |
| `swap-synth-for-stx` | `synth-in`, `min-stx-out` | Swap synthetic index tokens for STX |

#### Minting/Burning

| Function | Parameters | Description |
|----------|------------|-------------|
| `mint-synth` | `collateral-amount` | Mint synth tokens with STX collateral |
| `burn-synth` | `synth-amount` | Burn synth tokens to retrieve collateral |

#### Administration

| Function | Parameters | Description |
|----------|------------|-------------|
| `update-price` | `new-price` | Update index price (oracle only) |
| `set-price-oracle` | `new-oracle` | Set new price oracle address (owner only) |
| `withdraw-fees` | None | Withdraw accumulated protocol fees (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-pool-reserves` | None | Pool reserves and LP supply |
| `get-spot-price` | None | Current spot price (scaled 1e8) |
| `get-synth-output` | `stx-in` | Expected synth output for swap |
| `get-stx-output` | `synth-in` | Expected STX output for swap |
| `get-lp-position` | `user` | User's LP token balance |
| `get-user-collateral-info` | `user` | User's collateral and minted synth |
| `get-index-price` | None | Current oracle index price |
| `get-accumulated-fees` | None | Total accumulated protocol fees |
| `is-pool-initialized` | None | Pool initialization status |
| `get-required-collateral` | `synth-amount` | Required collateral for minting |

## Deployment

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings:
```toml
[project]
name = "IndexSynth"

[contracts.IndexSynth]
path = "contracts/IndexSynth.clar"
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Initialize the pool after deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Conduct security audit
3. Update Clarinet.toml for mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract deployment on explorer

### Post-Deployment Steps

1. **Initialize Pool**: Call `initialize-pool` with initial liquidity
2. **Set Oracle**: Configure the price oracle address
3. **Update Price**: Set initial index price via oracle
4. **Verify Functions**: Test all functions with small amounts

## Security Considerations

### Access Control
- Owner-only functions are protected by `CONTRACT-OWNER` checks
- Oracle updates restricted to designated `price-oracle` address
- Users can only modify their own positions

### Slippage Protection
- All swap and liquidity functions include minimum output parameters
- `ERR-SLIPPAGE-TOO-HIGH` reverts transactions exceeding tolerance

### Collateralization
- 150% collateral ratio provides buffer against price volatility
- Users cannot withdraw more collateral than their proportional share
- Insufficient collateral checks prevent undercollateralized minting

### Integer Math Safety
- All calculations use unsigned integers to prevent underflow
- Basis points scaling ensures precision in fee calculations
- Price scaling (1e8) maintains accuracy for financial calculations

### Known Limitations
- No liquidation mechanism for undercollateralized positions
- Price oracle is centralized (single authorized updater)
- No emergency pause functionality
- No time-weighted average price (TWAP) protection

### Recommended Practices
- Always use slippage protection parameters
- Monitor collateralization ratios during volatile markets
- Verify oracle price updates before large trades
- Test transactions with small amounts first

### Audit Status
This contract has not been formally audited. Use at your own risk. Consider professional security review before mainnet deployment.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

**Disclaimer**: This software is provided "as is" without warranty of any kind. Users are responsible for their own due diligence and risk assessment before interacting with smart contracts.
