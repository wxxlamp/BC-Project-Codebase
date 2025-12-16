
# CSIT5760 Individual Project Report
## Blockchain and Smart Contracts

**Name:** WANG Xinyu 
**Student ID:** 21184548
**Instructor:** Pritom Rajkhowa
**Semester:** Fall 2025  
**Date:** November 28, 2025

---

## Contents

1. **Project Overview**
    - 1.1 Project Title
    - 1.2 Objective
    - 1.3 Background & Motivation
2. **System Design**
    - 2.1 Architecture Overview
    - 2.2 Technology Stack
3. **Smart Contract Details**
    - 3.1 Contract Functionality
    - 3.2 Interface Description
    - 3.3 Smart Contract Code Snippet
4. **Test Cases and Validation**
    - 4.1 Testing Environment
    - 4.2 Test Cases
5. **Security Audit Report**
    - 5.1 Overview
    - 5.2 Common Vulnerabilities Checked
    - 5.3 Audit Findings
    - 5.4 Mitigation
6. **Conclusion & Future Work**
7. **Appendices**

---

## Chapter 1: Project Overview

### 1.1 Project Title
**HealthReward: Tokenized Patient Incentive System**

### 1.2 Objective
The primary objectives of this project are:
*   To design a decentralized incentive system that rewards patients for positive health behaviors (e.g., vaccinations, check-ups).
*   To implement a secure ERC20 token (`HRT`) using OpenZeppelin libraries with Role-Based Access Control (RBAC).
*   To demonstrate the practical application of blockchain in healthcare for transparent reward distribution.

### 1.3 Background & Motivation
Patient non-compliance (e.g., missing appointments, skipping medication) is a multi-billion dollar problem for healthcare systems globally. Traditional incentive programs often lack transparency, are difficult to audit, and suffer from slow settlement times. Blockchain technology offers a solution by providing an immutable ledger for verifying health actions and instantly distributing rewards. The **HealthRewardToken (HRT)** aims to bridge this gap by allowing trusted healthcare providers (e.g., hospitals) to mint tokens directly to patients' wallets upon verification of healthy activities.

---

## Chapter 2: System Design

### 2.1 Architecture Overview
The system revolves around a central smart contract (`HealthRewardToken`) deployed on the Ethereum network (Sepolia Testnet).

*   **Admin (Deployer):** Controls the system, grants/revokes roles.
*   **Minter (Hospital/Clinic):** Authorized entities that verify patient actions and mint HRT tokens.
*   **User (Patient):** Receives HRT tokens, holds them in their wallet, or transfers/redeems them.



### 2.2 Technology Stack
*   **Solidity (v0.8.20):** Smart contract programming language.
*   **Hardhat:** Development environment for compiling, deploying, and testing.
*   **OpenZeppelin Contracts:** Standard libraries for `ERC20` and `AccessControl` to ensure security.
*   **Slither:** Static analysis tool for security auditing.
*   **Sepolia Testnet:** Public blockchain network for deployment demonstration.

---

## Chapter 3: Smart Contract Details

### 3.1 Contract Functionality
The `HealthRewardToken` contract extends standard ERC20 functionality with restricted minting permissions.
*   **RBAC (Role-Based Access Control):** Defines `DEFAULT_ADMIN_ROLE` and `MINTER_ROLE`. Only addresses with `MINTER_ROLE` can mint new tokens.
*   **mintReward():** The core function allowing authorized hospitals to issue tokens to patients with a specific reason (logged via events).
*   **redeem():** Allows users to burn tokens, simulating the redemption of rewards for services.

### 3.2 Interface Description

| Function | Visibility | Description |
| :--- | :--- | :--- |
| `constructor()` | public | Initializes token name/symbol and grants Admin/Minter roles to deployer. |
| `mintReward(address to, uint256 amount, string reason)` | external | Mints `amount` of tokens to `to`. Requires `MINTER_ROLE`. Emits `RewardMinted` event. |
| `redeem(uint256 amount)` | external | Burns `amount` of tokens from caller's balance to redeem rewards. |
| `grantRole(bytes32 role, address account)` | public | (Inherited) Grants a specific role to an account. Requires Admin role. |
| `transfer(address to, uint256 value)` | public | (Inherited) Standard ERC20 transfer function. |

