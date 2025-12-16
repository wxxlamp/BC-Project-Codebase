// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "./RentalDepositToken.sol";
import "./RentalDepositEscrow.sol";

/// @notice Solidity-level tests for RentalDepositToken and RentalDepositEscrow.
contract RentalDepositEscrowTest is Test {
    RentalDepositToken internal token;
    RentalDepositEscrow internal escrow;

    address internal admin;
    address internal landlord;
    address internal tenant;

    uint256 internal constant DEPOSIT_AMOUNT = 1000 ether; // 1000 RDT (18 decimals)

    function setUp() public {
        // set deterministic addresses
        admin = address(0xA11CE);
        landlord = address(0xB0B0);
        tenant = address(0xC0C0);

        // prank so that msg.sender = admin when deploying token
        vm.startPrank(admin);
        token = new RentalDepositToken(); // admin is deployer & minter
        // deploy escrow with token and admin as dispute resolver
        escrow = new RentalDepositEscrow(address(token), admin);
        vm.stopPrank();

        // mint deposit tokens to tenant
        vm.prank(admin);
        token.mint(tenant, DEPOSIT_AMOUNT);

        // landlord creates rental
        vm.prank(landlord);
        escrow.createRental(tenant, DEPOSIT_AMOUNT);
    }

    /// @notice Tenant can pay deposit and both parties can approve full release.
    function testPayDepositAndFullRelease() public {
        // tenant approves escrow to spend deposit
        vm.prank(tenant);
        token.approve(address(escrow), DEPOSIT_AMOUNT);

        // tenant pays deposit
        vm.prank(tenant);
        escrow.payDeposit();

        // check escrow balance
        uint256 escrowBalance = token.balanceOf(address(escrow));
        assertEq(escrowBalance, DEPOSIT_AMOUNT, "Escrow should hold full deposit");

        // record tenant balance before release
        uint256 tenantBefore = token.balanceOf(tenant);

        // tenant approves release
        vm.prank(tenant);
        escrow.approveReleaseByTenant();

        // landlord approves release
        vm.prank(landlord);
        escrow.approveReleaseByLandlord();

        // deposit should be returned to tenant, rental closed
        uint256 tenantAfter = token.balanceOf(tenant);
        assertEq(
            tenantAfter,
            tenantBefore + DEPOSIT_AMOUNT,
            "Tenant should receive full deposit back"
        );

        (
            bool rentalActive,
            bool depositPaid,
            bool tenantApproved,
            bool landlordApproved,
            bool disputed
        ) = escrow.getRentalStatus();

        assertFalse(rentalActive, "Rental should be inactive");
        assertFalse(depositPaid, "Deposit should not be marked as paid anymore");
        assertFalse(disputed, "Should not be disputed");
        // tenantApproved / landlordApproved may be reset in internal logic; we don't rely on them here
    }

    /// @notice Landlord can request deduction and tenant can approve split of deposit.
    function testDeductionFlow() public {
        // tenant approves & pays deposit
        vm.startPrank(tenant);
        token.approve(address(escrow), DEPOSIT_AMOUNT);
        escrow.payDeposit();
        vm.stopPrank();

        uint256 landlordBefore = token.balanceOf(landlord);
        uint256 tenantBefore = token.balanceOf(tenant);

        uint256 deduction = 300 ether;

        // landlord requests deduction
        vm.prank(landlord);
        escrow.requestDeduction(deduction);

        // tenant approves deduction
        vm.prank(tenant);
        escrow.approveDeductionByTenant();

        uint256 landlordAfter = token.balanceOf(landlord);
        uint256 tenantAfter = token.balanceOf(tenant);

        assertEq(
            landlordAfter,
            landlordBefore + deduction,
            "Landlord should receive deducted amount"
        );
        assertEq(
            tenantAfter,
            tenantBefore + (DEPOSIT_AMOUNT - deduction),
            "Tenant should receive remaining deposit"
        );

        (bool rentalActive, , , , ) = escrow.getRentalStatus();
        assertFalse(rentalActive, "Rental should be closed after deduction");
    }

    /// @notice Admin can resolve a dispute and decide how much goes to landlord.
    function testAdminResolveDispute() public {
        // tenant approves & pays deposit
        vm.startPrank(tenant);
        token.approve(address(escrow), DEPOSIT_AMOUNT);
        escrow.payDeposit();
        vm.stopPrank();

        uint256 landlordBefore = token.balanceOf(landlord);
        uint256 tenantBefore = token.balanceOf(tenant);

        uint256 amountToLandlord = 400 ether;

        // admin resolves dispute
        vm.prank(admin);
        escrow.adminResolve(amountToLandlord);

        uint256 landlordAfter = token.balanceOf(landlord);
        uint256 tenantAfter = token.balanceOf(tenant);

        assertEq(
            landlordAfter,
            landlordBefore + amountToLandlord,
            "Landlord should receive admin-allocated amount"
        );
        assertEq(
            tenantAfter,
            tenantBefore + (DEPOSIT_AMOUNT - amountToLandlord),
            "Tenant should receive the rest of the deposit"
        );

        (bool rentalActive, , , , bool disputed) = escrow.getRentalStatus();
        assertFalse(rentalActive, "Rental should be closed after admin resolve");
        // disputed flag may be true during resolution, but after reset rental is closed
    }
}
