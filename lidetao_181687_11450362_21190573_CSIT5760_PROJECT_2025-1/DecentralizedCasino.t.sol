// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/DecentralizedCasino.sol";

contract CasinoTest is Test {
    CAS public cas;
    DecentralizedCasino public casino;

    address public owner = address(0x1);
    address public player1 = address(0x2);
    address public player2 = address(0x3);
    address public lp1 = address(0x4);
    address public lp2 = address(0x5);

    uint256 constant INITIAL_SUPPLY = 1_000_000_000 ether;

    function setUp() public {
        vm.prank(owner);
        cas = new CAS(INITIAL_SUPPLY);

        vm.prank(owner);
        casino = new DecentralizedCasino(address(cas));
        vm.prank(owner);
        cas.transfer(player1, 100_000 ether);
        vm.prank(owner);
        cas.transfer(player2, 100_000 ether);
        vm.prank(owner);
        cas.transfer(lp1, 200_000 ether);
        vm.prank(owner);
        cas.transfer(lp2, 150_000 ether);

        vm.prank(player1); cas.approve(address(casino), type(uint256).max);
        vm.prank(player2); cas.approve(address(casino), type(uint256).max);
        vm.prank(lp1);     cas.approve(address(casino), type(uint256).max);
        vm.prank(lp2);     cas.approve(address(casino), type(uint256).max);

        vm.prank(lp1);
        casino.depositBankroll(60_000 ether);
        vm.prank(lp2);
        casino.depositBankroll(40_000 ether);
    }

    function test_DepositBankroll() public view {
        (uint256 bal, , , , ) = casino.playerStats(lp1);
        assertEq(bal, 60_000 ether);

        (bal, , , , ) = casino.playerStats(lp2);
        assertEq(bal, 40_000 ether);
    }

    function test_JackpotAccumulation() public {
        uint256 wager = 500 ether;
        uint256 fee = wager * 100 / 10000; // 1%

        vm.prank(player1);
        casino.spinSlotMachine(wager);

        assertEq(casino.jackpot(), fee);
    }

    function test_SpinSlotMachine_Win_AccumulatesHouseEdge() public {
        uint256 wager = 100 ether;
        vm.prank(player1);
        casino.spinSlotMachine(wager);
        assertEq(casino.jackpot(), wager * 100 / 10000);
    }

    function test_LP_EarnsHouseEdge_WhenPlayerLoses() public {
        vm.prank(player1);
        casino.spinSlotMachine(200 ether);

        uint256 pending1 = casino.pendingRewards(lp1);
        uint256 pending2 = casino.pendingRewards(lp2);

        assertGt(pending1, 0);
        assertGt(pending2, 0);
        assertGt(pending1, pending2);
    }

    function test_LP_EarnsHouseEdge_WhenPlayerWins() public {
        for (uint i = 0; i < 5000; i++) {
            vm.roll(block.number + 1);
            vm.warp(block.timestamp + 12);
            vm.prank(player1);
            casino.spinSlotMachine(10 ether);
            if (casino.accumulatedHouseEdge() > 0) {
                break;
            }
        }

        uint256 pending1 = casino.pendingRewards(lp1);
        uint256 pending2 = casino.pendingRewards(lp2);
        assertGt(pending1, 0);
        assertGt(pending2, 0);
    }

    function test_ClaimRewards() public {
        vm.prank(player1);
        casino.spinSlotMachine(500 ether);

        uint256 pending = casino.pendingRewards(lp1);
        if (pending == 0) {
            vm.prank(player2);
            casino.spinSlotMachine(500 ether);
            pending = casino.pendingRewards(lp1);
        }

        uint256 balBefore = cas.balanceOf(lp1);

        vm.prank(lp1);
        casino.claimRewards();

        assertEq(cas.balanceOf(lp1), balBefore + pending);
        assertEq(casino.pendingRewards(lp1), 0);
    }

    function test_WithdrawBankroll_UpdatesRewards() public {
        vm.prank(player1);
        casino.spinSlotMachine(300 ether);

        uint256 pendingBefore = casino.pendingRewards(lp1);

        vm.prank(lp1);
        casino.withdrawBankroll(10_000 ether);

        uint256 pendingAfter = casino.pendingRewards(lp1);
        assertEq(pendingAfter, pendingBefore);
    }

    function test_PauseAndUnpause() public {
        vm.prank(owner);
        casino.pause();

        vm.expectRevert();
        vm.prank(player1);
        casino.spinSlotMachine(1 ether);

        vm.prank(owner);
        casino.unpause();

        vm.prank(player1);
        casino.spinSlotMachine(1 ether);
    }

    function test_EmergencyWithdraw() public {
        uint256 before = cas.balanceOf(owner);

        vm.prank(owner);
        casino.emergencyWithdrawCAS(1000 ether);

        assertEq(cas.balanceOf(owner), before + 1000 ether);
    }
}