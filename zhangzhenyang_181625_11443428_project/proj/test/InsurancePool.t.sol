// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/InsurancePool.sol";
import "../src/PoolToken.sol";

contract InsurancePoolTest is Test {
    InsurancePool public insurancePool;
    PoolToken public poolToken;

    address public admin = address(1);
    address public validator = address(2);
    address public member1 = address(3);
    address public member2 = address(4);
    address public member3 = address(5);

    function setUp() public {
        vm.startPrank(admin);
        
        // Deploy PoolToken
        poolToken = new PoolToken("Insurance Pool Token", "IPT", admin);
        
        // Deploy InsurancePool
        // Quorum 50%
        insurancePool = new InsurancePool(admin, validator, 50, address(poolToken));
        
        // Grant MINTER_ROLE to InsurancePool
        poolToken.grantRole(poolToken.MINTER_ROLE(), address(insurancePool));
        
        // Register members
        insurancePool.registerMember(member1);
        insurancePool.registerMember(member2);
        insurancePool.registerMember(member3);
        
        vm.stopPrank();
        
        // Fund members
        vm.deal(member1, 10 ether);
        vm.deal(member2, 10 ether);
        vm.deal(member3, 10 ether);
    }

    function testPayPremium() public {
        vm.startPrank(member1);
        insurancePool.payPremium{value: 1 ether}();
        
        assertEq(poolToken.balanceOf(member1), 1 ether);
        assertEq(address(insurancePool).balance, 1 ether);
        vm.stopPrank();
    }

    function testSubmitAndExecuteClaim() public {
        // 1. Members pay premium to fund the pool
        vm.prank(member1);
        insurancePool.payPremium{value: 2 ether}();
        vm.prank(member2);
        insurancePool.payPremium{value: 2 ether}();
        
        // 2. Member1 submits a claim
        vm.prank(member1);
        insurancePool.submitClaim(1 ether, "ipfs://evidence");
        
        (address claimant, uint256 amount,,,,,) = insurancePool.getClaim(1);
        assertEq(claimant, member1);
        assertEq(amount, 1 ether);
        
        // 3. Members vote
        // Total members = 3. Quorum 50%. Need at least 2 votes (since 1.5 -> 1 is < 50% of 3? No, 2/3 = 66%).
        // Wait, (totalVotes * 100) / totalMembers >= quorumPercent
        // If 1 vote: (1 * 100) / 3 = 33 < 50.
        // If 2 votes: (2 * 100) / 3 = 66 >= 50.
        
        vm.prank(member2);
        insurancePool.voteOnClaim(1, true);
        
        vm.prank(member3);
        insurancePool.voteOnClaim(1, true);
        
        // 4. Execute claim
        uint256 initialBalance = member1.balance;
        
        insurancePool.executeClaim(1);
        
        assertEq(member1.balance, initialBalance + 1 ether);
        
        (,,,,, bool executed,) = insurancePool.getClaim(1);
        assertTrue(executed);
    }

    function testValidatorFlag() public {
        // 1. Fund pool
        vm.prank(member1);
        insurancePool.payPremium{value: 1 ether}();
        
        // 2. Submit claim
        vm.prank(member1);
        insurancePool.submitClaim(0.5 ether, "ipfs://fake");
        
        // 3. Validator flags it
        vm.prank(validator);
        insurancePool.flagClaim(1);
        
        // 4. Try to execute (should fail)
        vm.expectRevert("Claim is flagged");
        insurancePool.executeClaim(1);
    }

    function testMintPoolTokenByAdmin() public {
        vm.prank(admin);
        insurancePool.mintPoolToken(member1, 100 ether);
        
        assertEq(poolToken.balanceOf(member1), 100 ether);
    }
    
    function testMintPoolTokenByNonAdminReverts() public {
        vm.prank(member1);
        vm.expectRevert();
        insurancePool.mintPoolToken(member1, 100 ether);
    }
}
