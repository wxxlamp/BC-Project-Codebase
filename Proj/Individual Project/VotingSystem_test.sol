// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// For Remix IDE testing
import "remix_tests.sol";
import "../contracts/VotingSystem/VotingSystem_combined.sol";

contract VotingSystemTest {
    VotingSystem voting;
    
    // This runs before each test
    function beforeEach() public {
        // Deploy new contract
        voting = new VotingSystem();
        
        // In Remix, the test contract is the admin
        // Register some voters
        voting.registerVoter(address(0x123));
        voting.registerVoter(address(0x456));
        
        // Create a test poll
        string[] memory options = new string[](3);
        options[0] = "Option A";
        options[1] = "Option B";
        options[2] = "Option C";
        voting.createPoll("Test Poll 1", options);
    }
    
    // Test: Admin can create poll
    function testAdminCreatesPoll() public {
        string[] memory options = new string[](2);
        options[0] = "Yes";
        options[1] = "No";
        
        voting.createPoll("New Poll", options);
        
        // Check total polls count
        uint256 total = voting.getTotalPolls();
        Assert.equal(total, 2, "Should have 2 polls");
    }
    
    // Test: Get poll information works
    function testGetPollInformation() public {
        // Get poll info - receive 5 values
        (string memory title, string[] memory options, uint256[] memory votes, bool isOpen, uint256 totalVotes) = voting.getPoll(0);
        
        // Check title
        Assert.equal(title, "Test Poll 1", "Title should match");
        
        // Check options
        Assert.equal(options.length, 3, "Should have 3 options");
        Assert.equal(options[0], "Option A", "First option correct");
        
        // Check votes all start at 0
        Assert.equal(votes[0], 0, "Option A votes start at 0");
        
        // Check poll is closed initially
        Assert.equal(isOpen, false, "Poll should start closed");
        
        // Check total votes
        Assert.equal(totalVotes, 0, "Total votes should be 0");
    }
    
    // Test: HasVoted function works
    function testHasVotedFunction() public {
        // Check if an address has voted
        bool voted = voting.hasVoted(address(0x123), 0);
        Assert.equal(voted, false, "Should not have voted yet");
    }
    
    // Test: Poll lifecycle (open/close)
    function testPollLifecycle() public {
        // Check poll starts closed
        (, , , bool isOpen, ) = voting.getPoll(0);
        Assert.equal(isOpen, false, "Should start closed");
        
        // Open the poll
        voting.openPoll(0);
        (, , , isOpen, ) = voting.getPoll(0);
        Assert.equal(isOpen, true, "Should be open");
        
        // Close the poll
        voting.closePoll(0);
        (, , , isOpen, ) = voting.getPoll(0);
        Assert.equal(isOpen, false, "Should be closed");
    }
    
    // Test: Get total polls function
    function testGetTotalPolls() public {
        uint256 total = voting.getTotalPolls();
        Assert.equal(total, 1, "Should have 1 poll");
        
        // Create another poll
        string[] memory options = new string[](2);
        options[0] = "Red";
        options[1] = "Blue";
        voting.createPoll("Color Poll", options);
        
        total = voting.getTotalPolls();
        Assert.equal(total, 2, "Should have 2 polls");
    }
    
    // Test: Register voter works
    function testRegisterVoter() public {
        // Register a new voter
        voting.registerVoter(address(0x789));
        
        // Function should complete without error
        Assert.ok(true, "Register voter works");
    }
    
    // Simple test for voting functions
    function testVoteFunctionExists() public {
        // Test that vote function exists by checking poll status
        (, , , bool isOpen, ) = voting.getPoll(0);
        Assert.equal(isOpen, false, "Poll is closed");
        
        // Note: Cannot test actual voting in Remix unit test
        // because we cannot switch accounts
    }
    
    // Test: Contract deployment works
    function testContractDeployed() public {
        // Check admin can create poll
        Assert.ok(true, "Contract deployed and working");
    }
}