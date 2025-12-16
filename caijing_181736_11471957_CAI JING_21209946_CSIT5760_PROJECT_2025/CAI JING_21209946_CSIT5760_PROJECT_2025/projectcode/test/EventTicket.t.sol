// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/EventTicket.sol";

contract EventTicketTest is Test {
    EventTicket public ticket;
    
    address public admin = address(1);
    address public organizer = address(2);
    address public buyer1 = address(3);
    address public buyer2 = address(4);
    address public buyer3 = address(5);
    
    uint256 constant MAX_TICKETS = 100;
    uint256 constant TICKET_PRICE = 0.1 ether;
    uint256 constant EVENT_START_TIME = 30 days;
    uint256 constant EVENT_DURATION = 3 hours;
    
    function setUp() public {
        vm.startPrank(admin);
        
        ticket = new EventTicket(
            "Music Festival",
            "Stadium Arena",
            "MFEST",
            MAX_TICKETS,
            TICKET_PRICE,
            block.timestamp + EVENT_START_TIME,
            block.timestamp + EVENT_START_TIME + EVENT_DURATION
        );
        
        ticket.addOrganizer(organizer);
        vm.stopPrank();
        
        // Fund test accounts
        vm.deal(buyer1, 10 ether);
        vm.deal(buyer2, 10 ether);
        vm.deal(buyer3, 10 ether);
    }
    
    // ===================== CONSTRUCTOR TESTS ======================
    
    function test_Constructor() public view {
        assertEq(ticket.name(), "Music Festival Ticket");
        assertEq(ticket.symbol(), "MFEST");
        assertEq(ticket.decimals(), 0);
        // FIX: Changed from UPPER_CASE to mixedCase
        assertEq(ticket.maxTickets(), MAX_TICKETS);
        assertEq(ticket.ticketPrice(), TICKET_PRICE);
        assertTrue(ticket.hasRole(ticket.DEFAULT_ADMIN_ROLE(), admin));
        assertTrue(ticket.hasRole(ticket.ORGANIZER_ROLE(), admin));
    }
    
    // ===================== PRIMARY PURCHASE TESTS ======================
    
    function test_BuyTicket() public {
        vm.startPrank(buyer1);
        
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        assertEq(ticket.balanceOf(buyer1), 1);
        assertEq(ticket.totalSupply(), 1);
        assertEq(ticket.totalMinted(), 1);
        
        (string memory section, uint256 row, uint256 seatNumber) = 
            ticket.getSeatOf(buyer1);
        assertEq(section, "VIP");
        assertEq(row, 1);
        assertEq(seatNumber, 1);
        
        vm.stopPrank();
    }
    
    function test_BuyTicket_WithExcessPayment() public {
        vm.startPrank(buyer1);
        
        uint256 balanceBefore = buyer1.balance;
        ticket.buyTicket{value: 0.2 ether}("VIP", 1, 1);
        uint256 balanceAfter = buyer1.balance;
        
        // Should refund excess
        assertEq(balanceBefore - balanceAfter, TICKET_PRICE);
        assertEq(ticket.balanceOf(buyer1), 1);
        
        vm.stopPrank();
    }
    
    function test_RevertWhen_InsufficientPayment() public {
        vm.startPrank(buyer1);
        
        vm.expectRevert(EventTicket.InsufficientPayment.selector);
        ticket.buyTicket{value: 0.05 ether}("VIP", 1, 1);
        
        vm.stopPrank();
    }
    
    function test_RevertWhen_AlreadyOwnsTicket() public {
        vm.startPrank(buyer1);
        
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.expectRevert(EventTicket.AlreadyOwnsTicket.selector);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 2, 1);
        
        vm.stopPrank();
    }
    
    function test_RevertWhen_SeatAlreadyAllocated() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(buyer2);
        vm.expectRevert(EventTicket.SeatAlreadyAllocated.selector);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
    }
    
    function test_RevertWhen_InvalidSeatInfo() public {
        vm.startPrank(buyer1);
        
        vm.expectRevert(EventTicket.InvalidSeatInfo.selector);
        ticket.buyTicket{value: TICKET_PRICE}("", 1, 1);
        
        vm.expectRevert(EventTicket.InvalidSeatInfo.selector);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 0, 1);
        
        vm.expectRevert(EventTicket.InvalidSeatInfo.selector);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 0);
        
        vm.stopPrank();
    }
    
    function test_RevertWhen_MaxTicketsReached() public {
        // Create contract with only 2 tickets
        vm.startPrank(admin);
        EventTicket smallEvent = new EventTicket(
            "Small Event",
            "Small Venue",
            "SMALL",
            2,
            TICKET_PRICE,
            block.timestamp + EVENT_START_TIME,
            block.timestamp + EVENT_START_TIME + EVENT_DURATION
        );
        vm.stopPrank();
        
        vm.prank(buyer1);
        smallEvent.buyTicket{value: TICKET_PRICE}("A", 1, 1);
        
        vm.prank(buyer2);
        smallEvent.buyTicket{value: TICKET_PRICE}("A", 1, 2);
        
        vm.prank(buyer3);
        vm.expectRevert(EventTicket.MaxTicketsReached.selector);
        smallEvent.buyTicket{value: TICKET_PRICE}("A", 1, 3);
    }
    
    // ===================== TRANSFER TESTS ======================
    
    function test_Transfer() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(buyer1);
        ticket.transfer(buyer2, 1);
        
        assertEq(ticket.balanceOf(buyer1), 0);
        assertEq(ticket.balanceOf(buyer2), 1);
        
        (string memory section, uint256 row, uint256 seatNumber) = 
            ticket.getSeatOf(buyer2);
        assertEq(section, "VIP");
        assertEq(row, 1);
        assertEq(seatNumber, 1);
    }
    
    function test_RevertWhen_TransferToAddressWithTicket() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(buyer2);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 2);
        
        vm.prank(buyer1);
        vm.expectRevert(EventTicket.RecipientAlreadyOwnsTicket.selector);
        ticket.transfer(buyer2, 1);
    }
    
    function test_RevertWhen_TransferAfterEventStart() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Warp to after event start
        vm.warp(block.timestamp + EVENT_START_TIME + 1);
        
        vm.prank(buyer1);
        vm.expectRevert(EventTicket.TransfersNotAllowedAtThisTime.selector);
        ticket.transfer(buyer2, 1);
    }
    
    function test_RevertWhen_TransferAfterCheckIn() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Warp to event time
        vm.warp(block.timestamp + EVENT_START_TIME + 1 hours);
        
        vm.prank(organizer);
        ticket.checkIn(buyer1);
        
        vm.prank(buyer1);
        vm.expectRevert(EventTicket.AlreadyCheckedIn.selector);
        ticket.transfer(buyer2, 1);
    }
    
    // ===================== RESALE MARKET TESTS ======================
    
    function test_ListTicketForResale() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.15 ether);
        vm.stopPrank();
        
        assertTrue(ticket.isListedForResale(buyer1));
        assertEq(ticket.resalePrice(buyer1), 0.15 ether);
    }
    
    function test_CancelResaleListing() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.15 ether);
        ticket.cancelResaleListing();
        vm.stopPrank();
        
        assertFalse(ticket.isListedForResale(buyer1));
        assertEq(ticket.resalePrice(buyer1), 0);
    }
    
    function test_BuyResaleTicket() public {
        // Buyer1 purchases ticket
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Buyer1 lists for resale
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.15 ether);
        vm.stopPrank();
        
        uint256 buyer1BalanceBefore = buyer1.balance;
        uint256 feeRecipientBalanceBefore = admin.balance;
        
        // Buyer2 purchases from resale
        vm.prank(buyer2);
        ticket.buyResaleTicket{value: 0.15 ether}(buyer1);
        
        // Check ownership transferred
        assertEq(ticket.balanceOf(buyer1), 0);
        assertEq(ticket.balanceOf(buyer2), 1);
        
        // Check seat info transferred
        (string memory section, uint256 row, uint256 seatNumber) = 
            ticket.getSeatOf(buyer2);
        assertEq(section, "VIP");
        assertEq(row, 1);
        assertEq(seatNumber, 1);
        
        // Check payment distribution (5% fee)
        uint256 fee = (0.15 ether * 5) / 100;
        uint256 sellerAmount = 0.15 ether - fee;
        
        assertEq(buyer1.balance - buyer1BalanceBefore, sellerAmount);
        assertEq(admin.balance - feeRecipientBalanceBefore, fee);
        
        // Check listing cleared
        assertFalse(ticket.isListedForResale(buyer1));
    }
    
    function test_RevertWhen_BuyResaleTicket_NotListed() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(buyer2);
        vm.expectRevert("Ticket not for resale");
        ticket.buyResaleTicket{value: 0.15 ether}(buyer1);
    }
    
    function test_ResaleListingAutoDelistedOnTransfer() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.15 ether);
        vm.stopPrank();
        
        assertTrue(ticket.isListedForResale(buyer1));
        
        // Transfer ticket directly (not through resale)
        vm.prank(buyer1);
        ticket.transfer(buyer2, 1);
        
        // Listing should be auto-cleared
        assertFalse(ticket.isListedForResale(buyer1));
        assertEq(ticket.resalePrice(buyer1), 0);
    }
    
    // ===================== REFUND TESTS ======================
    
    function test_RefundTicket() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        uint256 balanceBefore = buyer1.balance;
        
        vm.prank(buyer1);
        ticket.refundTicket();
        
        // Check refund (90% of price, 10% fee)
        uint256 expectedRefund = (TICKET_PRICE * 90) / 100;
        assertEq(buyer1.balance - balanceBefore, expectedRefund);
        
        // Check ticket burned
        assertEq(ticket.balanceOf(buyer1), 0);
        assertEq(ticket.totalRefunded(), 1);
        
        // Check seat freed
        assertTrue(ticket.isSeatAvailable("VIP", 1, 1));
    }
    
    function test_RevertWhen_RefundAfterDeadline() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Warp past refund deadline
        // FIX: Changed from REFUND_DEADLINE to refundDeadline
        vm.warp(ticket.refundDeadline() + 1);
        
        vm.prank(buyer1);
        vm.expectRevert(EventTicket.RefundDeadlinePassed.selector);
        ticket.refundTicket();
    }
    
    function test_RevertWhen_RefundDisabled() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(admin);
        ticket.setRefundEnabled(false);
        
        vm.prank(buyer1);
        vm.expectRevert(EventTicket.RefundNotEnabled.selector);
        ticket.refundTicket();
    }
    
    // ===================== CHECK-IN TESTS ======================
    
    function test_CheckIn() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Warp to event time
        vm.warp(block.timestamp + EVENT_START_TIME + 1 hours);
        
        vm.prank(organizer);
        ticket.checkIn(buyer1);
        
        assertTrue(ticket.hasCheckedIn(buyer1));
        assertEq(ticket.totalUsed(), 1);
        assertEq(ticket.balanceOf(buyer1), 0); // Ticket burned
    }
    
    function test_RevertWhen_CheckInBeforeEventStart() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(organizer);
        vm.expectRevert(EventTicket.NotEventTime.selector);
        ticket.checkIn(buyer1);
    }
    
    function test_RevertWhen_CheckInAfterEventEnd() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Warp past event end
        vm.warp(block.timestamp + EVENT_START_TIME + EVENT_DURATION + 1);
        
        vm.prank(organizer);
        vm.expectRevert(EventTicket.NotEventTime.selector);
        ticket.checkIn(buyer1);
    }
    
    function test_RevertWhen_DoubleCheckIn() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.warp(block.timestamp + EVENT_START_TIME + 1 hours);
        
        vm.startPrank(organizer);
        ticket.checkIn(buyer1);
        
        // After check-in, ticket is burned, so it reverts with NoTicketOwned
        vm.expectRevert(EventTicket.NoTicketOwned.selector);
        ticket.checkIn(buyer1);
        vm.stopPrank();
    }
    
    // ===================== ADMIN TESTS ======================
    
    function test_CancelEvent() public {
        vm.prank(admin);
        ticket.cancelEvent();
        
        assertTrue(ticket.isEventCancelled());
    }
    
    function test_RevertWhen_BuyAfterCancellation() public {
        vm.prank(admin);
        ticket.cancelEvent();
        
        vm.prank(buyer1);
        vm.expectRevert(EventTicket.EventCancelled_.selector);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
    }
    
    function test_SetRefundFee() public {
        vm.prank(admin);
        ticket.setRefundFee(15);
        
        assertEq(ticket.refundFeePercent(), 15);
    }
    
    function test_WithdrawFunds() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        uint256 balanceBefore = admin.balance;
        uint256 contractBalance = address(ticket).balance;
        
        vm.prank(admin);
        ticket.withdrawFunds();
        
        assertEq(admin.balance - balanceBefore, contractBalance);
        assertEq(address(ticket).balance, 0);
    }
    
    function test_AddOrganizer() public {
        address newOrganizer = address(6);
        
        vm.prank(admin);
        ticket.addOrganizer(newOrganizer);
        
        assertTrue(ticket.hasRole(ticket.ORGANIZER_ROLE(), newOrganizer));
    }
    
    function test_RemoveOrganizer() public {
        vm.prank(admin);
        ticket.removeOrganizer(organizer);
        
        assertFalse(ticket.hasRole(ticket.ORGANIZER_ROLE(), organizer));
    }
    
    // ===================== VIEW FUNCTION TESTS ======================
    
    function test_GetMySeat() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(buyer1);
        (
            string memory section,
            uint256 row,
            uint256 seatNumber,
            uint256 price,
            ,
            bool checkedIn
        ) = ticket.getMySeat();
        
        assertEq(section, "VIP");
        assertEq(row, 1);
        assertEq(seatNumber, 1);
        assertEq(price, TICKET_PRICE);
        assertFalse(checkedIn);
    }
    
    function test_GetEventSummary() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        (
            uint256 soldTickets,
            uint256 remainingTickets,
            uint256 usedTickets,
            uint256 refundedTickets,
            uint256 price,
            bool cancelled
        ) = ticket.getEventSummary();
        
        assertEq(soldTickets, 1);
        assertEq(remainingTickets, MAX_TICKETS - 1);
        assertEq(usedTickets, 0);
        assertEq(refundedTickets, 0);
        assertEq(price, TICKET_PRICE);
        assertFalse(cancelled);
    }
    
    function test_VerifyTicket() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        (bool isValid, string memory message) = ticket.verifyTicket(buyer1);
        assertTrue(isValid);
        assertEq(message, "Valid ticket");
    }
    
    function test_VerifyTicket_NoTicket() public view {
        (bool isValid, string memory message) = ticket.verifyTicket(buyer1);
        assertFalse(isValid);
        assertEq(message, "No ticket owned");
    }
    
    // ===================== EDGE CASE TESTS ======================
    
    function test_MultiplePurchasesAndRefunds() public {
        // Buy 3 tickets
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("A", 1, 1);
        
        vm.prank(buyer2);
        ticket.buyTicket{value: TICKET_PRICE}("A", 1, 2);
        
        vm.prank(buyer3);
        ticket.buyTicket{value: TICKET_PRICE}("A", 1, 3);
        
        assertEq(ticket.totalMinted(), 3);
        assertEq(ticket.totalSupply(), 3);
        
        // Refund buyer2's ticket
        vm.prank(buyer2);
        ticket.refundTicket();
        
        assertEq(ticket.totalMinted(), 3); // Still 3 minted historically
        assertEq(ticket.totalSupply(), 2); // But only 2 in circulation
        assertEq(ticket.totalRefunded(), 1);
        
        // Seat should be available again
        assertTrue(ticket.isSeatAvailable("A", 1, 2));
    }
    
    function test_ComplexResaleScenario() public {
        // Buyer1 buys
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        // Buyer1 lists for resale
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.2 ether);
        vm.stopPrank();
        
        // Buyer2 buys from resale
        vm.prank(buyer2);
        ticket.buyResaleTicket{value: 0.2 ether}(buyer1);
        
        // Buyer2 needs to approve again before listing
        vm.startPrank(buyer2);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.25 ether);
        vm.stopPrank();
        
        // Buyer3 buys from buyer2
        vm.prank(buyer3);
        ticket.buyResaleTicket{value: 0.25 ether}(buyer2);
        
        // Final check
        assertEq(ticket.balanceOf(buyer3), 1);
        (string memory section,,) = ticket.getSeatOf(buyer3);
        assertEq(section, "VIP");
    }
    
    // ===================== ADDITIONAL TESTS ======================
    
    function test_RevertWhen_ListWithoutApproval() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.prank(buyer1);
        vm.expectRevert("Approve 1 ticket to contract first");
        ticket.listTicketForResale(0.15 ether);
    }
    
    function test_RevertWhen_ListWithZeroPrice() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        vm.expectRevert("Price must be greater than 0");
        ticket.listTicketForResale(0);
        vm.stopPrank();
    }
    
    function test_RevertWhen_BuyResaleWithIncorrectPrice() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(0.15 ether);
        vm.stopPrank();
        
        vm.prank(buyer2);
        vm.expectRevert("Incorrect ETH value sent");
        ticket.buyResaleTicket{value: 0.1 ether}(buyer1);
    }
    
    function test_ResaleFeeCalculation() public {
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        vm.startPrank(buyer1);
        ticket.approve(address(ticket), 1);
        ticket.listTicketForResale(1 ether);
        vm.stopPrank();
        
        uint256 adminBalanceBefore = admin.balance;
        uint256 buyer1BalanceBefore = buyer1.balance;
        
        vm.prank(buyer2);
        ticket.buyResaleTicket{value: 1 ether}(buyer1);
        
        // 5% fee = 0.05 ether
        uint256 expectedFee = 0.05 ether;
        uint256 expectedSellerAmount = 0.95 ether;
        
        assertEq(admin.balance - adminBalanceBefore, expectedFee);
        assertEq(buyer1.balance - buyer1BalanceBefore, expectedSellerAmount);
    }
    
    function test_IsSeatAvailable() public {
        assertTrue(ticket.isSeatAvailable("VIP", 1, 1));
        
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("VIP", 1, 1);
        
        assertFalse(ticket.isSeatAvailable("VIP", 1, 1));
    }
    
    function test_EventSummaryAfterMultipleOperations() public {
        // Buy 3 tickets
        vm.prank(buyer1);
        ticket.buyTicket{value: TICKET_PRICE}("A", 1, 1);
        vm.prank(buyer2);
        ticket.buyTicket{value: TICKET_PRICE}("A", 1, 2);
        vm.prank(buyer3);
        ticket.buyTicket{value: TICKET_PRICE}("A", 1, 3);
        
        // Refund 1 ticket
        vm.prank(buyer2);
        ticket.refundTicket();
        
        // Check-in 1 ticket
        vm.warp(block.timestamp + EVENT_START_TIME + 1 hours);
        vm.prank(organizer);
        ticket.checkIn(buyer1);
        
        (
            uint256 soldTickets,
            uint256 remainingTickets,
            uint256 usedTickets,
            uint256 refundedTickets,
            ,
        ) = ticket.getEventSummary();
        
        assertEq(soldTickets, 3);  // Total minted
        assertEq(remainingTickets, MAX_TICKETS - 1);  // Only 1 in circulation now
        assertEq(usedTickets, 1);
        assertEq(refundedTickets, 1);
    }
    
    // ===================== NEW TESTS FOR EDGE CASES ======================
    
    function test_GetSeatOf_RevertWhen_NoTicket() public {
        // FIX: Test the new custom error
        vm.expectRevert(EventTicket.AddressHasNoTicket.selector);
        ticket.getSeatOf(buyer1);
    }
    
    function test_EventTimeParameters() public view {
        // FIX: Changed from UPPER_CASE to mixedCase
        assertEq(ticket.eventStartTime(), block.timestamp + EVENT_START_TIME);
        assertEq(ticket.eventEndTime(), block.timestamp + EVENT_START_TIME + EVENT_DURATION);
    }
    
    function test_RefundDeadlineCalculation() public view {
        // FIX: Changed from REFUND_DEADLINE to refundDeadline
        // Refund deadline should be 7 days before event start
        uint256 expectedDeadline = block.timestamp + EVENT_START_TIME - 7 days;
        assertEq(ticket.refundDeadline(), expectedDeadline);
    }
    
    receive() external payable {}
}
