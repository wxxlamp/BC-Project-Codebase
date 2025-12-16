// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./BaseVoting.sol";

contract SimpleMajorityVoting is BaseVoting {
    // Add custom voting duration setting
    event CustomVotingDurationSet(address indexed setter, uint256 duration);
    
    // Constructor: pass custom voting duration
    constructor(address _initialOwner, address _tokenAddress, uint256 _votingDuration) 
        BaseVoting(_initialOwner, _tokenAddress, _votingDuration) 
    {
        // Constructor can add initialization logic
    }
    
    function _getVotingPower(address _voter, uint256) internal override returns (uint256) {
        return governanceToken.balanceOf(_voter);
    }
    
    function _checkPassingCriteria(uint256 _proposalId) internal override returns (bool) {
        Proposal storage proposal = proposals[_proposalId];
        return proposal.forVotes > proposal.againstVotes;
    }
    
    function _executeProposalLogic(uint256) internal override returns (bool) {
        return true;
    }
    
    // Optional: add functionality specific to simple majority voting
    function getVoteDifference(uint256 _proposalId) external view returns (int256) {
        Proposal storage p = proposals[_proposalId];
        require(p.id == _proposalId, "Proposal does not exist");
        return int256(p.forVotes) - int256(p.againstVotes);
    }
}