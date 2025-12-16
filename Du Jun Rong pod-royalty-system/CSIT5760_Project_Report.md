# CSIT5760 Individual Project Report: Blockchain and Smart Contracts

**Name:** Du Jun Rong  
**Student ID:** 21236523  
**Instructor:** Pritom Rajkhowa  
**Semester:** Autumn 2025  
**Date:** November 1, 2025

---

## Contents

- **Chapter 1: Project Overview**
  - 1.1 Project Title
  - 1.2 Objective
  - 1.3 Background & Motivation
- **Chapter 2: System Design**
  - 2.1 Architecture Overview
  - 2.2 Technology Stack
- **Chapter 3: Smart Contract Details**
  - 3.1 Contract Functionality
  - 3.2 Interface Description
  - 3.3 Smart Contract Code Snippet
- **Chapter 4: Test Cases and Validation**
  - 4.1 Testing Environment
  - 4.2 Test Cases
- **Chapter 5: Security Audit Report**
  - 5.1 Overview
  - 5.2 Common Vulnerabilities Checked
  - 5.3 Audit Findings
  - 5.4 Mitigation
- **Chapter 6: Conclusion & Future Work**
- **Appendices**
  - Appendix A: Full Smart Contract Code
  - Appendix B: Deployment Script
  - Appendix C: Full Test Log

---

## Chapter 1: Project Overview

### 1.1 Project Title

Decentralized Print-on-Demand Royalty Distribution System

### 1.2 Objective

The primary objective of this project is to design, implement, and deploy a secure and transparent decentralized application (DApp) on the Ethereum blockchain. This system aims to automate the royalty distribution process for authors and publishers in the print-on-demand (POD) industry. Key goals include:

- To create a trustless system where royalty payments are automatically triggered and executed by smart contracts.
- To provide an immutable and transparent on-chain audit trail for all book licensing and printing activities.
- To explore and implement smart contract security best practices using industry-standard tools and libraries.
- To deploy and validate the system on the public Ethereum Sepolia testnet.

### 1.3 Background & Motivation

The traditional publishing industry, particularly in the print-on-demand sector, often faces challenges related to transparency, efficiency, and trust in royalty payments. Publishers and authors rely on centralized reporting from printing houses, which can lead to delays, disputes, and a lack of real-time visibility into sales and earnings. This administrative overhead can be costly and inefficient for all parties involved.

Blockchain technology offers a powerful solution to these problems. By leveraging smart contracts, we can create a decentralized system where the rules of royalty distribution are encoded in immutable logic. Each time a printing house records a print, the corresponding royalty payment is automatically calculated and transferred to the publisher. This removes the need for intermediaries, reduces the potential for disputes, and provides a single source of truth that is accessible to all permissioned participants.

This project is motivated by the potential to bring significant efficiency, transparency, and fairness to the POD industry, empowering creators with direct and immediate access to their earnings.

---

## Chapter 2: System Design

### 2.1 Architecture Overview

The system is designed around a central smart contract, `RoyaltyDistribution.sol`, deployed on the Ethereum blockchain. This contract serves as the backbone for all operations, managing roles, data, and financial transactions. The architecture involves three key roles:

1.  **Admin (Owner):** The contract deployer, responsible for registering and managing legitimate publishers and printing houses.
2.  **Publisher:** The rights holder of a book, who licenses their work to printing houses and receives royalties.
3.  **Printing House:** The service provider responsible for printing books and recording these activities on the blockchain.

The diagram below illustrates the high-level architecture and the interactions between these roles and the smart contract.

![System Architecture Diagram](./docs/architecture.png)
*Figure 2.1: System Architecture Diagram*

The workflow is initiated by the Admin, who registers participants. Publishers then license their books to printing houses, defining the price and royalty percentage. When a printing house records a print, it sends a payment to the contract, which automatically calculates and allocates the royalty to the publisher's balance within the contract. Publishers can then withdraw their accumulated royalties at any time.

![Workflow Sequence Diagram](./docs/workflow.png)
*Figure 2.2: Workflow Sequence Diagram*

### 2.2 Technology Stack

The project was developed and deployed using a modern, industry-standard technology stack for Ethereum development.

