// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";

// Adjust this import path to match your layout in foundry.toml (contracts/ or src/)
import "../contracts/EduCred.sol";

contract EduCredTest is Test {
    EduCred internal token;

    address internal admin;
    address internal registrar;
    address internal treasurer;
    address internal alice;
    address internal bob;
    address internal payout;

    uint256 internal constant INITIAL_PRICE = 0.01 ether; // 1 credit = 0.01 ETH

    // Role ids (must match contract)
    bytes32 internal constant DEFAULT_ADMIN_ROLE = 0x00;
    bytes32 internal constant REGISTRAR_ROLE = keccak256("REGISTRAR_ROLE");
    bytes32 internal constant TREASURER_ROLE = keccak256("TREASURER_ROLE");

    function setUp() public {
        admin = makeAddr("admin");
        registrar = makeAddr("registrar");
        treasurer = makeAddr("treasurer");
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        payout = makeAddr("payout");

        vm.deal(admin, 100 ether);
        vm.deal(alice, 50 ether);
        vm.deal(bob, 50 ether);

        vm.startPrank(admin);
        token = new EduCred(INITIAL_PRICE, payout);
        vm.stopPrank();
    }

    // ---------- Helpers ----------
    function _cost(uint256 tokens) internal view returns (uint256) {
        (uint256 price,,,) = token.getTokenSummary();
        return tokens * price;
    }

    function _buyExact(address buyer, uint256 tokens) internal {
        vm.prank(buyer);
        token.buyTokens{value: _cost(tokens)}(tokens);
    }

    // ---------- Existing core tests (kept) ----------

    function testInitialState() public {
        (uint256 priceWei, uint256 totalSupply, uint256 totalRedeemed, address treasury) = token.getTokenSummary();
        assertEq(priceWei, INITIAL_PRICE, "price");
        assertEq(totalSupply, 0, "supply");
        assertEq(totalRedeemed, 0, "redeemed");
        assertEq(treasury, payout, "payout");
        assertTrue(token.hasRole(DEFAULT_ADMIN_ROLE, admin), "admin role missing");
    }

    function testGrantRolesAndMint() public {
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        assertTrue(token.hasRole(REGISTRAR_ROLE, registrar), "registrar role not set");
        vm.stopPrank();

        vm.prank(registrar);
        token.mint(alice, 1_000);
        assertEq(token.balanceOf(alice), 1_000);
        assertEq(token.totalSupply(), 1_000);
    }

    function testMintRevertsIfNotRegistrar() public {
        vm.expectRevert();
        vm.prank(alice);
        token.mint(alice, 10);
    }



    function testBuyTokens_revertsOnIncorrectEth() public {
        vm.expectRevert();
        vm.prank(bob);
        token.buyTokens{value: INITIAL_PRICE * 9}(10);
        vm.expectRevert();
        vm.prank(bob);
        token.buyTokens{value: INITIAL_PRICE * 11}(10);
    }

    function testRedeem() public {
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        vm.stopPrank();

        vm.prank(registrar);
        token.mint(alice, 100);
        vm.prank(alice);
        token.redeem(40);

        assertEq(token.balanceOf(alice), 60);
        (, , uint256 totalRedeemed, ) = token.getTokenSummary();
        assertEq(totalRedeemed, 40);
    }

    function testRedeem_revertsIfTooMuch() public {
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        vm.stopPrank();

        vm.prank(registrar);
        token.mint(alice, 5);

        vm.expectRevert();
        vm.prank(alice);
        token.redeem(6);
    }

    function testSetPrice_onlyTreasurer() public {
        vm.startPrank(admin);
        token.grantTreasurer(treasurer);
        vm.stopPrank();

        vm.expectRevert();
        vm.prank(alice);
        token.setPrice(2 * INITIAL_PRICE);

        vm.prank(treasurer);
        token.setPrice(2 * INITIAL_PRICE);

        (uint256 price,,,) = token.getTokenSummary();
        assertEq(price, 2 * INITIAL_PRICE);
    }

    function testSetPayout_onlyAdmin() public {
        address newPayout = makeAddr("newPayout");

        vm.expectRevert();
        vm.prank(alice);
        token.setPayout(newPayout);

        vm.prank(admin);
        token.setPayout(newPayout);

        (,,, address got) = token.getTokenSummary();
        assertEq(got, newPayout);
    }

    function testWithdraw_onlyAdmin_andTransfersToPayout() public {
        _buyExact(bob, 5);

        uint256 beforeBal = payout.balance;
        uint256 withdrawAmount = INITIAL_PRICE * 3;

        vm.expectRevert();
        vm.prank(bob);
        token.withdraw(withdrawAmount);

        vm.prank(admin);
        token.withdraw(withdrawAmount);

        assertEq(payout.balance, beforeBal + withdrawAmount);
        assertEq(address(token).balance, (INITIAL_PRICE * 5) - withdrawAmount);
    }

    function testERC20_transfer_and_approve() public {
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        vm.stopPrank();
        vm.prank(registrar);
        token.mint(alice, 1000);

        vm.prank(alice);
        token.transfer(bob, 150);
        assertEq(token.balanceOf(bob), 150);
        assertEq(token.balanceOf(alice), 850);

        vm.prank(alice);
        token.approve(bob, 200);
        vm.prank(bob);
        token.transferFrom(alice, bob, 200);
        assertEq(token.balanceOf(bob), 350);
        assertEq(token.balanceOf(alice), 650);
        assertEq(token.allowance(alice, bob), 0);
    }

    // ---------- Robust summary test (works for mint-on-buy OR inventory-on-buy) ----------
    function testGetTokenSummary_afterOperations() public {
        // roles
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        token.grantTreasurer(treasurer);
        vm.stopPrank();

        // Baseline
        uint256 s0 = token.totalSupply();
        (uint256 p0,,,) = token.getTokenSummary();
        assertEq(p0, INITIAL_PRICE);

        // mint to alice
        vm.prank(registrar);
        token.mint(alice, 500);
        uint256 s1 = token.totalSupply();

        // set new price
        vm.prank(treasurer);
        token.setPrice(3 * INITIAL_PRICE);

        // purchase (bob buys 20 tokens at new price)
        uint256 cost = 20 * 3 * INITIAL_PRICE;
        vm.prank(bob);
        token.buyTokens{value: cost}(20);
        uint256 s2 = token.totalSupply();

        // The delta supply caused by buy is either 0 (inventory sale) or 20 (mint-on-buy)
        uint256 delta = s2 - s1;
        assertTrue(delta == 0 || delta == 20, "unexpected supply delta on buy");

        // redeem some
        vm.prank(alice);
        token.redeem(120);
        uint256 s3 = token.totalSupply();

        // After redeem, totalSupply must be s2 - 120 (burn)
        assertEq(s3, s2 - 120, "supply after redeem");

        (uint256 priceWei, uint256 totalSupply, uint256 totalRedeemed, address treasury) = token.getTokenSummary();
        assertEq(priceWei, 3 * INITIAL_PRICE, "price");
        assertEq(totalSupply, s3, "supply");
        assertEq(totalRedeemed, 120, "redeemed");
        assertEq(treasury, payout, "payout kept");
    }

    // ---------- New tests to improve branch coverage ----------

    function testBuyTokens_zeroAmount_reverts() public {
        vm.expectRevert();
        vm.prank(bob);
        token.buyTokens{value: 0}(0);
    }

    function testWithdraw_revertsIfExceedsBalance() public {
        // nothing in contract -> withdraw should revert
        vm.prank(admin);
        vm.expectRevert();
        token.withdraw(1);
        // Add balance then withdraw too much
        _buyExact(bob, 2); // contract has 2 * price
        vm.prank(admin);
        vm.expectRevert();
        token.withdraw(3 * INITIAL_PRICE);
    }

    function testChangePriceAffectsCost() public {
        // treasurer updates price
        vm.startPrank(admin);
        token.grantTreasurer(treasurer);
        vm.stopPrank();
        vm.prank(treasurer);
        token.setPrice(2 * INITIAL_PRICE);

        // Sending old cost should revert
        vm.expectRevert();
        vm.prank(bob);
        token.buyTokens{value: 1 * INITIAL_PRICE}(1);

        // Sending new cost succeeds
        vm.prank(bob);
        token.buyTokens{value: 2 * INITIAL_PRICE}(1);
        assertEq(token.balanceOf(bob), 1);
    }

    function testOnlyAdminCanGrantRoles() public {
        vm.expectRevert();
        vm.prank(alice);
        token.grantRegistrar(alice);

        vm.expectRevert();
        vm.prank(bob);
        token.grantTreasurer(bob);
    }

    function testAllowanceInsufficientReverts() public {
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        vm.stopPrank();
        vm.prank(registrar);
        token.mint(alice, 50);

        vm.prank(alice);
        token.approve(bob, 10);
        vm.prank(bob);
        vm.expectRevert();
        token.transferFrom(alice, bob, 11);
    }

    function testRedeemAll() public {
        vm.startPrank(admin);
        token.grantRegistrar(registrar);
        vm.stopPrank();
        vm.prank(registrar);
        token.mint(alice, 12);
        vm.prank(alice);
        token.redeem(12);
        assertEq(token.balanceOf(alice), 0);
    }

    function testSetPayoutThenWithdrawGoesToNewPayout() public {
        address newPayout = makeAddr("newPayout2");
        _buyExact(bob, 4); // fund contract
        uint256 beforeNew = newPayout.balance;

        vm.prank(admin);
        token.setPayout(newPayout);
        vm.prank(admin);
        token.withdraw(2 * INITIAL_PRICE);

        assertEq(newPayout.balance, beforeNew + 2 * INITIAL_PRICE);
    }
}
