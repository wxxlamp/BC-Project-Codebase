// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title Decentralized Supply Chain Tracking and Incentive System
 * @dev
 * - Admin registers verified supply chain participants (manufacturer/distributor/retailer)
 * - Participants update product status, stored immutably on-chain
 * - Admin distributes ERC20 token rewards for valid updates
 * - Provides full traceability of product movement and event history
 * - Supports ownership transfer along the supply chain
 * - Includes basic penalty/audit controls (freeze participant)
 */
contract SupplyChainIncentive {
    // ------------------------------------------------------------------------
    // Data Structures
    // ------------------------------------------------------------------------

    struct Participant {
        string role;        // e.g., "MANUFACTURER", "DISTRIBUTOR", "RETAILER"
        bool isRegistered;
        bool isFrozen;      // Suspended for audit/penalties
    }

    struct StatusUpdate {
        string status;      // Shipment/production state info
        address updatedBy;
        uint256 timestamp;
    }

    // ------------------------------------------------------------------------
    // State Variables
    // ------------------------------------------------------------------------

    address public admin;                   // Contract owner
    IERC20 public rewardToken;              // ERC20 reward token interface

    // participant address => participant info
    mapping(address => Participant) public participants;
    uint256 public totalParticipants;

    // productId => status update history
    mapping(uint256 => StatusUpdate[]) private _productHistory;

    // productId => current owner
    mapping(uint256 => address) public productOwner;

    // productId => whether this product has been seen before
    mapping(uint256 => bool) public knownProduct;
    uint256 public totalProducts;

    uint256 public totalStatusUpdates;
    uint256 public totalRewardsDistributed;

    // ------------------------------------------------------------------------
    // Events
    // ------------------------------------------------------------------------

    event ParticipantRegistered(address indexed participant, string role);
    event ParticipantFrozen(address indexed participant, bool frozen);

    event StatusUpdated(
        uint256 indexed productId,
        string status,
        address indexed updatedBy,
        uint256 timestamp
    );

    event OwnershipTransferred(
        uint256 indexed productId,
        address indexed from,
        address indexed to
    );

    event RewardDistributed(
        address indexed participant,
        uint256 amount,
        uint256 timestamp
    );

    // ------------------------------------------------------------------------
    // Modifiers
    // ------------------------------------------------------------------------

    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can call this");
        _;
    }

    modifier onlyActiveParticipant() {
        require(participants[msg.sender].isRegistered, "Not registered");
        require(!participants[msg.sender].isFrozen, "Account is frozen");
        _;
    }

    // ------------------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------------------

    /**
     * @param _token ERC20 token contract for participant rewards
     * @notice Admin must deposit reward tokens into this contract for distribution.
     */
    constructor(address _token) {
        require(_token != address(0), "Invalid token address");
        admin = msg.sender;
        rewardToken = IERC20(_token);
    }

    // ------------------------------------------------------------------------
    // Participant Management
    // ------------------------------------------------------------------------

    /**
     * @notice Admin registers a verified supply chain participant.
     * @param participant Address of the participant to register.
     * @param role Human-readable role string (e.g., "MANUFACTURER").
     */
    function registerParticipant(address participant, string calldata role)
        external
        onlyAdmin
    {
        require(participant != address(0), "Invalid address");
        require(!participants[participant].isRegistered, "Already registered");
        require(bytes(role).length > 0, "Role required");

        participants[participant] = Participant({
            role: role,
            isRegistered: true,
            isFrozen: false
        });

        totalParticipants++;
        emit ParticipantRegistered(participant, role);
    }

    /**
     * @notice Admin freezes or unfreezes a participant (penalty/audit).
     * @param participant Address of the participant.
     * @param frozen True to freeze, false to unfreeze.
     */
    function setParticipantFrozen(address participant, bool frozen)
        external
        onlyAdmin
    {
        require(participants[participant].isRegistered, "Not registered");
        participants[participant].isFrozen = frozen;

        emit ParticipantFrozen(participant, frozen);
    }

    // ------------------------------------------------------------------------
    // Supply Chain Tracking
    // ------------------------------------------------------------------------

    /**
     * @notice Records a supply chain status update for a given productId.
     *         - If the product is new, the caller becomes its initial owner.
     *         - If the product already exists, only the current owner can update.
     * @param newStatus Text description of the new status.
     * @param productId Unique identifier of the product.
     */
    function updateStatus(string calldata newStatus, uint256 productId)
        external
        onlyActiveParticipant
    {
        require(bytes(newStatus).length > 0, "Status required");
        require(productId != 0, "Invalid product");

        if (!knownProduct[productId]) {
            // First time this product is seen
            knownProduct[productId] = true;
            totalProducts++;
            productOwner[productId] = msg.sender;
        } else {
            // For existing products, only the current owner can update
            require(productOwner[productId] == msg.sender, "Not product owner");
        }

        _productHistory[productId].push(
            StatusUpdate({
                status: newStatus,
                updatedBy: msg.sender,
                timestamp: block.timestamp
            })
        );

        totalStatusUpdates++;
        emit StatusUpdated(productId, newStatus, msg.sender, block.timestamp);
    }

    /**
     * @notice Returns complete trace history of a product.
     * @param productId Unique identifier of the product.
     * @return history Array of StatusUpdate objects for the product.
     */
    function getProductHistory(uint256 productId)
        external
        view
        returns (StatusUpdate[] memory history)
    {
        return _productHistory[productId];
    }

    // ------------------------------------------------------------------------
    // Ownership Transfer
    // ------------------------------------------------------------------------

    /**
     * @notice Transfers product ownership to the next supply chain participant.
     * @param to Address of the new owner (must be a registered, unfrozen participant).
     * @param productId Unique identifier of the product.
     */
    function transferOwnership(address to, uint256 productId)
        external
        onlyActiveParticipant
    {
        require(to != address(0), "Invalid address");
        require(knownProduct[productId], "Unknown product");
        require(productOwner[productId] == msg.sender, "Not owner");
        require(participants[to].isRegistered, "Recipient not registered");
        require(!participants[to].isFrozen, "Recipient frozen");

        productOwner[productId] = to;

        emit OwnershipTransferred(productId, msg.sender, to);
    }

    // ------------------------------------------------------------------------
    // Rewards
    // ------------------------------------------------------------------------

    /**
     * @notice Admin distributes ERC20 rewards for valid contributions.
     * @param participant Address of the participant receiving the reward.
     * @param amount Amount of ERC20 tokens to transfer.
     */
    function distributeReward(address participant, uint256 amount)
        external
        onlyAdmin
    {
        require(participants[participant].isRegistered, "Not registered");
        require(!participants[participant].isFrozen, "Frozen participant");
        require(amount > 0, "Invalid amount");

        bool success = rewardToken.transfer(participant, amount);
        require(success, "Token transfer failed");

        totalRewardsDistributed += amount;
        emit RewardDistributed(participant, amount, block.timestamp);
    }

    // ------------------------------------------------------------------------
    // Summary (Dashboard)
    // ------------------------------------------------------------------------

    /**
     * @notice Returns aggregated system-level statistics for dashboard use.
     * @return participantsCount Total number of registered participants.
     * @return statusCount Total number of product status updates recorded.
     * @return rewardTotal Total amount of ERC20 reward tokens distributed.
     * @return productsCount Total number of products being tracked.
     */
    function getSystemSummary()
        external
        view
        returns (
            uint256 participantsCount,
            uint256 statusCount,
            uint256 rewardTotal,
            uint256 productsCount
        )
    {
        return (
            totalParticipants,
            totalStatusUpdates,
            totalRewardsDistributed,
            totalProducts
        );
    }
}
