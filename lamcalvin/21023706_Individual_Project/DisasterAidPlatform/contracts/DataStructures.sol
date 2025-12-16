// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract DataStructures {
    
   // ========== Enumerations ==========
    
    enum IdentityType { Personal, Organization }
    enum Severity { Severe, Emergency, Fair }
    enum RegisterStatus { Pending, Approved, Rejected, NoLongerRecipient }
    
    // ========== Structs ==========
    
    // Register 
    struct RegisterInfo {
        string name;
        address addr;
        IdentityType identity;
        string eventName;
        Severity severity;
        RegisterStatus status;
        uint256 timestamp;
    }
    
    //Personal Recipient
    struct PersonalRecipient {
        string name;
        address addr;
        Severity severity;
        bool hasClaimed;
    }
    
    //Organization Recipient
    struct OrganizationRecipient {
        string name;
        address addr;
        bool isWhitelisted;
    }
    
    //Event
    struct EventData {
        string name;
        bool isActive;
        uint256 totalFunds;
        uint256 deadline;
        uint256 recipientCount;
        uint256 severeCount;
        uint256 emergencyCount;
        uint256 fairCount;
        bool isFinalized;
    }
    
    //Organization Donation
    struct OrgDonation {
        address donor;
        address organization;
        uint256 amount;
        bool adminApproved;
        bool orgApproved;
        bool finalized;
    }
    
    //Constant
    
    uint256 public constant MAX_RECIPIENTS = 100;
    
    //Events
    
    event Registered(address indexed recipient, IdentityType identity, string eventName);
    event StatusUpdated(address indexed recipient, RegisterStatus status);
    event EventAdded(string eventName, uint256 deadline);
    event EventRemoved(string eventName);
    event DeadlineUpdated(string eventName, uint256 newDeadline);
    event Donated(address indexed donor, string eventName, uint256 amount);
    event FundsDistributed(string eventName, uint256 totalAmount);
    event SurplusReturned(address indexed donor, uint256 amount);
    event OrgDonationCreated(uint256 indexed donationId, address donor, address org, uint256 amount);
    event OrgDonationApproved(uint256 indexed donationId, address approver);
    event OrgDonationFinalized(uint256 indexed donationId);
    event RecipientRemoved(address indexed recipient, string eventName);
}
