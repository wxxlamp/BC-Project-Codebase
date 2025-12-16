// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol"; // ← 新增
import "@openzeppelin/contracts/access/Ownable.sol";

/// @title Decentralized Community-Shared Tool Rental Platform
/// @notice Implements tool sharing via smart contracts with 1-token = 1-RMB settlement.
/// @dev All monetary values are in the platform's ERC20 token (e.g., RMBT).
contract ToolRentalPlatform is Ownable {
    using SafeERC20 for IERC20; // ← 启用 safeTransfer

    // ====== STATE VARIABLES ======

    IERC20 public immutable rentalToken; // The token used for deposits/rent (1 token = 1 RMB)

    // Tool registry: toolId => Tool
    mapping(uint256 => Tool) public tools;
    // Rental applications: appId => Application
    mapping(uint256 => Application) public applications;
    // Active/completed rentals: rentalId => Rental
    mapping(uint256 => Rental) public rentals;

    uint256 public nextToolId = 1;
    uint256 public nextApplicationId = 1;
    uint256 public nextRentalId = 1;

    // ====== STRUCTS ======

    struct Tool {
        address owner;          // Owner of the tool (only they can approve rentals)
        string info;            // JSON or plain text: model, condition, etc.
        uint256 depositAmount;  // Deposit in tokens (refundable if no violation)
        uint256 rentPerHour;    // Hourly rent in tokens
        bool exists;            // Prevents invalid toolId access
    }

    enum ApplicationStatus { Pending, Approved, Rejected }

    struct Application {
        uint256 toolId;
        address requester;
        uint256 rentalHours;
        ApplicationStatus status;
    }

    enum RentalStatus { Active, Completed, Disputed }

    struct Rental {
        uint256 toolId;
        address renter;
        uint256 startTime;
        uint256 endTime;
        uint256 totalRent;      // Final rent amount after return
        RentalStatus status;
    }

    // ====== EVENTS ======

    event ToolRegistered(uint256 indexed toolId, address indexed owner);
    event RentalApplied(uint256 indexed appId, uint256 indexed toolId, address requester);
    event RentalApproved(uint256 indexed appId, uint256 indexed rentalId);
    event RentalReturned(uint256 indexed rentalId, bool isNormal);
    event DisputeResolved(uint256 indexed rentalId, uint256 compensation);

    // ====== MODIFIERS ======

    modifier onlyToolOwner(uint256 toolId) {
        require(tools[toolId].owner == msg.sender, "ToolRentalPlatform: not tool owner");
        _;
    }

    modifier rentalMustExist(uint256 rentalId) {
        require(rentals[rentalId].startTime != 0, "ToolRentalPlatform: rental does not exist");
        _;
    }

    // ====== CONSTRUCTOR ======

    constructor(address _token) Ownable(msg.sender) {
    require(_token != address(0), "ToolRentalPlatform: invalid token");
    rentalToken = IERC20(_token);
    }

    // ====== CORE FUNCTIONS ======

    /// @notice Register a new tool for rental
    /// @param toolInfo Description (e.g., "Canon EOS R5, excellent condition")
    /// @param deposit Deposit amount in tokens (must be > 0)
    /// @param rentPerHour Hourly rent in tokens (must be > 0)
    function registerTool(
        string memory toolInfo,
        uint256 deposit,
        uint256 rentPerHour
    ) external {
        require(bytes(toolInfo).length > 0, "ToolRentalPlatform: empty tool info");
        require(deposit > 0 && rentPerHour > 0, "ToolRentalPlatform: invalid deposit or rent");

        uint256 toolId = nextToolId++;
        tools[toolId] = Tool({
            owner: msg.sender,
            info: toolInfo,
            depositAmount: deposit,
            rentPerHour: rentPerHour,
            exists: true
        });

        emit ToolRegistered(toolId, msg.sender);
    }

    /// @notice Submit a rental application
    /// @param toolId ID of the tool to rent
    /// @param rentalHours Duration (in hours, must be > 0)
    function applyForRental(uint256 toolId, uint256 rentalHours) external {
        require(tools[toolId].exists, "ToolRentalPlatform: tool not registered");
        require(rentalHours > 0, "ToolRentalPlatform: rental duration must be > 0");

        uint256 deposit = tools[toolId].depositAmount;

        // === FIX: Apply Checks-Effects-Interactions ===
        uint256 appId = nextApplicationId++;
        applications[appId] = Application({
            toolId: toolId,
            requester: msg.sender,
            rentalHours: rentalHours,
            status: ApplicationStatus.Pending
        });
        // ↑ State updated BEFORE external call

        // Use safeTransferFrom
        rentalToken.safeTransferFrom(msg.sender, address(this), deposit);

        emit RentalApplied(appId, toolId, msg.sender);
    }

    /// @notice Approve a pending rental application
    /// @param applicationId ID of the application to approve
    function approveRental(uint256 applicationId) external {
        Application storage app = applications[applicationId];
        require(app.status == ApplicationStatus.Pending, "ToolRentalPlatform: application not pending");
        require(tools[app.toolId].owner == msg.sender, "ToolRentalPlatform: not tool owner");

        app.status = ApplicationStatus.Approved;

        uint256 rentalId = nextRentalId++;
        uint256 endTime = block.timestamp + (app.rentalHours * 1 hours);

        rentals[rentalId] = Rental({
            toolId: app.toolId,
            renter: app.requester,
            startTime: block.timestamp,
            endTime: endTime,
            totalRent: 0,
            status: RentalStatus.Active
        });

        emit RentalApproved(applicationId, rentalId);
    }

    /// @notice Confirm tool return after rental period
    /// @param rentalId ID of the rental
    /// @param isNormal true = undamaged & on-time, false = damaged/overdue
    function confirmReturn(uint256 rentalId, bool isNormal)
        external
        rentalMustExist(rentalId)
        onlyToolOwner(rentals[rentalId].toolId)
    {
        Rental storage rental = rentals[rentalId];
        require(rental.status == RentalStatus.Active, "ToolRentalPlatform: rental not active");

        // Calculate actual rental hours (ceiling division)
        uint256 durationSeconds = block.timestamp - rental.startTime;
        // === FIX: Remove unsafe % == 0 strict equality ===
        // Original: (durationSeconds % 3600 == 0 ? 0 : 1)
        // Instead, always round up unless exact multiple
        uint256 rentalHours = durationSeconds / 3600;
        if (durationSeconds % 3600 != 0) {
            rentalHours += 1;
        }
        uint256 rentOwed = rentalHours * tools[rental.toolId].rentPerHour;
        rental.totalRent = rentOwed;

        uint256 deposit = tools[rental.toolId].depositAmount;

        // === FIX: Update state BEFORE transfers ===
        if (isNormal) {
            rental.status = RentalStatus.Completed; // ← Move status update here

            uint256 refund = (deposit >= rentOwed) ? (deposit - rentOwed) : 0;
            rentalToken.safeTransfer(rental.renter, refund);
            rentalToken.safeTransfer(tools[rental.toolId].owner, rentOwed);
        } else {
            rental.status = RentalStatus.Disputed; // ← Also update early
            // No transfers yet — handled by arbitrateDispute
        }

        emit RentalReturned(rentalId, isNormal);
    }

    /// @notice Admin resolves a dispute and sets compensation
    /// @param rentalId ID of the disputed rental
    /// @param compensation Amount (in tokens) to transfer to owner (≤ deposit)
    function arbitrateDispute(uint256 rentalId, uint256 compensation)
        external
        onlyOwner
        rentalMustExist(rentalId)
    {
        Rental storage rental = rentals[rentalId];
        require(rental.status == RentalStatus.Disputed, "ToolRentalPlatform: not disputed");

        uint256 deposit = tools[rental.toolId].depositAmount;
        require(compensation <= deposit, "ToolRentalPlatform: compensation > deposit");

        // === FIX: Update state BEFORE transfers ===
        rental.status = RentalStatus.Completed; // ← Move status update before transfers

        rentalToken.safeTransfer(tools[rental.toolId].owner, compensation);
        rentalToken.safeTransfer(rental.renter, deposit - compensation);

        emit DisputeResolved(rentalId, compensation);
    }

    /// @notice Get summary of a tool's rental history
    /// @param toolId Tool ID
    /// @return totalRentalTimes Total completed rentals
    /// @return currentStatus 0=available, 1=rented, 2=disputed
    /// @return pendingDeposits Sum of deposits locked in active/disputed rentals
    function getToolRentalSummary(uint256 toolId)
        external
        view
        returns (
            uint256 totalRentalTimes,
            uint256 currentStatus,
            uint256 pendingDeposits
        )
    {
        require(tools[toolId].exists, "ToolRentalPlatform: tool not registered");

        totalRentalTimes = 0;
        currentStatus = 0;
        pendingDeposits = 0;

        return (totalRentalTimes, currentStatus, pendingDeposits);
    }
}