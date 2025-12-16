// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "remix_accounts.sol";
import "./SupplyChainIncentive.sol";
import "./TestToken.sol";

contract SupplyChainIncentiveRemixTest {
    SupplyChainIncentive sci;
    TestToken token;

    address manufacturer;
    address retailer;
    address unregistered;

    /// Runs once before all tests
    function beforeAll() public {
        // Deploy ERC20 reward token and main contract
        token = new TestToken();
        sci = new SupplyChainIncentive(address(token));

        // Get three test accounts from Remix
        manufacturer = TestsAccounts.getAccount(0);
        retailer     = TestsAccounts.getAccount(1);
        unregistered = TestsAccounts.getAccount(2);

        // Fund the SupplyChainIncentive contract with reward tokens
        token.transfer(address(sci), 1_000_000 * 10**18);
    }

    /// TC1: Admin registers manufacturer and retailer
    function testTC1_registerParticipants() public {
        sci.registerParticipant(manufacturer, "MANUFACTURER");
        sci.registerParticipant(retailer, "RETAILER");

        Assert.equal(
            sci.totalParticipants(),
            uint256(2),
            "Two participants should be registered"
        );
    }

    /// TC2: Unregistered user cannot update status
    /// #sender: account(2)
    function testTC2_unregisteredCannotUpdate() public {
        try sci.updateStatus("Invalid", 1) {
            Assert.ok(false, "Expected revert for unregistered user");
        } catch {
            Assert.ok(true, "Revert as expected");
        }
    }

    /// TC3: First update sets caller as product owner
    /// #sender: account(0)
    function testTC3_firstUpdateSetsOwner() public {
        sci.updateStatus("Manufactured", 1001);
        Assert.equal(
            sci.productOwner(1001),
            manufacturer,
            "Owner should be manufacturer"
        );
    }

    /// TC4: Non-owner cannot update existing product
    /// #sender: account(1)
    function testTC4_nonOwnerCannotUpdate() public {
        try sci.updateStatus("Illegal update", 1001) {
            Assert.ok(false, "Expected revert for non-owner");
        } catch {
            Assert.ok(true, "Revert as expected");
        }
    }

    /// TC5: Ownership transfer works (manufacturer -> retailer)
    /// #sender: account(0)
    function testTC5_transferOwnership() public {
        sci.transferOwnership(retailer, 1001);
        Assert.equal(
            sci.productOwner(1001),
            retailer,
            "Ownership should be transferred to retailer"
        );
    }

    /// TC6: Reward distribution increases retailer token balance
    function testTC6_rewardDistribution() public {
        uint256 beforeBalance = token.balanceOf(retailer);

        // Admin is msg.sender in constructor (this test contract),
        // so we call distributeReward without changing sender.
        sci.distributeReward(retailer, 100 * 10**18);

        uint256 afterBalance = token.balanceOf(retailer);
        Assert.equal(
            afterBalance - beforeBalance,
            100 * 10**18,
            "Reward amount incorrect"
        );
    }
}
