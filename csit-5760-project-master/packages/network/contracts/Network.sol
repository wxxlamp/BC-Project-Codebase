// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "./Sensor.sol";

enum SensorEventType {
    JOIN,
    LEAVE
}

struct SensorRegistry {
    mapping(uint => address) sensors;
    uint[] sensorIds;
}

contract Network is AccessControl {
    address public immutable owner;
    uint public id;
    string public name;
    bool public freezed = false;
    //
    SensorRegistry sensorRegistry;
    // AccessControl roles
    bytes32 public constant VALIDATOR_ROLE = keccak256("VALIDATOR_ROLE");
    bytes32 public constant DEVICE_ROLE = keccak256("DEVICE_ROLE");

    event SensorEvent(uint id, SensorEventType eventType);
    event ValidatorAdded(address indexed validator);
    event ValidatorRemoved(address indexed validator);
    event NetworkFrozen();
    event NetworkUnfrozen();

    constructor(
        uint networkId,
        string memory networkName,
        address[] memory initialValidators
    ) {
        id = networkId;
        name = networkName;
        owner = msg.sender;
        // grant admin role to owner
        _grantRole(DEFAULT_ADMIN_ROLE, owner);
        // grant validator role to initial validators
        for (uint i = 0; i < initialValidators.length; i++) {
            _grantRole(VALIDATOR_ROLE, initialValidators[i]);
        }
    }

    modifier onlyValidator() {
        require(
            hasRole(VALIDATOR_ROLE, msg.sender),
            "onlyValidator: only network validator can perform this action"
        );
        _;
    }

    modifier onlyOwner() {
        require(
            hasRole(DEFAULT_ADMIN_ROLE, msg.sender),
            "onlyOwner: only network owner can perform this action"
        );
        _;
    }

    modifier isNotFreezed() {
        require(!freezed, "ifNotFreezed: network is freezed");
        _;
    }

    // sensors related functions
    function addSensor(
        address deviceAddress,
        uint sensorId,
        string calldata publicKey
    ) external isNotFreezed onlyOwner {
        require(
            sensorRegistry.sensors[sensorId] == address(0),
            "addSensor: sensor already exists"
        );

        Sensor newSensor = new Sensor(
            owner,
            deviceAddress,
            address(this),
            sensorId,
            publicKey
        );
        sensorRegistry.sensors[sensorId] = address(newSensor);
        sensorRegistry.sensorIds.push(sensorId);

        // Grant device role to the device address so it can be used with role checks
        _grantRole(DEVICE_ROLE, deviceAddress);

        emit SensorEvent(sensorId, SensorEventType.JOIN);
    }

    function getSensors() external view returns (address[] memory) {
        uint256 len = sensorRegistry.sensorIds.length;
        address[] memory list = new address[](len);
        for (uint256 i = 0; i < len; ++i) {
            list[i] = sensorRegistry.sensors[sensorRegistry.sensorIds[i]];
        }
        return list;
    }

    function getSensorCount() external view returns (uint256) {
        return sensorRegistry.sensorIds.length;
    }

    /// @notice returns the sensor contract address at the given index
    function getSensor(uint256 index) external view returns (address) {
        uint256 len = sensorRegistry.sensorIds.length;
        require(index < len, "getSensor: index out of bounds");
        return sensorRegistry.sensors[sensorRegistry.sensorIds[index]];
    }

    /// @notice return sensor address by sensor id
    function getSensorById(uint256 sensorId) external view returns (address) {
        address sensorAddr = sensorRegistry.sensors[sensorId];
        require(
            sensorAddr != address(0),
            "getSensorById: sensor not registered"
        );
        return sensorAddr;
    }

    function removeSensor(uint256 index) external isNotFreezed onlyOwner {
        uint256 len = sensorRegistry.sensorIds.length;
        require(index < len, "removeSensor: index out of bounds");

        uint256 idToRemove = sensorRegistry.sensorIds[index];
        delete sensorRegistry.sensors[idToRemove];

        // If removing the last element, just pop. Otherwise replace and pop.
        if (index != len - 1) {
            sensorRegistry.sensorIds[index] = sensorRegistry.sensorIds[len - 1];
        }
        sensorRegistry.sensorIds.pop();

        emit SensorEvent(idToRemove, SensorEventType.LEAVE);
    }

    /// @notice Freeze network operations
    /// @notice Freeze network operations
    function freeze() external onlyOwner {
        freezed = true;
        emit NetworkFrozen();
    }

    /// @notice Unfreeze network operations
    /// @notice Unfreeze network operations
    function unfreeze() external onlyOwner {
        freezed = false;
        emit NetworkUnfrozen();
    }

    // regulators related functions
    function addValidator(
        address newValidator
    ) external isNotFreezed onlyOwner {
        require(
            !hasRole(VALIDATOR_ROLE, newValidator),
            "addValidator: already a validator"
        );
        _grantRole(VALIDATOR_ROLE, newValidator);
        emit ValidatorAdded(newValidator);
    }

    function removeValidator(
        address validator
    ) external isNotFreezed onlyOwner {
        require(
            hasRole(VALIDATOR_ROLE, validator),
            "removeValidator: not a validator"
        );
        _revokeRole(VALIDATOR_ROLE, validator);
        emit ValidatorRemoved(validator);
    }

    /// @notice Devices call this to submit readings for a registered sensorId.
    /// The network contract forwards the reading to the corresponding Sensor contract.
    function transmitData(
        uint256 sensorId,
        uint256 timestamp,
        uint256 value,
        uint8 fixedPoint,
        uint256 sequence,
        bytes calldata signature
    ) external isNotFreezed {
        address sensorAddr = sensorRegistry.sensors[sensorId];
        require(
            sensorAddr != address(0),
            "transmitData: sensor not registered"
        );

        Sensor sensor = Sensor(sensorAddr);

        // Short-circuit: check local role first (cheaper) before making an external call
        if (!hasRole(DEVICE_ROLE, msg.sender)) {
            require(
                msg.sender == sensor.deviceAddress(),
                "transmitData: only device can submit readings"
            );
        }

        // forward sequence and signature to sensor
        sensor.addReading(timestamp, value, fixedPoint, sequence, signature);
    }
}
