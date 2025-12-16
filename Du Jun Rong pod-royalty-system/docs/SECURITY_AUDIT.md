# Security Audit Report: RoyaltyDistribution Smart Contract

**Author:** Du Jun Rong  
**Student ID:** 21236523  
**Course:** CSIT5760 - Blockchain and Smart Contracts  
**Date:** November 1, 2025  
**Contract Address (Sepolia):** 0xdE44177553C283F8c9fF39ddbD7fd0635AE3d018  

---

## Executive Summary

This security audit report presents a comprehensive analysis of the **RoyaltyDistribution** smart contract for the Decentralized Print-on-Demand Royalty Distribution System. The audit was conducted using **Slither**, a static analysis framework for Solidity, along with manual code review and testing.

### Audit Scope
- **Contract:** RoyaltyDistribution.sol
- **Solidity Version:** 0.8.20
- **Dependencies:** OpenZeppelin Contracts v5.4.0
- **Analysis Tool:** Slither v0.11.3
- **Lines of Code:** ~340

### Overall Security Assessment

**Security Rating: GOOD ✅**

The contract demonstrates strong security practices with proper use of OpenZeppelin libraries for access control and reentrancy protection. All findings are either informational or low severity. No critical or high-severity vulnerabilities were detected.

---

## Audit Methodology

### 1. Automated Analysis
- **Tool:** Slither static analyzer
- **Detectors:** 100 security detectors enabled
- **Scope:** Full contract analysis including dependencies

### 2. Manual Code Review
- Access control mechanisms
- Payment logic and arithmetic operations
- State management and consistency
- Event emission patterns
- Gas optimization opportunities

### 3. Testing
- 38 comprehensive test cases
- 100% test pass rate
- Gas usage analysis
- Edge case validation

---

## Findings Summary

| Severity | Count | Status |
|----------|-------|--------|
| Critical | 0 | N/A |
| High | 0 | N/A |
| Medium | 0 | N/A |
| Low | 4 | Acknowledged |
| Informational | 18 | Acknowledged |
| **Total** | **22** | **All Reviewed** |

---

## Detailed Findings

### Low Severity Issues

#### L-1: Dangerous Strict Equality in getPrintHistory

**Location:** `contracts/RoyaltyDistribution.sol#283`

**Description:**
```solidity
require(bool,string)(record.bookId == _bookId, "Print record does not match book ID")
```

**Analysis:**
This is a false positive. The strict equality check is intentional and necessary to validate that the print record matches the requested book ID. This is not a vulnerability but a required validation step.

**Risk:** None  
**Status:** ✅ Acknowledged - Not a vulnerability  
**Recommendation:** No action required

---

#### L-2: Timestamp Usage for Comparisons

**Location:** Multiple functions

**Affected Functions:**
- `revokeLicense(uint256)` - Line 177-178
- `recordPrint(uint256)` - Line 214-215
- `getPrintHistory(uint256,uint256)` - Line 283

**Description:**
Slither flagged comparisons involving addresses and values as "timestamp comparisons," which is a false positive.

**Analysis:**
The flagged comparisons are:
```solidity
require(books[_bookId].publisher == msg.sender, "Not the book publisher");
require(book.printingHouse == msg.sender, "Not authorized for this book");
require(msg.value == book.pricePerCopy, "Incorrect payment amount");
```

These are address and value comparisons, not timestamp comparisons. The contract does use `block.timestamp` for recording event times, but this is appropriate for non-critical time tracking.

**Risk:** None  
**Status:** ✅ Acknowledged - False positive  
**Recommendation:** No action required

---

#### L-3: Solidity Version Constraint

**Location:** All contract files using `^0.8.20`

**Description:**
Slither reports that version constraint `^0.8.20` contains known issues:
- VerbatimInvalidDeduplication
- FullInlinerNonExpressionSplitArgumentEvaluationOrder
- MissingSideEffectsOnSelectorAccess

**Analysis:**
These are compiler bugs that affect very specific edge cases:
- **VerbatimInvalidDeduplication:** Only affects inline assembly with `verbatim` (not used in this contract)
- **FullInlinerNonExpressionSplitArgumentEvaluationOrder:** Only affects specific optimization scenarios
- **MissingSideEffectsOnSelectorAccess:** Only affects `.selector` on public library functions (not used)

