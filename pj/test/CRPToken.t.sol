// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/CRPToken.sol";

contract CRPTokenTest is Test {
    CRPToken token;

    address owner     = address(0xAAA);
    address minter    = address(0x111);
    address user1     = address(0x222);
    address attacker  = address(0x999);

    // Re-declare event for expectEmit
    event MinterUpdated(address indexed previousMinter, address indexed newMinter);

    // ============================================================
    //                         SETUP
    // ============================================================
    function setUp() public {
        token = new CRPToken(owner);
    }

    // ============================================================
    //              ✅ BASIC DEPLOYMENT TESTS
    // ============================================================

    function testInitialOwnerIsCorrect() public view {
        assertEq(token.owner(), owner);
    }

    function testInitialMinterIsZero() public view {
        assertEq(token.minter(), address(0));
    }

    function testTokenMetadata() public view {
        assertEq(token.name(), "CrowdRewardPoint");
        assertEq(token.symbol(), "CRP");
    }

    // ============================================================
    //              ❌ REVERT TESTS (SECURITY)
    // ============================================================

    function testNonOwnerCannotSetMinter() public {
        vm.prank(attacker);
        vm.expectRevert(
            abi.encodeWithSelector(
                Ownable.OwnableUnauthorizedAccount.selector,
                attacker
            )
        );
        token.setMinter(minter);
    }

    function testMintShouldFailIfNotMinter() public {
        vm.prank(attacker);
        vm.expectRevert("CRPToken: caller is not the minter");
        token.mint(user1, 100);
    }

    // ============================================================
    //              ✅ CORE BUSINESS LOGIC TESTS
    // ============================================================

    function testOwnerCanSetMinter() public {
        vm.prank(owner);
        token.setMinter(minter);
        assertEq(token.minter(), minter);
    }

    function testMinterCanMintTokens() public {
        vm.prank(owner);
        token.setMinter(minter);

        vm.prank(minter);
        token.mint(user1, 500);

        assertEq(token.balanceOf(user1), 500);
        assertEq(token.totalSupply(), 500);
    }

    function testMintMultipleTimes() public {
        vm.prank(owner);
        token.setMinter(minter);

        vm.prank(minter);
        token.mint(user1, 100);

        vm.prank(minter);
        token.mint(user1, 200);

        assertEq(token.balanceOf(user1), 300);
        assertEq(token.totalSupply(), 300);
    }

    // ============================================================
    //                   ✅ EVENTS TESTS
    // ============================================================

    function testEmitMinterUpdated() public {
        vm.prank(owner);
        vm.expectEmit(true, true, false, false, address(token));
        emit MinterUpdated(address(0), minter);

        token.setMinter(minter);
    }
}
