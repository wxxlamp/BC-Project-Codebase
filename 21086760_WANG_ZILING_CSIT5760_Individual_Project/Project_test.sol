// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "remix_tests.sol";
import "./HMT.sol";
import "./MutualHealthcareFund.sol";

contract ProjectTest {
    HealthMutualToken hmt;
    MutualHealthcareFund fund;
    
    // Simulated user address (the test contract itself)
    address user = address(this);

    // Runs once before all tests
    function beforeAll() public {
        // 1. Deploy the HealthMutualToken contract
        hmt = new HealthMutualToken();

        // 2. Deploy the MutualHealthcareFund contract
        // Parameters: token address, membership fee of 100 HMT, reserve ratio = 10%
        fund = new MutualHealthcareFund(address(hmt), 100 ether, 10);
    }

    // Test 1: Minting tokens
    function testMint() public {
        // Mint 1000 HMT to the test user
        hmt.mint(user, 1000 ether);

        // Verify user balance
        Assert.equal(hmt.balanceOf(user), 1000 ether, "Mint failed");
    }

    // Test 2: Approving token usage and enrolling as a fund member
    function testEnroll() public {
        // Approve the fund contract to spend 500 HMT
        hmt.approve(address(fund), 500 ether);

        // Enroll the test user as a member
        fund.enrollMember();

        // Query membership data
        (bool isMember, uint256 staked,,,,,) = fund.queryParticipant(user);

        Assert.equal(isMember, true, "Enrollment failed");
        Assert.equal(staked, 100 ether, "Stake amount incorrect");
    }

    // Test 3: Create a reimbursement request (claim)
    function testRequestClaim() public {
        // Submit a reimbursement claim of 20 HMT
        fund.requestReimbursement(20 ether, "QmHash_Test");

        // Fetch claim details (claim ID = 0)
        (,, uint256 amount,, MutualHealthcareFund.ClaimStatus status,,,,)
            = fund.queryRequestDetails(0);

        // Validate stored claim amount
        Assert.equal(amount, 20 ether, "Claim amount incorrect");

        // Status 0 corresponds to Pending
        Assert.equal(uint(status), 0, "Claim status should be Pending");
    }
}