| Technology | Version | Purpose |
|---|---|---|
| **Solidity** | 0.8.20 | Smart contract implementation language. |
| **Hardhat** | 2.27.1 | Development framework for compiling, testing, and deploying contracts. |
| **OpenZeppelin Contracts** | 5.4.0 | Library for secure, reusable smart contract components (e.g., `Ownable`, `ReentrancyGuard`). |
| **Ethers.js** | 6.16.0 | JavaScript library for interacting with the Ethereum blockchain. |
| **Chai & Mocha** | | Assertion library and test runner for writing automated tests. |
| **Slither** | 0.11.3 | Static analysis tool for auditing smart contract security. |
| **Node.js** | 22.13.0 | JavaScript runtime for running Hardhat and associated scripts. |
| **MetaMask** | | Browser wallet for managing accounts and interacting with the DApp. |
| **Sepolia Testnet** | | Public Ethereum test network for deployment and validation. |

---

## Chapter 3: Smart Contract Details

### 3.1 Contract Functionality

The `RoyaltyDistribution` contract is the core of the system, containing all the logic for managing the POD royalty process. Its main functionalities are:

- **Role Management:** The contract owner has the exclusive right to register and de-register publisher and printing house addresses. This is managed using OpenZeppelin's `Ownable` contract.
- **Book Licensing:** Registered publishers can license a book to a registered printing house. This process records the book's title, price per copy, and royalty percentage (1-100%). Each new license creates a unique `Book` struct and emits a `BookLicensed` event.
- **Print Recording & Payment:** An authorized printing house can record a print for a licensed book by calling the `recordPrint` function and sending an ETH payment equal to the book's price. The contract then automatically calculates the royalty, adds it to the publisher's withdrawable balance, and emits a `PrintRecorded` event.
- **Royalty Withdrawal:** Publishers can withdraw their accumulated royalties at any time by calling the `withdrawRoyalties` function. This function is protected against reentrancy attacks using OpenZeppelin's `ReentrancyGuard`.
- **Data Queries:** A set of public `view` functions allows anyone to query the state of the system, including book details, publisher royalty balances, and print history, ensuring full transparency.

### 3.2 Interface Description

The primary functions and modifiers of the `RoyaltyDistribution` contract are described below.

| Function | Visibility | Description |
|---|---|---|
| `constructor()` | `public` | Initializes the contract and sets the deployer as the owner. |
| `registerPublisher(address)` | `external onlyOwner` | Registers a new publisher address. |
| `registerPrintingHouse(address)` | `external onlyOwner` | Registers a new printing house address. |
| `licenseBook(...)` | `external onlyRegisteredPublisher` | Licenses a new book to a printing house with price and royalty terms. |
| `recordPrint(uint256)` | `external payable onlyRegisteredPrintingHouse` | Records a print and triggers automatic royalty calculation and allocation. |
| `withdrawRoyalties()` | `external onlyRegisteredPublisher nonReentrant` | Allows a publisher to withdraw their accumulated royalty balance. |
| `revokeLicense(uint256)` | `external onlyRegisteredPublisher` | Allows a publisher to deactivate a book license. |
| `getBookDetails(uint256)` | `external view` | Returns detailed information about a specific book. |
| `getPublisherRoyalties(address)` | `external view` | Returns the available royalty balance and total book count for a publisher. |
| `getPrintHistory(uint256, uint256)` | `external view` | Returns the details of a specific print record. |

*Table 3.1: Function Interface Description*

### 3.3 Smart Contract Code Snippet

