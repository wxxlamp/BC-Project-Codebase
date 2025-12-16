// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/RentalEscrow.sol";
import "../src/RentalToken.sol";

/**
 * @title Rental Escrow System Tests
 * @notice Covers Functional, Security, and State Machine logic.
 */
contract RentalEscrowTest is Test {
    RentalEscrow public escrow;
    RentalToken public token;

    // Test Users
    address admin = makeAddr("admin");
    address landlord = makeAddr("landlord");
    address tenant = makeAddr("tenant");
    address arbiter = makeAddr("arbiter");
    address stranger = makeAddr("stranger");

    uint256 constant DEPOSIT_AMOUNT = 1000 ether;

    function setUp() public {
        // 1. Deploy contracts
        vm.startPrank(admin);
        token = new RentalToken(); 
        escrow = new RentalEscrow(address(token));

        // 2. Register Roles
        escrow.registerLandlord(landlord);
        escrow.registerArbitrator(arbiter);
        
        // 3. Mint tokens to tenant for testing
        token.mint(tenant, DEPOSIT_AMOUNT * 10); 
        vm.stopPrank();

        // 4. Tenant approves the escrow contract
        vm.startPrank(tenant);
        token.approve(address(escrow), type(uint256).max);
        vm.stopPrank();
    }

    // ==========================================
    // TC1: Full Refund Flow (Happy Path)
    // ==========================================
    function test_TC1_FullRefund() public {
        // 1. Create Agreement
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp + 365 days, "ipfs://meta");

        // 2. Deposit
        vm.prank(tenant);
        escrow.depositToEscrow(id);

        // 3. Request Release (Full Refund)
        vm.prank(tenant);
        escrow.requestRelease(id, DEPOSIT_AMOUNT, 0);

        // 4. Approve Release
        uint256 balanceBefore = token.balanceOf(tenant);
        vm.prank(landlord);
        escrow.approveRelease(id);

        // 5. Assertions
        assertEq(token.balanceOf(tenant), balanceBefore + DEPOSIT_AMOUNT);
        
        RentalEscrow.EscrowState state;
        (,,,, state,) = escrow.getAgreementDetails(id);
        assertEq(uint(state), uint(RentalEscrow.EscrowState.Completed));
    }

    // ==========================================
    // TC2: Partial Deduction (Happy Path)
    // ==========================================
    function test_TC2_PartialDeduction() public {
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp + 30 days, "ipfs://meta");
        
        vm.prank(tenant);
        escrow.depositToEscrow(id);

        // Landlord requests 20% deduction (800 to tenant, 200 to landlord)
        vm.prank(landlord);
        escrow.requestRelease(id, 800 ether, 200 ether);

        uint256 tenantStart = token.balanceOf(tenant);
        uint256 landlordStart = token.balanceOf(landlord);

        // Tenant approves
        vm.prank(tenant);
        escrow.approveRelease(id);

        assertEq(token.balanceOf(tenant), tenantStart + 800 ether);
        assertEq(token.balanceOf(landlord), landlordStart + 200 ether);
    }

    // ==========================================
    // TC3: Dispute Resolution
    // ==========================================
    function test_TC3_DisputeResolution() public {
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp, "ipfs://meta");
        vm.prank(tenant);
        escrow.depositToEscrow(id);

        // 1. Dispute raised
        vm.prank(landlord);
        escrow.raiseDispute(id);

        // 2. Arbiter resolves (50/50 split)
        vm.prank(arbiter);
        escrow.arbitratorResolve(id, 500 ether, 500 ether);

        // 3. Assertions
        RentalEscrow.EscrowState state;
        (,,,, state,) = escrow.getAgreementDetails(id);
        assertEq(uint(state), uint(RentalEscrow.EscrowState.Completed));
    }

    // ==========================================
    // TC4: Unauthorized Landlord (Security)
    // ==========================================
    function test_TC4_UnauthorizedLandlord() public {
        vm.startPrank(stranger);
        vm.expectRevert("Caller is not a verified landlord");
        escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp, "ipfs");
        vm.stopPrank();
    }

    // ==========================================
    // TC5: Unauthorized Arbiter (Security)
    // ==========================================
    function test_TC5_UnauthorizedArbiter() public {
        // Setup a dispute
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp, "ipfs");
        vm.prank(tenant);
        escrow.depositToEscrow(id);
        vm.prank(tenant);
        escrow.raiseDispute(id);

        // Stranger tries to resolve
        vm.startPrank(stranger);
        vm.expectRevert("Not the assigned arbiter");
        escrow.arbitratorResolve(id, 500 ether, 500 ether);
        vm.stopPrank();
    }

    // ==========================================
    // TC6: Premature Release (State Logic)
    // ==========================================
    function test_TC6_PrematureRelease() public {
        // Create agreement but DO NOT deposit
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp, "ipfs");

        // Try to request release immediately
        vm.startPrank(tenant);
        vm.expectRevert("Invalid state"); // State is Created, must be Active
        escrow.requestRelease(id, DEPOSIT_AMOUNT, 0);
        vm.stopPrank();
    }

    // ==========================================
    // TC7: Invalid Split Amount (Logic)
    // ==========================================
    function test_TC7_InvalidSplit() public {
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp, "ipfs");
        vm.prank(tenant);
        escrow.depositToEscrow(id);

        // Try to request amounts that don't add up to 1000
        vm.startPrank(tenant);
        vm.expectRevert("Amounts must match total deposit");
        escrow.requestRelease(id, 500 ether, 400 ether); // Total 900 != 1000
        vm.stopPrank();
    }

    // ==========================================
    // TC8: Double Deposit Prevention (State Logic)
    // ==========================================
    function test_TC8_DoubleDeposit() public {
        vm.prank(landlord);
        uint256 id = escrow.createAgreement(tenant, arbiter, DEPOSIT_AMOUNT, block.timestamp, "ipfs");
        
        // 1. First Deposit (Success)
        vm.prank(tenant);
        escrow.depositToEscrow(id);

        // 2. Second Deposit (Should Fail)
        vm.startPrank(tenant);
        vm.expectRevert("Invalid state for deposit");  // State is already Active
        escrow.depositToEscrow(id);
        vm.stopPrank();
    }
}