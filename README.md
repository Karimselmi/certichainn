# CertiChain — Smart Contract Security Audit & Remediation (Foundry)

## Setup & Usage

```bash
# Install dependencies (forge-std)
forge install foundry-rs/forge-std

# Compile with Solidity 0.8.20
forge build

# Run all 25 tests (10 exploit proofs + 15 resistance & non-regression tests)
forge test -vvv
```

## Structure
- `src/CertiChain_vulnerable.sol` — Original vulnerable contract (verbatim from project brief)
- `src/CertiChain_Attaquant.sol` — Reusable attacker contract targeting `ICertiChain`
- `src/CertiChain_Securise.sol` — Remediated contract fixing F1–F13
- `test/CertiChainVulnerable.t.sol` — 10 Foundry tests proving exploitability (Étape 2)
- `test/CertiChainSecurise.t.sol` — 15 Foundry tests proving resistance & legitimate flows (Étape 4)