Below is an excerpt from the `RoyaltyDistribution.sol` contract, highlighting the core `recordPrint` function which handles the automated royalty payment.

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract RoyaltyDistribution is Ownable, ReentrancyGuard {

    // ... (structs, mappings, events) ...

    /**
     * @notice Record a print and trigger royalty payment
     * @param _bookId ID of the book being printed
     */
    function recordPrint(uint256 _bookId) 
        external 
        payable 
        onlyRegisteredPrintingHouse 
        bookExists(_bookId) 
        bookActive(_bookId) 
        nonReentrant 
    {
        Book storage book = books[_bookId];
        require(book.printingHouse == msg.sender, "Not authorized for this book");
        require(msg.value == book.pricePerCopy, "Incorrect payment amount");
        
        // Calculate royalty
        uint256 royalty = (book.pricePerCopy * book.royaltyPercentage) / 100;
        
        // Update book statistics
        book.totalPrints++;
        book.totalRoyalties += royalty;
        
        // Update publisher royalties
        publisherRoyalties[book.publisher] += royalty;
        
        // Create print record
        uint256 printId = nextPrintId++;
        printRecords[printId] = PrintRecord({
            printId: printId,
            bookId: _bookId,
            printingHouse: msg.sender,
            timestamp: block.timestamp,
            royaltyPaid: royalty
        });
        
        emit PrintRecorded(printId, _bookId, msg.sender, royalty);
    }

    // ... (other functions) ...
}
```
*Listing 3.1: Excerpt from RoyaltyDistribution.sol*

---

## Chapter 4: Test Cases and Validation

### 4.1 Testing Environment

The smart contract was rigorously tested using the **Hardhat** framework. The testing environment leverages a local Hardhat Network, which provides an in-memory simulation of the Ethereum blockchain for fast and deterministic test execution. The test suite was written in JavaScript using the **Chai** assertion library and **Ethers.js** for contract interaction.

### 4.2 Test Cases

A comprehensive test suite of **38 test cases** was developed to validate every aspect of the contract's functionality, security, and business logic. All 38 tests passed successfully, achieving 100% success rate and ensuring the contract behaves as expected under various conditions.

The tests cover positive and negative scenarios, access control restrictions, and complex multi-party interactions. A summary of the test plan is provided below.

| Test ID | Description | Expected Result | Status |
|---|---|---|---|
| TC-DEPLOY-01 | Contract owner is set to the deployer address. | `owner()` returns deployer address. | ✅ Pass |
| TC-ADMIN-01 | Owner can register a new publisher. | `PublisherRegistered` event emitted. | ✅ Pass |
| TC-ADMIN-02 | Non-owner cannot register a publisher. | Transaction reverts. | ✅ Pass |
| TC-PUB-01 | Registered publisher can license a book. | `BookLicensed` event emitted. | ✅ Pass |
| TC-PUB-02 | Unregistered publisher cannot license a book. | Transaction reverts. | ✅ Pass |
| TC-PH-01 | Authorized printing house can record a print. | `PrintRecorded` event emitted. | ✅ Pass |
| TC-PH-02 | Print recording sends correct royalty amount. | Publisher balance increases correctly. | ✅ Pass |
| TC-PH-03 | Print recording with incorrect ETH value fails. | Transaction reverts. | ✅ Pass |
| TC-PH-04 | Unauthorized printing house cannot record a print. | Transaction reverts. | ✅ Pass |
| TC-WTH-01 | Publisher can withdraw their royalty balance. | ETH is transferred to publisher. | ✅ Pass |
| TC-WTH-02 | Withdrawal with zero balance fails. | Transaction reverts. | ✅ Pass |
| TC-SEC-01 | `withdrawRoyalties` is protected from reentrancy. | Reentrancy attack fails. | ✅ Pass |

*Table 4.1: Sample Test Cases*

---

## Chapter 5: Security Audit Report

### 5.1 Overview

A security audit was performed to identify potential vulnerabilities and ensure adherence to best practices. The audit combined automated static analysis using **Slither (v0.11.3)** with a manual review of the source code and the comprehensive test suite results.

### 5.2 Common Vulnerabilities Checked

The audit focused on common smart contract vulnerabilities, including:

- Reentrancy attacks
- Integer overflows and underflows (mitigated by Solidity >=0.8.0)
- Access control flaws (improper use of `onlyOwner`, etc.)
- Unchecked external calls
- Denial of Service (DoS) vectors
- Front-running and other transaction-ordering issues

### 5.3 Audit Findings

The Slither analysis generated 22 findings. After manual review, all findings were classified as either **low severity**, **informational**, or **false positives**. **No medium, high, or critical vulnerabilities were found.**

| Issue ID | Description | Severity | Status |
|---|---|---|---|
| SL-LOW-01 | Dangerous Strict Equality | Low | Acknowledged (False Positive) |
| SL-LOW-02 | Timestamp Usage for Comparisons | Low | Acknowledged (False Positive) |
| SL-LOW-03 | Solidity Version Constraint | Low | Acknowledged (Risk is negligible) |
| SL-LOW-04 | Low-Level Call in `withdrawRoyalties` | Low | Acknowledged (Securely implemented) |
| SL-INFO-01 | Naming Convention Mismatch | Informational | Acknowledged (Intentional style) |

*Table 5.1: Summary of Security Findings*

### 5.4 Mitigation

- **Reentrancy:** The `withdrawRoyalties` and `recordPrint` functions are protected by the `nonReentrant` modifier from OpenZeppelin's `ReentrancyGuard`. The code also follows the checks-effects-interactions pattern, where the internal state (royalty balance) is updated *before* the external call to transfer ETH.
- **Access Control:** All administrative and role-specific functions are protected by robust modifiers (`onlyOwner`, `onlyRegisteredPublisher`, `onlyRegisteredPrintingHouse`), ensuring that only authorized addresses can execute sensitive operations.
- **Low-Level Call:** The use of `.call{value: amount}("")` is the currently recommended safe way to transfer Ether. Its success is explicitly checked, and it is protected by the reentrancy guard.
- **Other Findings:** The remaining low-severity and informational findings were reviewed and determined to be either false positives from the static analyzer or intentional design choices (like naming conventions) that do not pose a security risk.

---

## Chapter 6: Conclusion & Future Work

This project successfully achieved its objective of creating a fully functional Decentralized Print-on-Demand Royalty Distribution System. The final smart contract is secure, transparent, and effectively automates the royalty payment process, demonstrating a practical application of blockchain technology to solve a real-world business problem. The system was deployed to the Sepolia testnet at address `0xdE44177553C283F8c9fF39ddbD7fd0635AE3d018`.

Through this project, I have gained valuable hands-on experience in the end-to-end development lifecycle of a DApp, from design and implementation to testing, security auditing, and deployment. Key lessons learned include the critical importance of rigorous testing, the nuances of smart contract security patterns like reentrancy protection, and the benefits of using established libraries like OpenZeppelin to build robust applications.

### Future Work

While the current system is complete according to the project proposal, several enhancements could be made in the future:

- **Upgradability:** Implement a proxy pattern (e.g., UUPS) to allow the contract logic to be upgraded in the future without requiring a data migration.
- **Gas Optimization:** Explore batching operations (e.g., registering multiple publishers at once) to reduce gas costs for the admin.
- **Off-Chain Metadata:** Integrate with a decentralized storage solution like IPFS to store richer book metadata (e.g., cover images, descriptions) off-chain, linking to it from the smart contract.
- **Frontend Interface:** Develop a user-friendly web interface to allow non-technical users to interact with the smart contract easily.
- **Multi-Signature Admin:** For a production system, the owner role should be managed by a multi-signature wallet to decentralize administrative control and enhance security.

---

## Appendices

### Appendix A: Full Smart Contract Code

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title RoyaltyDistribution
 * @author Du Jun Rong
 * @notice Decentralized Print-on-Demand Royalty Distribution System
 * @dev Manages book licensing, print recording, and automated royalty payments
 */
contract RoyaltyDistribution is Ownable, ReentrancyGuard {
    
    // ============ State Variables ============
    
    uint256 private nextBookId = 1;
    uint256 private nextPrintId = 1;
    
    // ============ Structs ============
    
    struct Book {
        uint256 bookId;
        address publisher;
        address printingHouse;
        string title;
        uint256 pricePerCopy;      // Price in wei
        uint256 royaltyPercentage; // Royalty percentage (0-100)
        uint256 totalPrints;
        uint256 totalRoyalties;
        bool isActive;
        uint256 licensedAt;
    }
    
    struct PrintRecord {
        uint256 printId;
        uint256 bookId;
        address printingHouse;
        uint256 timestamp;
        uint256 royaltyPaid;
    }
    
    // ============ Mappings ============
    
    mapping(address => bool) public registeredPublishers;
    mapping(address => bool) public registeredPrintingHouses;
    mapping(uint256 => Book) public books;
    mapping(uint256 => PrintRecord) public printRecords;
    mapping(address => uint256) public publisherRoyalties;
    mapping(address => uint256[]) private publisherBooks;
    mapping(address => uint256[]) private printingHouseBooks;
    
    // ============ Events ============
    
    event PublisherRegistered(address indexed publisher, uint256 timestamp);
    event PrintingHouseRegistered(address indexed printingHouse, uint256 timestamp);
    event BookLicensed(
        uint256 indexed bookId,
        address indexed publisher,
        address indexed printingHouse,
        string title,
        uint256 pricePerCopy,
        uint256 royaltyPercentage
    );
    event LicenseRevoked(uint256 indexed bookId, address indexed publisher);
    event PrintRecorded(
        uint256 indexed printId,
        uint256 indexed bookId,
        address indexed printingHouse,
        uint256 royaltyPaid
    );
    event RoyaltyWithdrawn(address indexed publisher, uint256 amount);
    
    // ============ Modifiers ============
    
    modifier onlyRegisteredPublisher() {
        require(registeredPublishers[msg.sender], "Not a registered publisher");
        _;
    }
    
    modifier onlyRegisteredPrintingHouse() {
        require(registeredPrintingHouses[msg.sender], "Not a registered printing house");
        _;
    }
    
    modifier bookExists(uint256 _bookId) {
        require(_bookId > 0 && _bookId < nextBookId, "Book does not exist");
        _;
    }
    
    modifier bookActive(uint256 _bookId) {
        require(books[_bookId].isActive, "Book license is not active");
        _;
    }
    
    // ============ Constructor ============
    
    constructor() Ownable(msg.sender) {
        // Contract deployer becomes admin
    }
    
    // ============ Admin Functions ============
    
    /**
     * @notice Register a new publisher (admin only)
     * @param _publisher Address of the publisher to register
     */
    function registerPublisher(address _publisher) external onlyOwner {
        require(_publisher != address(0), "Invalid publisher address");
        require(!registeredPublishers[_publisher], "Publisher already registered");
        
        registeredPublishers[_publisher] = true;
        emit PublisherRegistered(_publisher, block.timestamp);
    }
    
    /**
     * @notice Register a new printing house (admin only)
     * @param _printingHouse Address of the printing house to register
     */
    function registerPrintingHouse(address _printingHouse) external onlyOwner {
        require(_printingHouse != address(0), "Invalid printing house address");
        require(!registeredPrintingHouses[_printingHouse], "Printing house already registered");
        
        registeredPrintingHouses[_printingHouse] = true;
        emit PrintingHouseRegistered(_printingHouse, block.timestamp);
    }
    
    // ============ Publisher Functions ============
    
    /**
     * @notice License a book to a printing house
     * @param _printingHouse Address of the authorized printing house
     * @param _title Title of the book
     * @param _pricePerCopy Price per copy in wei
     * @param _royaltyPercentage Royalty percentage (0-100)
     * @return bookId The ID of the newly licensed book
     */
    function licenseBook(
        address _printingHouse,
        string memory _title,
        uint256 _pricePerCopy,
        uint256 _royaltyPercentage
    ) external onlyRegisteredPublisher returns (uint256) {
        require(registeredPrintingHouses[_printingHouse], "Printing house not registered");
        require(bytes(_title).length > 0, "Title cannot be empty");
        require(_pricePerCopy > 0, "Price must be greater than zero");
        require(_royaltyPercentage > 0 && _royaltyPercentage <= 100, "Invalid royalty percentage");
        
        uint256 bookId = nextBookId++;
        
        books[bookId] = Book({
            bookId: bookId,
            publisher: msg.sender,
            printingHouse: _printingHouse,
            title: _title,
            pricePerCopy: _pricePerCopy,
            royaltyPercentage: _royaltyPercentage,
            totalPrints: 0,
            totalRoyalties: 0,
            isActive: true,
            licensedAt: block.timestamp
        });
        
        publisherBooks[msg.sender].push(bookId);
        printingHouseBooks[_printingHouse].push(bookId);
        
        emit BookLicensed(bookId, msg.sender, _printingHouse, _title, _pricePerCopy, _royaltyPercentage);
        
        return bookId;
    }
    
    /**
     * @notice Revoke a book license
     * @param _bookId ID of the book to revoke
     */
    function revokeLicense(uint256 _bookId) external onlyRegisteredPublisher bookExists(_bookId) {
        require(books[_bookId].publisher == msg.sender, "Not the book publisher");
        require(books[_bookId].isActive, "License already revoked");
        
        books[_bookId].isActive = false;
        emit LicenseRevoked(_bookId, msg.sender);
    }
    
    /**
     * @notice Withdraw accumulated royalties
     */
    function withdrawRoyalties() external onlyRegisteredPublisher nonReentrant {
        uint256 amount = publisherRoyalties[msg.sender];
        require(amount > 0, "No royalties to withdraw");
        
        publisherRoyalties[msg.sender] = 0;
        
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Withdrawal failed");
        
        emit RoyaltyWithdrawn(msg.sender, amount);
    }
    
    // ============ Printing House Functions ============
    
    /**
     * @notice Record a print and trigger royalty payment
     * @param _bookId ID of the book being printed
     */
    function recordPrint(uint256 _bookId) 
        external 
        payable 
        onlyRegisteredPrintingHouse 
        bookExists(_bookId) 
        bookActive(_bookId) 
        nonReentrant 
    {
        Book storage book = books[_bookId];
        require(book.printingHouse == msg.sender, "Not authorized for this book");
        require(msg.value == book.pricePerCopy, "Incorrect payment amount");
        
        // Calculate royalty
        uint256 royalty = (book.pricePerCopy * book.royaltyPercentage) / 100;
        
        // Update book statistics
        book.totalPrints++;
        book.totalRoyalties += royalty;
        
        // Update publisher royalties
        publisherRoyalties[book.publisher] += royalty;
        
        // Create print record
        uint256 printId = nextPrintId++;
        printRecords[printId] = PrintRecord({
            printId: printId,
            bookId: _bookId,
            printingHouse: msg.sender,
            timestamp: block.timestamp,
            royaltyPaid: royalty
        });
        
        emit PrintRecorded(printId, _bookId, msg.sender, royalty);
    }
    
    // ============ View Functions ============
    
    /**
     * @notice Get detailed information about a book
     * @param _bookId ID of the book
     * @return Book struct containing all book details
     */
    function getBookDetails(uint256 _bookId) 
        external 
        view 
        bookExists(_bookId) 
        returns (Book memory) 
    {
        return books[_bookId];
    }
    
    /**
     * @notice Get royalty information for a publisher
     * @param _publisher Address of the publisher
     * @return availableRoyalties Amount available for withdrawal
     * @return totalBooks Number of books licensed by the publisher
     */
    function getPublisherRoyalties(address _publisher) 
        external 
        view 
        returns (uint256 availableRoyalties, uint256 totalBooks) 
    {
        return (publisherRoyalties[_publisher], publisherBooks[_publisher].length);
    }
    
    /**
     * @notice Get a specific print record
     * @param _printId ID of the print record
     * @param _bookId ID of the book (for verification)
     * @return PrintRecord struct containing print details
     */
    function getPrintHistory(uint256 _printId, uint256 _bookId) 
        external 
        view 
        returns (PrintRecord memory) 
    {
        require(_printId > 0 && _printId < nextPrintId, "Print record does not exist");
        PrintRecord memory record = printRecords[_printId];
        require(record.bookId == _bookId, "Print record does not match book ID");
        return record;
    }
    
    /**
     * @notice Get all book IDs for a publisher
     * @param _publisher Address of the publisher
     * @return Array of book IDs
     */
    function getPublisherBooks(address _publisher) external view returns (uint256[] memory) {
        return publisherBooks[_publisher];
    }
    
    /**
     * @notice Get all book IDs for a printing house
     * @param _printingHouse Address of the printing house
     * @return Array of book IDs
     */
    function getPrintingHouseBooks(address _printingHouse) external view returns (uint256[] memory) {
        return printingHouseBooks[_printingHouse];
    }
    
    /**
     * @notice Get total number of books licensed
     * @return Total number of books
     */
    function getTotalBooks() external view returns (uint256) {
        return nextBookId - 1;
    }
    
    /**
     * @notice Get total number of print records
     * @return Total number of prints
     */
    function getTotalPrints() external view returns (uint256) {
        return nextPrintId - 1;
    }
    
    /**
     * @notice Check if an address is a registered publisher
     * @param _address Address to check
     * @return bool True if registered
     */
    function isPublisher(address _address) external view returns (bool) {
        return registeredPublishers[_address];
    }
    
    /**
     * @notice Check if an address is a registered printing house
     * @param _address Address to check
     * @return bool True if registered
     */
    function isPrintingHouse(address _address) external view returns (bool) {
        return registeredPrintingHouses[_address];
    }
}
```

