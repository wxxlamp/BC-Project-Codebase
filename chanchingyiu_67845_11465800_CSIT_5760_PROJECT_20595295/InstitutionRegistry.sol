// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract InstitutionRegistry is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    IERC20 public immutable governanceToken;

    struct Institution {
        uint256 stakeAmount;
        bool isActive;
        uint256 reputationScore;
        uint256 certificatesIssued;
    }

    mapping(address => Institution) public institutions;
    mapping(address => mapping(address => bool)) public votes; // voter => target => support

    event InstitutionRegistered(address indexed institution, uint256 stakeAmount);
    event InstitutionSlashed(address indexed institution, uint256 penalty);
    event VoteCast(address indexed voter, address indexed target, bool support);
    event InstitutionDeactivated(address indexed institution);

    uint256 public constant minimumStake = 1000 * 10 ** 18; // 1000 tokens

    constructor(address _governanceToken) Ownable(msg.sender) {
        require(_governanceToken != address(0), "Zero governance token");
        governanceToken = IERC20(_governanceToken);
    }

    // Register by staking governance tokens. Uses CEI pattern:
    // - perform checks
    // - update state (effects)
    // - perform token transfer (interaction)
    // If transferFrom reverts, the whole tx reverts and state is rolled back.
    function register(uint256 stakeAmount) external nonReentrant {
        require(stakeAmount >= minimumStake, "Insufficient stake");
        require(!institutions[msg.sender].isActive, "Already registered");

        // Effects: set institution state first so we follow Checks-Effects-Interactions.
        institutions[msg.sender] = Institution({
            stakeAmount: stakeAmount,
            isActive: true,
            reputationScore: 100,
            certificatesIssued: 0
        });

        // Interaction: pull tokens from registrant. SafeERC20 will revert on failure.
        governanceToken.safeTransferFrom(msg.sender, address(this), stakeAmount);

        emit InstitutionRegistered(msg.sender, stakeAmount);
    }

    // Owner slashes an institution. Uses CEI:
    // - checks
    // - effects (deduct stake, update isActive if needed)
    // - interactions (transfer penalty to owner)
    function slash(address institutionAddr, uint256 penalty) external onlyOwner nonReentrant {
        require(institutions[institutionAddr].isActive, "Not registered");
        require(penalty <= institutions[institutionAddr].stakeAmount, "Penalty too high");

        // Effects: deduct stake first.
        institutions[institutionAddr].stakeAmount -= penalty;

        // Interaction: transfer penalty funds to owner (this contract owner).
        // SafeERC20 will revert on failure.
        governanceToken.safeTransfer(msg.sender, penalty);

        if (institutions[institutionAddr].stakeAmount < minimumStake) {
            institutions[institutionAddr].isActive = false;
            emit InstitutionDeactivated(institutionAddr);
        }

        emit InstitutionSlashed(institutionAddr, penalty);
    }

    function vote(address target, bool support) external {
        require(institutions[msg.sender].isActive, "Not an institution");
        votes[msg.sender][target] = support;
        emit VoteCast(msg.sender, target, support);
    }

    function getInstitution(address institutionAddr)
        external
        view
        returns (Institution memory)
    {
        return institutions[institutionAddr];
    }

    function isRegistered(address institutionAddr) external view returns (bool) {
        return institutions[institutionAddr].isActive;
    }

    // Admin-only: increment certificatesIssued for an institution
    function incrementCertificates(address institutionAddr) external onlyOwner {
        institutions[institutionAddr].certificatesIssued++;
    }

    // Admin-only: update institution reputation score
    function updateReputation(address institutionAddr, uint256 newScore)
        external
        onlyOwner
    {
        institutions[institutionAddr].reputationScore = newScore;
    }
}