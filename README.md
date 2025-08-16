# YieldCurve Smart Contract

A sophisticated DeFi protocol on Stacks blockchain that creates synthetic exposure to traditional assets by modeling yield curve dynamics and interest rate movements. This protocol enables users to mint synthetic assets that track underlying asset prices while incorporating yield curve considerations for different maturities.

## 🚀 Features

- **Synthetic Asset Creation**: Mint synthetic tokens representing exposure to traditional assets
- **Yield Curve Modeling**: Dynamic interest rate curves with multiple maturity points
- **Price Oracle Integration**: Real-time asset price updates through oracle system
- **Maturity-Based Positions**: Time-locked positions with configurable maturity periods
- **Automated Payouts**: Calculate returns based on underlying asset performance and yield curves
- **Risk Management**: Built-in volatility controls and position limits

## 📋 Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v2.5
- **Token Standard**: SIP-010 compatible fungible tokens
- **Precision**: 6 decimal places (1,000,000 units = 1.0)
- **Maximum Maturity**: ~1 year (52,560 blocks)
- **Minimum Maturity**: 1 day (144 blocks)

## 🏗️ Architecture

### Core Components

1. **Asset Registry**: Tracks synthetic assets with metadata (name, symbol, price, volatility)
2. **Yield Curve Engine**: Manages interest rates across different maturity periods
3. **Position Management**: Records user positions with entry price, amount, and maturity
4. **Oracle System**: Handles external price feeds and yield curve updates
5. **Synthetic Token**: ERC-20 style fungible token representing synthetic positions

### Data Structures

```clarity
;; Asset Definition
{
  asset-id: uint,
  name: string-ascii 50,
  symbol: string-ascii 10,
  underlying-price: uint,
  volatility: uint,
  last-updated: uint,
  is-active: bool
}

;; User Position
{
  user: principal,
  asset-id: uint,
  amount: uint,
  entry-price: uint,
  entry-block: uint,
  maturity: uint
}

;; Yield Curve Point
{
  maturity: uint,
  rate: uint,
  last-updated: uint
}
```

## 🛠️ Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0+
- [Node.js](https://nodejs.org/) v16+
- [Stacks CLI](https://github.com/hirosystems/stacks.js)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd YieldCurve
```

2. Install dependencies:
```bash
cd YieldCurve_contract
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## 💡 Usage Examples

### Contract Initialization

```clarity
;; Initialize the contract with oracle address
(contract-call? .YieldCurve initialize 'SP1234...ORACLE)
```

### Adding New Assets

```clarity
;; Add a new synthetic asset (admin only)
(contract-call? .YieldCurve add-asset 
  "Apple Stock" 
  "AAPL" 
  u150000000  ;; $150.00 with 6 decimal precision
  u200000     ;; 20% volatility
)
```

### Minting Synthetic Positions

```clarity
;; Mint synthetic exposure to asset ID 1 for 6 months
(contract-call? .YieldCurve mint-synthetic 
  u1          ;; asset-id
  u1000000000 ;; $1000.00 collateral
  u4320       ;; ~6 months maturity in blocks
)
```

### Price Updates (Oracle)

```clarity
;; Update asset price (oracle only)
(contract-call? .YieldCurve update-asset-price 
  u1          ;; asset-id
  u155000000  ;; new price: $155.00
)
```

### Yield Curve Updates

```clarity
;; Update yield curve point (oracle only)
(contract-call? .YieldCurve update-yield-curve 
  u4320   ;; 6-month maturity
  u52500  ;; 5.25% annual rate
)
```

### Redeeming Positions

```clarity
;; Redeem matured position
(contract-call? .YieldCurve redeem-synthetic u1)
```

## 📚 Contract Functions

### Public Functions

| Function | Description | Access |
|----------|-------------|---------|
| `initialize` | Set up contract with oracle address | Owner only |
| `add-asset` | Register new synthetic asset | Owner only |
| `update-asset-price` | Update underlying asset price | Oracle only |
| `update-yield-curve` | Modify yield curve rates | Oracle only |
| `mint-synthetic` | Create new synthetic position | Public |
| `redeem-synthetic` | Claim matured position payout | Public |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-asset` | Retrieve asset details | Asset info or none |
| `get-yield-rate` | Get rate for specific maturity | Rate or none |
| `get-user-position` | Get user's position details | Position or none |
| `get-position-value` | Calculate current position value | Current value |
| `get-total-supply` | Total synthetic tokens in circulation | Token amount |
| `get-contract-owner` | Contract owner address | Principal |
| `get-oracle-address` | Oracle address | Principal or none |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR_UNAUTHORIZED` | Caller lacks required permissions |
| u101 | `ERR_INVALID_AMOUNT` | Invalid amount specified |
| u102 | `ERR_INSUFFICIENT_BALANCE` | Insufficient token balance |
| u103 | `ERR_ASSET_NOT_FOUND` | Asset or position not found |
| u104 | `ERR_INVALID_MATURITY` | Invalid maturity period |
| u105 | `ERR_ORACLE_ERROR` | Oracle-related error |
| u106 | `ERR_ALREADY_EXISTS` | Resource already exists |

## 🚀 Deployment Guide

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --devnet
clarinet deployments apply -p devnet
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production parameters
2. Set up secure oracle infrastructure
3. Deploy with proper multi-sig controls:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

### Post-Deployment Setup

1. Initialize contract with oracle address
2. Set up initial yield curve points
3. Add first set of synthetic assets
4. Configure monitoring and alerting

## 🔒 Security Considerations

### Access Controls
- **Contract Owner**: Can add assets and initialize contract
- **Oracle**: Can update prices and yield curves
- **Users**: Can mint and redeem their own positions

### Risk Management
- Maximum volatility limit (100%)
- Maximum interest rate limit (200%)
- Maturity bounds (1 day to 1 year)
- Position isolation per user/asset pair

### Best Practices
- Use multi-sig wallet for contract owner
- Implement circuit breakers for oracle updates
- Regular security audits recommended
- Monitor for unusual trading patterns

### Known Limitations
- Simple linear interpolation for yield curves
- No partial position redemption
- Single position per user per asset
- Oracle dependency for price accuracy

## 📊 Yield Curve Dynamics

The protocol uses a piecewise linear yield curve with three standard maturity points:

- **3 months** (2,160 blocks): Base rate + short-term premium
- **6 months** (4,320 blocks): Medium-term benchmark rate  
- **1 year** (8,640 blocks): Long-term rate with term premium

Rates are interpolated between these points for intermediate maturities.

## 🧮 Mathematical Models

### Synthetic Amount Calculation
```
synthetic_amount = amount × (1 + (maturity × yield_rate) / (blocks_per_year × precision))
```

### Payout Calculation
```
payout = synthetic_amount × (current_price / entry_price)
```

### Yield Interpolation
Linear interpolation between nearest maturity points in the yield curve.

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🔗 Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Testing Guide](https://docs.hiro.so/clarinet/)
- [SIP-010 Token Standard](https://github.com/stacksgov/sips/blob/main/sips/sip-010/sip-010-fungible-token-standard.md)

## 📞 Support

For technical questions and support:
- Create an issue in this repository
- Join the Stacks Discord community
- Review the Clarity documentation

---

**⚠️ Disclaimer**: This is experimental DeFi software. Use at your own risk. Always conduct thorough testing before mainnet deployment.