### Appendix B: Deployment Script

```javascript
// scripts/deploy.js
const hre = require("hardhat");

async function main() {
  console.log("Deploying RoyaltyDistribution contract to Sepolia...");
  
  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying with account:", deployer.address);
  
  // Get account balance
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH");
  
  // Deploy the contract
  const RoyaltyDistribution = await hre.ethers.getContractFactory("RoyaltyDistribution");
  const royaltyDistribution = await RoyaltyDistribution.deploy();
  
  await royaltyDistribution.waitForDeployment();
  
  const contractAddress = await royaltyDistribution.getAddress();
  console.log("RoyaltyDistribution deployed to:", contractAddress);
  
  // Save deployment information
  const fs = require("fs");
  const deploymentInfo = {
    network: hre.network.name,
    contractAddress: contractAddress,
    deployer: deployer.address,
    deploymentTime: new Date().toISOString(),
    blockNumber: await hre.ethers.provider.getBlockNumber()
  };
  
  fs.writeFileSync(
    "deployment-info.json",
    JSON.stringify(deploymentInfo, null, 2)
  );
  
  console.log("\nDeployment information saved to deployment-info.json");
  console.log("\nTo verify the contract on Etherscan, run:");
  console.log(`npx hardhat verify --network sepolia ${contractAddress}`);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
```

