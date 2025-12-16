// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract RentalEscrow is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant LANDLORD_ROLE = keccak256("LANDLORD_ROLE");
    bytes32 public constant TENANT_ROLE = keccak256("TENANT_ROLE");

    enum LeaseState { None, Pending, Active, Ended, InDispute, Resolved }

    struct Lease {
        uint256 id;
        address landlord;
        address tenant;
        IERC20 token;
        uint256 deposit;
        uint256 leaseStart;
        uint256 leaseEnd;
        LeaseState state;
        uint256 claimAmount;
        string evidenceHash;
    }

    uint256 public leaseCount;
    mapping(uint256 => Lease) public leases;
    mapping(uint256 => bool) public depositLocked;

    event LeaseCreated(uint256 indexed leaseId, address indexed landlord, address indexed tenant, uint256 deposit);
    event LeaseConfirmed(uint256 indexed leaseId, address tenant);
    event ViolationSubmitted(uint256 indexed leaseId, uint256 claimAmount, string evidenceHash);
    event DisputeResolved(uint256 indexed leaseId, bool landlordWins, uint256 landlordAmount, uint256 tenantAmount);
    event RefundIssued(uint256 indexed leaseId, address to, uint256 amount);

    constructor(address admin) {
        // IMPORTANT: use _grantRole instead of deprecated _setupRole
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
    }

    function grantLandlordRole(address landlord) external onlyRole(ADMIN_ROLE) {
        _grantRole(LANDLORD_ROLE, landlord);
    }

    function grantTenantRole(address tenant) external onlyRole(ADMIN_ROLE) {
        _grantRole(TENANT_ROLE, tenant);
    }

    function createLease(
        address tenant,
        address tokenAddress,
        uint256 deposit,
        uint256 leaseStart,
        uint256 leaseEnd
    ) external onlyRole(LANDLORD_ROLE) returns (uint256) {
        require(hasRole(TENANT_ROLE, tenant), "tenant not registered");
        require(deposit > 0, "deposit > 0");
        require(leaseEnd > leaseStart, "invalid period");

        leaseCount += 1;

        leases[leaseCount] = Lease({
            id: leaseCount,
            landlord: msg.sender,
            tenant: tenant,
            token: IERC20(tokenAddress),
            deposit: deposit,
            leaseStart: leaseStart,
            leaseEnd: leaseEnd,
            state: LeaseState.Pending,
            claimAmount: 0,
            evidenceHash: ""
        });

        emit LeaseCreated(leaseCount, msg.sender, tenant, deposit);
        return leaseCount;
    }

    function confirmLease(uint256 leaseId) external nonReentrant {
        Lease storage L = leases[leaseId];
        require(L.id != 0, "lease not found");
        require(msg.sender == L.tenant, "only tenant");
        require(L.state == LeaseState.Pending, "not pending");

        L.token.safeTransferFrom(msg.sender, address(this), L.deposit);
        depositLocked[leaseId] = true;

        L.state = LeaseState.Active;

        emit LeaseConfirmed(leaseId, msg.sender);
    }

    function submitViolation(uint256 leaseId, uint256 claimAmount, string calldata evidenceHash)
        external onlyRole(LANDLORD_ROLE)
    {
        Lease storage L = leases[leaseId];
        require(L.id != 0, "lease not found");
        require(msg.sender == L.landlord, "only landlord");
        require(depositLocked[leaseId], "no deposit");
        require(claimAmount <= L.deposit, "claim > deposit");
        require(
            L.state == LeaseState.Active || L.state == LeaseState.Ended,
            "invalid state"
        );

        L.claimAmount = claimAmount;
        L.evidenceHash = evidenceHash;
        L.state = LeaseState.InDispute;

        emit ViolationSubmitted(leaseId, claimAmount, evidenceHash);
    }

    function resolveDispute(uint256 leaseId, bool landlordWins)
        external onlyRole(ADMIN_ROLE) nonReentrant
    {
        Lease storage L = leases[leaseId];
        require(L.id != 0, "lease not found");
        require(L.state == LeaseState.InDispute, "not in dispute");

        uint256 landlordAmount = landlordWins ? L.claimAmount : 0;
        uint256 tenantAmount = landlordWins ? (L.deposit - L.claimAmount) : L.deposit;

        if (landlordAmount > 0) {
            L.token.safeTransfer(L.landlord, landlordAmount);
        }
        if (tenantAmount > 0) {
            L.token.safeTransfer(L.tenant, tenantAmount);
        }

        L.state = LeaseState.Resolved;
        depositLocked[leaseId] = false;

        emit DisputeResolved(leaseId, landlordWins, landlordAmount, tenantAmount);
    }

    function requestRefund(uint256 leaseId) external nonReentrant {
        Lease storage L = leases[leaseId];
        require(L.id != 0, "lease not found");
        require(msg.sender == L.tenant, "only tenant");
        require(block.timestamp >= L.leaseEnd, "lease not ended");
        require(depositLocked[leaseId], "no deposit");
        require(
            L.state == LeaseState.Active || L.state == LeaseState.Ended,
            "invalid state"
        );

        uint256 amount = L.deposit;
        L.token.safeTransfer(L.tenant, amount);

        L.state = LeaseState.Resolved;
        depositLocked[leaseId] = false;

        emit RefundIssued(leaseId, L.tenant, amount);
    }

    function getLease(uint256 leaseId)
        external
        view
        returns (
            uint256 id,
            address landlord,
            address tenant,
            address token,
            uint256 deposit,
            uint256 leaseStart,
            uint256 leaseEnd,
            LeaseState state,
            uint256 claimAmount,
            string memory evidenceHash
        )
    {
        Lease storage L = leases[leaseId];
        require(L.id != 0, "lease not found");

        return (
            L.id,
            L.landlord,
            L.tenant,
            address(L.token),
            L.deposit,
            L.leaseStart,
            L.leaseEnd,
            L.state,
            L.claimAmount,
            L.evidenceHash
        );
    }
}