### 3.3 Smart Contract Code Snippet

**Listing 3.1: HealthRewardToken.sol**
```sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title HealthRewardToken
 * @dev Implementation of the HealthReward Token (HRT).
 * This ERC20 token includes access control mechanisms to allow only authorized entities (e.g., hospitals)
 * to mint tokens as rewards for patients.
 */
contract HealthRewardToken is ERC20, AccessControl {
    // Create a new role identifier for the minter role
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /**
     * @dev Emitted when a reward is minted to a patient.
     * @param to The address of the patient receiving the reward.
     * @param amount The amount of tokens minted.
     * @param reason The reason for the reward (e.g., "Vaccination", "Checkup").
     */
    event RewardMinted(address indexed to, uint256 amount, string reason);

    /**
     * @dev Constructor that initializes the token and sets up roles.
     * Grants `DEFAULT_ADMIN_ROLE` and `MINTER_ROLE` to the account that deploys the contract.
     */
    constructor() ERC20("HealthReward", "HRT") {
        // Grant the contract deployer the default admin role
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        // Grant the contract deployer the minter role
        _grantRole(MINTER_ROLE, msg.sender);
    }

    /**
     * @dev Mints new tokens to a specific address.
     * Can only be called by an account with the `MINTER_ROLE`.
     *
     * @param to The address that will receive the minted tokens.
     * @param amount The amount of tokens to mint.
     * @param reason A description string explaining why the reward is given.
     */
    function mintReward(address to, uint256 amount, string memory reason) external onlyRole(MINTER_ROLE) {
        _mint(to, amount);
        emit RewardMinted(to, amount, reason);
    }

    /**
     * @dev Burns a specific amount of tokens from the caller's account.
     * This can be used when a patient redeems their tokens for services.
     *
     * @param amount The amount of tokens to burn.
     */
    function redeem(uint256 amount) external {
        _burn(msg.sender, amount);
    }
}

```

---

## Chapter 4: Test Cases and Validation

### 4.1 Testing Environment
*   **Framework:** Hardhat (Mocha/Chai for assertions).
*   **Network:** Hardhat Local Network for unit tests; Sepolia Testnet for integration validation.

### 4.2 Test Cases

| Test ID | Description | Expected Result | Status |
| :--- | :--- | :--- | :--- |
| **TC1** | Deployer has Admin and Minter roles initially | Returns `true` for `hasRole` checks | Pass |
| **TC2** | Admin grants Minter role to Hospital | Hospital address gains `MINTER_ROLE` | Pass |
| **TC3** | Hospital mints tokens to Patient | Patient balance increases; Event emitted | Pass |
| **TC4** | Unauthorized user tries to mint tokens | Transaction reverts with "AccessControl" error | Pass |
| **TC5** | Patient transfers tokens to another user | Balances update correctly | Pass |