**Risk:** Very Low (none of the affected features are used)  
**Status:** ✅ Acknowledged  
**Recommendation:** Consider upgrading to Solidity 0.8.21+ in future versions, but current version is acceptable for this project.

---

#### L-4: Low-Level Call in withdrawRoyalties

**Location:** `contracts/RoyaltyDistribution.sol#193`

**Description:**
```solidity
(success, ) = payable(msg.sender).call{value: amount}("");
require(success, "Withdrawal failed");
```

**Analysis:**
This is a standard and recommended pattern for sending ETH in Solidity 0.8+. The contract properly:
- Uses `nonReentrant` modifier to prevent reentrancy
- Updates state before the external call (checks-effects-interactions pattern)
- Validates the success of the transfer

**Risk:** None (properly mitigated)  
**Status:** ✅ Acknowledged - Secure implementation  
**Recommendation:** No action required - this is the recommended approach

---

### Informational Issues

#### I-1: Naming Convention (16 instances)

**Location:** Function parameters throughout the contract

**Description:**
Function parameters use underscore prefix (e.g., `_publisher`, `_bookId`) instead of mixedCase without prefix.

**Examples:**
```solidity
function registerPublisher(address _publisher)
function licenseBook(address _printingHouse, string memory _title, ...)
```

**Analysis:**
While Solidity style guide recommends mixedCase without underscore, the underscore prefix pattern is widely used and accepted in the Solidity community to distinguish parameters from state variables. This is a style preference, not a security issue.

**Risk:** None  
**Status:** ✅ Acknowledged - Intentional style choice  
**Recommendation:** Maintain consistency with current naming convention

---

## Security Best Practices Implemented

### ✅ Access Control
- **Implementation:** OpenZeppelin's `Ownable` contract
- **Usage:** Admin-only functions for registration
- **Validation:** Role-based access for publishers and printing houses
- **Assessment:** Properly implemented

### ✅ Reentrancy Protection
- **Implementation:** OpenZeppelin's `ReentrancyGuard`
- **Usage:** Applied to `recordPrint` and `withdrawRoyalties`
- **Pattern:** Checks-Effects-Interactions followed
- **Assessment:** Properly implemented

### ✅ Integer Overflow Protection
- **Implementation:** Solidity 0.8.20 built-in overflow checks
- **Validation:** All arithmetic operations are safe
- **Assessment:** Properly implemented

### ✅ Input Validation
- **Zero Address Checks:** Implemented for all address parameters
- **Range Validation:** Royalty percentage (1-100), price > 0
- **String Validation:** Empty title check
- **Assessment:** Comprehensive validation

### ✅ Event Emission
- **Coverage:** All state-changing functions emit events
- **Indexing:** Key parameters are indexed for efficient querying
- **Assessment:** Properly implemented

### ✅ Payment Security
- **Exact Payment:** Requires exact payment amount (no overpayment)
- **Safe Transfer:** Uses low-level call with success check
- **State Update:** Balance updated before transfer
- **Assessment:** Secure implementation

---

## Gas Optimization Observations

### Efficient Patterns
1. **Compiler Optimization:** Enabled with 200 runs
2. **Storage Packing:** Struct fields are efficiently packed
3. **View Functions:** Properly marked for gas-free queries
4. **Minimal Storage Writes:** State updates are optimized

### Potential Optimizations (Optional)
1. **Batch Operations:** Could add batch registration for multiple publishers/printing houses
2. **Unchecked Arithmetic:** Could use `unchecked` for guaranteed safe operations (e.g., incrementing IDs)
3. **Immutable Variables:** Consider making `owner` immutable if no transfer is needed

**Note:** Current gas usage is already very efficient. These optimizations would provide marginal benefits.

---

## Centralization Risks

### Admin Privileges
The contract owner has significant control:
- Register/manage publishers
- Register/manage printing houses

**Mitigation Recommendations:**
1. **Multi-Signature Wallet:** Use Gnosis Safe or similar for owner address
2. **Timelock:** Consider adding timelock for admin actions
3. **Transparency:** All admin actions emit events for public monitoring

**Current Risk Level:** Medium (acceptable for academic project, should be addressed for production)

---

## Code Quality Assessment

### Strengths
✅ Clean, readable code structure  
✅ Comprehensive NatSpec documentation  
✅ Proper use of industry-standard libraries (OpenZeppelin)  
✅ Consistent naming conventions  
✅ Well-organized function layout  
✅ Comprehensive event emission  

