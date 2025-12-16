// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @title Rental Deposit Escrow
/// @notice Escrow contract for managing rental deposits using an ERC20 token (e.g., RDT).
/// @dev Handles deposit payment, release approvals, deduction requests, and admin dispute resolution.
contract RentalDepositEscrow {
    IERC20 public immutable depositToken;   // ERC20 token used for deposits
    address public immutable admin;         // Admin with authority to resolve disputes

    address public landlord;
    address public tenant;

    uint256 public depositAmount;
    bool public rentalActive;
    bool public depositPaid;
    bool public tenantApproved;
    bool public landlordApproved;
    bool public disputed;

    uint256 public deductionRequested;

    /// @notice Emitted when a new rental agreement is created.
    event RentalCreated(address indexed landlord, address indexed tenant, uint256 depositAmount);

    /// @notice Emitted when the tenant successfully pays the deposit.
    event DepositPaid(address indexed tenant, uint256 amount);

    /// @notice Emitted when either party approves the release of the deposit.
    event ReleaseApproved(address indexed by, bool tenantApproved, bool landlordApproved);

    /// @notice Emitted when the landlord submits a deduction request.
    event DeductionRequested(address indexed landlord, uint256 amount);

    /// @notice Emitted when the tenant approves the deduction request.
    event DeductionApproved(address indexed tenant, uint256 landlordAmount, uint256 tenantAmount);

    /// @notice Emitted when the admin resolves a dispute between both parties.
    event AdminResolved(address indexed admin, uint256 landlordAmount, uint256 tenantAmount);

    /// @notice Emitted when the rental is concluded and escrow is closed.
    event RentalClosed();

    /// @notice Initializes the escrow contract.
    /// @param _depositToken Address of the ERC20 token used for deposits.
    /// @param _admin Address of the admin responsible for dispute resolution.
    constructor(address _depositToken, address _admin) {
        require(_depositToken != address(0), "Invalid token address");
        require(_admin != address(0), "Invalid admin address");
        depositToken = IERC20(_depositToken);
        admin = _admin;
    }

    /// @notice Creates a new rental agreement with a specified tenant and deposit amount.
    /// @dev Only the landlord (msg.sender) can call this function.
    /// @param _tenant The address of the tenant.
    /// @param _depositAmount Required deposit amount denominated in the ERC20 token.
    function createRental(address _tenant, uint256 _depositAmount) external {
        require(!rentalActive, "Rental already active");
        require(_tenant != address(0), "Invalid tenant address");
        require(_depositAmount > 0, "Deposit amount must be greater than zero");

        landlord = msg.sender;
        tenant = _tenant;
        depositAmount = _depositAmount;

        rentalActive = true;
        depositPaid = false;
        tenantApproved = false;
        landlordApproved = false;
        disputed = false;
        deductionRequested = 0;

        emit RentalCreated(landlord, tenant, depositAmount);
    }

    /// @notice Allows the tenant to pay the deposit.
    /// @dev Tenant must approve the escrow contract to spend `depositAmount` before calling this function.
    function payDeposit() external {
        require(rentalActive, "No active rental");
        require(msg.sender == tenant, "Only the tenant may pay the deposit");
        require(!depositPaid, "Deposit already paid");

        bool ok = depositToken.transferFrom(tenant, address(this), depositAmount);
        require(ok, "Token transfer failed");

        depositPaid = true;
        emit DepositPaid(tenant, depositAmount);
    }

    /// @notice Tenant approves the release of the deposit at the end of the rental period.
    function approveReleaseByTenant() external {
        require(rentalActive, "No active rental");
        require(depositPaid, "Deposit not yet paid");
        require(msg.sender == tenant, "Only the tenant can approve");
        tenantApproved = true;

        emit ReleaseApproved(msg.sender, tenantApproved, landlordApproved);
        _tryReleaseDeposit();
    }

    /// @notice Landlord approves the release of the deposit at the end of the rental period.
    function approveReleaseByLandlord() external {
        require(rentalActive, "No active rental");
        require(depositPaid, "Deposit not yet paid");
        require(msg.sender == landlord, "Only the landlord can approve");
        landlordApproved = true;

        emit ReleaseApproved(msg.sender, tenantApproved, landlordApproved);
        _tryReleaseDeposit();
    }

    /// @notice Landlord requests a partial deduction from the deposit.
    /// @param amount The amount to be deducted and transferred to the landlord if tenant approves.
    function requestDeduction(uint256 amount) external {
        require(rentalActive, "No active rental");
        require(depositPaid, "Deposit not yet paid");
        require(msg.sender == landlord, "Only the landlord can request deductions");
        require(amount > 0 && amount <= depositAmount, "Invalid deduction amount");

        deductionRequested = amount;
        disputed = false;

        emit DeductionRequested(landlord, amount);
    }

    /// @notice Tenant approves the landlord’s deduction request.
    /// @dev Tokens are distributed: requested amount to landlord, remainder to tenant.
    function approveDeductionByTenant() external {
        require(rentalActive, "No active rental");
        require(depositPaid, "Deposit not yet paid");
        require(msg.sender == tenant, "Only the tenant can approve deductions");
        require(deductionRequested > 0, "No deduction request pending");

        uint256 landlordAmount = deductionRequested;
        uint256 tenantAmount = depositAmount - landlordAmount;

        if (landlordAmount > 0) {
            require(depositToken.transfer(landlord, landlordAmount), "Transfer to landlord failed");
        }
        if (tenantAmount > 0) {
            require(depositToken.transfer(tenant, tenantAmount), "Transfer to tenant failed");
        }

        emit DeductionApproved(tenant, landlordAmount, tenantAmount);
        _closeRental();
    }

    /// @notice Admin resolves a dispute and determines the deposit distribution.
    /// @dev Admin decides how much goes to the landlord; the rest goes to the tenant.
    /// @param amountToLandlord Amount allocated to the landlord.
    function adminResolve(uint256 amountToLandlord) external {
        require(msg.sender == admin, "Only admin may resolve disputes");
        require(rentalActive, "No active rental");
        require(depositPaid, "Deposit not yet paid");
        require(amountToLandlord <= depositAmount, "Invalid allocation amount");

        disputed = true;

        uint256 landlordAmount = amountToLandlord;
        uint256 tenantAmount = depositAmount - landlordAmount;

        if (landlordAmount > 0) {
            require(depositToken.transfer(landlord, landlordAmount), "Transfer to landlord failed");
        }
        if (tenantAmount > 0) {
            require(depositToken.transfer(tenant, tenantAmount), "Transfer to tenant failed");
        }

        emit AdminResolved(msg.sender, landlordAmount, tenantAmount);
        _closeRental();
    }

    /// @notice Returns the current status of the rental agreement.
    /// @return _rentalActive Whether a rental is active.
    /// @return _depositPaid Whether the deposit has been paid.
    /// @return _tenantApproved Whether tenant approved the release.
    /// @return _landlordApproved Whether landlord approved the release.
    /// @return _disputed Whether the agreement is disputed.
    function getRentalStatus()
        external
        view
        returns (
            bool _rentalActive,
            bool _depositPaid,
            bool _tenantApproved,
            bool _landlordApproved,
            bool _disputed
        )
    {
        return (rentalActive, depositPaid, tenantApproved, landlordApproved, disputed);
    }

    /// @notice Returns total deposit and the amount currently locked in escrow.
    /// @return totalDeposit Total deposit amount of the rental.
    /// @return lockedAmount Amount of tokens still locked in escrow.
    function getDepositInfo()
        external
        view
        returns (uint256 totalDeposit, uint256 lockedAmount)
    {
        totalDeposit = depositAmount;
        lockedAmount = (rentalActive && depositPaid) ? depositAmount : 0;
    }

        /// @dev Attempts to release the deposit if both parties have approved.
    function _tryReleaseDeposit() internal {
        if (tenantApproved && landlordApproved && rentalActive && depositPaid && !disputed) {
            require(depositToken.transfer(tenant, depositAmount), "Transfer to tenant failed");
            emit RentalClosed();
            _resetState();
        }
    }

    /// @dev Concludes the rental and resets internal state.
    function _closeRental() internal {
        emit RentalClosed();
        _resetState();
    }

    /// @dev Resets rental-related state variables.
    function _resetState() internal {
        rentalActive = false;
        depositPaid = false;
        tenantApproved = false;
        landlordApproved = false;
        disputed = false;
        deductionRequested = 0;
        depositAmount = 0;
    }
}