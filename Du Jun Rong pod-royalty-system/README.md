# Decentralized Print-on-Demand Royalty Distribution System

**Author:** Du Jun Rong  
**Student ID:** 21236523  
**Course:** CSIT5760 - Blockchain and Smart Contracts  
**Date:** November 1, 2025  

---

## Project Overview

This project implements a decentralized application (DApp) on the Ethereum blockchain to automate royalty distribution in the print-on-demand (POD) industry. The system enables transparent, trustless, and automated royalty payments to publishers whenever printing houses record book prints on the blockchain.

## Deployed Contract

- **Network:** Ethereum Sepolia Testnet
- **Contract Address:** `0xdE44177553C283F8c9fF39ddbD7fd0635AE3d018`
- **Deployer Address:** `0x293B38d10A34eE4CDf1933DEe4F648525aBCa45E`
- **Deployment Block:** 9777153
- **View on Etherscan:** [https://sepolia.etherscan.io/address/0xdE44177553C283F8c9fF39ddbD7fd0635AE3d018](https://sepolia.etherscan.io/address/0xdE44177553C283F8c9fF39ddbD7fd0635AE3d018)

## Features

- ✅ **Admin Registration:** Only contract owner can register publishers and printing houses
- ✅ **Book Licensing:** Publishers license books to printing houses with defined royalty percentages
- ✅ **Automated Royalty Payment:** Each print recording automatically calculates and allocates royalties
- ✅ **Secure Withdrawals:** Publishers can withdraw accumulated royalties with reentrancy protection
- ✅ **Transparent Audit Trail:** All transactions and events are recorded on-chain
- ✅ **Real-time Queries:** View functions provide instant access to book details, royalties, and print history

## Technology Stack

| Technology | Version | Purpose |
|---|---|---|
| Solidity | 0.8.20 | Smart contract language |
| Hardhat | 2.27.1 | Development framework |
| OpenZeppelin | 5.4.0 | Security libraries |
| Ethers.js | 6.16.0 | Blockchain interaction |
| Chai | Latest | Testing assertions |
| Slither | 0.11.3 | Security auditing |
| Node.js | 22.13.0 | Runtime environment |

## Project Structure

```
pod-royalty-system/
├── contracts/
│   └── RoyaltyDistribution.sol      # Main smart contract
├── scripts/
│   └── deploy.js                    # Deployment script
├── test/
│   └── RoyaltyDistribution.test.js  # Comprehensive test suite (38 tests)
├── docs/
│   ├── architecture.png             # System architecture diagram
│   ├── workflow.png                 # Workflow sequence diagram
│   ├── TEST_REPORT.md               # Detailed test documentation
│   └── SECURITY_AUDIT.md            # Security audit report
├── hardhat.config.js                # Hardhat configuration
├── deployment-info.json             # Deployment details
├── CSIT5760_Project_Report.md       # Full project report (Markdown)
├── CSIT5760_Project_Report.pdf      # Full project report (PDF)
└── README.md                        # This file
```

## Installation & Setup

### Prerequisites

- Node.js v18+ and pnpm
- MetaMask or similar Ethereum wallet
- Sepolia testnet ETH (for deployment)

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd pod-royalty-system

# Install dependencies
pnpm install

# Create .env file with your credentials
echo "SEPOLIA_RPC_URL=https://eth-sepolia.g.alchemy.com/v2/YOUR_API_KEY" > .env
echo "PRIVATE_KEY=your_private_key_here" >> .env
```

## Usage

### Compile Contracts

```bash
pnpm exec hardhat compile
```

### Run Tests

```bash
pnpm exec hardhat test
```

Expected output: **38 passing tests** in ~926ms

### Deploy to Sepolia

```bash
pnpm exec hardhat run scripts/deploy.js --network sepolia
```

### Verify on Etherscan

```bash
npx hardhat verify --network sepolia <CONTRACT_ADDRESS>
```

## Smart Contract Interface

### Admin Functions

| Function | Description |
|---|---|
| `registerPublisher(address)` | Register a new publisher (owner only) |
| `registerPrintingHouse(address)` | Register a new printing house (owner only) |

### Publisher Functions

| Function | Description |
|---|---|
| `licenseBook(address, string, uint256, uint256)` | License a book to a printing house |
| `revokeLicense(uint256)` | Revoke a book license |
| `withdrawRoyalties()` | Withdraw accumulated royalties |

### Printing House Functions

| Function | Description |
|---|---|
| `recordPrint(uint256) payable` | Record a print and trigger royalty payment |

### View Functions

| Function | Description |
|---|---|
| `getBookDetails(uint256)` | Get book information |
| `getPublisherRoyalties(address)` | Get publisher's royalty balance |
| `getPrintHistory(uint256, uint256)` | Get print record details |
| `getPublisherBooks(address)` | Get all books by a publisher |
| `getPrintingHouseBooks(address)` | Get all books for a printing house |
| `getTotalBooks()` | Get total number of books |
| `getTotalPrints()` | Get total number of prints |

## Testing

The project includes a comprehensive test suite with **38 test cases** covering:

- ✅ Deployment and initialization
- ✅ Access control enforcement
- ✅ Publisher and printing house registration
- ✅ Book licensing workflow
- ✅ Print recording and royalty calculation
- ✅ Withdrawal functionality
- ✅ License revocation
- ✅ View functions accuracy
- ✅ Edge cases and error conditions
- ✅ Multi-party scenarios

**Test Results:** 100% pass rate (38/38 passing)

## Security

### Security Measures

- **Access Control:** OpenZeppelin's `Ownable` for admin functions
- **Reentrancy Protection:** OpenZeppelin's `ReentrancyGuard` on withdrawal and payment functions
- **Integer Overflow Protection:** Solidity 0.8.20 built-in checks
- **Input Validation:** Comprehensive validation on all parameters
- **Safe ETH Transfer:** Low-level call with success check

### Security Audit

The contract was audited using **Slither v0.11.3**. All findings were reviewed and classified as:

- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 4 (all acknowledged/false positives)
- **Informational:** 18 (naming conventions)

**Security Rating:** ✅ **GOOD** - Ready for testnet deployment

Full audit report available in `docs/SECURITY_AUDIT.md`

## Documentation

- **Project Report (PDF):** `CSIT5760_Project_Report.pdf`
- **Test Report:** `docs/TEST_REPORT.md`
- **Security Audit:** `docs/SECURITY_AUDIT.md`
- **Architecture Diagram:** `docs/architecture.png`
- **Workflow Diagram:** `docs/workflow.png`

## Gas Usage

| Operation | Average Gas | Assessment |
|---|---|---|
| Contract Deployment | 1,720,425 | Efficient (5.7% of block limit) |
| Register Publisher | 47,900 | Very efficient |
| Register Printing House | 47,878 | Very efficient |
| License Book | 304,828 | Moderate (includes storage) |
| Record Print | 213,937 | Reasonable (includes payment) |
| Withdraw Royalties | 34,535 | Very efficient |

## Example Workflow

1. **Admin** deploys the contract and becomes the owner
2. **Admin** registers a publisher address
3. **Admin** registers a printing house address
4. **Publisher** licenses a book to the printing house (e.g., 10% royalty, 0.01 ETH per copy)
5. **Printing House** records a print by sending 0.01 ETH to the contract
6. **Contract** automatically calculates royalty (0.001 ETH) and adds it to publisher's balance
7. **Publisher** withdraws accumulated royalties at any time

## Future Enhancements

- Implement upgradability using UUPS proxy pattern
- Add batch registration functions for gas optimization
- Integrate IPFS for book metadata storage
- Develop a user-friendly web interface
- Implement multi-signature admin control
- Add emergency pause functionality

## License

This project is developed for academic purposes as part of CSIT5760 coursework.

## Contact

**Author:** Du Jun Rong  
**Student ID:** 21236523  
**Course:** CSIT5760 - Blockchain and Smart Contracts  
**Institution:** [University Name]  
**Date:** November 1, 2025  

---

**Note:** This project is deployed on the Sepolia testnet for educational purposes. For production deployment, additional security measures and professional auditing are recommended.
