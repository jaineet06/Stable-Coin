# 🪙 Foundry DeFi Stablecoin

A fully decentralized, **over-collateralized stablecoin system** built using Foundry.  
Users deposit approved collateral (WETH/WBTC) and mint an ERC20 stablecoin pegged **1:1 to USD**.  
The system maintains solvency through strict collateral ratios, Chainlink price oracles, and a liquidation engine.

---

## 🧩 Architecture & Components

### **1. DecentralizedStableCoin.sol**
- ERC20 token representing the stablecoin.
- *Only* the `DSCEngine` contract can:
  - Mint new stablecoins
  - Burn stablecoins
- Ensures:
  - No unlimited minting
  - Stablecoin supply always backed by collateral
  - Fully controlled monetary policy

---

### **2. DSCEngine.sol**
Core logic of the entire protocol — the “brain”.

**Responsibilities:**
- *Collateral Management*  
  - Accepts WETH/WBTC as collateral  
  - Tracks how much each user deposits  

- *Minting & Burning*  
  - Users mint stablecoins by locking collateral  
  - Users redeem collateral only by burning their stablecoins  

- *Collateralization Rules*  
  - Typically requires **200% collateral ratio**  
  - Uses Chainlink oracles for USD valuation  

**Health Factor Formula:**

```
healthFactor = (CollateralValue * LiquidationThreshold) / TotalDebt
```

- If **healthFactor < 1**, user becomes liquidatable  
- Engine **reverts** any action that would push health factor below 1  

---

### **3. OracleLib.sol**
- Secure wrapper around Chainlink price feeds  
- Adds:
  - Price *staleness protection*
  - Cleaner & safer oracle access  
- Ensures minting and liquidation logic always uses fresh, valid prices  

---

## ⭐ Features
- *Decentralized, permissionless minting*
- *Over-collateralized stablecoin*
- *Liquidation engine with bonus*
- *Chainlink oracle integration*
- *Gas-optimized Solidity code*
- *Fully tested using Foundry*

---

## 💻 Tech Stack
- *Solidity*
- *Foundry*
- *OpenZeppelin Contracts*
- *Chainlink Price Feeds*

---

## 🧪 Testing Strategy

The protocol is thoroughly tested using **Foundry** with a focus on safety-critical paths.

### Test Coverage Includes:
- Collateral deposit & redemption
- Stablecoin minting & burning
- Health factor enforcement
- Liquidation mechanics (partial & full)
- Oracle price changes & staleness
- Revert conditions & edge cases
- Invariant testing for system solvency

### Testing Techniques Used:
- Unit tests
- Fuzz testing
- Handler-based invariant tests
- Mocked Chainlink price feeds

> All tests are designed to ensure the protocol remains solvent under extreme market conditions.

---
## ⚖️ Liquidation Mechanism

When a user's **health factor falls below 1**, their position becomes eligible for liquidation.

### Liquidation Flow:
1. Collateral price drops (via oracle update)
2. User becomes under-collateralized
3. A liquidator:
   - Burns their own DSC
   - Repays part or all of the user's debt
   - Receives equivalent collateral + liquidation bonus
4. User’s debt decreases
5. System regains solvency

This mechanism ensures:
- Bad debt is removed
- Stablecoin remains fully backed
- The $1 peg is preserved

---
## 🔐 Protocol Invariants

The system enforces the following invariants at all times:

- Total DSC supply is always over-collateralized
- Users cannot mint DSC if health factor < 1
- Liquidations must improve user health factor
- Liquidators must remain healthy after liquidation
- Oracle prices must be fresh and valid

Invariant testing is used to continuously validate these properties.

---

## 📦 Install & Setup

### Prerequisites
- [Foundry](https://getfoundry.sh/)
- Git

---

### 1️⃣ Install Foundry
```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 2️⃣ Clone the Repository
```bash
git clone https://github.com/<your-username>/<your-repo>.git
cd <your-repo>
```

### 3️⃣ Install Dependencies
```bash
make install
```

### 4️⃣ Build Contracts
```bash
forge build
```

### 5️⃣ Run Tests
```bash
forge test
forge coverage
```

---
## ⚠️ Disclaimer

This project is provided **for educational and research purposes only**.

- The smart contracts have **not been audited**
- The code is **not production-ready**
- Do **not** deploy or use with real funds
- The authors assume **no responsibility** for any loss or damage

Use at your **own risk**.

---

## 🔗 Links
[![portfolio](https://img.shields.io/badge/my_portfolio-000?style=for-the-badge&logo=ko-fi&logoColor=white)](https://jaineet.vercel.app/)
[![linkedin](https://img.shields.io/badge/linkedin-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/jaineet-shah-5894a731b)

---

✨ Made with ❤️ and ☕ (chai) ✨