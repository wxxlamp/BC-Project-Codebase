// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";


/// @title Decentralized Racing Club Governance DAO
contract RacingClubDAO is Ownable {

    struct Proposal {
        address proposer;
        string ruleName;
        uint256 newValue;
        uint256 forVotes;
        uint256 againstVotes;
        bool executed;
    }

    mapping(bytes32 => uint256) public rules;          // rule registry
    mapping(bytes32 => bool) public ruleExists;        // rule validation
    mapping(uint256 => Proposal) public proposals;     // proposals
    mapping(uint256 => mapping(address => bool)) public hasVoted; // voter tracking

    mapping (address => bool) public isMember; // member check
    mapping(address => uint256) public votingPower; //voting power for each member
    uint256 public totalVotingPower;

    string[] public ruleNames; //string list for rules
    uint256 public nextProposalId; //proposal Id increnment

    // Events
    event RuleAdded(string ruleName, uint256 initialValue);
    event ProposalCreated(uint256 indexed id, address indexed proposer, string ruleName, uint256 newValue);
    event VoteCast(address indexed voter, uint256 indexed id, bool support, uint256 weight);
    event ProposalExecuted(uint256 indexed id, string ruleName, uint256 newValue);
    event MemberRegistered(address indexed member);
    event TokenMint(address indexed member, uint256 amount);
    
    /// @notice constructor, initializes the DAO by registering the deployer as the first member with 100 voting tokens, and sets default rule
    constructor() Ownable(msg.sender) {
        isMember[msg.sender] = true;
        emit MemberRegistered(msg.sender);
        votingPower[msg.sender] = 100;
        totalVotingPower += 100;
        emit TokenMint(msg.sender, 100);
        // Initialize default rules
        _addRule("laps", 20);
        _addRule("maxCars", 20);
        _addRule("entryFee", 1 ether);
    }

    /// @notice Allows the owner to register new members into the Racing DAO.
    /// @param member The member to be add.
    function registerMember(address member) external onlyOwner {
        require(member != address(0), "Zero address");
        require(!isMember[member], "Already registered");
        isMember[member] = true;
        emit MemberRegistered(member);
    }

    /// @notice owner can mint voting tokens to registered members, increasing their voting power and total voting power.
    /// @param member The member to add certain amont of voting tokens.
    /// @param amount The amount to be mint to the member.
    function mint(address member, uint256 amount) external onlyOwner {
        require(member != address(0), "Zero address");
        require(isMember[member], "Not a registered member");
        require(amount > 0, "Amount must be positive");
        votingPower[member] += amount;
        totalVotingPower += amount;
        emit TokenMint(member, amount);
    }

    /// @notice Internal helper to add rule
    /// @param ruleName The rule name
    /// @param initialValue The init value of added rule
    function _addRule(string memory ruleName, uint256 initialValue) internal {
        bytes32 key = keccak256(bytes(ruleName));
        require(!ruleExists[key], "Rule already exists");
        rules[key] = initialValue;
        ruleExists[key] = true;
        ruleNames.push(ruleName);
        emit RuleAdded(ruleName, initialValue);
    }

    /// @notice Admin can add new rules
    /// @param ruleName The rule name
    /// @param initialValue The init value of added rule
    function addRule(string memory ruleName, uint256 initialValue) external onlyOwner {
        _addRule(ruleName, initialValue);
    }

    /// @notice Submit a proposal to change a rule
    /// @param ruleName The rule name that going to change by voting
    /// @param newValue The new value of chosen rule
    function proposeRuleChange(string memory ruleName, uint256 newValue) external returns (uint256) {
        require(isMember[msg.sender], "Not a registered member");
        bytes32 key = keccak256(bytes(ruleName));
        require(ruleExists[key], "Rule does not exist");

        uint256 id = nextProposalId++;
        proposals[id] = Proposal({
            proposer: msg.sender,
            ruleName: ruleName,
            newValue: newValue,
            forVotes: 0,
            againstVotes: 0,
            executed: false
        });

        emit ProposalCreated(id, msg.sender, ruleName, newValue);
        return id;
    }

    /// @notice Vote for or against a proposal
    /// @param proposalId The Id of proposal to vote
    /// @param support The bool repersenting support or not, true -> support, false -> against
    function vote(uint256 proposalId, bool support) external {
        require(isMember[msg.sender], "Not a registered member");
        Proposal storage p = proposals[proposalId];
        require(p.proposer != address(0), "Proposal does not exist");
        require(!p.executed, "Already executed");
        require(!hasVoted[proposalId][msg.sender], "Already voted");

        uint256 weight = votingPower[msg.sender];
        require(weight > 0, "No voting power");

        if (support) {
            p.forVotes += weight;
        } else {
            p.againstVotes += weight;
        }

        hasVoted[proposalId][msg.sender] = true;
        emit VoteCast(msg.sender, proposalId, support, weight);

        if (p.forVotes > totalVotingPower / 2) {
            _execute(proposalId);
        }
    }

    /// @notice Execute proposal if approved
    /// @param proposalId The Id of proposal to execute
    function _execute(uint256 proposalId) internal {
        Proposal storage p = proposals[proposalId];
        require(!p.executed, "Already executed");

        rules[keccak256(bytes(p.ruleName))] = p.newValue;
        p.executed = true;

        emit ProposalExecuted(proposalId, p.ruleName, p.newValue);
    }

    ///getter functions ---------------------------------------------------------------------------------------

    /// @notice Query voting power of a member
    /// @param member The address of member to be checked
    function getVotingPower(address member) external  view  returns (uint256){
        require(isMember[member], "Not a registered member");
        return votingPower[member];
    }

    /// @notice Retrieve all rule names by strings
    function getAllRuleNames() external view returns (string[] memory) {
        return ruleNames;
    }

    /// @notice Query current rule value
    /// @param ruleName The string of rule to be checked
    function getRule(string memory ruleName) external view returns (uint256) {
        bytes32 key = keccak256(bytes(ruleName));
        require(ruleExists[key], "Rule does not exist");
        return rules[key];
    }

    /// @notice Query proposal details
    /// @param id The id of Proposal to be checked
    function getProposal(uint256 id) external view returns 
    (
        address proposer, string memory ruleName, uint256 newValue, uint256 forVotes, uint256 againstVotes, bool executed
    ) 
    {
        Proposal storage p = proposals[id];
        proposer = p.proposer;
        ruleName = p.ruleName;
        newValue = p.newValue;
        forVotes = p.forVotes;
        againstVotes = p.againstVotes;
        executed = p.executed;
    }
}