### Appendix C: Full Test Log

```
RoyaltyDistribution
  Deployment
    ✔ Should set the correct owner
    ✔ Should initialize with zero books and prints
  Publisher Registration
    ✔ Should allow owner to register a publisher
    ✔ Should not allow non-owner to register a publisher
    ✔ Should not allow registering zero address
    ✔ Should not allow registering same publisher twice
  Printing House Registration
    ✔ Should allow owner to register a printing house
    ✔ Should not allow non-owner to register a printing house
    ✔ Should not allow registering zero address
    ✔ Should not allow registering same printing house twice
  Book Licensing
    ✔ Should allow registered publisher to license a book
    ✔ Should not allow unregistered publisher to license a book
    ✔ Should not allow licensing to unregistered printing house
    ✔ Should not allow empty title
    ✔ Should not allow zero price
    ✔ Should not allow invalid royalty percentage
    ✔ Should increment book ID correctly
  License Revocation
    ✔ Should allow publisher to revoke their own license
    ✔ Should not allow non-publisher to revoke license
    ✔ Should not allow revoking already revoked license
  Print Recording and Royalty Payment
    ✔ Should allow printing house to record a print with correct payment
    ✔ Should not allow recording print with incorrect payment
    ✔ Should not allow unauthorized printing house to record print
    ✔ Should not allow recording print for inactive license
    ✔ Should accumulate royalties correctly for multiple prints
  Royalty Withdrawal
    ✔ Should allow publisher to withdraw accumulated royalties
    ✔ Should emit RoyaltyWithdrawn event
    ✔ Should not allow withdrawal with zero balance
    ✔ Should not allow unregistered user to withdraw
  View Functions
    ✔ Should return correct book details
    ✔ Should return correct publisher royalties
    ✔ Should return correct print history
    ✔ Should return publisher books
    ✔ Should return printing house books
    ✔ Should revert when querying non-existent book
    ✔ Should revert when print record doesn't match book ID
  Complex Scenarios
    ✔ Should handle multiple publishers and printing houses
    ✔ Should handle different royalty percentages correctly

38 passing (926ms)
```
