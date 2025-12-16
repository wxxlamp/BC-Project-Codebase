// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Script.sol";
import "../src/EventTicket.sol";

contract DeployEventTicket is Script {
    
    function run() external returns (EventTicket) {
        string memory eventName = "Music Festival 2025";
        string memory eventVenue = "Stadium Arena";
        string memory tokenSymbol = "MFEST";
        uint256 maxTickets = 1000;
        uint256 ticketPrice = 0.1 ether;
        uint256 eventStartTime = block.timestamp + 30 days;
        uint256 eventEndTime = eventStartTime + 6 hours;
        
        vm.startBroadcast();
        
        EventTicket ticket = new EventTicket(
            eventName,
            eventVenue,
            tokenSymbol,
            maxTickets,
            ticketPrice,
            eventStartTime,
            eventEndTime
        );
        
        vm.stopBroadcast();
        
        console.log("EventTicket deployed at:");
        console.logAddress(address(ticket));
        
        return ticket;
    }
}
