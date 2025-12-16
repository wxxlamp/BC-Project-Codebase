# EduCred — Run & Test Guide

This repository contains the **EduCred** Solidity project plus a Foundry test suite
(unit + fuzz). Follow the steps below to build and run the tests locally.

---

## 1) Prerequisites

- **Git**
- **Windows** users: use *PowerShell* or *Git Bash* (and consider enabling long paths):
  ```bash
  git config --global core.longpaths true
  ```
- **Foundry** (includes `forge` and `cast`)
  ```bash
  # One-liner install
  curl -L https://foundry.paradigm.xyz | bash
  # Add to PATH (restart shell) then:
  foundryup
  ```


---

## 2) Project layout

```
contracts/
  EduCred.sol
test/
  EduCred.t.sol
  EduCredFuzz.t.sol
foundry.toml
lib/
```


## 3) Install dependencies

From the repository root:

```bash
# Initialize git (if needed)
git init

# Foundry stdlib + OpenZeppelin v5
forge install foundry-rs/forge-std@v1
forge install openzeppelin/openzeppelin-contracts@v5
```

> **OpenZeppelin v5 import note:** `Pausable.sol` and `ReentrancyGuard.sol` live under `@openzeppelin/contracts/utils/` (not `security/`).

---

## 4) Build

```bash
forge build
```

---

## 5) Run tests

```bash
# Verbose (recommended)
forge test -vv


```

### Coverage & Gas (optional)

```bash
# Coverage
forge coverage

# Gas report snapshot
forge snapshot
```

> A recent run showed ~**67.7% lines**, **40.7% branches**, **61.1% functions** coverage.
Your numbers may vary depending on compiler and library versions.

---

## 6) Slither (static analysis)

Install Slither (see prerequisites), then run from repo root:

```bash
slither EduCred.sol
```

Typical warnings addressed in this project:
- strict equality checks (code smell)
- variable shadowing
- low-level `.call` result handling
- pragma / version consistency

---

## 7) Remix (optional)

- You can **compile `EduCred.sol`** in Remix for quick inspection.
- **Do not** compile `*.t.sol` tests in Remix; they depend on Foundry’s `forge-std` and will fail with `ds-test` not found.

---

## 8) Troubleshooting

- **`Source "@openzeppelin/..." not found`**  
  Run `forge install openzeppelin/openzeppelin-contracts@v5` and ensure your `remappings` include
  `@openzeppelin/=lib/openzeppelin-contracts/`. Also verify you use v5 paths (e.g., `utils/Pausable.sol`).

- **`ds-test/test.sol not found`** in Remix  
  Don’t compile tests in Remix. Use `forge test` in the terminal.

- **Windows long-path issues**  
  Run `git config --global core.longpaths true` before `forge install`.

---

## 9) Commands Quick Reference

```bash
# Install toolchain
foundryup

# Install deps
forge install foundry-rs/forge-std@v1
forge install openzeppelin/openzeppelin-contracts@v5

# Build & test
forge build
forge test -vv

# Coverage & gas
forge coverage
forge snapshot
```

