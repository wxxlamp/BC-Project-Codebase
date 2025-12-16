// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

abstract contract BaseVoting is Ownable {
    struct Proposal {
        uint256 id;
        address proposer;
        string description;
        uint256 startTime;
        uint256 endTime;
        uint256 forVotes;
        uint256 againstVotes;
        bool executed;
        bytes data;
    }

    IERC20 public governanceToken;
    mapping(uint256 => Proposal) public proposals;
    mapping(uint256 => mapping(address => bool)) public hasVoted;
    uint256 public proposalCount;
    uint256 public votingDuration;
    
    event ProposalCreated(uint256 indexed proposalId, address indexed proposer, string description);
    event Voted(uint256 indexed proposalId, address indexed voter, bool support, uint256 votes);
    event ProposalExecuted(uint256 indexed proposalId, bool success);
    
    constructor(address _initialOwner, address _tokenAddress, uint256 _duration) 
        Ownable(_initialOwner) 
    {
        governanceToken = IERC20(_tokenAddress);
        votingDuration = _duration;
    }
    
    function createProposal(string memory _description, bytes memory _data) external virtual returns (uint256) {
        require(governanceToken.balanceOf(msg.sender) > 0, "Must hold tokens to propose");
        
        proposalCount++;
        proposals[proposalCount] = Proposal({
            id: proposalCount,
            proposer: msg.sender,
            description: _description,
            startTime: block.timestamp,
            endTime: block.timestamp + votingDuration,
            forVotes: 0,
            againstVotes: 0,
            executed: false,
            data: _data
        });

        emit ProposalCreated(proposalCount, msg.sender, _description);
        return proposalCount;
    }
    
    // Modified to be virtual so subclasses can override
    function vote(uint256 _proposalId, bool _support) external virtual {
        Proposal storage proposal = proposals[_proposalId];
        require(block.timestamp >= proposal.startTime && block.timestamp <= proposal.endTime, "Not in voting period");
        require(!hasVoted[_proposalId][msg.sender], "Already voted");
        require(governanceToken.balanceOf(msg.sender) > 0, "No voting power");

        uint256 votingPower = _getVotingPower(msg.sender, _proposalId);
        hasVoted[_proposalId][msg.sender] = true;

        if (_support) {
            proposal.forVotes += votingPower;
        } else {
            proposal.againstVotes += votingPower;
        }

        emit Voted(_proposalId, msg.sender, _support, votingPower);
    }
    
    function executeProposal(uint256 _proposalId) external virtual {
        Proposal storage proposal = proposals[_proposalId];
        require(block.timestamp > proposal.endTime, "Voting not ended");
        require(!proposal.executed, "Already executed");
        require(_checkPassingCriteria(_proposalId), "Proposal did not pass");
        
        proposal.executed = true;
        
        bool success = _executeProposalLogic(_proposalId);
        
        emit ProposalExecuted(_proposalId, success);
    }
    
    // Abstract methods - must be implemented by subclasses
    function _getVotingPower(address _voter, uint256 _proposalId) internal virtual returns (uint256);
    function _checkPassingCriteria(uint256 _proposalId) internal virtual returns (bool);
    function _executeProposalLogic(uint256 _proposalId) internal virtual returns (bool);
    
    function getProposalStatus(uint256 _proposalId) external view returns (
        uint256 forVotes,
        uint256 againstVotes,
        bool executed,
        bool inProgress
    ) {
        Proposal storage p = proposals[_proposalId];
        return (
            p.forVotes,
            p.againstVotes,
            p.executed,
            block.timestamp >= p.startTime && block.timestamp <= p.endTime
        );
    }
    
    function setVotingDuration(uint256 _duration) external onlyOwner {
        votingDuration = _duration;
    }
    
    receive() external payable {
        revert("This contract does not accept ETH");
    }
    
    function rescueERC20(address _token, uint256 _amount) external onlyOwner {
        IERC20(_token).transfer(owner(), _amount);
    }
}