// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./BaseVoting.sol";

contract QuorumBasedVoting is BaseVoting {
    uint256 public quorumPercentage;
    uint256 public totalTokenSupply;
    
    event QuorumSet(uint256 newPercentage);
    event TotalSupplyUpdated(uint256 oldTotalSupply, uint256 newTotalSupply);
    
    constructor(
        address _initialOwner, 
        address _tokenAddress, 
        uint256 _totalSupply,
        uint256 _votingDuration,
        uint256 _initialQuorumPercentage
    ) 
        BaseVoting(_initialOwner, _tokenAddress, _votingDuration) 
    {
        require(_initialQuorumPercentage > 0 && _initialQuorumPercentage <= 100, "Invalid quorum percentage");
        require(_totalSupply > 0, "Total supply must be greater than 0");
        
        quorumPercentage = _initialQuorumPercentage;
        totalTokenSupply = _totalSupply;
    }
    
    function _getVotingPower(address _voter, uint256) internal override returns (uint256) {
        return governanceToken.balanceOf(_voter);
    }
    
    function _checkPassingCriteria(uint256 _proposalId) internal override returns (bool) {
        Proposal storage proposal = proposals[_proposalId];
        
        // Check quorum
        uint256 totalVoted = proposal.forVotes + proposal.againstVotes;
        uint256 quorumRequired = (totalTokenSupply * quorumPercentage) / 100;
        
        require(totalVoted >= quorumRequired, "Quorum not reached");
        return proposal.forVotes > proposal.againstVotes;
    }
    
    function _executeProposalLogic(uint256) internal override returns (bool) {
        return true;
    }
    
    // Set quorum percentage
    function setQuorumPercentage(uint256 _percentage) external onlyOwner {
        require(_percentage > 0 && _percentage <= 100, "Invalid percentage");
        quorumPercentage = _percentage;
        emit QuorumSet(_percentage);
    }
    
    // Update total supply (when new tokens are minted)
    function updateTotalSupply(uint256 newTotalSupply) external onlyOwner {
        require(newTotalSupply > 0, "Total supply must be greater than 0");
        emit TotalSupplyUpdated(totalTokenSupply, newTotalSupply);
        totalTokenSupply = newTotalSupply;
    }
    
    // Get quorum status
    function getQuorumStatus(uint256 _proposalId) external view returns (
        uint256 current, 
        uint256 required, 
        bool met,
        uint256 percentage
    ) {
        Proposal storage p = proposals[_proposalId];
        require(p.id == _proposalId, "Proposal does not exist");
        
        uint256 totalVoted = p.forVotes + p.againstVotes;
        uint256 requiredQuorum = (totalTokenSupply * quorumPercentage) / 100;
        
        return (
            totalVoted, 
            requiredQuorum, 
            totalVoted >= requiredQuorum,
            quorumPercentage
        );
    }
    
    // Get voting progress information
    function getVotingProgress(uint256 _proposalId) external view returns (
        uint256 forVotes,
        uint256 againstVotes,
        uint256 totalVotes,
        uint256 quorumRequired,
        uint256 quorumProgress, // Percentage progress
        bool quorumMet
    ) {
        Proposal storage p = proposals[_proposalId];
        require(p.id == _proposalId, "Proposal does not exist");
        
        uint256 _totalVoted = p.forVotes + p.againstVotes;
        uint256 _quorumRequired = (totalTokenSupply * quorumPercentage) / 100;
        uint256 _quorumProgress = _quorumRequired > 0 ? 
            (_totalVoted * 100) / _quorumRequired : 0;
        
        return (
            p.forVotes,
            p.againstVotes,
            _totalVoted,
            _quorumRequired,
            _quorumProgress,
            _totalVoted >= _quorumRequired
        );
    }
    
    // Check if proposal meets quorum (without execution)
    function checkQuorum(uint256 _proposalId) external view returns (bool) {
        Proposal storage p = proposals[_proposalId];
        require(p.id == _proposalId, "Proposal does not exist");
        
        uint256 totalVoted = p.forVotes + p.againstVotes;
        uint256 quorumRequired = (totalTokenSupply * quorumPercentage) / 100;
        
        return totalVoted >= quorumRequired;
    }
    
    // Get quorum configuration information
    function getQuorumConfig() external view returns (
        uint256 percentage,
        uint256 requiredTokens,
        uint256 currentTotalSupply
    ) {
        uint256 requiredTokens = (totalTokenSupply * quorumPercentage) / 100;
        return (quorumPercentage, requiredTokens, totalTokenSupply);
    }
}