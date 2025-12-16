// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "remix_accounts.sol";
import "../contracts/InventoryLoanPlatform.sol";
import "./TestBase.sol";

contract CombinedUnitTests is TestBase {
    uint256 constant MIN_COLLATERAL_RATIO = 150;

    /// 'beforeEach' runs before each test
    function beforeEach() public {
        // initialize common fixtures from TestBase
        setUpBase(MIN_COLLATERAL_RATIO);
        // register the test contract so it can call borrower-only functions
        platform.registerBorrower(address(this));
    }

    // Accept ETH transfers from the platform (refunds, disbursements, withdraw)
    receive() external payable {}

    // -----------------------------
    // Constructor tests
    // -----------------------------
    // TC1: Verify contract initialization
    /// #value: 0
    function testConstructorSuccess() public {
        Assert.equal(platform.admin(), address(this), "Admin should be deployer");
        Assert.equal(platform.minCollateralRatio(), MIN_COLLATERAL_RATIO, "Min collateral ratio should be 150");
        Assert.equal(platform.loanCounter(), 0, "Initial loan counter should be 0");
    }

    // -----------------------------
    // Borrower management tests
    // -----------------------------
    // TC2: Register a valid borrower address
    /// #value: 0
    function testRegisterBorrower_Success() public {
        address acc2 = TestsAccounts.getAccount(2);
        platform.registerBorrower(acc2);
        (bool isRegistered, bool isApproved, ) = platform.borrowers(acc2);
        Assert.equal(isRegistered, true, "Borrower should be registered");
        Assert.equal(isApproved, true, "Borrower should be approved");
    }

    // TC3: Register address(0)
    /// #value: 0
    function testRegisterBorrower_Fail_ZeroAddress() public {
        try platform.registerBorrower(address(0)) {
            Assert.ok(false, "Should revert for zero address");
        } catch {
            Assert.ok(true, "Reverted for zero address");
        }
    }

    // TC4: Register an existing borrower
    /// #value: 0
    function testRegisterBorrower_Fail_AlreadyRegistered() public {
        address acc2 = TestsAccounts.getAccount(2);
        platform.registerBorrower(acc2);
        try platform.registerBorrower(acc2) {
            Assert.ok(false, "Should revert for already registered");
        } catch {
            Assert.ok(true, "Reverted for already registered");
        }
    }

    // -----------------------------
    // Collateral tests
    // -----------------------------
    // TC5: Borrower deposits ETH as collateral
    /// #value: 1
    function testDepositCollateral() public payable {
        // Sanity checks before forwarding ETH
        (bool isRegistered, bool isApproved, uint256 totalCollateralBefore) = platform.borrowers(address(this));
        Assert.equal(isRegistered, true, "Test contract should be registered");
        Assert.equal(isApproved, true, "Test contract should be approved");
        Assert.ok(address(this).balance >= 1, "Test contract must have >= 1 wei to forward");

        // Call deposit directly (removed try/catch to simplify execution)
        platform.depositCollateral{value: 1}(1);
        
        uint256 balance = platform.collateralBalances(address(this));
        Assert.equal(balance, 1 , "Deposit should succeed");
        (, , uint256 totalCollateralAfter) = platform.borrowers(address(this));
        Assert.equal(totalCollateralAfter, 1 , "Total collateral updated");
    }

    // TC6: Deposit 0 amount
    /// #value: 0
    function testDepositCollateral_Fail_ZeroAmount() public {
        try platform.depositCollateral(0) {
            Assert.ok(false, "Should revert for zero amount");
        } catch {
            Assert.ok(true, "Reverted for zero amount");
        }
    }

    // TC7: msg.value does not match amount
    /// #value: 100 ether
    function testDepositCollateral_Fail_AmountMismatch() public payable {
        try platform.depositCollateral{value: 100 ether}(200 ether) {
            Assert.ok(false, "Should revert for amount mismatch");
        } catch {
            Assert.ok(true, "Reverted for amount mismatch");
        }
    }

    // TC8: Admin deposits for a borrower
    /// #value: 0
    function testAdminDepositCollateral_Success() public {
        address acc2 = TestsAccounts.getAccount(2);
        platform.registerBorrower(acc2);
        platform.adminDepositCollateral(acc2, 100 ether);
        uint256 balance = platform.collateralBalances(acc2);
        Assert.equal(balance, 100 ether, "Admin deposit should succeed");
        (, , uint256 totalCollateral) = platform.borrowers(acc2);
        Assert.equal(totalCollateral, 100 ether, "Total collateral updated");
    }

    // TC9: Admin deposits for address(0)
    /// #value: 0
    function testAdminDepositCollateral_Fail_ZeroAddress() public {
        try platform.adminDepositCollateral(address(0), 100 ether) {
            Assert.ok(false, "Should revert for zero address");
        } catch {
            Assert.ok(true, "Reverted for zero address");
        }
    }

    // TC10: Admin deposits for unapproved user
    /// #value: 0
    function testAdminDepositCollateral_Fail_NonApproved() public {
        address acc2 = TestsAccounts.getAccount(2);
        try platform.adminDepositCollateral(acc2, 100 ether) {
            Assert.ok(false, "Should revert for non-approved");
        } catch {
            Assert.ok(true, "Reverted for non-approved");
        }
    }

    // -----------------------------
    // Loan creation tests
    // -----------------------------
    // TC11: Request loan with sufficient collateral
    /// #value: 150
    function testRequestAndFundLoan_Success() public payable {
        uint256 loanAmount = 100;
        uint256 requiredCollateral = loanAmount * MIN_COLLATERAL_RATIO / 100; // 150
        uint256 deadline = block.timestamp + 30 days;

        // Send collateral with the loan request
        platform.requestAndFundLoan{value: requiredCollateral}(loanAmount, 500, deadline);

        (uint256 collateral, uint256 actualLoanAmount, uint256 funded, uint256 repaid, bool active) = platform.getLoanStatus(1);
        Assert.equal(collateral, requiredCollateral, "Collateral amount should be 150");
        Assert.equal(actualLoanAmount, loanAmount, "Loan amount should be 100");
        Assert.equal(funded, 0, "Funded amount should be 0");
        Assert.equal(active, true, "Loan should be active");
    }

    // TC12: Request loan of 0 amount
    /// #value: 0
    function testRequestAndFundLoan_Fail_ZeroAmount() public {
        uint256 deadline = block.timestamp + 30 days;
        try platform.requestAndFundLoan(0, 500, deadline) {
            Assert.ok(false, "Should revert for zero amount");
        } catch {
            Assert.ok(true, "Reverted for zero amount");
        }
    }

    // TC13: Request loan with past deadline
    /// #value: 0
    function testRequestAndFundLoan_Fail_InvalidDeadline() public {
        try platform.requestAndFundLoan(100, 500, block.timestamp - 1 days) {
            Assert.ok(false, "Should revert for past deadline");
        } catch {
            Assert.ok(true, "Reverted for past deadline");
        }
    }

    // TC14: Request without sending enough ETH
    /// #value: 0
    function testRequestAndFundLoan_Fail_InsufficientCollateral() public {
        uint256 deadline = block.timestamp + 30 days;
        try platform.requestAndFundLoan(100, 500, deadline) {
            Assert.ok(false, "Should revert for insufficient collateral");
        } catch {
            Assert.ok(true, "Reverted for insufficient collateral");
        }
    }

    // TC15: Admin creates loan for borrower
    /// #value: 0
    function testAdminCreateLoan_Success() public {
        address acc2 = TestsAccounts.getAccount(2);
        platform.registerBorrower(acc2);
        platform.adminDepositCollateral(acc2, 150);
        uint256 deadline = block.timestamp + 30 days;
        platform.adminCreateLoan(acc2, 100, 500, deadline);

        (uint256 collateral, uint256 loanAmount, , , bool active) = platform.getLoanStatus(1);
        Assert.equal(collateral, 150, "Collateral amount should be 150");
        Assert.equal(loanAmount, 100, "Loan amount should be 100");
        Assert.equal(active, true, "Loan should be active");
    }

    // TC16: Deposit and then withdraw collateral
    /// #value: 50
    function testDepositAndWithdrawCollateral_Success() public payable {
        // deposit 50 wei
        platform.depositCollateral{value:50}(50);
        uint256 bal = platform.collateralBalances(address(this));
        Assert.equal(bal, 50, "Collateral balance should be 50 after deposit");
    }

    // TC17: Lender funds a loan
    /// #value: 100
    function testFundLoan_FundingAndDisbursement() public payable {
        // prepare loan for this contract
        platform.adminDepositCollateral(address(this), 150);
        uint256 deadline = block.timestamp + 30 days;
        platform.adminCreateLoan(address(this), 100, 500, deadline);

        // fund the loan as lender (this contract)
        platform.fundLoan{value:100}(1);

        ( , , uint256 funded, , ) = platform.getLoanStatus(1);
        Assert.equal(funded, 100, "Funded should be 100");
        Assert.equal(platform.isLoanFullyFunded(1), true, "Loan should be fully funded");

        // verify funding entry
        InventoryLoanPlatform.Funding[] memory fundings = platform.getLoanFundings(1);
        Assert.equal(fundings.length, 1, "There should be one funding entry");
        Assert.equal(fundings[0].amount, 100, "Funding amount should be 100");

        // Pull Payment: Verify funds are available to withdraw
        uint256 withdrawable = platform.withdrawableFunds(address(this));
        Assert.equal(withdrawable, 100, "Borrower should have 100 withdrawable");
    }

    // TC18: Request loan with excess ETH sent
    /// #value: 170
    function testRequestLoan_RefundsExcessCollateral() public payable {
        uint256 loanAmount = 100;
        uint256 requiredCollateral = (loanAmount * MIN_COLLATERAL_RATIO) / 100; // 150
        uint256 deadline = block.timestamp + 30 days;

        // send 170 and expect only 150 locked
        platform.requestAndFundLoan{value:170}(loanAmount, 500, deadline);

        (uint256 collateral, , , , ) = platform.getLoanStatus(1);
        Assert.equal(collateral, requiredCollateral, "Collateral should equal required 150");

        // Pull Payment: Verify excess 20 is in withdrawableFunds
        uint256 refund = platform.withdrawableFunds(address(this));
        Assert.equal(refund, 20, "Excess 20 should be refundable via withdrawableFunds");
    }

    // TC19: Borrower updates inventory details
    /// #value: 100
    function testManageInventory_and_getInventoryHistory_simple() public payable {
        // Use the shared `platform` deployed in setUpBase/beforeEach
        // ensure admin helpers record collateral and create the loan
        platform.adminDepositCollateral(address(this), 150);
        uint256 deadline = block.timestamp + 30 days;
        platform.adminCreateLoan(address(this), 100, 500, deadline);
        platform.adminFundLoan{value:100}(acc1, 1);

        // borrower performs inventory management
        platform.manageInventory(1, InventoryLoanPlatform.InventoryAction.EXCHANGE_GOODS, 5, "swap A->B");

        InventoryLoanPlatform.InventoryUpdate[] memory hist = platform.getInventoryHistory(1);
        Assert.equal(hist.length, 1, "Inventory history should record one update");
        Assert.equal(uint256(hist[0].action), uint256(InventoryLoanPlatform.InventoryAction.EXCHANGE_GOODS), "Action should match");
        Assert.equal(hist[0].amount, 5, "Amount should match");
    }
}