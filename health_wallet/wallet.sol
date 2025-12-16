// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract HealthWallet is ERC721URIStorage, Ownable, ReentrancyGuard {
    enum AccessAction { GRANTED, REVOKED, RECORD_CREATED, RECORD_UPDATED, EMERGENCY_ACCESS }

    struct Accessdetail {
        bool canaccess;
        uint256 accessperiod; // 0 means "no expiry" (in blocks)
    }

    struct HealthRecord {
        uint256 tokenId;
        uint256 lastUpdated;
        mapping(address => Accessdetail) accessList;
        mapping(address => bool) emergencyResponders;
    }

    struct Provider {
        string providerName;
        bool isRegistered;
        uint256 registrationDate;
    }

    struct AccessLog {
        address accessor;
        address grantedBy;
        AccessAction action;
        uint256 timestamp;
        string description;
    }

    mapping(address => HealthRecord) public records;
    mapping(address => bool) public hasProfile;
    mapping(address => Provider) public providers;
    mapping(uint256 => address) public tokenIdToPatient;
    mapping(address => AccessLog[]) private accessLogs;

    uint256 public tokenCounter;
    address[] public registeredProviders;

    // Constants for block-based time calculation
    // Assuming ~12 seconds per block on Ethereum mainnet
    uint256 private constant BLOCKS_PER_HOUR = 300;
    uint256 private constant BLOCKS_PER_DAY = 7200;

    event ProviderRegistered(
        address indexed providerAddress,
        string providerName,
        uint256 timestamp
    );
    event RecordUploaded(
        address indexed patientAddress,
        string recordUrl,
        uint256 timestamp
    );
    event AccessGranted(
        address indexed patientAddress,
        address indexed providerAddress,
        uint256 timestamp
    );
    event AccessRevoked(
        address indexed patientAddress,
        address indexed providerAddress,
        uint256 timestamp
    );

    constructor() ERC721("Health Record", "HLTH") Ownable(msg.sender) {}

    modifier onlyRegisteredProvider() {
        require(providers[msg.sender].isRegistered, "Provider not registered");
        _;
    }

    modifier onlyPatient() {
        require(hasProfile[msg.sender], "Patient profile does not exist");
        _;
    }

    /*//////////////////////////////////////////////////////////////
                             INTERNAL HELPERS
    //////////////////////////////////////////////////////////////*/

    function _hasValidAccess(
        address patientAddress,
        address accessor
    ) internal view returns (bool) {
        if (!hasProfile[patientAddress]) {
            return false;
        }

        if (accessor == patientAddress) {
            return true;
        }

        Accessdetail storage detail = records[patientAddress].accessList[accessor];

        if (!detail.canaccess) {
            return false;
        }

        if (detail.accessperiod == 0) {
            return true;
        }

        // Changed from timestamp to block number comparison
        return block.number <= detail.accessperiod;
    }

    /*//////////////////////////////////////////////////////////////
                             PROVIDERS
    //////////////////////////////////////////////////////////////*/

    function registerProvider(
        address providerAddress,
        string memory providerName
    ) public onlyOwner {
        require(providerAddress != address(0), "Invalid provider address");
        require(!providers[providerAddress].isRegistered, "Provider already registered");
        require(bytes(providerName).length > 0, "Provider name cannot be empty");

        providers[providerAddress] = Provider({
            providerName: providerName,
            isRegistered: true,
            registrationDate: block.timestamp
        });

        registeredProviders.push(providerAddress);

        emit ProviderRegistered(providerAddress, providerName, block.timestamp);
    }

    function deregisterProvider(address providerAddress) public onlyOwner {
        require(providers[providerAddress].isRegistered, "Provider not registered");
        providers[providerAddress].isRegistered = false;
    }

    /*//////////////////////////////////////////////////////////////
                             PATIENT / RECORD
    //////////////////////////////////////////////////////////////*/

    /// @dev Fixed reentrancy by following CEI pattern: all state changes before external call
    function registerPatient(string memory ipfsUrl) public nonReentrant {
        // CHECKS
        require(!hasProfile[msg.sender], "Patient already has a health record");
        require(bytes(ipfsUrl).length > 0, "Record URL cannot be empty");

        // EFFECTS - Update all state variables BEFORE external calls
        tokenCounter += 1;
        uint256 tokenId = tokenCounter;

        // Mark profile as existing immediately
        hasProfile[msg.sender] = true;
        tokenIdToPatient[tokenId] = msg.sender;

        // Initialize record storage
        HealthRecord storage rec = records[msg.sender];
        rec.tokenId = tokenId;
        rec.lastUpdated = block.timestamp;
        rec.accessList[msg.sender].canaccess = true;
        rec.accessList[msg.sender].accessperiod = 0;

        // Add access log before external call
        accessLogs[msg.sender].push(
            AccessLog({
                accessor: msg.sender,
                grantedBy: msg.sender,
                action: AccessAction.RECORD_CREATED,
                timestamp: block.timestamp,
                description: "Patient registered and created health record"
            })
        );

        // INTERACTIONS - External calls LAST
        _safeMint(msg.sender, tokenId);
        _setTokenURI(tokenId, ipfsUrl);

        emit RecordUploaded(msg.sender, ipfsUrl, block.timestamp);
    }

    function updateRecord(
        address patientAddress,
        string memory ipfsUrl
    ) public nonReentrant {
        require(hasProfile[patientAddress], "Patient profile does not exist");
        require(
            _hasValidAccess(patientAddress, msg.sender),
            "Not authorized to access this patient record"
        );
        require(bytes(ipfsUrl).length > 0, "Record URL cannot be empty");

        uint256 tokenId = records[patientAddress].tokenId;

        _setTokenURI(tokenId, ipfsUrl);
        records[patientAddress].lastUpdated = block.timestamp;

        string memory description = msg.sender == patientAddress
            ? "Patient updated their own record"
            : "Provider updated patient record";

        _addAccessLog(
            patientAddress,
            msg.sender,
            msg.sender,
            AccessAction.RECORD_UPDATED,
            description
        );

        emit RecordUploaded(patientAddress, ipfsUrl, block.timestamp);
    }

    function getRecordDetail(
        address patientAddress
    ) public view returns (string memory url, uint256 lastUpdated) {
        require(hasProfile[patientAddress], "Patient profile does not exist");
        require(
            _hasValidAccess(patientAddress, msg.sender),
            "Not authorized to access this patient record"
        );

        uint256 tokenId = records[patientAddress].tokenId;
        return (tokenURI(tokenId), records[patientAddress].lastUpdated);
    }

    /*//////////////////////////////////////////////////////////////
                             ACCESS CONTROL
    //////////////////////////////////////////////////////////////*/

    /// @dev durationInBlocks: 0 means "no expiry". Use helper functions to convert time to blocks
    /// @param durationInBlocks Number of blocks for access (e.g., use blocksForDays(7) for 7 days)
    function grantAccess(address providerAddress, uint256 durationInBlocks) public onlyPatient nonReentrant {
        require(providers[providerAddress].isRegistered, "Provider not registered");
        require(providerAddress != address(0), "Invalid provider address");

        Accessdetail storage detail = records[msg.sender].accessList[providerAddress];

        // Changed to block number comparison
        bool isCurrentlyActive = detail.canaccess &&
            (detail.accessperiod == 0 || block.number <= detail.accessperiod);

        require(!isCurrentlyActive, "Access already granted and not expired");

        detail.canaccess = true;
        if (durationInBlocks == 0) {
            detail.accessperiod = 0;
        } else {
            detail.accessperiod = block.number + durationInBlocks;
        }

        _addAccessLog(
            msg.sender,
            providerAddress,
            msg.sender,
            AccessAction.GRANTED,
            string(
                abi.encodePacked(
                    "Access granted to provider: ",
                    providers[providerAddress].providerName
                )
            )
        );

        emit AccessGranted(msg.sender, providerAddress, block.timestamp);
    }

    function revokeAccess(address providerAddress) public onlyPatient nonReentrant {
        require(providerAddress != msg.sender, "Cannot revoke own access");

        Accessdetail storage detail = records[msg.sender].accessList[providerAddress];

        // Changed to block number comparison
        bool isCurrentlyActive = detail.canaccess &&
            (detail.accessperiod == 0 || block.number <= detail.accessperiod);

        require(isCurrentlyActive, "Access not currently active");

        detail.canaccess = false;
        detail.accessperiod = 0;

        _addAccessLog(
            msg.sender,
            providerAddress,
            msg.sender,
            AccessAction.REVOKED,
            string(
                abi.encodePacked(
                    "Access revoked from provider: ",
                    providers[providerAddress].providerName
                )
            )
        );

        emit AccessRevoked(msg.sender, providerAddress, block.timestamp);
    }

    function checkAccess(
        address patientAddress,
        address providerAddress
    ) public view returns (bool) {
        return _hasValidAccess(patientAddress, providerAddress);
    }

    /*//////////////////////////////////////////////////////////////
                        EMERGENCY ACCESS CONTROL
    //////////////////////////////////////////////////////////////*/

    function enableEmergencyAccess(address emergencyResponder) public onlyPatient nonReentrant {
        require(emergencyResponder != address(0), "Invalid responder address");
        require(providers[emergencyResponder].isRegistered, "Responder not registered");

        HealthRecord storage rec = records[msg.sender];
        require(!rec.emergencyResponders[emergencyResponder], "Already an emergency responder");

        rec.emergencyResponders[emergencyResponder] = true;

        _addAccessLog(
            msg.sender,
            emergencyResponder,
            msg.sender,
            AccessAction.GRANTED,
            "Emergency responder designated"
        );
    }

    function disableEmergencyAccess(address emergencyResponder) public onlyPatient nonReentrant {
        HealthRecord storage rec = records[msg.sender];
        require(rec.emergencyResponders[emergencyResponder], "Not an emergency responder");

        rec.emergencyResponders[emergencyResponder] = false;

        _addAccessLog(
            msg.sender,
            emergencyResponder,
            msg.sender,
            AccessAction.REVOKED,
            "Emergency responder removed"
        );
    }

    function isEmergencyResponder(address patient, address responder)
        public
        view
        returns (bool)
    {
        if (!hasProfile[patient]) return false;
        return records[patient].emergencyResponders[responder];
    }

    function emergencyGetRecordDetail(
        address patientAddress,
        string memory reason
    ) public nonReentrant returns (string memory url, uint256 lastUpdated) {
        require(hasProfile[patientAddress], "Patient profile does not exist");

        HealthRecord storage rec = records[patientAddress];
        require(
            rec.emergencyResponders[msg.sender],
            "Caller not designated as emergency responder"
        );

        uint256 tokenId = rec.tokenId;
        url = tokenURI(tokenId);
        lastUpdated = rec.lastUpdated;

        _addAccessLog(
            patientAddress,
            msg.sender,
            msg.sender,
            AccessAction.EMERGENCY_ACCESS,
            bytes(reason).length > 0 ? reason : "Emergency override access"
        );
    }

    /*//////////////////////////////////////////////////////////////
                               AUDIT LOGS
    //////////////////////////////////////////////////////////////*/

    function _addAccessLog(
        address patientAddress,
        address accessor,
        address grantedBy,
        AccessAction action,
        string memory description
    ) private {
        accessLogs[patientAddress].push(
            AccessLog({
                accessor: accessor,
                grantedBy: grantedBy,
                action: action,
                timestamp: block.timestamp,
                description: description
            })
        );
    }

    function getAccessLog(uint256 tokenId) public view returns (AccessLog[] memory) {
        address patientAddress = tokenIdToPatient[tokenId];
        require(patientAddress != address(0), "Record does not exist");
        require(
            _hasValidAccess(patientAddress, msg.sender) || msg.sender == owner(),
            "Not authorized to view access logs"
        );

        return accessLogs[patientAddress];
    }

    function getAccessLogCount(uint256 tokenId) public view returns (uint256) {
        address patientAddress = tokenIdToPatient[tokenId];
        require(patientAddress != address(0), "Record does not exist");
        require(
            _hasValidAccess(patientAddress, msg.sender) || msg.sender == owner(),
            "Not authorized to view access logs"
        );

        return accessLogs[patientAddress].length;
    }

    /*//////////////////////////////////////////////////////////////
                           PROVIDER HELPERS
    //////////////////////////////////////////////////////////////*/

    function getProviderCount() public view returns (uint256) {
        return registeredProviders.length;
    }

    function getProviderInfo(address providerAddress)
        public
        view
        returns (string memory providerName, bool isRegistered, uint256 registrationDate)
    {
        Provider memory provider = providers[providerAddress];
        return (provider.providerName, provider.isRegistered, provider.registrationDate);
    }

    /*//////////////////////////////////////////////////////////////
                        TIME CONVERSION HELPERS
    //////////////////////////////////////////////////////////////*/

    /// @notice Convert hours to approximate block count
    function blocksForHours(uint256 hour) public pure returns (uint256) {
        return hour * BLOCKS_PER_HOUR;
    }

    /// @notice Convert days to approximate block count
    function blocksForDays(uint256 day) public pure returns (uint256) {
        return day * BLOCKS_PER_DAY;
    }
}
