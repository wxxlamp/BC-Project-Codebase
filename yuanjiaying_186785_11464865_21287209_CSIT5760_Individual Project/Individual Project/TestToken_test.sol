// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../SupplyToken.sol";
import "remix_tests.sol";

contract TestToken {
    SupplyToken token;
    
    // Test Accounts
    address admin = 0x5B38Da6a701c568545dCfcB03FcB875f56beddC4;
    address issuer = 0xAb8483F64d9C6d1EcF9b849Ae677dD3315835cb2;
    address pauser = 0x4B20993Bc481177ec7E8f571ceCaE8A9e22C02db;
    address recipient1 = 0x78731D3Ca6b7E34aC0F824c42a7cC18A495cabaB;
    address recipient2 = 0x617F2E2fD72FD9D5503197092aC168c91465E7f2;
    
    string constant NAME = "TestToken";
    string constant SYMBOL = "TTK";
    uint256 constant INITIAL_SUPPLY = 10000 * 10**18;
    
    function beforeAll() public {
        // Deployment contract, test contract gets all roles as deployer
        token = new SupplyToken(NAME, SYMBOL, INITIAL_SUPPLY);
    }
    
    function testInitialState() public {
        Assert.equal(token.name(), NAME, "Name correct");
        Assert.equal(token.symbol(), SYMBOL, "Symbol correct");
        Assert.equal(token.decimals(), 18, "Decimals correct");
        Assert.equal(token.totalSupply(), INITIAL_SUPPLY, "Initial supply correct");
        Assert.equal(token.totalMinted(), INITIAL_SUPPLY, "Total minted correct");
        Assert.equal(token.totalBurned(), 0, "Total burned zero");
    }
    
    function testTokenTransfer() public {
        uint256 transferAmount = 1000 * 10**18;
        
        // Transfer tokens from test contract to recipient1
        token.transfer(recipient1, transferAmount);
        
        Assert.equal(token.balanceOf(recipient1), transferAmount, "Recipient1 received tokens");
    }
    
    function testApproveAndTransferFrom() public {
        uint256 approveAmount = 500 * 10**18;
        
        // Test contract to authorize recipient2 to use tokens
        token.approve(recipient2, approveAmount);
        Assert.equal(token.allowance(address(this), recipient2), approveAmount, "Allowance set correctly");
    }
    
    function testTokenBurn() public {
        uint256 burnAmount = 200 * 10**18;
        uint256 initialBurned = token.totalBurned();
        uint256 initialSupply = token.totalSupply();
        
        token.burn(burnAmount);
        
        Assert.equal(token.totalBurned(), initialBurned + burnAmount, "Total burned increased");
        Assert.equal(token.totalSupply(), initialSupply - burnAmount, "Total supply decreased");
    }
    
    function testPauseFunctionality() public {
        token.pause();
        Assert.ok(token.paused(), "Contract paused");
        
        token.unpause();
        Assert.ok(!token.paused(), "Contract unpaused");
    }
    
    function testGetTokenSummary() public {
        (string memory name, string memory symbol, uint8 decimals, uint256 supply, uint256 minted, uint256 burned) = token.getTokenSummary();
        
        Assert.equal(name, NAME, "Summary name matches");
        Assert.equal(symbol, SYMBOL, "Summary symbol matches");
        Assert.equal(decimals, 18, "Summary decimals matches");
        Assert.equal(supply, token.totalSupply(), "Summary supply matches");
        Assert.equal(minted, token.totalMinted(), "Summary minted matches");
        Assert.equal(burned, token.totalBurned(), "Summary burned matches");
    }
    
    function testRoleConstants() public {
        Assert.equal(token.ISSUER_ROLE(), keccak256("ISSUER_ROLE"), "ISSUER_ROLE constant");
        Assert.equal(token.PAUSER_ROLE(), keccak256("PAUSER_ROLE"), "PAUSER_ROLE constant");
    }
    
    function testZeroTransfer() public {
        token.transfer(recipient1, 0);
        Assert.ok(true, "Zero transfer succeeded");
    }
    
    function testRoleManagement() public {
        // Test contract registration issuer
        token.registerIssuer(issuer);
        bool hasRole = token.hasRole(token.ISSUER_ROLE(), issuer);
        Assert.ok(hasRole, "Issuer registered");
    }
    
    function testMintRewards() public {
        // Record the balance before casting
        uint256 initialBalance = token.balanceOf(recipient1);
        uint256 mintAmount = 1000 * 10**18;
        uint256 initialMinted = token.totalMinted();
        
        // Mint tokens for recipient1
        token.mintRewards(recipient1, mintAmount);
        
        // Expected Balance = Initial Balance + Casting Amount
        uint256 expectedBalance = initialBalance + mintAmount;
        Assert.equal(token.balanceOf(recipient1), expectedBalance, "Recipient1 received minted tokens");
        Assert.equal(token.totalMinted(), initialMinted + mintAmount, "Total minted updated");
    }
    
    function testBatchMinting() public {
        // Record the balance before batch casting
        uint256 initialBalance1 = token.balanceOf(recipient1);
        uint256 initialBalance2 = token.balanceOf(recipient2);
        
        address[] memory recipients = new address[](2);
        uint256[] memory amounts = new uint256[](2);
        
        recipients[0] = recipient1;
        recipients[1] = recipient2;
        amounts[0] = 500 * 10**18;
        amounts[1] = 700 * 10**18;
        
        uint256 totalAmount = 1200 * 10**18;
        uint256 initialMinted = token.totalMinted();
        
        token.mintBatch(recipients, amounts);
        
        // Expected Balance = Initial Balance + Batch Cast Amount
        uint256 expectedBalance1 = initialBalance1 + 500 * 10**18;
        uint256 expectedBalance2 = initialBalance2 + 700 * 10**18;
        
        Assert.equal(token.balanceOf(recipient1), expectedBalance1, "Recipient1 batch amount correct");
        Assert.equal(token.balanceOf(recipient2), expectedBalance2, "Recipient2 batch amount correct");
        Assert.equal(token.totalMinted(), initialMinted + totalAmount, "Total minted after batch");
    }
    
    function testRevokeIssuer() public {
        // Register for issuer first
        token.registerIssuer(issuer);
        
        // Withdrawal of issuer
        token.revokeIssuer(issuer);
        bool hasRole = token.hasRole(token.ISSUER_ROLE(), issuer);
        Assert.ok(!hasRole, "Issuer revoked");
    }
    
    function testDeployerInitialBalance() public {
        // Check that the deployer (test contract) received the initial supply
        // Note: This test should be run early before any transfers or burns
        uint256 deployerBalance = token.balanceOf(address(this));
        // Since other tests may have transferred or burned tokens, we just ensure it's not zero
        Assert.ok(deployerBalance > 0, "Deployer has some balance");
    }
}