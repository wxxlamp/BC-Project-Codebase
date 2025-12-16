// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";

/**
 * @title MerchantPrepaidCard
 * @dev A decentralized prepaid card system using a dual-pool architecture and share-based accounting.
 * * Key Features:
 * 1. Dual Pools: Escrow Pool (User Protection) & Operating Pool (Merchant Liquidity).
 * 2. Share Accounting: Tracks user value independent of merchant withdrawals.
 * 3. Governance Lending: Merchants must borrow from Escrow via community vote.
 * 4. Vote Locking: Voting on proposals locks user refunds (but allows deposits) to ensure "skin in the game".
 * 5. Dual-Path Liquidation: Automated default (Hard) and Whistleblower proposals (Soft).
 */
contract MerchantPrepaidCard is ReentrancyGuard, Ownable {
    using Math for uint256;

    // ================= State Variables: Asset System =================

    // Actual ETH balances tracked logically
    uint256 public escrowPoolBalance;    // Locked funds, accessible only via spending or approved loans
    uint256 public operatingPoolBalance; // Merchant's working capital, withdrawable by owner
    uint256 public merchantStake;        // Merchant's security deposit, used as the last resort for refunds

    // ================= State Variables: Share Accounting System =================

    // The system uses a "Share" model (similar to ERC-4626) to handle value accrual (penalties)
    // without iterating through all users to update balances.
    uint256 public totalShares;
    uint256 public totalUserDeposits;
    uint256 public totalPenalties;       // Accumulated interest/penalties from loans (increases Share Price)
    uint256 public totalUserSpends;      // Total value consumed by users (used to calculate Net Asset Value)
    
    mapping(address => uint256) public userShares;
    
    // [Vote Locking] Tracks the timestamp until which a user's refund is locked due to active voting
    mapping(address => uint256) public userLockedUntil;

    // ================= Configuration & Constants =================

    uint256 immutable public operatingRatio;       // Percentage of deposit that goes directly to Operating Pool (0-100)
    uint256 public constant PRECISION = 1e18; 
    uint256 public constant GRACE_PERIOD = 7 days;       // Time before overdue loan triggers hard liquidation
    uint256 public constant PENALTY_RATE_PER_DAY = 5;    // 0.5% daily interest on overdue loans (Base 1000)
    uint256 public constant CHALLENGE_BOND = 0.05 ether; // ETH required to propose a liquidation

    // Counters for unique ID generation (Ensures history tracking and prevents state collision)
    uint256 public currentLoanId;
    uint256 public currentLiquidationId;

    bool public isLiquidating = false;   // Global circuit breaker

    // ================= Structs =================

    struct LoanRequest {
        uint256 id;
        uint256 amount;
        uint256 repayDate;
        uint256 votingDeadline; // Timestamp when voting ends. If not approved by then, lock expires.
        bool isApproved;
        bool isRepaid;
        uint256 approvals;      // Weighted votes in favor
        uint256 totalVotes;     // Total weighted votes cast
        mapping(address => bool) hasVoted; // Prevents double voting
    }

    struct LiquidationProposal {
        uint256 id;
        address proposer;
        uint256 bondAmount;
        uint256 endTime;
        uint256 approvals;
        uint256 totalVotes;
        bool executed;          // Whether the proposal has been finalized (passed or failed)
        mapping(address => bool) hasVoted;
    }

    // Mappings to store historical records
    mapping(uint256 => LoanRequest) public loans;
    mapping(uint256 => LiquidationProposal) public liquidations;

    // ================= Events =================
    
    event Deposit(address indexed user, uint256 amount, uint256 sharesMinted);
    event Spend(address indexed user, uint256 amount, uint256 sharesBurned);
    event Refund(address indexed user, uint256 amount);
    
    event LoanRequested(uint256 indexed loanId, uint256 amount, uint256 repayDate);
    event LoanApproved(uint256 indexed loanId);
    event LoanRepaid(uint256 indexed loanId, uint256 principal, uint256 penalty);
    
    event LiquidationProposed(uint256 indexed propId, address indexed proposer);
    event LiquidationExecuted(string reason);

    event OperatingFundsWithdrawn(address indexed merchant, uint256 amount);

    // ================= Initialization =================

    /**
     * @param _operatingRatio The percentage (0-100) of deposits allocated to the Operating Pool.
     * Note: OpenZeppelin v5+ requires passing the initial owner explicitly.
     */
    constructor(uint256 _operatingRatio) Ownable(msg.sender) {
        require(_operatingRatio <= 100, "Invalid ratio");
        operatingRatio = _operatingRatio;
    }

    // Allow contract to receive ETH (e.g., from loan repayments or stake deposits)
    receive() external payable {}

    // ================= Helper Functions =================

    function _safeTransferETH(address to, uint256 value) internal {
        (bool success, ) = to.call{value: value}("");
        require(success, "ETH transfer failed");
    }

    // ================= Core Math Logic =================

    /**
     * @dev Calculates the value of 1 Share in ETH (1e18 precision).
     * Formula: (TotalDeposits + TotalPenalties - TotalSpends) / TotalShares
     * * Rationale:
     * 1. Merchant withdrawals from Operating Pool do NOT reduce Share Price.
     * 2. Loan Penalties increase `totalPenalties`, causing Share Price to rise (Benefit to users).
     * 3. User Spends reduce the "Virtual Asset" pool, maintaining the peg.
     */
    function getPricePerShare() public view returns (uint256) {
        if (totalShares == 0) return 1 * PRECISION;
        
        uint256 totalVirtualAssets = totalUserDeposits + totalPenalties;
        
        // Safety check to prevent underflow, though logic ensures Assets >= Spends
        if (totalVirtualAssets <= totalUserSpends) return 0;
        
        return ((totalVirtualAssets - totalUserSpends) * PRECISION) / totalShares;
    }

    /**
     * @dev Calculates the penalty interest for an active loan.
     * Rule: 0.5% of principal per day after the repayment date.
     */
    function getPendingPenalty(uint256 loanId) public view returns (uint256) {
        LoanRequest storage loan = loans[loanId];
        if (!loan.isApproved || loan.isRepaid) return 0;
        
        if (block.timestamp <= loan.repayDate) {
            return 0; // Not overdue
        }

        uint256 overdueSeconds = block.timestamp - loan.repayDate;
        // Calculation: Principal * 0.005 * DaysOverdue
        uint256 penalty = (loan.amount * PENALTY_RATE_PER_DAY * overdueSeconds) / (1000 * 1 days);
        return penalty;
    }

    // ================= User Functions =================

    /**
     * @dev User deposits ETH to receive Shares.
     * Funds are split between Operating Pool and Escrow Pool based on `operatingRatio`.
     * Note: Deposits are allowed even if the user is locked from refunding (Vote Locking).
     */
    function deposit() external payable nonReentrant {
        require(msg.value > 0, "Amount > 0");
        require(!isLiquidating, "Liquidating");

        uint256 amount = msg.value;
        
        // Split funds
        uint256 opAmount = (amount * operatingRatio) / 100;
        uint256 escAmount = amount - opAmount;
        
        operatingPoolBalance += opAmount;
        escrowPoolBalance += escAmount;

        // Mint Shares
        uint256 price = getPricePerShare();
        uint256 sharesToMint = (amount * PRECISION) / price;
        
        userShares[msg.sender] += sharesToMint;
        totalShares += sharesToMint;
        totalUserDeposits += amount;

        emit Deposit(msg.sender, amount, sharesToMint);
    }

    /**
     * @dev User consumes service/products.
     * Mechanism: 
     * 1. Burns user shares equivalent to the Fiat/ETH value.
     * 2. Releases the LOCKED portion (Escrow) of the funds to the Merchant (Operating).
     */
    function spend(uint256 fiatAmount) external nonReentrant {
        require(!isLiquidating, "Liquidating");
        
        uint256 price = getPricePerShare();
        uint256 sharesToBurn = (fiatAmount * PRECISION) / price;
        require(userShares[msg.sender] >= sharesToBurn, "Insufficient shares");

        // Burn shares
        userShares[msg.sender] -= sharesToBurn;
        totalShares -= sharesToBurn;
        totalUserSpends += fiatAmount; // Updates accounting to keep Price stable

        // Unlock Asset: Move the Escrow portion of the spend to Operating Pool
        // The Operating portion is already considered "owned" by the merchant upon deposit
        uint256 amountToRelease = (fiatAmount * (100 - operatingRatio)) / 100;
        
        // Logic check: If Escrow is empty (lent out), we strictly cannot move funds,
        // but the merchant effectively gains claim over future repayments.
        if (escrowPoolBalance >= amountToRelease) {
            escrowPoolBalance -= amountToRelease;
            operatingPoolBalance += amountToRelease;
        }

        emit Spend(msg.sender, fiatAmount, sharesToBurn);
    }

    /**
     * @dev User requests a refund.
     * Implementation: "Proportional Liability + Stake Guarantee" model.
     * Constraint: Cannot refund if funds are locked by active voting.
     * Logic:
     * 1. Calculate fiat value.
     * 2. Split liability between Escrow and Operating pools based on ratio.
     * 3. If a pool lacks funds, the deficit is covered by Merchant Stake.
     * 4. Insolvency follows First-Come-First-Serve.
     */
    function refund(uint256 shareAmount) public nonReentrant {
        // [Vote Locking Check]
        require(block.timestamp > userLockedUntil[msg.sender], "Funds locked by voting");
        require(userShares[msg.sender] >= shareAmount, "Insufficient shares");

        // 1. Calculate Fiat Value
        uint256 price = getPricePerShare();
        uint256 fiatValue = (shareAmount * price) / PRECISION;

        // 2. Burn Shares & Update Global Accounting
        userShares[msg.sender] -= shareAmount;
        totalShares -= shareAmount;
        
        // Adjust Total Deposits
        if (totalUserDeposits >= fiatValue) {
            totalUserDeposits -= fiatValue;
        } else {
            totalUserDeposits = 0;
        }

        // 3. Calculate Proportional Targets
        uint256 targetEscrow = (fiatValue * (100 - operatingRatio)) / 100;
        uint256 targetOp = fiatValue - targetEscrow;

        uint256 refundFromEscrow = 0;
        uint256 refundFromOp = 0;
        uint256 refundFromStake = 0;
        uint256 deficit = 0; // Accumulates shortfall

        // 4. Deduct from Escrow Pool
        if (escrowPoolBalance >= targetEscrow) {
            escrowPoolBalance -= targetEscrow;
            refundFromEscrow = targetEscrow;
        } else {
            // Insufficient: Take all available and record deficit
            refundFromEscrow = escrowPoolBalance;
            deficit += (targetEscrow - escrowPoolBalance);
            escrowPoolBalance = 0;
        }

        // 5. Deduct from Operating Pool
        if (operatingPoolBalance >= targetOp) {
            operatingPoolBalance -= targetOp;
            refundFromOp = targetOp;
        } else {
            // Insufficient: Take all available and record deficit
            refundFromOp = operatingPoolBalance;
            deficit += (targetOp - operatingPoolBalance);
            operatingPoolBalance = 0;
        }

        // 6. Cover Deficit with Merchant Stake
        if (deficit > 0) {
            uint256 stakeDed = Math.min(merchantStake, deficit);
            merchantStake -= stakeDed;
            refundFromStake = stakeDed;
        }

        // 7. Final Transfer
        uint256 totalRefund = refundFromEscrow + refundFromOp + refundFromStake;
        
        require(totalRefund > 0, "No funds available to refund");
        
        _safeTransferETH(msg.sender, totalRefund); 
        emit Refund(msg.sender, totalRefund);
    }

    // ================= Merchant Functions =================

    /**
     * @dev Merchant deposits security bond.
     */
    function depositStake() external payable onlyOwner {
        merchantStake += msg.value;
    }

    /**
     * @dev Merchant extracts revenue.
     * Can only withdraw from Operating Pool. Does not affect User Share Price.
     */
    function withdrawOperatingFunds(uint256 amount) external onlyOwner {
        require(!isLiquidating, "Liquidating");
        require(operatingPoolBalance >= amount, "Insufficient operating funds");
        
        operatingPoolBalance -= amount;

        emit OperatingFundsWithdrawn(msg.sender, amount);

        _safeTransferETH(msg.sender, amount);
    }

    // ================= Governance Lending Mechanism =================

    /**
     * @dev Merchant requests to borrow from Escrow Pool.
     * Constraints: Max 50% of Escrow balance.
     * Sets a voting deadline.
     */
    function requestLoan(uint256 amount, uint256 repayDate) external onlyOwner {
        require(!isLiquidating, "Liquidating");
        
        // Serial loans check
        if (currentLoanId > 0) {
            require(loans[currentLoanId].isRepaid || !loans[currentLoanId].isApproved, "Prev loan active");
        }
        
        require(amount <= escrowPoolBalance / 2, "Max 50% Escrow");
        
        // Voting deadline is set to 3 days from now
        uint256 votingDeadline = block.timestamp + 3 days;
        require(repayDate > votingDeadline, "Repay date must be after voting deadline");

        currentLoanId++;
        LoanRequest storage newLoan = loans[currentLoanId];
        newLoan.id = currentLoanId;
        newLoan.amount = amount;
        newLoan.repayDate = repayDate;
        newLoan.votingDeadline = votingDeadline;
        
        emit LoanRequested(currentLoanId, amount, repayDate);
    }

    /**
     * @dev Users vote on loan requests.
     * Effect: Casting a vote locks the user's refund capability until the voting deadline.
     */
    function voteOnLoan(uint256 loanId, bool approve) external {
        require(!isLiquidating, "Liquidating");
        
        LoanRequest storage loan = loans[loanId];
        require(loan.amount > 0 && !loan.isApproved, "Invalid loan state");
        require(block.timestamp <= loan.votingDeadline, "Voting period ended");
        require(!loan.hasVoted[msg.sender], "Already voted");

        uint256 weight = userShares[msg.sender];
        require(weight > 0, "No voting power");

        // [Vote Locking] Update lock time
        if (loan.votingDeadline > userLockedUntil[msg.sender]) {
            userLockedUntil[msg.sender] = loan.votingDeadline;
        }

        loan.hasVoted[msg.sender] = true;
        loan.totalVotes += weight;
        if (approve) loan.approvals += weight;

        // Check for immediate approval (Quorum 20%, Threshold 50%)
        if (loan.totalVotes >= (totalShares * 20 / 100)) {
            if (loan.approvals > loan.totalVotes / 2) {
                loan.isApproved = true;
                escrowPoolBalance -= loan.amount;
                operatingPoolBalance += loan.amount;
                emit LoanApproved(loanId);
            }
        }
    }

    /**
     * @dev Merchant repays the loan with penalty logic.
     */
    function repayLoan(uint256 loanId) external payable onlyOwner {
        LoanRequest storage loan = loans[loanId];
        require(loan.isApproved && !loan.isRepaid, "Loan not active");
        
        uint256 penalty = getPendingPenalty(loanId);
        uint256 totalDue = loan.amount + penalty;

        require(msg.value >= totalDue, "Insufficient repayment amount");

        if (msg.value > totalDue) {
            _safeTransferETH(msg.sender, msg.value - totalDue);
        }

        escrowPoolBalance += loan.amount;
        if (penalty > 0) {
            totalPenalties += penalty;
            escrowPoolBalance += penalty; 
        }

        loan.isRepaid = true;
        emit LoanRepaid(loanId, loan.amount, penalty);
    }

    // ================= Liquidation Mechanism =================

    /**
     * @dev Track 1: Hard Default Liquidation.
     * Trigger: Active loan overdue > 7 days.
     */
    function executeHardLiquidation(uint256 loanId) external {
        LoanRequest storage loan = loans[loanId];
        require(loan.isApproved && !loan.isRepaid, "Loan not active");
        require(block.timestamp > loan.repayDate + GRACE_PERIOD, "Still in grace period");
        
        isLiquidating = true;
        emit LiquidationExecuted("Hard Default");
    }

    /**
     * @dev Track 2: Soft Liquidation Proposal.
     * Requirement: CHALLENGE_BOND in ETH.
     * Constraint: Serial execution (prev proposal must be settled).
     */
    function proposeLiquidation() external payable {
        require(!isLiquidating, "Liquidating");
        require(msg.value == CHALLENGE_BOND, "Incorrect bond amount");

        // Serialize proposals
        if (currentLiquidationId > 0) {
            LiquidationProposal storage lastProp = liquidations[currentLiquidationId];
            require(lastProp.executed, "Prev proposal active/unsettled");
        }

        currentLiquidationId++;
        LiquidationProposal storage prop = liquidations[currentLiquidationId];
        prop.id = currentLiquidationId;
        prop.proposer = msg.sender;
        prop.bondAmount = msg.value;
        prop.endTime = block.timestamp + 3 days;
        prop.executed = false;
        
        emit LiquidationProposed(currentLiquidationId, msg.sender);
    }

    /**
     * @dev Vote on liquidation.
     * Effect: Casting a vote locks user refund until proposal ends.
     */
    function voteOnLiquidation(uint256 propId, bool support) external {
        require(propId == currentLiquidationId, "Not latest proposal");

        LiquidationProposal storage prop = liquidations[propId];
        require(!prop.executed, "Already executed");
        require(block.timestamp < prop.endTime, "Voting period ended");
        require(!prop.hasVoted[msg.sender], "Already voted");

        uint256 weight = userShares[msg.sender];
        require(weight > 0, "No voting power");

        // [Vote Locking] Update lock time
        if (prop.endTime > userLockedUntil[msg.sender]) {
            userLockedUntil[msg.sender] = prop.endTime;
        }

        prop.hasVoted[msg.sender] = true;
        prop.totalVotes += weight;
        if (support) prop.approvals += weight;

        // Check for early pass
        if (prop.totalVotes >= (totalShares * 30 / 100)) {
            if (prop.approvals > (prop.totalVotes * 2 / 3)) {
                _executeSoftLiquidation(propId, true);
            }
        }
    }

    /**
     * @dev Finalize a proposal if time expired.
     */
    function settleLiquidationProposal(uint256 propId) external {
        LiquidationProposal storage prop = liquidations[propId];
        require(!prop.executed && block.timestamp >= prop.endTime, "Not ready to settle");
        
        bool passed = false;
        if (prop.totalVotes >= (totalShares * 30 / 100)) {
             if (prop.approvals > (prop.totalVotes * 2 / 3)) passed = true;
        }
        _executeSoftLiquidation(propId, passed);
    }

    /**
     * @dev Execution logic.
     * Passed: Refund bond, Whistleblower priority refund, Lock contract.
     * Failed: Confiscate bond to Operating Pool.
     */
    function _executeSoftLiquidation(uint256 propId, bool passed) internal {
        LiquidationProposal storage prop = liquidations[propId];
        prop.executed = true;

        if (passed) {
            _safeTransferETH(prop.proposer, prop.bondAmount);
            
            // Priority Refund for Whistleblower
            uint256 shares = userShares[prop.proposer];
            // Bypass lock check for whistleblower reward as special case, 
            // or simply ensure logic allows it. Ideally, liquidation overrides locks.
            // Here we call refund, but refund checks lock. 
            // Since contract is about to be liquidated, we should allow this.
            // However, `userLockedUntil` might block it.
            // Fix: Whistleblower lock matches prop.endTime. Since we are HERE, 
            // if triggered early, timestamp < endTime.
            // To guarantee reward, we reset lock for proposer.
            userLockedUntil[prop.proposer] = 0; 
            
            if (shares > 0) refund(shares);

            isLiquidating = true;
            emit LiquidationExecuted("Soft Liquidation Passed");
        } else {
            operatingPoolBalance += prop.bondAmount;
        }
    }
}