// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./SupplyToken.sol";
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
        // msg.sender is the test runner, not the admin address
        // But the contract constructor grants the role to msg.sender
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
        
        // Transfer tokens from admin address to recipient1
        token.transfer(recipient1, transferAmount);
        
        Assert.equal(token.balanceOf(recipient1), transferAmount, "Recipient1 received tokens");
    }
    
    function testApproveAndTransferFrom() public {
        uint256 approveAmount = 500 * 10**18;
        
        // Administrator authorizes recipient2 to use tokens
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
}