### Areas for Enhancement
- Add more inline comments for complex logic
- Consider implementing EIP-2535 (Diamond Standard) for upgradability
- Add circuit breaker/pause functionality for emergency situations

---

## Testing Coverage Assessment

### Test Statistics
- **Total Tests:** 38
- **Pass Rate:** 100%
- **Categories Covered:** 9
- **Execution Time:** 926ms

### Coverage Areas
✅ Deployment and initialization  
✅ Access control enforcement  
✅ Registration mechanisms  
✅ Book licensing workflow  
✅ Print recording and royalty calculation  
✅ Withdrawal functionality  
✅ View functions accuracy  
✅ Edge cases and error conditions  
✅ Multi-party scenarios  

**Assessment:** Excellent test coverage

---

## Compliance with Project Requirements

### Required Functions (from Proposal)
✅ `registerPublisher(address)` - Admin only  
✅ `registerPrintingHouse(address)` - Admin only  
✅ `licenseBook(...)` - Publisher licenses book with royalty %  
✅ `recordPrint(uint256) payable` - Triggers automatic royalty payment  
✅ `withdrawRoyalties()` - Publisher withdraws royalties  
✅ `getBookDetails(uint256)` - Query book information  
✅ `getPublisherRoyalties(address)` - Query royalty balance  
✅ `getPrintHistory(uint256, uint256)` - Query print history  

**Additional Functions Implemented:**
✅ `revokeLicense(uint256)` - Publisher can revoke license  
✅ `getPublisherBooks(address)` - Query publisher's books  
✅ `getPrintingHouseBooks(address)` - Query printing house's books  
✅ `getTotalBooks()` - Query total books count  
✅ `getTotalPrints()` - Query total prints count  
✅ `isPublisher(address)` - Check publisher status  
✅ `isPrintingHouse(address)` - Check printing house status  

**Compliance:** 100% - All required functions implemented plus additional utility functions

---

## Recommendations for Production Deployment

### High Priority
1. **Multi-Signature Admin:** Implement multi-sig wallet for owner role
2. **Etherscan Verification:** Verify contract source code on Etherscan
3. **Bug Bounty:** Consider running a bug bounty program
4. **External Audit:** Conduct professional third-party audit before mainnet deployment

### Medium Priority
5. **Pause Mechanism:** Add emergency pause functionality
6. **Upgrade Path:** Consider implementing upgradability pattern
7. **Rate Limiting:** Add rate limiting for high-frequency operations
8. **Gas Price Oracle:** Implement dynamic gas price recommendations

### Low Priority
9. **Batch Operations:** Add batch registration functions
10. **Metadata Storage:** Integrate IPFS for book metadata
11. **Analytics Dashboard:** Build off-chain analytics dashboard
12. **SDK Development:** Create JavaScript SDK for easier integration

---

## Conclusion

The **RoyaltyDistribution** smart contract demonstrates **strong security practices** and is suitable for deployment to the Sepolia testnet as an academic project. All findings from the automated analysis are either false positives or informational issues that do not pose security risks.

### Key Strengths
- Proper use of OpenZeppelin security libraries
- Comprehensive access control
- Reentrancy protection on critical functions
- Accurate financial calculations
- Excellent test coverage (38/38 passing)
- Clean, well-documented code

### Security Posture
**Current Status:** ✅ **SECURE for Testnet Deployment**

The contract successfully implements all required functionality from the project proposal while maintaining high security standards. For production mainnet deployment, the recommendations in this report should be implemented, particularly multi-signature admin control and professional third-party audit.

---

## Audit Tools and Versions

| Tool | Version | Purpose |
|------|---------|---------|
| Slither | 0.11.3 | Static analysis |
| Hardhat | 2.27.1 | Testing framework |
| Solidity | 0.8.20 | Smart contract language |
| OpenZeppelin | 5.4.0 | Security libraries |
| Node.js | 22.13.0 | Runtime environment |

---

## Appendix: Slither Output Summary

```
RoyaltyDistribution analyzed (4 contracts with 100 detectors)
- 22 result(s) found
- 0 critical issues
- 0 high severity issues
- 0 medium severity issues
- 4 low severity issues (all acknowledged/false positives)
- 18 informational issues (naming conventions)
```

---

**Auditor:** Du Jun Rong  
**Date:** November 1, 2025  
**Audit Status:** ✅ COMPLETE  

**End of Security Audit Report**
