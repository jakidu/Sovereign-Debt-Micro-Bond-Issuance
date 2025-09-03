# 🏛️ Sovereign Debt & Micro-Bond Issuance Platform

A decentralized platform enabling cities, municipalities, and community projects to issue small-scale bonds directly to citizens and investors, bypassing traditional investment banks.

## 🌟 Features

- **🏦 Direct Bond Issuance**: Cities and municipalities can create bonds without intermediaries
- **💰 Micro-Investment**: Citizens can invest with minimal amounts
- **📊 Interest Calculations**: Automatic compound interest based on holding period
- **🔒 Secure Governance**: Only approved issuers can create bonds
- **📈 Portfolio Tracking**: Comprehensive investor and issuer statistics
- **⚡ Instant Settlement**: Automated claim processing at maturity

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for transactions

### Installation

```bash
git clone <repository-url>
cd Sovereign-Debt-Micro-Bond-Issuance
clarinet check
```

## 📖 Usage Guide

### For Contract Owner 👑

**Approve Issuer**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond approve-issuer 'ST1MUNICIPALITY...)
```

**Set Platform Fee**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond set-platform-fee u300) ;; 3% fee
```

### For Issuers 🏢

**Create Bond**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond create-bond 
  u1000000    ;; 1M microSTX total amount
  u500        ;; 5% interest rate
  u52560      ;; ~1 year maturity (blocks)
  u10000      ;; 10k microSTX minimum investment
)
```

**Cancel Bond** (if no investments)
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond cancel-bond u1)
```

### For Investors 💼

**Invest in Bond**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond invest-in-bond u1 u50000) ;; Bond ID 1, 50k microSTX
```

**Claim Returns** (after maturity)
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond claim-returns u1)
```

### Read-Only Functions 📊

**Get Bond Information**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond get-bond-info u1)
```

**Check Investment Details**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond get-investment-info u1 'ST1INVESTOR...)
```

**View Portfolio**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond get-investor-portfolio 'ST1INVESTOR...)
```

**Calculate Potential Yield**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond calculate-bond-yield u1 u100000)
```

**Platform Statistics**
```clarity
(contract-call? .Sovereign-Debt-Micro-Bond get-platform-stats)
```

## 💡 Key Concepts

### Bond Structure 📋
- **Total Amount**: Full bond value in microSTX
- **Interest Rate**: Annual percentage (basis points)
- **Maturity**: Duration in Stacks blocks
- **Minimum Investment**: Smallest allowed investment

### Interest Calculation 📈
Interest is calculated based on:
- Principal amount invested
- Annual interest rate
- Blocks held until maturity
- Assumes ~52,560 blocks per year

### Platform Fees 💳
- Default: 2.5% of investment amount
- Paid to contract owner
- Adjustable by contract owner
- Maximum: 10%

## 🔐 Security Features

- ✅ Only approved issuers can create bonds
- ✅ Funds are held in contract until maturity
- ✅ Platform fees are automatically deducted
- ✅ Double-spending prevention
- ✅ Maturity validation before claims

## 📊 Error Codes

- `u1`: Not authorized
- `u2`: Bond not found
- `u3`: Insufficient funds
- `u4`: Bond already matured
- `u5`: Bond not yet matured
- `u6`: Returns already claimed
- `u7`: Invalid amount
- `u8`: Issuer not approved

## 🛠️ Development

### Testing
```bash
clarinet test
```

### Console
```bash
clarinet console
```

### Check Contract
```bash
clarinet check
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Run tests
4. Submit pull request

## 📄 License

MIT License - see LICENSE file for details

---

Built with ❤️ for decentralized municipal finance
