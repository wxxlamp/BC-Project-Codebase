// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.21;

import "forge-std/Test.sol";
import "../src/SkinEscrow.sol"; // 假设合约在 src 目录下
// import {Test} from "forge-std/Test.sol";
// import {EscrowSystem} from "D:/SCUT/HK_Msc/HKUST_IT/BlockChain/coverage/src/SkinEscrow.sol";//../src/SkinEscrow.sol";//src\SkinEscrow.sol
contract SkinEscrowTest is Test {
    SkinEscrow public escrow;
    address seller = address(0x1);
    address buyer = address(0x2);
    address oracle = address(0x3);
    address owner = address(0xABCD);
    function setUp() public {
        vm.prank(owner);
        escrow = new SkinEscrow(oracle);
    }

    function test_CreateTrade() public {
        vm.startPrank(seller);
        uint256 tradeId = escrow.createTrade(
            buyer,
            1 ether,
            7, // 7天
            1001,
            2002,
            3003
        );
        vm.stopPrank();

        (address _seller, address _buyer, uint256 _price, uint256 _itemHash, SkinEscrow.TradeStatus status, uint256 deadline) = escrow.trades(tradeId);
        assertEq(_seller, seller);
        assertEq(_buyer, buyer);
        assertEq(_price, 1 ether);
        // assertEq(status, uint8(SkinEscrow.TradeStatus.Created));
        assertEq(uint(status), uint(SkinEscrow.TradeStatus.Created));
        assertGt(deadline, block.number);
        assertEq(_itemHash, uint256(keccak256(abi.encodePacked(uint256(1001), uint256(2002), uint256(3003)))));
    }

    function test_FundTrade() public {
        vm.startPrank(seller);
        uint256 tradeId = escrow.createTrade(buyer, 1 ether, 7, 1, 2, 3);
        vm.stopPrank();

        vm.deal(buyer, 2 ether);
        vm.startPrank(buyer);
        escrow.fundTrade{value: 1 ether}(tradeId);
        vm.stopPrank();
        assertEq(address(escrow).balance, 1 ether);
        (, , , , SkinEscrow.TradeStatus status, ) = escrow.trades(tradeId);
        // assertEq(status, uint8(SkinEscrow.TradeStatus.Funded));
        assertEq(uint(status), uint(SkinEscrow.TradeStatus.Funded));
    }

    function test_ConfirmDelivery() public {
        vm.startPrank(seller);
        uint256 tradeId = escrow.createTrade(buyer, 1 ether, 7, 1, 2, 3);
        vm.stopPrank();
        
        vm.deal(buyer, 2 ether);
        vm.startPrank(buyer);
        escrow.fundTrade{value: 1 ether}(tradeId);
        vm.stopPrank();

        vm.startPrank(seller);
        vm.expectRevert(bytes("Only oracle can call"));
        escrow.confirmDelivery(tradeId);
        vm.stopPrank();

        vm.startPrank(oracle);
        escrow.confirmDelivery(tradeId);
        vm.stopPrank();

        // (, , , , uint8 status, ) = escrow.trades(tradeId);
        // assertEq(status, uint8(SkinEscrow.TradeStatus.Delivered));
        (, , , , SkinEscrow.TradeStatus status, ) = escrow.trades(tradeId);
        assertEq(uint(status), uint(SkinEscrow.TradeStatus.Delivered));
    }

    function test_RefundAfterDeadline() public {
        vm.startPrank(seller);
        uint256 tradeId = escrow.createTrade(buyer, 1 ether, 1, 1, 2, 3); // deadline = 1 DAY
        vm.stopPrank();

        vm.deal(buyer, 2 ether);
        vm.startPrank(buyer);
        escrow.fundTrade{value: 1 ether}(tradeId);
        vm.stopPrank();
        assertEq(buyer.balance, 1 ether);
        vm.startPrank(buyer);
        vm.expectRevert(bytes("Deadline not passed"));
        escrow.refundTrade(tradeId);
        vm.stopPrank();
        
        vm.roll(block.number + 100000);

        vm.startPrank(buyer);
        escrow.refundTrade(tradeId);
        vm.stopPrank();

        (, , , , SkinEscrow.TradeStatus status, ) = escrow.trades(tradeId);
        assertEq(uint(status), uint8(SkinEscrow.TradeStatus.Refunded));
        assertEq(buyer.balance, 2 ether);
    }
    function test_setOracle() public {
        address newOracle = address(0x4);
        address zeroAddress = address(0x0);
        // normal update test
        vm.prank(owner);
        escrow.updateOracle(newOracle);
        vm.prank(owner);
        assertEq(escrow.oracle(), newOracle);
        // zero address test
        vm.prank(owner);
        vm.expectRevert(bytes("Oracle cannot be zero"));
        escrow.updateOracle(zeroAddress);
        // only owner test
        vm.prank(address(0x9999)); 
        vm.expectRevert("Only owner can call");
        escrow.updateOracle(address(0x5678));
    }
   
    function test_FullTradeLifecycle() public {
        // seller create a trade
        vm.startPrank(seller);
        uint256 tradeId = escrow.createTrade(buyer, 2 ether, 30, 11, 22, 33); // 30天
        vm.stopPrank();

        // buyer deposit funds
        vm.deal(buyer, 5 ether);
        vm.startPrank(buyer);
        escrow.fundTrade{value: 2 ether}(tradeId);
        vm.stopPrank();

        // Oracle confirm delivery
        vm.startPrank(oracle);
        escrow.confirmDelivery(tradeId);
        vm.stopPrank();


        (, , , , SkinEscrow.TradeStatus statusBefore, ) = escrow.trades(tradeId);
        assertEq(uint(statusBefore), uint8(SkinEscrow.TradeStatus.Delivered));

        // orcale settle trade
        uint256 sellerBalanceBefore = seller.balance;
        vm.startPrank(seller);
        vm.expectRevert(bytes("Only oracle can call"));
        escrow.settleTrade(tradeId);
        vm.stopPrank();
        vm.startPrank(oracle);
        escrow.settleTrade(tradeId);
        vm.stopPrank();
        uint256 sellerBalanceAfter = seller.balance;

        assertEq(sellerBalanceAfter, sellerBalanceBefore + 2 ether);
        
        (, , , , SkinEscrow.TradeStatus statusAfter, ) = escrow.trades(tradeId);
        assertEq(uint(statusAfter), uint8(SkinEscrow.TradeStatus.Settled));
}

}
