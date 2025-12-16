// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
/*
this contract is for data storage of the funding system.
*/
abstract contract CrowdfundingStorage {
    //some constants
    uint256 internal constant MIN_DURATION = 7 days;
    uint256 internal constant MAX_DURATION = 365 days;
    uint256 internal constant BASIS_POINTS = 10000;
    
    // project status
    enum ProjectStatus { Active, Completed, Failed, Frozen }
    
    // project structure
    struct Project {
        address creator;    //creator address
        uint96 fundingGoal; //amount goal of money the creator wants to raise
        uint96 amountRaised;//the amount has already been raised
        uint40 deadline;    //project deadline
        uint40 createdAt;   //project creation time
        uint16 donorCount;  //how many donors
        ProjectStatus status;//project status
        bool allowAnonymous;    //if allow anonymous donation
    }
    //donation structure
    struct Donation {
        uint96 amount;  //donation amount
        uint32 timestamp;//donation time
        address donor;  //donor address
    }
    //expense structure
    struct Expense {
        bytes32 receiptHash; //receipt hash
        uint96 amount;      //expense value
        uint32 timestamp;   //expense happend at waht time
        address recipient;  //spent money to whom
    }
    
    // projects number count
    uint256 public projectCount;
    address public immutable treasury;//receive money
    address public immutable feeManager;//manage contract
    uint256 public platformFee = 50;  //platform fee 0.5%
    
    // data
    mapping(uint256 => Project) public projects;//projects: projectid -> struct project
    mapping(uint256 => bytes32[]) public projectDocuments;//project proof and info documents: projectid -> document bytes
    mapping(uint256 => Expense[]) public projectExpenses; //project expenses by the proposer: projectid -> expense info
    mapping(bytes32 => bool) public usedHashes;//for receipt not be used for many times
    mapping(uint256 => bool) public frozenProjects;//frozen project in emergent cases
    mapping(uint256 => Donation[]) public projectDonations;//donations to project : projectid -> donations list
    mapping(uint256 => mapping(address => uint256)) public donorTotalByProject;//donation amount of donors for each project
    mapping(uint256 => uint256) public withdrawalNonce;// projectid -> withdraw nounce to enable verification
    
    // for governance
    address[] public approvers;//committee to approve large amount transfer
    uint256 public requiredApprovals;//required num of people to make committee
    mapping(address => bool) public verifiedInstitutions;//verified institution to be destination of transferring


}
