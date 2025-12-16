// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title Trackless
 * @dev A decentralized lost-item discovery and reward contract using $TRACK token.
 */
contract Trackless {
    // ========== Constants ==========
    uint256 public constant MIN_STAKE = 100 * 1e18;   // 100 $TRACK
    uint256 public constant BASE_REWARD = 10 * 1e18;  // 10 $TRACK
    uint256 public constant QUERY_FEE = 1 * 1e18;     // 1 $TRACK

    // ========== Immutable State Variables ==========
    address public immutable admin;
    IERC20 public immutable trackToken;
    address public immutable treasury;

    // ========== Events ==========
    event DeviceRegistered(bytes32 indexed deviceId, address indexed owner);
    event OwnershipTransferred(bytes32 indexed deviceId, address indexed oldOwner, address indexed newOwner);
    event ItemDeclaredLost(bytes32 indexed deviceId);
    event ReportSubmitted(bytes32 indexed deviceId, bytes32 indexed reporterIdHash, string geohash, uint256 timestamp);
    event ReportQueried(bytes32 indexed deviceId, address indexed querier);
    event BountySent(address indexed reporter, uint256 amount);

    // ========== Storage ==========
    struct Device {
        address owner;
        bool isLost;
        bool isActive;
    }

    struct Report {
        bytes32 reporterIdHash;
        string geohash;
        uint256 timestamp;
    }

    mapping(bytes32 => Device) public devices;
    mapping(bytes32 => Report) public latestReports;
    mapping(bytes32 => mapping(address => uint256)) public lastReportTime;

    modifier onlyAdmin() {
        require(msg.sender == admin, "Trackless: Caller is not the admin");
        _;
    }

    constructor(address _trackToken, address _treasury) {
        require(_trackToken != address(0), "Trackless: Invalid TRACK token address");
        require(_treasury != address(0), "Trackless: Invalid treasury address");
        admin = msg.sender;
        trackToken = IERC20(_trackToken);
        treasury = _treasury;
    }

    function registerDevice(bytes32 deviceId) external {
        require(!devices[deviceId].isActive, "Trackless: Device already registered");

        // --- Effects ---
        devices[deviceId] = Device({
            owner: msg.sender,
            isLost: false,
            isActive: true
        });

        emit DeviceRegistered(deviceId, msg.sender);

        // --- Interaction ---
        require(
            trackToken.transferFrom(msg.sender, address(this), MIN_STAKE),
            "Trackless: Stake transfer failed"
        );
    }

    function transferOwnership(bytes32 deviceId, address newOwner) external {
        require(devices[deviceId].isActive, "Trackless: Device not active");
        require(devices[deviceId].owner == msg.sender, "Trackless: Caller is not the device owner");
        require(newOwner != address(0), "Trackless: Invalid new owner");

        // --- Effects ---
        address oldOwner = msg.sender;
        delete devices[deviceId]; // Deactivate device (sets all fields to default)

        emit OwnershipTransferred(deviceId, oldOwner, newOwner);

        // --- Interaction ---
        require(
            trackToken.transfer(oldOwner, MIN_STAKE),
            "Trackless: Stake refund failed"
        );
    }

    function declareLost(bytes32 deviceId) external {
        require(devices[deviceId].isActive, "Trackless: Device not active");
        require(devices[deviceId].owner == msg.sender, "Trackless: Caller is not the device owner");

        devices[deviceId].isLost = true;
        emit ItemDeclaredLost(deviceId);
    }

    function submitReport(
        bytes32 deviceId,
        bytes32 reporterIdHash,
        string calldata geohash,
        uint256 timestamp
    ) external {
        require(devices[deviceId].isActive && devices[deviceId].isLost, "Trackless: Device not lost or inactive");
        require(bytes(geohash).length >= 4 && bytes(geohash).length <= 12, "Trackless: Invalid geohash length");
        require(timestamp >= block.timestamp - 24 hours, "Trackless: Report too old");

        uint256 lastTime = lastReportTime[deviceId][msg.sender];
        require(block.timestamp >= lastTime + 5 minutes, "Trackless: Report cooldown active");

        require(
            trackToken.balanceOf(address(this)) >= BASE_REWARD,
            "Trackless: Insufficient reward balance"
        );

        // --- Effects ---
        latestReports[deviceId] = Report(reporterIdHash, geohash, timestamp);
        lastReportTime[deviceId][msg.sender] = block.timestamp;

        emit ReportSubmitted(deviceId, reporterIdHash, geohash, timestamp);

        // --- Interaction ---
        require(
            trackToken.transfer(msg.sender, BASE_REWARD),
            "Trackless: Reward transfer failed"
        );
    }

    function queryLatestReport(bytes32 deviceId)
        external
        returns (string memory geohash, uint256 timestamp)
    {
        require(devices[deviceId].isActive, "Trackless: Device not active");
        require(devices[deviceId].owner == msg.sender, "Trackless: Caller is not the device owner");
        require(bytes(latestReports[deviceId].geohash).length > 0, "Trackless: No valid report exists");

        geohash = latestReports[deviceId].geohash;
        timestamp = latestReports[deviceId].timestamp;

        emit ReportQueried(deviceId, msg.sender);

        // --- Interaction ---
        require(
            trackToken.transferFrom(msg.sender, treasury, QUERY_FEE),
            "Trackless: Query fee transfer failed"
        );
    }

    function sendBounty(address reporter, uint256 amount) external {
        require(reporter != address(0), "Trackless: Invalid reporter address");
        require(amount > 0, "Trackless: Amount must be greater than zero");

        emit BountySent(reporter, amount);

        // --- Interaction ---
        require(
            trackToken.transferFrom(msg.sender, reporter, amount),
            "Trackless: Bounty transfer failed"
        );
    }

    function getDeviceStatus(bytes32 deviceId)
        external
        view
        returns (bool isRegistered, bool isLost, address owner)
    {
        Device memory dev = devices[deviceId];
        return (dev.isActive, dev.isLost, dev.owner);
    }

    function withdrawTokens(uint256 amount) external onlyAdmin {
        require(amount <= trackToken.balanceOf(address(this)), "Trackless: Insufficient balance");
        require(trackToken.transfer(treasury, amount), "Trackless: Withdrawal failed");
    }
}