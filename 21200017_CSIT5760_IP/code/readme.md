# Decentralized Academic Peer Review System

A blockchain-based academic peer review system implementing double-blind review process on Ethereum.

## Overview

This smart contract system manages the complete academic paper review workflow, including paper submission, reviewer assignment, review submission, and final decision making with identity protection.

## Key Features

- **Double-blind Review**: Author and reviewer identities remain hidden during the review process
- **Role-based Access Control**: Chair, Reviewer, and Author roles with specific permissions
- **Paper Management**: Submit papers with IPFS hash references
- **Review Process**: Assign reviewers, submit scores (1-10) and comments
- **Status Tracking**: Papers progress through Submitted → UnderReview → Final Decision
- **Identity Revelation**: Chair can reveal identities after review completion

## Smart Contract Architecture

### Main Components

- **Paper Management**: Submission, tracking, and status management
- **Reviewer System**: Registration, assignment, and workload tracking
- **Review Process**: Score submission, comments, and completion tracking
- **Access Control**: Role-based permissions for all operations
- **Privacy Protection**: Double-blind mechanism with selective revelation

### Paper Status Flow

```
Submitted → UnderReview → Accepted/Rejected/RevisionNeeded
```

## Installation

Install Foundry:
```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

Build the project:
```bash
forge build
```

## Testing

Run all tests:
```bash
forge test
```

Run tests with verbosity:
```bash
forge test -vvv
```

Run only unit tests:
```bash
forge test --match-contract AcademicPeerReviewTest
```

Run only property-based tests:
```bash
forge test --match-contract AcademicPeerReviewPropertyTest
```

### Test Coverage

The project includes two types of tests:

1. **Unit Tests** (`test/AcademicPeerReview.t.sol`): 69 tests covering specific scenarios and edge cases
2. **Property-Based Tests** (`test/AcademicPeerReview.property.t.sol`): 22 fuzz tests verifying system invariants across random inputs

Property-based tests use Foundry's fuzzing capabilities to automatically generate hundreds of test cases, ensuring the system behaves correctly across a wide range of inputs.

## Deployment

Start local blockchain:
```bash
anvil
```

Deploy contract:
```bash
forge script script/Deploy.s.sol --rpc-url http://localhost:8545 --broadcast
```

## Usage Examples

### Query Chair Address
```bash
cast call <CONTRACT_ADDRESS> "chair()(address)"
```

### Submit a Paper
```bash
cast send <CONTRACT_ADDRESS> "submitPaper(string,string,string)" \
  "QmPaperHash123" \
  "Paper Title" \
  "QmAbstractHash456" \
  --from <AUTHOR_ADDRESS>
```

### Add Reviewer (Chair only)
```bash
cast send <CONTRACT_ADDRESS> "addReviewer(address,string)" \
  <REVIEWER_ADDRESS> \
  "Computer Science" \
  --from <CHAIR_ADDRESS>
```

### Assign Reviewer (Chair only)
```bash
cast send <CONTRACT_ADDRESS> "assignReviewer(uint256,address)" \
  1 \
  <REVIEWER_ADDRESS> \
  --from <CHAIR_ADDRESS>
```

### Submit Review
```bash
cast send <CONTRACT_ADDRESS> "submitReview(uint256,uint8,string,string)" \
  1 \
  8 \
  "QmPublicComments" \
  "QmConfidentialComments" \
  --from <REVIEWER_ADDRESS>
```

## Contract Functions

### Chair Functions
- `addReviewer(address, string)` - Register a new reviewer
- `deactivateReviewer(address)` - Deactivate a reviewer
- `assignReviewer(uint256, address)` - Assign reviewer to paper
- `makeDecision(uint256, PaperStatus)` - Make final decision on paper
- `revealAuthor(uint256)` - Reveal author identity
- `revealReviewer(uint256)` - Reveal reviewer identity

### Author Functions
- `submitPaper(string, string, string)` - Submit a new paper
- `getMyPapers()` - View own submitted papers

### Reviewer Functions
- `submitReview(uint256, uint8, string, string)` - Submit review
- `getMyAssignments()` - View assigned reviews

### Query Functions
- `getPaperDetails(uint256)` - Get paper information
- `getReviewDetails(uint256)` - Get review information
- `getPaperReviews(uint256)` - Get all reviews for a paper
- `getSystemStats()` - Get system statistics
- `isReviewer(address)` - Check if address is reviewer

## Technical Details

- **Solidity Version**: ^0.8.30
- **Framework**: Foundry
- **Testing**: Forge (unit tests)
- **License**: MIT

## Security Considerations

- Chair role is centralized (single point of control)
- IPFS hash format is not validated on-chain
- Array growth may impact gas costs for papers with many reviews
- Not audited - for educational purposes only

## Project Structure

```
├── src/
│   └── AcademicPeerReview.sol           # Main contract
├── test/
│   ├── AcademicPeerReview.t.sol         # Unit tests
│   ├── AcademicPeerReview.property.t.sol # Property-based tests
│   └── helpers/
│       └── TestHelpers.sol              # Test utilities
├── script/
│   └── Deploy.s.sol                     # Deployment script
└── foundry.toml                         # Foundry configuration
```


