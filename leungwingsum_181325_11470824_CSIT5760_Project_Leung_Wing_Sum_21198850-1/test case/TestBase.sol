// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_accounts.sol";
import "../contracts/InventoryLoanPlatform.sol";

contract TestBase {
    InventoryLoanPlatform public platform;

    address public acc0;
    address public acc1;
    address public acc2;
    address payable public acc3;

    /// Call this from child `beforeEach` to initialize common fixtures.
    function setUpBase(uint256 minCollateralRatio) public {
        acc0 = TestsAccounts.getAccount(0);
        acc1 = TestsAccounts.getAccount(1);
        acc2 = TestsAccounts.getAccount(2);
        acc3 = payable(TestsAccounts.getAccount(3));

        platform = new InventoryLoanPlatform(minCollateralRatio);
        platform.registerBorrower(acc1);
    }

    // Helper to create a loan using admin helpers
    function adminCreateLoanFor(address borrower, uint256 loanAmount, uint256 interestRate, uint256 deadline) public {
        platform.adminDepositCollateral(borrower, (loanAmount * platform.minCollateralRatio()) / 100);
        platform.adminCreateLoan(borrower, loanAmount, interestRate, deadline);
    }
}
