// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol"; // Remix testing library
import "../contracts/EDUToken.sol";

contract EDUTokenTest {
    EDUToken token;
    address admin;
    address institution;
    address student;
    
    // Setup function - runs before all tests
    function beforeAll() public {
        admin = address(this);
        institution = address(0x123);
        student = address(0x456);
        
        token = new EDUToken();
    }
    
    // Test constructor and initialization
    function testConstructor() public {
        // Test token name and symbol
        Assert.equal(token.name(), "Academic Verification Token", "Name should be correct");
        Assert.equal(token.symbol(), "EDU", "Symbol should be correct");
        
        // Test admin role
        bytes32 adminRole = token.DEFAULT_ADMIN_ROLE();
        Assert.ok(token.hasRole(adminRole, admin), "Deployer should be admin");
        
        // Test minter role
        bytes32 minterRole = token.MINTER_ROLE();
        Assert.ok(token.hasRole(minterRole, admin), "Deployer should be minter");
    }
    
    // Test minting function
    function testMintFunction() public {
        uint256 initialSupply = token.totalSupply();
        uint256 mintAmount = 1000 * 10**18;
        
        // Admin mints tokens
        token.mint(student, mintAmount);
        
        // Test total supply
        Assert.equal(token.totalSupply(), initialSupply + mintAmount, "Total supply should increase");
        
        // Test balance
        Assert.equal(token.balanceOf(student), mintAmount, "Student should receive tokens");
    }
    
    // Test ERC20 transfer function
    function testERC20Transfer() public {
        // Mint some tokens first
        token.mint(admin, 1000 * 10**18);
        
        // Transfer test
        uint256 transferAmount = 500 * 10**18;
        bool success = token.transfer(student, transferAmount);
        
        Assert.ok(success, "Transfer should succeed");
        Assert.equal(token.balanceOf(student), transferAmount, "Student should receive tokens");
        Assert.equal(token.balanceOf(admin), 500 * 10**18, "Admin balance should decrease");
    }
    
    // Test burn function
    function testBurnFunction() public {
        // Mint tokens first
        token.mint(admin, 1000 * 10**18);
        uint256 initialSupply = token.totalSupply();
        uint256 initialBalance = token.balanceOf(admin);
        
        // Burn tokens
        uint256 burnAmount = 200 * 10**18;
        token.burn(burnAmount);
        
        // Test total supply
        Assert.equal(token.totalSupply(), initialSupply - burnAmount, "Total supply should decrease");
        
        // Test balance
        Assert.equal(token.balanceOf(admin), initialBalance - burnAmount, "Admin balance should decrease");
    }
    
    // Test approve and transferFrom
    function testApproveAndTransferFrom() public {
        // Mint tokens
        token.mint(admin, 1000 * 10**18);
        
        // Approve institution to spend tokens
        uint256 allowanceAmount = 300 * 10**18;
        token.approve(institution, allowanceAmount);
        
        // Check allowance
        Assert.equal(token.allowance(admin, institution), allowanceAmount, "Allowance should be set");
        
        // Note: In Remix tests, we can't easily call transferFrom from different address
        // This is a limitation of Remix testing framework
    }
    
    // Test decimals
    function testDecimals() public {
        Assert.equal(token.decimals(), 18, "Decimals should be 18");
    }
}