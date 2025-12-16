// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AccessManaged.sol";

/**
 * A small mock to test onlyCreator modifier
 */
contract AccessManagedMock is AccessManaged {
    constructor(address initialOwner) AccessManaged(initialOwner) {}

    function onlyCreatorFunc() external view onlyCreator returns (uint256) {
        return 999;
    }
}

contract AccessManagedTest is Test {
    event CreatorGranted(address indexed creator);
    event CreatorRevoked(address indexed creator);

    AccessManagedMock access;

    address owner     = address(0xAAA);
    address creator1  = address(0x111);
    address creator2  = address(0x222);
    address attacker  = address(0x999);

    // ============================================================
    //                     SETUP
    // ============================================================
    function setUp() public {
        access = new AccessManagedMock(owner);
    }

    // ============================================================
    //               ✅ BASIC DEPLOYMENT TESTS
    // ============================================================

    function testInitialOwner() public view {
        assertEq(access.owner(), owner);
    }

    function testCreatorInitiallyFalse() public view {
        assertFalse(access.isCreator(creator1));
        assertFalse(access.isCreator(creator2));
    }

    // ============================================================
    //               ❌ REVERT TESTS (SECURITY)
    // ============================================================

    function testNonOwnerCannotGrantCreator() public {
        vm.prank(attacker);
        vm.expectRevert(
            abi.encodeWithSelector(
                Ownable.OwnableUnauthorizedAccount.selector,
                attacker
            )
        );
        access.grantCreator(creator1);

    }

    function testGrantToZeroAddressShouldFail() public {
        vm.prank(owner);
        vm.expectRevert("AccessManaged: invalid creator");
        access.grantCreator(address(0));
    }

    function testGrantCreatorTwiceShouldFail() public {
        vm.prank(owner);
        access.grantCreator(creator1);

        vm.prank(owner);
        vm.expectRevert("AccessManaged: already a creator");
        access.grantCreator(creator1);
    }

    function testRevokeNonCreatorShouldFail() public {
        vm.prank(owner);
        vm.expectRevert("AccessManaged: not a creator");
        access.revokeCreator(creator1);
    }

    function testNonCreatorCannotCallOnlyCreatorFunc() public {
        vm.prank(attacker);
        vm.expectRevert("AccessManaged: caller is not a creator");
        access.onlyCreatorFunc();
    }

    // ============================================================
    //            ✅ CORE BUSINESS LOGIC TESTS
    // ============================================================

    function testOwnerCanGrantCreator() public {
        vm.prank(owner);
        access.grantCreator(creator1);

        assertTrue(access.isCreator(creator1));
    }

    function testOwnerCanRevokeCreator() public {
        vm.prank(owner);
        access.grantCreator(creator1);

        vm.prank(owner);
        access.revokeCreator(creator1);

        assertFalse(access.isCreator(creator1));
    }

    function testCreatorCanCallOnlyCreatorFunction() public {
        vm.prank(owner);
        access.grantCreator(creator1);

        vm.prank(creator1);
        uint256 value = access.onlyCreatorFunc();
        assertEq(value, 999);
    }

    // ============================================================
    //                  ✅ EVENTS TESTS
    // ============================================================

    function testEmitCreatorGranted() public {
        vm.prank(owner);
        vm.expectEmit(true, false, false, false);
        emit CreatorGranted(creator1);

        access.grantCreator(creator1);
    }

    function testEmitCreatorRevoked() public {
        vm.prank(owner);
        access.grantCreator(creator1);

        vm.prank(owner);
        vm.expectEmit(true, false, false, false);
        emit CreatorRevoked(creator1);

        access.revokeCreator(creator1);
    }

}
