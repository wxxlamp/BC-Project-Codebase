// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import "remix_tests.sol";     // Remix built-in testing library
import "remix_accounts.sol";  // Provides test accounts
import "../contracts/MahjongToken.sol";

contract MahjongTokenTest {
    MahjongToken token;
    address owner;
    address admin2;
    address user1;

    function beforeAll() public {
        owner = TestsAccounts.getAccount(0);
        admin2 = TestsAccounts.getAccount(1);
        user1 = TestsAccounts.getAccount(2);

        // Deploy contract — constructor sets owner as admin
        token = new MahjongToken();
    }

    /// ============ Minting Tests ============
    /// #sender: account-0
    /// #value: 10
    function testMint() public payable {
        Assert.equal(msg.sender, TestsAccounts.getAccount(0), "wrong sender in checkSenderIs0AndValueis10");
        Assert.equal(msg.value, 10, "wrong value in checkSenderIs0AndValueis10");
        (bool success, ) = address(token).call{value: 10}("");
        Assert.ok(success, "ETH transfer failed");
    }

    /// ============ Admin Management Tests ============
    /// #sender: account-0  
    /// #value: 10
    function testAddAdmin() public {
        token.addAdmin(admin2);
        Assert.equal(token.isAdmin(admin2), true, "");
    }

    /// ============ Brun Tests ============
    /// #sender: account-0  
    /// #value: 10
    function testBurnTokens() public payable {
        Assert.equal(msg.sender, TestsAccounts.getAccount(0), "wrong sender in checkSenderIs0AndValueis10");
        Assert.equal(msg.value, 10, "wrong value in checkSenderIs0AndValueis10");
        (bool success, ) = address(token).call{value: 10}("");
        Assert.ok(success, "Mint to user1 failed");
        token.burnTokens(address(this), 10);
    }

}