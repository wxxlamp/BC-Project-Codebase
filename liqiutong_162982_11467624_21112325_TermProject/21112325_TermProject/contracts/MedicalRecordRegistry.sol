// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

/// @notice Minimal interface for the incentive token.
/// @dev Our HealthRecordToken implements this.
interface IHealthRecordToken {
    function mint(address to, uint256 amount) external;
    function totalSupply() external view returns (uint256);
}

/// @title Decentralized Medical Record Registry
/// @notice Stores metadata references to medical records and rewards providers
///         with ERC20 tokens when they create records.
contract MedicalRecordRegistry is AccessControl {
    // -------------------- Roles --------------------
    bytes32 public constant PROVIDER_ROLE = keccak256("PROVIDER_ROLE");

    // -------------------- Record Storage --------------------
    struct Record {
        address patient;
        address provider;
        string recordType;
        uint256 timestamp;
        string recordUri;
        bytes32 recordHash;
        bool exists;
    }

    // recordId => Record
    mapping(bytes32 => Record) private records;

    // recordId => (viewer => canView)
    mapping(bytes32 => mapping(address => bool)) private recordAccess;

    // patient => list of recordIds
    mapping(address => bytes32[]) private patientRecords;

    // -------------------- Metrics --------------------
    uint256 private providerCount;        // active providers
    uint256 private recordCount;          // total records created
    uint256 private totalAccessGrants;    // cumulative access grants (not decremented)

    // Incentive token & reward
    IHealthRecordToken public immutable rewardToken;
    uint256 public immutable rewardPerRecord;

    // -------------------- Events --------------------
    event ProviderRegistered(address indexed provider);
    event ProviderDeactivated(address indexed provider);

    event RecordCreated(
        bytes32 indexed recordId,
        address indexed patient,
        address indexed provider,
        string recordType,
        uint256 timestamp,
        string recordUri,
        bytes32 recordHash
    );

    event AccessGranted(
        bytes32 indexed recordId,
        address indexed patient,
        address indexed viewer
    );

    event AccessRevoked(
        bytes32 indexed recordId,
        address indexed patient,
        address indexed viewer
    );

    // -------------------- Constructor --------------------
    /// @param tokenAddress Address of deployed HealthRecordToken (or compatible).
    /// @param rewardPerRecord_ Reward paid to provider per record created.
    constructor(address tokenAddress, uint256 rewardPerRecord_) {
        require(tokenAddress != address(0), "MRR: invalid token");
        rewardToken = IHealthRecordToken(tokenAddress);
        rewardPerRecord = rewardPerRecord_;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    // -------------------- Role Management --------------------

    /// @notice Admin-only. Grants PROVIDER_ROLE to a verified healthcare provider.
    function registerProvider(address provider) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(provider != address(0), "MRR: invalid provider address");

        if (!hasRole(PROVIDER_ROLE, provider)) {
            providerCount += 1;
        }

        _grantRole(PROVIDER_ROLE, provider);
        emit ProviderRegistered(provider);
    }

    /// @notice Admin-only. Revokes provider permissions.
    function deactivateProvider(address provider) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(hasRole(PROVIDER_ROLE, provider), "MRR: not a provider");

        _revokeRole(PROVIDER_ROLE, provider);

        if (providerCount > 0) {
            providerCount -= 1;
        }

        emit ProviderDeactivated(provider);
    }

    // -------------------- Record Management --------------------

    /// @notice Only providers may call this. Creates a record entry linked to a patient
    ///         and rewards the provider via token minting.
    function createRecord(
        address patient,
        string calldata recordType,
        uint256 timestamp,
        string calldata recordUri,
        bytes32 recordHash
    ) external onlyRole(PROVIDER_ROLE) returns (bytes32 recordId) {
        require(patient != address(0), "MRR: invalid patient");
        require(timestamp > 0, "MRR: invalid timestamp");
        require(bytes(recordUri).length > 0, "MRR: empty URI");
        require(recordHash != bytes32(0), "MRR: empty hash");

        // Derive a unique ID from data + counter
        recordId = keccak256(
            abi.encodePacked(
                patient,
                msg.sender,
                recordType,
                timestamp,
                recordUri,
                recordHash,
                block.chainid,
                recordCount
            )
        );
        require(!records[recordId].exists, "MRR: record already exists");

        records[recordId] = Record({
            patient: patient,
            provider: msg.sender,
            recordType: recordType,
            timestamp: timestamp,
            recordUri: recordUri,
            recordHash: recordHash,
            exists: true
        });

        // Track record IDs per patient
        patientRecords[patient].push(recordId);

        recordCount += 1;

        // Reward the provider (this contract must have MINTER_ROLE on token)
        rewardToken.mint(msg.sender, rewardPerRecord);

        emit RecordCreated(
            recordId,
            patient,
            msg.sender,
            recordType,
            timestamp,
            recordUri,
            recordHash
        );

        return recordId;
    }

    // -------------------- Access Control (Patient-Centric) --------------------

    /// @notice Patient-only. Grants view rights to a specialist/insurer.
    function grantAccess(bytes32 recordId, address viewer) external {
        Record storage rec = records[recordId];
        require(rec.exists, "MRR: record does not exist");
        require(rec.patient == msg.sender, "MRR: only patient can grant");
        require(viewer != address(0), "MRR: invalid viewer");

        if (!recordAccess[recordId][viewer]) {
            recordAccess[recordId][viewer] = true;
            totalAccessGrants += 1;
        }

        emit AccessGranted(recordId, msg.sender, viewer);
    }

    /// @notice Patient-only. Removes previously granted access.
    function revokeAccess(bytes32 recordId, address viewer) external {
        Record storage rec = records[recordId];
        require(rec.exists, "MRR: record does not exist");
        require(rec.patient == msg.sender, "MRR: only patient can revoke");
        require(viewer != address(0), "MRR: invalid viewer");

        if (recordAccess[recordId][viewer]) {
            recordAccess[recordId][viewer] = false;
        }

        emit AccessRevoked(recordId, msg.sender, viewer);
    }

    /// @notice Checks whether a viewer is authorized to access the off-chain record.
    function canViewRecord(bytes32 recordId, address viewer) public view returns (bool) {
        Record storage rec = records[recordId];
        if (!rec.exists) {
            return false;
        }

        // Patient, provider, and admin always have access
        if (
            viewer == rec.patient ||
            viewer == rec.provider ||
            hasRole(DEFAULT_ADMIN_ROLE, viewer)
        ) {
            return true;
        }

        return recordAccess[recordId][viewer];
    }

    // -------------------- View Functions --------------------

    /// @notice Returns non-sensitive metadata for a record.
    function getRecordMetadata(bytes32 recordId)
        external
        view
        returns (
            address patient,
            address provider,
            string memory recordType,
            uint256 timestamp,
            string memory recordUri,
            bytes32 recordHash
        )
    {
        Record storage rec = records[recordId];
        require(rec.exists, "MRR: record does not exist");

        return (
            rec.patient,
            rec.provider,
            rec.recordType,
            rec.timestamp,
            rec.recordUri,
            rec.recordHash
        );
    }

    /// @notice Returns all record IDs associated with a given patient.
    function getRecordsByPatient(address patient)
        external
        view
        returns (bytes32[] memory)
    {
        return patientRecords[patient];
    }

    /// @notice View aggregated statistics and total token supply.
    function getStatistics()
        external
        view
        returns (
            uint256 _providerCount,
            uint256 _recordCount,
            uint256 _totalGrantedAccess,
            uint256 _totalTokensMinted
        )
    {
        _providerCount = providerCount;
        _recordCount = recordCount;
        _totalGrantedAccess = totalAccessGrants;
        _totalTokensMinted = rewardToken.totalSupply();
    }
}
