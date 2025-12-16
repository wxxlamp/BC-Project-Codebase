// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol"; // this import is automatically resolved by Remix
import "../contracts/CarbonOffsetToken.sol";

contract CarbonOffsetTokenTest {
    CarbonOffsetToken token;
    uint256 constant INITIAL_PRICE = 1000000000000000; // 0.001 ETH
    address admin;

    /// @dev Runs once before all tests
    function beforeAll() public {
        admin = address(this);

        // Deploy a new token contract
        token = new CarbonOffsetToken(INITIAL_PRICE);

        // Mint initial supply directly to the admin (this test contract)
        token.mint(admin, 1000);
    }

    function checkInitialSetup() public {
        Assert.equal(
            token.tokenPrice(),
            INITIAL_PRICE,
            "Initial price should be INITIAL_PRICE"
        );

        Assert.equal(
            token.issuerCount(),
            uint256(1),
            "Issuer count should be 1"
        );

        bool isAdmin = token.hasRole(token.ADMIN_ROLE(), admin);
        Assert.ok(isAdmin, "Deployer should have ADMIN_ROLE");
    }

    function checkMintedSupply() public {
        Assert.equal(
            token.balanceOf(admin),
            uint256(1000),
            "Admin balance should be 1000 after mint"
        );

        Assert.equal(
            token.totalSupply(),
            uint256(1000),
            "Total supply should be 1000 after mint"
        );

        Assert.equal(
            token.totalRetired(),
            uint256(0),
            "Total retired should initially be 0"
        );
    }

    function checkRetire() public {
        uint256 retireAmount = 200;

        token.retire(retireAmount);

        Assert.equal(
            token.balanceOf(admin),
            uint256(800),
            "Balance after retire should be 800"
        );

        Assert.equal(
            token.totalSupply(),
            uint256(800),
            "Total supply after retire should be 800"
        );

        Assert.equal(
            token.totalRetired(),
            retireAmount,
            "Total retired should be 200"
        );
    }

    function checkSetPrice() public {
        uint256 newPrice = 2 * INITIAL_PRICE;
        token.setPrice(newPrice);

        Assert.equal(
            token.tokenPrice(),
            newPrice,
            "New price should be updated"
        );
    }
}
