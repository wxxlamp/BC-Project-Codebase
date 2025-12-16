// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./PoolToken.sol";

contract InsurancePool is AccessControl, ReentrancyGuard {
    bytes32 public constant MEMBER_ROLE = keccak256("MEMBER_ROLE");
    bytes32 public constant VALIDATOR_ROLE = keccak256("VALIDATOR_ROLE");

    struct Claim {
        uint256 id;
        address claimant;
        uint256 amount;
        string evidenceUri;
        uint256 approvalCount;
        uint256 rejectionCount;
        bool executed;
        bool flagged;
        mapping(address => bool) hasVoted;
    }

    PoolToken public immutable poolToken;
    uint256 public immutable quorumPercent;
    uint256 public claimCount;
    uint256 public totalMembers;

    mapping(uint256 => Claim) public claims;

    event MemberRegistered(address indexed member);
    event PremiumPaid(address indexed member, uint256 amount);
    event ClaimSubmitted(uint256 indexed claimId, address indexed claimant, uint256 amount, string evidenceUri);
    event VotedOnClaim(uint256 indexed claimId, address indexed voter, bool support);
    event ClaimFlagged(uint256 indexed claimId, address indexed validator);
    event ClaimExecuted(uint256 indexed claimId, uint256 amount);

    constructor(address admin, address validator, uint256 _quorumPercent, address _poolToken) {
        require(_quorumPercent <= 100, "Invalid quorum percent");
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(VALIDATOR_ROLE, validator);
        
        // Admin is also a member initially? Maybe not, but let's stick to roles.
        
        quorumPercent = _quorumPercent;
        poolToken = PoolToken(_poolToken);
    }

    function registerMember(address member) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(!hasRole(MEMBER_ROLE, member), "Already a member");
        _grantRole(MEMBER_ROLE, member);
        totalMembers++;
        emit MemberRegistered(member);
    }

    function payPremium() external payable onlyRole(MEMBER_ROLE) {
        require(msg.value > 0, "Premium must be greater than 0");
        
        emit PremiumPaid(msg.sender, msg.value);
        
        // Mint PoolTokens 1:1 for simplicity, or based on some rate
        poolToken.mint(msg.sender, msg.value);
    }

    function submitClaim(uint256 amount, string calldata evidenceUri) external onlyRole(MEMBER_ROLE) {
        require(amount <= address(this).balance, "Insufficient pool funds");
        
        claimCount++;
        Claim storage newClaim = claims[claimCount];
        newClaim.id = claimCount;
        newClaim.claimant = msg.sender;
        newClaim.amount = amount;
        newClaim.evidenceUri = evidenceUri;
        
        emit ClaimSubmitted(claimCount, msg.sender, amount, evidenceUri);
    }

    function voteOnClaim(uint256 claimId, bool support) external onlyRole(MEMBER_ROLE) {
        Claim storage claim = claims[claimId];
        require(claim.id != 0, "Claim does not exist");
        require(!claim.executed, "Claim already executed");
        require(!claim.hasVoted[msg.sender], "Already voted");
        
        claim.hasVoted[msg.sender] = true;
        if (support) {
            claim.approvalCount++;
        } else {
            claim.rejectionCount++;
        }
        
        emit VotedOnClaim(claimId, msg.sender, support);
    }

    function flagClaim(uint256 claimId) external onlyRole(VALIDATOR_ROLE) {
        Claim storage claim = claims[claimId];
        require(claim.id != 0, "Claim does not exist");
        require(!claim.executed, "Claim already executed");
        
        claim.flagged = true;
        emit ClaimFlagged(claimId, msg.sender);
    }

    function executeClaim(uint256 claimId) external nonReentrant {
        Claim storage claim = claims[claimId];
        require(claim.id != 0, "Claim does not exist");
        require(!claim.executed, "Claim already executed");
        require(!claim.flagged, "Claim is flagged");
        
        uint256 totalVotes = claim.approvalCount + claim.rejectionCount;
        // Check quorum: (totalVotes / totalMembers) * 100 >= quorumPercent
        // Avoid division by zero
        require(totalMembers > 0, "No members");
        require((totalVotes * 100) / totalMembers >= quorumPercent, "Quorum not met");
        
        // Simple majority for approval
        require(claim.approvalCount > claim.rejectionCount, "Claim rejected");
        
        require(address(this).balance >= claim.amount, "Insufficient funds");
        
        claim.executed = true;
        (bool success, ) = claim.claimant.call{value: claim.amount}("");
        require(success, "Transfer failed");
        
        emit ClaimExecuted(claimId, claim.amount);
    }

    function getClaim(uint256 claimId) external view returns (
        address claimant,
        uint256 amount,
        string memory evidenceUri,
        uint256 approvalCount,
        uint256 rejectionCount,
        bool executed,
        bool flagged
    ) {
        Claim storage claim = claims[claimId];
        return (
            claim.claimant,
            claim.amount,
            claim.evidenceUri,
            claim.approvalCount,
            claim.rejectionCount,
            claim.executed,
            claim.flagged
        );
    }

    // Demonstration of Token Minting by Admin (as requested in proposal)
    function mintPoolToken(address to, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE) {
        poolToken.mint(to, amount);
    }
    
    // Helper to check interface support
    function supportsInterface(bytes4 interfaceId) public view override(AccessControl) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
    
    // Helper to view balance of member (PoolToken)
    function balanceOf(address member) external view returns (uint256) {
        return poolToken.balanceOf(member);
    }
}
