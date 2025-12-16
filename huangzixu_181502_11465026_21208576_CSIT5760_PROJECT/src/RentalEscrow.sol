// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title Decentralized Rental Security Deposit Escrow
 * @author CSIT5760 Student
 * @notice Handles rental deposits, role management, and dispute resolution.
 */
contract RentalEscrow is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // --- Roles ---
    bytes32 public constant LANDLORD_ROLE = keccak256("LANDLORD_ROLE");
    bytes32 public constant ARBITRATOR_ROLE = keccak256("ARBITRATOR_ROLE");

    // --- State Definitions ---
    enum EscrowState {
        Created,            // Agreement created by landlord
        Active,             // Tenant has deposited funds
        ReleaseRequested,   // One party requested a payout
        Disputed,           // Escalated to arbiter
        Completed,          // Funds released, contract closed
        Cancelled           // Cancelled before deposit
    }

    struct Agreement {
        uint256 id;
        address landlord;
        address tenant;
        address arbiter;    // Designated arbiter for this contract
        uint256 depositAmount;
        uint256 leaseEndTimestamp;
        string ipfsMetadata; // Link to PDF/Metadata
        EscrowState state;
        
        // Settlement Proposal fields
        uint256 proposedRefundToTenant; // How much to give back to tenant
        uint256 proposedPayToLandlord;  // How much landlord keeps
        address initiatedBy;            // Who started the release request
    }

    // --- Storage ---
    IERC20 public immutable paymentToken;
    uint256 private agreementIdCounter;
    mapping(uint256 => Agreement) public agreements;

    // --- Events ---
    event AgreementCreated(uint256 indexed agreementId, address indexed landlord, address indexed tenant, uint256 amount);
    event DepositReceived(uint256 indexed agreementId, address indexed tenant, uint256 amount);
    event ReleaseRequested(uint256 indexed agreementId, address initiator, uint256 toTenant, uint256 toLandlord);
    event DisputeRaised(uint256 indexed agreementId, address raiser);
    event AgreementResolved(uint256 indexed agreementId, uint256 toTenant, uint256 toLandlord, string reason);

    // --- Modifiers ---
    modifier onlyLandlord() {
        require(hasRole(LANDLORD_ROLE, msg.sender), "Caller is not a verified landlord");
        _;
    }

    modifier onlyAgreementParty(uint256 _id) {
        require(msg.sender == agreements[_id].landlord || msg.sender == agreements[_id].tenant, "Not a party to this agreement");
        _;
    }

    constructor(address _tokenAddress) {
        require(_tokenAddress != address(0), "Invalid token address");
        paymentToken = IERC20(_tokenAddress);
        
        // Grant deployer the default admin role (can register landlords/arbiters)
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    // ==========================================
    // 1. User Registration (Admin Functions)
    // ==========================================

    function registerLandlord(address _landlord) external onlyRole(DEFAULT_ADMIN_ROLE) {
        grantRole(LANDLORD_ROLE, _landlord);
    }

    function registerArbitrator(address _arbiter) external onlyRole(DEFAULT_ADMIN_ROLE) {
        grantRole(ARBITRATOR_ROLE, _arbiter);
    }

    // ==========================================
    // 2. Agreement Lifecycle
    // ==========================================

    /**
     * @notice Landlord creates a rental agreement terms
     */
    function createAgreement(
        address _tenant,
        address _arbiter,
        uint256 _depositAmount,
        uint256 _leaseEndTimestamp,
        string memory _ipfsMetadata
    ) external onlyLandlord returns (uint256) {
        require(_tenant != address(0), "Invalid tenant");
        require(hasRole(ARBITRATOR_ROLE, _arbiter), "Invalid or unauthorized arbiter");
        require(_depositAmount > 0, "Deposit must be > 0");

        agreementIdCounter++;
        uint256 newId = agreementIdCounter;

        agreements[newId] = Agreement({
            id: newId,
            landlord: msg.sender,
            tenant: _tenant,
            arbiter: _arbiter,
            depositAmount: _depositAmount,
            leaseEndTimestamp: _leaseEndTimestamp,
            ipfsMetadata: _ipfsMetadata,
            state: EscrowState.Created,
            proposedRefundToTenant: 0,
            proposedPayToLandlord: 0,
            initiatedBy: address(0)
        });

        emit AgreementCreated(newId, msg.sender, _tenant, _depositAmount);
        return newId;
    }

    /**
     * @notice Tenant deposits the security deposit
     */
    function depositToEscrow(uint256 _agreementId) external nonReentrant {
        Agreement storage agr = agreements[_agreementId];
        
        require(msg.sender == agr.tenant, "Only designated tenant can deposit");
        require(agr.state == EscrowState.Created, "Invalid state for deposit");

        // Transfer tokens from tenant to this contract
        // NOTE: Tenant must have called token.approve() first
        paymentToken.safeTransferFrom(msg.sender, address(this), agr.depositAmount);

        agr.state = EscrowState.Active;
        emit DepositReceived(_agreementId, msg.sender, agr.depositAmount);
    }

    // ==========================================
    // 3. Release & Settlement Flow
    // ==========================================

    /**
     * @notice Either party requests how the funds should be split/returned.
     * @param _refundToTenant Amount to go back to tenant
     * @param _payToLandlord Amount to go to landlord (damages/rent arrears)
     */
    function requestRelease(uint256 _agreementId, uint256 _refundToTenant, uint256 _payToLandlord) external onlyAgreementParty(_agreementId) {
        Agreement storage agr = agreements[_agreementId];
        require(agr.state == EscrowState.Active || agr.state == EscrowState.ReleaseRequested, "Invalid state");
        require(_refundToTenant + _payToLandlord == agr.depositAmount, "Amounts must match total deposit");

        // If the OTHER party already requested exactly this split, we treat this as an approval
        if (agr.state == EscrowState.ReleaseRequested && agr.initiatedBy != msg.sender) {
             if (agr.proposedRefundToTenant == _refundToTenant && agr.proposedPayToLandlord == _payToLandlord) {
                 _finalizeRelease(_agreementId, _refundToTenant, _payToLandlord);
                 return;
             }
        }

        // Otherwise, update the proposal
        agr.proposedRefundToTenant = _refundToTenant;
        agr.proposedPayToLandlord = _payToLandlord;
        agr.initiatedBy = msg.sender;
        agr.state = EscrowState.ReleaseRequested;

        emit ReleaseRequested(_agreementId, msg.sender, _refundToTenant, _payToLandlord);
    }

    /**
     * @notice The other party approves the current release proposal
     */
    function approveRelease(uint256 _agreementId) external nonReentrant onlyAgreementParty(_agreementId) {
        Agreement storage agr = agreements[_agreementId];
        require(agr.state == EscrowState.ReleaseRequested, "No pending request");
        require(msg.sender != agr.initiatedBy, "Cannot approve own request");

        _finalizeRelease(_agreementId, agr.proposedRefundToTenant, agr.proposedPayToLandlord);
    }

    // ==========================================
    // 4. Dispute Resolution
    // ==========================================

    /**
     * @notice Escalates the agreement to a dispute state. Locks funds until arbiter acts.
     */
    function raiseDispute(uint256 _agreementId) external onlyAgreementParty(_agreementId) {
        Agreement storage agr = agreements[_agreementId];
        require(agr.state == EscrowState.Active || agr.state == EscrowState.ReleaseRequested, "Cannot dispute now");

        agr.state = EscrowState.Disputed;
        emit DisputeRaised(_agreementId, msg.sender);
    }

    /**
     * @notice Arbiter makes the final decision on fund split.
     */
    function arbitratorResolve(uint256 _agreementId, uint256 _refundToTenant, uint256 _payToLandlord) external nonReentrant {
        Agreement storage agr = agreements[_agreementId];
        require(msg.sender == agr.arbiter, "Not the assigned arbiter");
        require(agr.state == EscrowState.Disputed, "Not in dispute");
        require(_refundToTenant + _payToLandlord == agr.depositAmount, "Invalid split amounts");

        _finalizeRelease(_agreementId, _refundToTenant, _payToLandlord);
    }

    // ==========================================
    // 5. Internal Helper
    // ==========================================

    function _finalizeRelease(uint256 _id, uint256 _toTenant, uint256 _toLandlord) internal {
        Agreement storage agr = agreements[_id];
        
        agr.state = EscrowState.Completed;

        if (_toTenant > 0) {
            paymentToken.safeTransfer(agr.tenant, _toTenant);
        }
        if (_toLandlord > 0) {
            paymentToken.safeTransfer(agr.landlord, _toLandlord);
        }

        emit AgreementResolved(_id, _toTenant, _toLandlord, "Mutual Agreement or Arbitration");
    }

    // ==========================================
    // 6. View Functions (For Dashboard/Verification)
    // ==========================================

    function getAgreementDetails(uint256 _id) external view returns (
        address landlord, 
        address tenant, 
        address arbiter, 
        uint256 depositAmount, 
        EscrowState state,
        string memory ipfsMetadata
    ) {
        Agreement memory agr = agreements[_id];
        return (agr.landlord, agr.tenant, agr.arbiter, agr.depositAmount, agr.state, agr.ipfsMetadata);
    }
}