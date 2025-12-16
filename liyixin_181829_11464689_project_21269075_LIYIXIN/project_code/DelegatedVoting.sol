// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./BaseVoting.sol";

contract DelegatedVoting is BaseVoting {
    // Delegation information: each address can only delegate to one address
    mapping(address => address) public delegations;
    
    event Delegated(address indexed delegator, address indexed delegate);
    event Undelegated(address indexed delegator);
    
    // Constructor: supports custom voting time
    constructor(
        address _initialOwner, 
        address _tokenAddress,
        uint256 _votingDuration
    ) 
        BaseVoting(_initialOwner, _tokenAddress, _votingDuration) 
    {
        // Simplified version doesn't need additional initialization
    }
    
    // Delegate voting rights to another address
    function delegate(address _delegate) external {
        require(_delegate != address(0), "Invalid delegate");
        require(_delegate != msg.sender, "Cannot delegate to self");
        require(governanceToken.balanceOf(msg.sender) > 0, "No tokens to delegate");
        
        // Record delegation relationship
        delegations[msg.sender] = _delegate;
        emit Delegated(msg.sender, _delegate);
    }
    
    // Cancel delegation
    function undelegate() external {
        require(delegations[msg.sender] != address(0), "Not delegated");
        
        delete delegations[msg.sender];
        emit Undelegated(msg.sender);
    }
    
    // Override vote function to handle delegation logic
    function vote(uint256 _proposalId, bool _support) external override {
        Proposal storage proposal = proposals[_proposalId];
        
        require(proposal.id == _proposalId, "Proposal does not exist");
        require(block.timestamp >= proposal.startTime && block.timestamp <= proposal.endTime, "Not in voting period");
        require(!hasVoted[_proposalId][msg.sender], "Already voted");
        
        // Calculate voting power
        uint256 votingPower = _getVotingPower(msg.sender, _proposalId);
        require(votingPower > 0, "No voting power");
        
        hasVoted[_proposalId][msg.sender] = true;
        
        if (_support) {
            proposal.forVotes += votingPower;
        } else {
            proposal.againstVotes += votingPower;
        }
        
        emit Voted(_proposalId, msg.sender, _support, votingPower);
    }
    
    // Calculate voting power (simplified version)
    function _getVotingPower(address _voter, uint256 _proposalId) internal override returns (uint256) {
        address delegateOf = delegations[_voter];
        
        // If user delegated to someone else
        if (delegateOf != address(0)) {
            // Only the delegate can vote
            require(msg.sender == delegateOf, "Only delegate can vote");
            return governanceToken.balanceOf(_voter);
        }
        
        // Otherwise use own token balance
        return governanceToken.balanceOf(_voter);
    }
    
    // Check passing criteria: simple majority
    function _checkPassingCriteria(uint256 _proposalId) internal override returns (bool) {
        Proposal storage proposal = proposals[_proposalId];
        return proposal.forVotes > proposal.againstVotes;
    }
    
    // Execute proposal logic
    function _executeProposalLogic(uint256) internal override returns (bool) {
        return true; // Simplified version doesn't perform specific operations
    }
    
    // Check if user can vote
    function canVote(address _voter, uint256 _proposalId) external view returns (bool) {
        if (proposals[_proposalId].id != _proposalId) return false;
        if (block.timestamp < proposals[_proposalId].startTime || 
            block.timestamp > proposals[_proposalId].endTime) return false;
        if (hasVoted[_proposalId][_voter]) return false;
        if (delegations[_voter] != address(0)) return false; // Delegated users cannot vote themselves
        
        return governanceToken.balanceOf(_voter) > 0;
    }
    
    // Get user's voting power
    function getVotingPower(address _voter) external view returns (uint256) {
        if (delegations[_voter] != address(0)) {
            return 0; // Delegated users have no direct voting power
        }
        return governanceToken.balanceOf(_voter);
    }
}