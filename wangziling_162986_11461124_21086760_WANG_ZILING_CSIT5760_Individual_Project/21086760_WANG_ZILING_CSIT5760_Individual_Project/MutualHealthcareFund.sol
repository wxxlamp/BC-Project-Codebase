// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v4.9.6/contracts/access/AccessControl.sol";
import "https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v4.9.6/contracts/security/Pausable.sol";
import "https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v4.9.6/contracts/security/ReentrancyGuard.sol";
import "https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v4.9.6/contracts/token/ERC20/IERC20.sol";

/// @title Decentralized Mutual Healthcare Fund Protocol
/// @notice Mutual healthcare fund with staking, reimbursement, weighted voting, reserve pool, and emergency pause.
contract MutualHealthcareFund is AccessControl, Pausable, ReentrancyGuard {
    // ---------- Roles ----------
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    // ---------- Basic Parameters ----------
    IERC20 public immutable hmtToken;
    uint256 public stakingAmount;
    uint256 public reservePercentage;
    uint256 public totalReserve;
    uint256 public activeMemberCount;

    uint256 public constant LOCKUP_PERIOD = 30 days;
    uint256 public claimCooldown = 7 days;
    uint256 public maxOpenClaimsPerMember = 3;
    uint256 public votingPeriod = 3 days;

    // ---------- Member Data ----------
    struct Member {
        bool isMember;
        uint256 stakedAmount;
        uint256 reserveAmount;
        uint256 joinTimestamp;
        uint256 reputation;
        uint256 withdrawalRequestedAt;
        uint256 openClaims;
        uint256 lastClaimTimestamp;
    }

    // ---------- Claim ----------
    enum ClaimStatus { Pending, Disbursed, Denied, Withdrawn }

    struct Claim {
        uint256 id;
        address requester;
        uint256 amount;
        string documentHash;
        uint256 yesVotes;
        uint256 noVotes;
        ClaimStatus status;
        uint256 createdAt;
        uint256 votingDeadline;
    }

    mapping(address => Member) private members;
    mapping(uint256 => Claim) private claims;
    mapping(uint256 => mapping(address => bool)) private hasVoted;

    uint256 public nextClaimId;

    // ---------- Events ----------
    event MemberEnrolled(address indexed member, uint256 amount);
    event WithdrawalInitiated(address indexed member, uint256 timestamp);
    event WithdrawalCompleted(address indexed member, uint256 amount);
    event ClaimSubmitted(uint256 indexed id, address requester, uint256 amount, string documentHash);
    event VoteCast(uint256 indexed id, address voter, bool support, uint256 weight);
    event ClaimFinalized(uint256 indexed id, ClaimStatus status);
    event ReputationAdjusted(address indexed member, int256 delta, uint256 newReputation);
    event EmergencyPaused(address indexed sender);
    event EmergencyUnpaused(address indexed sender);

    // ---------- Constructor ----------
    constructor(
        address hmtTokenAddress,
        uint256 _stakingAmount,
        uint256 reserveAllocation
    ) {
        require(hmtTokenAddress != address(0), "Invalid HMT address");
        require(_stakingAmount > 0, "Invalid stake");
        require(reserveAllocation >= 1 && reserveAllocation <= 100, "Invalid reserve %");

        hmtToken = IERC20(hmtTokenAddress);
        stakingAmount = _stakingAmount;
        reservePercentage = reserveAllocation;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(PAUSER_ROLE, msg.sender);
    }

    // ================================================================
    //                       MEMBER FUNCTIONS
    // ================================================================

    function enrollMember() external whenNotPaused nonReentrant {
        Member storage m = members[msg.sender];
        require(!m.isMember, "Already member");

        bool success = hmtToken.transferFrom(msg.sender, address(this), stakingAmount);
        require(success, "Transfer failed");

        uint256 reserveCut = (stakingAmount * reservePercentage) / 100;
        totalReserve += reserveCut;

        m.isMember = true;
        m.stakedAmount = stakingAmount;
        m.reserveAmount = reserveCut;
        m.joinTimestamp = block.timestamp;
        m.reputation = 100;

        activeMemberCount++;

        emit MemberEnrolled(msg.sender, stakingAmount);
    }

    function initiateWithdrawal() external whenNotPaused {
        Member storage m = members[msg.sender];
        require(m.isMember, "Not member");
        require(m.openClaims == 0, "Pending claims exist");
        require(m.withdrawalRequestedAt == 0, "Already requested");

        m.withdrawalRequestedAt = block.timestamp;

        emit WithdrawalInitiated(msg.sender, block.timestamp);
    }

    function completeWithdrawal() external nonReentrant {
        Member storage m = members[msg.sender];
        require(m.isMember, "Not member");
        require(m.withdrawalRequestedAt != 0, "Not requested");
        require(block.timestamp >= m.withdrawalRequestedAt + LOCKUP_PERIOD, "Still locked");

        uint256 withdrawable = m.stakedAmount - m.reserveAmount;
        require(withdrawable > 0, "Nothing to withdraw");

        m.isMember = false;
        m.stakedAmount = 0;
        m.reserveAmount = 0;
        m.reputation = 0;
        m.withdrawalRequestedAt = 0;
        m.openClaims = 0;

        activeMemberCount--;

        bool success = hmtToken.transfer(msg.sender, withdrawable);
        require(success, "Transfer failed");

        emit WithdrawalCompleted(msg.sender, withdrawable);
    }

    // ================================================================
    //                       CLAIM FUNCTIONS
    // ================================================================

    function requestReimbursement(uint256 amount, string memory documentHash)
        external
        whenNotPaused
    {
        Member storage m = members[msg.sender];
        require(m.isMember, "Not member");
        require(amount > 0, "Invalid amount");
        require(block.timestamp >= m.lastClaimTimestamp + claimCooldown, "Cooldown");
        require(m.openClaims < maxOpenClaimsPerMember, "Too many claims");

        uint256 available = hmtToken.balanceOf(address(this)) - totalReserve;
        require(amount <= available, "Insufficient pool");

        uint256 claimId = nextClaimId++;
        Claim storage c = claims[claimId];

        c.id = claimId;
        c.requester = msg.sender;
        c.amount = amount;
        c.documentHash = documentHash;
        c.status = ClaimStatus.Pending;
        c.createdAt = block.timestamp;
        c.votingDeadline = block.timestamp + votingPeriod;

        m.openClaims++;
        m.lastClaimTimestamp = block.timestamp;

        emit ClaimSubmitted(claimId, msg.sender, amount, documentHash);
    }

    function castVote(uint256 claimId, bool support) external whenNotPaused {
        Member storage voter = members[msg.sender];
        require(voter.isMember, "Not member");

        Claim storage c = claims[claimId];
        require(c.status == ClaimStatus.Pending, "Not pending");
        require(c.requester != msg.sender, "Cannot vote own claim");
        require(block.timestamp < c.votingDeadline, "Voting ended");
        require(!hasVoted[claimId][msg.sender], "Already voted");

        hasVoted[claimId][msg.sender] = true;

        uint256 weight = voter.stakedAmount + voter.reputation;
        if (support) c.yesVotes += weight;
        else c.noVotes += weight;

        emit VoteCast(claimId, msg.sender, support, weight);
    }

    function finalizeRequest(uint256 claimId) external whenNotPaused nonReentrant {
        Claim storage c = claims[claimId];
        require(c.status == ClaimStatus.Pending, "Not pending");
        require(block.timestamp >= c.votingDeadline, "Voting ongoing");

        Member storage requester = members[c.requester];
        requester.openClaims--;

        uint256 poolAvailable = hmtToken.balanceOf(address(this)) - totalReserve;

        bool approved = (c.yesVotes > c.noVotes) && (c.amount <= poolAvailable);

        if (approved) {
            c.status = ClaimStatus.Disbursed;
            bool ok = hmtToken.transfer(c.requester, c.amount);
            require(ok, "Transfer failed");
            _adjustReputation(c.requester, 5);
        } else {
            c.status = ClaimStatus.Denied;
            _adjustReputation(c.requester, -3);
        }

        emit ClaimFinalized(claimId, c.status);
    }

    function withdrawRequest(uint256 claimId) external whenNotPaused {
        Claim storage c = claims[claimId];
        require(c.status == ClaimStatus.Pending, "Not pending");
        require(c.requester == msg.sender, "Not requester");

        Member storage requester = members[msg.sender];
        requester.openClaims--;

        c.status = ClaimStatus.Withdrawn;

        emit ClaimFinalized(claimId, c.status);
    }

    // ================================================================
    //                         VIEW FUNCTIONS
    // ================================================================

    function queryPoolMetrics()
        external
        view
        returns (uint256 poolBalance, uint256 reserveBalance, uint256 membersCount)
    {
        poolBalance = hmtToken.balanceOf(address(this));
        reserveBalance = totalReserve;
        membersCount = activeMemberCount;
    }

    function queryParticipant(address account)
        external
        view
        returns (
            bool isMember,
            uint256 staked,
            uint256 reserveAmt,
            uint256 reputation,
            uint256 withdrawnAt,
            uint256 openClaims,
            uint256 lastClaimTime
        )
    {
        Member storage m = members[account];
        return (
            m.isMember,
            m.stakedAmount,
            m.reserveAmount,
            m.reputation,
            m.withdrawalRequestedAt,
            m.openClaims,
            m.lastClaimTimestamp
        );
    }

    function queryRequestDetails(uint256 claimId)
        external
        view
        returns (
            uint256 id,
            address requester,
            uint256 amount,
            string memory documentHash,
            ClaimStatus status,
            uint256 yesVotes,
            uint256 noVotes,
            uint256 createdAt,
            uint256 deadline
        )
    {
        Claim storage c = claims[claimId];
        return (
            c.id,
            c.requester,
            c.amount,
            c.documentHash,
            c.status,
            c.yesVotes,
            c.noVotes,
            c.createdAt,
            c.votingDeadline
        );
    }

    // ================================================================
    //                 INTERNAL: REPUTATION ADJUSTMENT
    // ================================================================

    function _adjustReputation(address p, int256 delta) internal {
        Member storage m = members[p];
        if (!m.isMember) return;

        if (delta > 0) {
            m.reputation += uint256(delta);
        } else {
            uint256 absVal = uint256(-delta);
            if (m.reputation <= absVal) m.reputation = 0;
            else m.reputation -= absVal;
        }

        emit ReputationAdjusted(p, delta, m.reputation);
    }

    // ================================================================
    //                     ADMIN CONFIGURATION
    // ================================================================

    function updateStakingAmount(uint256 newAmount) external onlyRole(ADMIN_ROLE) {
        require(newAmount > 0, "Invalid");
        stakingAmount = newAmount;
    }

    function updateReservePercentage(uint256 newPercent) external onlyRole(ADMIN_ROLE) {
        require(newPercent >= 1 && newPercent <= 100, "Invalid");
        reservePercentage = newPercent;
    }

    function updateVotingPeriod(uint256 newPeriod) external onlyRole(ADMIN_ROLE) {
        require(newPeriod >= 1 hours, "Too short");
        votingPeriod = newPeriod;
    }

    function updateClaimCooldown(uint256 newCooldown) external onlyRole(ADMIN_ROLE) {
        require(newCooldown <= 30 days, "Too long");
        claimCooldown = newCooldown;
    }

    function updateMaxOpenClaimsPerMember(uint256 newMax) external onlyRole(ADMIN_ROLE) {
        require(newMax >= 1, "Invalid");
        maxOpenClaimsPerMember = newMax;
    }

    // ================================================================
    //                      CIRCUIT BREAKER
    // ================================================================

    function activateEmergencyPause() external onlyRole(PAUSER_ROLE) {
        _pause();
        emit EmergencyPaused(msg.sender);
    }

    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
        emit EmergencyUnpaused(msg.sender);
    }
}
