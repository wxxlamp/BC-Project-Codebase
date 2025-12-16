// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../contracts/EduCred.sol";

contract EduCredFuzz is Test {
    EduCred internal token;
    address internal admin = address(0xA11CE);
    address internal bob   = address(0xB0B);
    address internal payout = address(0xBEEF);
    uint256 internal constant INITIAL_PRICE = 1e14; // 0.0001 ETH per credit to keep cost small in fuzz

    function setUp() public {
        vm.deal(admin, 100 ether);
        vm.deal(bob, 50 ether);
        vm.prank(admin);
        token = new EduCred(INITIAL_PRICE, payout);
    }

    function testFuzz_BuyTokensExact(uint96 tokens) public {
        // Bound tokens to a reasonable range [1, 1e6]
        uint256 t = bound(uint256(tokens), 1, 1_000_000);
        uint256 cost = t * INITIAL_PRICE;

        // Ensure bob has enough ETH for the purchase
        vm.assume(cost <= bob.balance);

        vm.prank(bob);
        token.buyTokens{value: cost}(t);

        assertEq(token.balanceOf(bob), t);
        assertEq(address(token).balance, cost);
    }

    function testFuzz_TransferAfterBuy(uint96 tokens, uint96 spend) public {
        uint256 t = bound(uint256(tokens), 1, 1_000_000);
        uint256 s = bound(uint256(spend), 0, t);
        uint256 cost = t * INITIAL_PRICE;
        vm.assume(cost <= bob.balance);

        vm.prank(bob);
        token.buyTokens{value: cost}(t);

        address carol = address(0xC0FFEE);
        vm.prank(bob);
        token.transfer(carol, s);

        assertEq(token.balanceOf(bob), t - s);
        assertEq(token.balanceOf(carol), s);
    }
}