**Listing 4.1: Automated Test Snippet (Hardhat)**
```js
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("HealthRewardToken", function () {
  let Token, token;
  let admin, hospital, patient, stranger;
  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

  beforeEach(async function () {
    [admin, hospital, patient, stranger] = await ethers.getSigners();
    Token = await ethers.getContractFactory("HealthRewardToken");
    token = await Token.deploy();
    await token.waitForDeployment();
  });

  //  Access Control
  it("Should set default admin role", async function () {
    const DEFAULT_ADMIN_ROLE = await token.DEFAULT_ADMIN_ROLE();
    expect(await token.hasRole(DEFAULT_ADMIN_ROLE, admin.address)).to.be.true;
  });

  it("Should allow admin to grant MINTER_ROLE to hospital", async function () {
    await token.grantRole(MINTER_ROLE, hospital.address);
    expect(await token.hasRole(MINTER_ROLE, hospital.address)).to.be.true;
  });

  //  Minting & Permission
  it("Should allow hospital to mint tokens to patient", async function () {
    
    await token.grantRole(MINTER_ROLE, hospital.address);
    
    // give patient 100 coins
    await expect(token.connect(hospital).mintReward(patient.address, 100n, "Vaccination"))
      .to.emit(token, "RewardMinted")
      .withArgs(patient.address, 100n, "Vaccination");
      
    expect(await token.balanceOf(patient.address)).to.equal(100n);
  });

  it("Should FAIL if stranger tries to mint", async function () {
    await expect(
      token.connect(stranger).mintReward(patient.address, 100n, "Hacking")
    ).to.be.reverted; // AccessControl will revert
  });

  //  ERC20 Standard (Transfer)
  it("Should allow patient to transfer tokens", async function () {
    await token.mintReward(patient.address, 100n, "Checkup");
    await token.connect(patient).transfer(stranger.address, 50n);
    expect(await token.balanceOf(stranger.address)).to.equal(50n);
  });
});

```

---

## Chapter 5: Security Audit Report

### 5.1 Overview
The smart contract was audited using **Slither** (static analysis tool) and manual code review. The focus was on ensuring proper access control and standard compliance.

### 5.2 Common Vulnerabilities Checked
*   Access Control Violations (Unauthorized Minting)
*   Reentrancy Attacks
*   Integer Overflow/Underflow (handled by Solidity 0.8+)
*   Centralization Risks

### 5.3 Audit Findings

| Issue ID | Description | Severity |
| :--- | :--- | :--- |
| **SC-1** | Multiple Solidity Versions (due to OpenZeppelin dependencies) | Informational |
| **SC-2** | Centralization Risk: Single Admin controls all roles | Medium |
| **SC-3** | Missing zero-address check in `mintReward` (Handled by ERC20 `_mint`) | Low |

### 5.4 Mitigation
*   **SC-1:** Hardhat configuration was updated to lock the compiler version to `0.8.20` to ensure deterministic builds.
*   **SC-2:** Documented as a design choice for the prototype. For production, the Admin role should be transferred to a MultiSig Wallet or DAO governance contract.
*   **SC-3:** No code change needed as OpenZeppelin's internal `_mint` function automatically reverts if the recipient is the zero address.

---

## Chapter 6: Conclusion & Future Work

**Conclusion:**
This project successfully demonstrated a blockchain-based patient incentive system. By leveraging OpenZeppelin's `ERC20` and `AccessControl` libraries, the `HealthRewardToken` ensures that only authorized healthcare providers can issue rewards, preventing fraud while maintaining transparency. The contract was deployed and verified on the Sepolia Testnet.

**Lessons Learned:**
*   The importance of using established libraries (OpenZeppelin) to avoid common security pitfalls.
*   How RBAC (Role-Based Access Control) provides granular permission management compared to simple `Ownable` patterns.

**Future Work:**
*   **Meta-Transactions:** Implement gasless transactions so patients don't need ETH to redeem rewards.
*   **Integration with IoT:** Automatically trigger minting when a wearable device records a healthy activity (e.g., 10,000 steps).
*   **Governance:** Introduce a DAO structure where token holders can vote on new healthcare partners.

---

## Appendix A: Appendices

### A.1 Deployment Script (`deploy.js`)
```js
const { ethers } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying contract with account:", deployer.address);

  const Token = await ethers.getContractFactory("HealthRewardToken");
  const token = await Token.deploy();
  await token.waitForDeployment();

  console.log("HealthRewardToken deployed to:", token.target);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

```

### A.2 Deployment Details
*   **Network:** Sepolia Testnet
*   **Contract Address:** `0xC48C09351De23C8DBbBad522427231eb89D08Bd8`
*   **Verified Code Link:**  https://sepolia.etherscan.io/address/0xC48C09351De23C8DBbBad522427231eb89D08Bd8#code



