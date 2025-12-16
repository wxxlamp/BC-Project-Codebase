// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/RacingClubDAO.sol";

contract RacingClubDAOTest is Test {
    RacingClubDAO dao;
    address owner = address(this);
    address alice = address(0xA1);
    address bob   = address(0xB1);

    function setUp() public {
        dao = new RacingClubDAO();
    }

    function testInitialSetup() public {
        assertEq(dao.getRule("laps"), 20);
        assertEq(dao.getRule("maxCars"), 20);
        assertEq(dao.getRule("entryFee"), 1 ether);

        assertEq(dao.getVotingPower(owner), 100);
    }

    function testRegisterAndMint() public {
        dao.registerMember(alice);
        assertTrue(dao.isMember(alice));

        dao.mint(alice, 50);
        assertEq(dao.getVotingPower(alice), 50);
        assertEq(dao.totalVotingPower(), 150);
    }

    function testMintUnregisteredFails() public {
        vm.expectRevert("Not a registered member");
        dao.mint(alice, 10);
    }

    function testMintZeroFails() public {
        dao.registerMember(alice);
        vm.expectRevert("Amount must be positive");
        dao.mint(alice, 0);
    }

    function testRegisterZeroAddressFails() public {
        vm.expectRevert("Zero address");
        dao.registerMember(address(0));
    }

    function testRegisterDuplicateFails() public {
        dao.registerMember(alice);
        vm.expectRevert("Already registered");
        dao.registerMember(alice);
    }

    function testProposeAndVoteNotDone() public {
        dao.registerMember(alice);
        dao.registerMember(bob);

        dao.mint(alice, 60);
        dao.mint(bob, 40);

        vm.prank(alice);
        uint256 proposalId = dao.proposeRuleChange("laps", 30);

        vm.prank(bob);
        dao.vote(proposalId, true);

        (, , uint256 newValue, , , bool executed) = dao.getProposal(proposalId);
        assertFalse(executed);
        assertEq(dao.getRule("laps"), 20);
    }

    function testProposeAndVoteSuccess() public {
        dao.registerMember(alice);
        dao.registerMember(bob);

        dao.mint(alice, 60);
        dao.mint(bob, 40);

        vm.prank(alice);
        uint256 proposalId = dao.proposeRuleChange("laps", 30);

        vm.prank(bob);
        dao.vote(proposalId, true);

        vm.prank(owner);
        dao.vote(proposalId, true);

        (, , uint256 newValue, , , bool executed) = dao.getProposal(proposalId);
        assertTrue(executed);
        assertEq(newValue, 30);
        assertEq(dao.getRule("laps"), 30);
    }

    function testProposeAndVoteNotPass() public {
        dao.registerMember(alice);
        dao.registerMember(bob);

        dao.mint(alice, 60);
        dao.mint(bob, 40);

        vm.prank(alice);
        uint256 proposalId = dao.proposeRuleChange("laps", 30);

        vm.prank(bob);
        dao.vote(proposalId, true);

        vm.prank(owner);
        dao.vote(proposalId, false);

        (, , uint256 newValue, , , bool executed) = dao.getProposal(proposalId);
        assertFalse(executed);

        assertEq(dao.getRule("laps"), 20);
    }

    function testDoubleVoteFails() public {
        dao.registerMember(alice);
        dao.mint(alice, 50);

        vm.prank(alice);
        uint256 proposalId = dao.proposeRuleChange("maxCars", 25);

        vm.prank(alice);
        dao.vote(proposalId, true);

        vm.prank(alice);
        vm.expectRevert("Already voted");
        dao.vote(proposalId, true);
    }

    function testAddRule() public {
        dao.addRule("pitStops", 2);
        assertEq(dao.getRule("pitStops"), 2);
    }

    function testAddRuleDuplicateFails() public {
        vm.prank(owner);
        vm.expectRevert("Rule already exists");
        dao.addRule("laps", 50);
    }

    function testUnregisteredCannotPropose() public {
        vm.prank(alice);
        vm.expectRevert("Not a registered member");
        dao.proposeRuleChange("laps", 50);
    }

    function testProposeNonexistentRuleFails() public {
        dao.registerMember(alice);
        vm.prank(alice);
        vm.expectRevert("Rule does not exist");
        dao.proposeRuleChange("e", 10);
    }
}
