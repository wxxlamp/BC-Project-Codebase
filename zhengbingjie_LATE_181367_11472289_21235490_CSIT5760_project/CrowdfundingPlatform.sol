// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Importing OpenZeppelin contracts for ERC20 standard and Access Control
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title CrowdfundingTokenPlatform
 * @dev A decentralized crowdfunding platform where backers receive ERC20 tokens as rewards.
 * The contract manages roles (Admin, Creator), project creation, funding, and token minting.
 */
contract CrowdfundingTokenPlatform is ERC20, AccessControl, ReentrancyGuard {
    
    // Define the role for project creators
    bytes32 public constant CREATOR_ROLE = keccak256("CREATOR_ROLE");

    // Counter for generating unique project IDs
    uint256 private _projectIdCounter;

    // Struct to store project details
    struct Project {
        address creator;        // The address of the project creator
        uint256 goalInWei;      // The funding goal in Wei
        uint256 currentAmount;  // The amount of ETH currently raised
        uint256 tokenPrice;     // Number of tokens rewarded per 1 Wei contributed
        bool fundsWithdrawn;    // Status of whether the creator has withdrawn the funds
        bool exists;            // To check if the project ID is valid
    }

    // Mapping from project ID to Project struct
    mapping(uint256 => Project) public projects;

    // Events to log important activities on the blockchain
    event CreatorRoleGranted(address indexed creator);
    event ProjectCreated(uint256 indexed projectId, address indexed creator, uint256 goal, uint256 tokenPrice);
    event ProjectFunded(uint256 indexed projectId, address indexed backer, uint256 ethAmount, uint256 tokensMinted);
    event FundsWithdrawn(uint256 indexed projectId, address indexed creator, uint256 amount);

    /**
     * @dev Constructor sets the token name and symbol, and grants the deployer the default admin role.
     */
    constructor() ERC20("ProjectRewardToken", "PRT") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    /**
     * @dev Function to grant the CREATOR_ROLE to a specific address.
     * Can only be called by an account with the DEFAULT_ADMIN_ROLE.
     * @param creator The address to be whitelisted as a creator.
     */
    function grantCreatorRole(address creator) external onlyRole(DEFAULT_ADMIN_ROLE) {
        grantRole(CREATOR_ROLE, creator);
        emit CreatorRoleGranted(creator);
    }

    /**
     * @dev Allows a user with CREATOR_ROLE to launch a new project.
     * @param goalInWei The funding target in Wei (1 ETH = 10^18 Wei).
     * @param tokenPrice_TokensPerWei How many tokens a backer receives for every 1 Wei sent.
     * @return projectId The ID of the newly created project.
     */
    function createProject(uint256 goalInWei, uint256 tokenPrice_TokensPerWei) external onlyRole(CREATOR_ROLE) returns (uint256) {
        require(goalInWei > 0, "Goal must be greater than 0");
        require(tokenPrice_TokensPerWei > 0, "Token price must be greater than 0");

        uint256 projectId = _projectIdCounter;
        _projectIdCounter++;

        projects[projectId] = Project({
            creator: msg.sender,
            goalInWei: goalInWei,
            currentAmount: 0,
            tokenPrice: tokenPrice_TokensPerWei,
            fundsWithdrawn: false,
            exists: true
        });

        emit ProjectCreated(projectId, msg.sender, goalInWei, tokenPrice_TokensPerWei);
        return projectId;
    }

    /**
     * @dev Allows any user to fund a specific project by sending ETH.
     * The user receives project tokens in return based on the project's rate.
     * @param projectId The ID of the project to fund.
     */
    function fundProject(uint256 projectId) external payable nonReentrant {
        require(projects[projectId].exists, "Project does not exist");
        require(msg.value > 0, "Must send ETH to fund");

        Project storage project = projects[projectId];

        // Update the project's raised amount
        project.currentAmount += msg.value;

        // Calculate token reward: ETH Amount (in Wei) * Price Rate
        uint256 tokensToMint = msg.value * project.tokenPrice;

        // Mint ERC20 tokens to the backer
        _mint(msg.sender, tokensToMint);

        emit ProjectFunded(projectId, msg.sender, msg.value, tokensToMint);
    }

    /**
     * @dev Allows the project creator to withdraw the accumulated ETH.
     * Can only be called if the funding goal has been met.
     * @param projectId The ID of the project to withdraw funds from.
     */
    function withdrawFunds(uint256 projectId) external nonReentrant {
        Project storage project = projects[projectId];

        require(project.exists, "Project does not exist");
        require(msg.sender == project.creator, "Only the creator can withdraw funds");
        require(project.currentAmount >= project.goalInWei, "Funding goal not reached yet");
        require(!project.fundsWithdrawn, "Funds already withdrawn");
        require(project.currentAmount > 0, "No funds to withdraw");

        // Mark as withdrawn to prevent re-entrancy or double withdrawal
        project.fundsWithdrawn = true;
        uint256 amountToTransfer = project.currentAmount;

        // Reset project balance (optional logic choice, but safe for accounting)
        // Note: We keep currentAmount for historical record, but the contract balance decreases.

        // Transfer ETH to the creator
        (bool success, ) = payable(msg.sender).call{value: amountToTransfer}("");
        require(success, "Transfer failed");

        emit FundsWithdrawn(projectId, msg.sender, amountToTransfer);
    }

    /**
     * @dev View function to get the full details of a project.
     * @param projectId The ID of the project.
     * @return creator Address of the creator.
     * @return goal Funding goal in Wei.
     * @return currentAmount Amount raised so far.
     * @return tokenPrice Tokens awarded per Wei.
     * @return goalMet Boolean indicating if the goal is reached.
     * @return isWithdrawn Boolean indicating if funds have been withdrawn.
     */
    function getProjectDetails(uint256 projectId) external view returns (
        address creator,
        uint256 goal,
        uint256 currentAmount,
        uint256 tokenPrice,
        bool goalMet,
        bool isWithdrawn
    ) {
        require(projects[projectId].exists, "Project does not exist");
        Project memory project = projects[projectId];
        
        return (
            project.creator,
            project.goalInWei,
            project.currentAmount,
            project.tokenPrice,
            project.currentAmount >= project.goalInWei,
            project.fundsWithdrawn
        );
    }

    /**
     * @dev Helper to see the total number of projects created.
     */
    function getProjectCount() external view returns (uint256) {
        return _projectIdCounter;
    }
}