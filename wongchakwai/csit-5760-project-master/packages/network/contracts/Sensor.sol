// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./Network.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

struct ReadingValue {
    uint timestamp;
    uint256 sequence;
    uint value;
    bytes signature;
    uint8 fixedPoint;
    bool valid;
    address validator;
}

contract Sensor is EIP712 {
    address public immutable owner;
    address public immutable deviceAddress;
    address public immutable networkAddress;
    uint256 public immutable id;
    string public publicKey;

    // last accepted sequence number (replay protection)
    uint256 public lastSequence;

    // store readings on-chain as structs rather than separate contracts
    ReadingValue[] public readings;

    event NewReading(
        uint timestamp,
        uint256 sequence,
        uint value,
        bytes signature
    );
    event ReadingValidated(uint index, bool valid, address validator);
    event SensorReset();

    bytes32 private constant READING_TYPEHASH =
        keccak256(
            "Reading(uint256 id,uint256 sequence,uint256 timestamp,uint256 value,uint8 fixedPoint)"
        );

    constructor(
        address _owner,
        address _deviceAddress,
        address _networkAddress,
        uint sensorId,
        string memory _publicKey
    ) EIP712("Sensor", "1") {
        owner = _owner;
        deviceAddress = _deviceAddress;
        networkAddress = _networkAddress;
        id = sensorId;
        publicKey = _publicKey;
        lastSequence = 0;
    }

    modifier onlyOwner() {
        require(
            msg.sender == owner,
            "onlyOwner: only sensor owner can perform this action"
        );
        _;
    }

    modifier onlyDevice() {
        require(
            msg.sender == deviceAddress,
            "onlyDevice: only device can perform this action"
        );
        _;
    }

    modifier onlyNetwork() {
        require(
            msg.sender == networkAddress,
            "onlyNetwork: only network contract can perform this action"
        );
        _;
    }

    modifier onlyValidator() {
        require(
            Network(networkAddress).hasRole(
                Network(networkAddress).VALIDATOR_ROLE(),
                msg.sender
            ),
            "onlyValidator: only network validators can perform this action"
        );
        _;
    }

    modifier isNotFreezed() {
        require(
            !Network(networkAddress).freezed(),
            "isNotFreezed: network is freezed"
        );
        _;
    }

    function getPublicKey() external view returns (string memory) {
        return publicKey;
    }

    function getReadingCount() external view returns (uint256) {
        return readings.length;
    }

    function getReading(
        uint256 index
    ) external view returns (ReadingValue memory) {
        require(index < readings.length, "getReading: index out of bounds");
        return readings[index];
    }

    function getLatestReading() external view returns (ReadingValue memory) {
        require(readings.length > 0, "getLatestReading: no readings available");
        return readings[readings.length - 1];
    }

    function getReadingSince(
        uint256 timestamp,
        uint256 limit
    ) external view returns (ReadingValue[] memory) {
        uint256 matched = 0;
        uint256 len = readings.length;
        // First, count how many readings match (from latest to oldest)
        for (uint256 i = len; i > 0; --i) {
            if (readings[i - 1].timestamp >= timestamp) {
                matched++;
                if (matched == limit) break;
            }
        }

        ReadingValue[] memory result = new ReadingValue[](matched);
        uint256 resultIndex = 0;
        // Collect readings (from latest to oldest)
        for (uint256 i = len; i > 0 && resultIndex < matched; --i) {
            if (readings[i - 1].timestamp >= timestamp) {
                result[resultIndex] = readings[i - 1];
                resultIndex++;
            }
        }
        return result;
    }

    /// @notice Adds a new reading. Only callable by the Network contract.
    /// Includes sequence for replay protection and uses EIP-712 typed signatures.
    function addReading(
        uint256 timestamp,
        uint256 value,
        uint8 fixedPoint,
        uint256 sequence,
        bytes calldata signature
    ) external isNotFreezed onlyNetwork {
        // sequence must be strictly increasing
        require(
            sequence > lastSequence,
            "addReading: sequence not greater than last"
        );

        // Build the typed data hash per EIP-712: Reading(id, sequence, timestamp, value, fixedPoint)
        bytes32 structHash = keccak256(
            abi.encode(
                READING_TYPEHASH,
                id,
                sequence,
                timestamp,
                value,
                fixedPoint
            )
        );
        bytes32 digest = _hashTypedDataV4(structHash);

        address recovered = address(0);
        if (signature.length == 65) {
            recovered = ECDSA.recover(digest, signature);
        }

        require(
            recovered == deviceAddress,
            "addReading: invalid signature or sender"
        );
        // Accept reading and update lastSequence
        readings.push(
            ReadingValue({
                timestamp: timestamp,
                sequence: sequence,
                value: value,
                signature: bytes(signature),
                fixedPoint: fixedPoint,
                valid: false,
                validator: address(0)
            })
        );
        lastSequence = sequence;
        emit NewReading(timestamp, sequence, value, signature);
    }

    /// @notice Validate a reading at `index`. Only callable by a network validator.
    function validateReading(
        uint256 index,
        bool isValid
    ) external isNotFreezed onlyValidator {
        require(
            index < readings.length,
            "validateReading: index out of bounds"
        );
        ReadingValue storage rv = readings[index];
        rv.valid = isValid;
        rv.validator = msg.sender;
        emit ReadingValidated(index, isValid, msg.sender);
    }

    function resetReadings() external isNotFreezed onlyOwner {
        delete readings;
        lastSequence = 0;
        emit SensorReset();
    }
}
