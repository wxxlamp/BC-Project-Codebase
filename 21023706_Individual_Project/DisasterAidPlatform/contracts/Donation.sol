// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./AdminManagement.sol";

contract Donation is AdminManagement {
    
    // ========== Organization Donation Data ==========
    
    OrgDonation[] public orgDonations;
    
    // ========== Donation Functions ==========
    
    function donateToEvent(string memory _eventName, address _recipient) 
        public 
        payable 
        eventMustExist(_eventName) 
        notFinalized(_eventName)
    {
        require(msg.value > 0, "Donation must be greater than 0");
        require(personalWhitelist[_recipient], "Unauthorized recipient");
        
        // SC-3: Added validation to ensure recipient belongs to this event
        require(
            keccak256(abi.encodePacked(eventRecipients[_eventName][_recipient].name)) != keccak256(abi.encodePacked("")),
            "Recipient not part of this event"
        );

        if (eventDonorContributions[_eventName][msg.sender] == 0) {
            eventDonors[_eventName].push(msg.sender);
        }
        
        eventDonorContributions[_eventName][msg.sender] += msg.value;
        eventDataMap[_eventName].totalFunds += msg.value;
        
        emit Donated(msg.sender, _eventName, msg.value);
    }
    
    function donateToOrganization(address _organization) public payable {
        require(msg.value > 0, "Donation must be greater than 0");
        require(organizationWhitelist[_organization], "Not an authorized organization");
        
        orgDonations.push(OrgDonation({
            donor: msg.sender,
            organization: _organization,
            amount: msg.value,
            adminApproved: false,
            orgApproved: false,
            finalized: false
        }));
        
        emit OrgDonationCreated(orgDonations.length - 1, msg.sender, _organization, msg.value);
    }
    
    function approveOrgDonation(uint256 _donationId) public {
        require(_donationId < orgDonations.length, "Invalid donation ID");
        OrgDonation storage donation = orgDonations[_donationId];
        require(!donation.finalized, "Donation already finalized");
        
        if (msg.sender == admin) {
            donation.adminApproved = true;
            emit OrgDonationApproved(_donationId, msg.sender);
        } else if (msg.sender == donation.organization) {
            donation.orgApproved = true;
            emit OrgDonationApproved(_donationId, msg.sender);
        } else {
            revert("Unauthorized approver");
        }
        
        if (donation.adminApproved && donation.orgApproved) {
            // Effects: Update state first
            donation.finalized = true;
            
            // Interactions: External call last
            (bool success, ) = payable(donation.organization).call{value: donation.amount}("");
            require(success, "Transfer to organization failed");
            
            emit OrgDonationFinalized(_donationId);
        }
    }
    
    // ========== View Functions ==========
    
    function getDonorContribution(string memory _eventName, address _donor) public view returns (uint256) {
        return eventDonorContributions[_eventName][_donor];
    }
    
    function getEventDonors(string memory _eventName) public view returns (address[] memory) {
        return eventDonors[_eventName];
    }
    
    function getOrgDonationStatus(uint256 _donationId) 
        public 
        view 
        returns (bool adminApproved, bool orgApproved, bool finalized) 
    {
        require(_donationId < orgDonations.length, "Invalid donation ID");
        OrgDonation memory donation = orgDonations[_donationId];
        return (donation.adminApproved, donation.orgApproved, donation.finalized);
    }
    
    // Structure to return donation info
    struct DonationInfo {
        string eventName;
        uint256 contribution;
    }
    
    function getMyDonations(string memory _eventName) public view returns (DonationInfo memory) {
        uint256 contribution = eventDonorContributions[_eventName][msg.sender];
        return DonationInfo({
            eventName: _eventName,
            contribution: contribution
        });
    }
}
