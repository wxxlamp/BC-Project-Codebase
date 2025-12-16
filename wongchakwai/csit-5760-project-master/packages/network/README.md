# Title: Decentralized IoT Sensor Network

## Brief Description (Motivation)

Currently, users must rely on the trustworthiness of providers to obtain meter information, and in some cases, they cannot access usage data until billing. This system allows IoT devices to securely register, transmit data, and interact with a blockchain-based network. The goal is to ensure data integrity, transparency, real-time access to data, and trustless interactions between users and providers.

## System Features

- **Device / Sensor Management**: Network owners can add and remove sensors. Each sensor is deployed as its own `Sensor` contract and tracked by the `Network` registry.
- **Data Transmission**: Sensors' readings are submitted via the `Network.transmitData` entrypoint; the `Sensor` contract stores readings and verifies signatures when required.
- **Reading Querying**: `Sensor` contracts expose read-only methods to query readings (latest, by index, and since a timestamp with a limit).
- **Access Control**: The system uses OpenZeppelin `AccessControl`. There are three important roles:
  - `DEFAULT_ADMIN_ROLE`: the network owner (granted at deployment).
  - `VALIDATOR_ROLE`: addresses that can validate readings (`Sensor.validateReading`).
  - `DEVICE_ROLE`: addresses that may forward signed payloads on behalf of a device (relayers).
- **Relayer Pattern**: A reading may be submitted either directly by the device (the device is `msg.sender`) or forwarded by an authorized relayer that supplies a device signature. The `Sensor` contract performs signature verification (via `ECDSA.recover`).
- **Event Logging**: Key events are emitted for sensor join/leave, validator changes, new readings, validations, and sensor resets.

## Roles & Important Behaviours

- Adding a sensor via `Network.addSensor(...)` deploys a new `Sensor` contract, registers it in the network registry, pushes the sensor id to the index array, and grants the `DEVICE_ROLE` to the sensor's device address.
- `Network.transmitData(...)` looks up the sensor by id and forwards the call to the sensor. It enforces that the caller is either the assigned device or an address with `DEVICE_ROLE` (relayer).
- Signature verification is performed inside `Sensor.addReading(...)` by computing the keccak256-packed hash of `(id, timestamp, value, fixedPoint)`, converting it to an Ethereum Signed Message hash, and calling `ECDSA.recover`. If the recovered address matches the device address, the reading is accepted when sent by a relayer.

## Detailed Interface

### Network.sol

- `constructor(uint networkId, string memory networkName, address[] memory initialValidators)` — Initialize network `id`, `name`, and grant `DEFAULT_ADMIN_ROLE` to deployer; grant `VALIDATOR_ROLE` to any `initialValidators`.
- `addSensor(address deviceAddress, uint sensorId, string calldata publicKey)` — Deploys a new `Sensor` contract for `sensorId`, stores it in the registry, grants `DEVICE_ROLE` to `deviceAddress`, and emits `SensorEvent`.
- `getSensors() view returns (address[] memory)` — Returns addresses of all registered `Sensor` contracts.
- `getSensorCount() view returns (uint)` — Returns the number of registered sensors.
- `getSensor(uint index) view returns (address)` — Returns the sensor contract address for the sensor at `index` (reverts if out of bounds).
- `removeSensor(uint index)` — Removes sensor from registry and emits `SensorEvent` for leave (only owner).
- `addValidator(address newValidator)` — Grants `VALIDATOR_ROLE` to `newValidator` (only owner).
- `removeValidator(address validator)` — Revokes `VALIDATOR_ROLE` (only owner).
- `transmitData(uint sensorId, uint timestamp, uint value, uint8 fixedPoint, bytes calldata signature)` — Forwards a reading to the sensor contract. Caller must be the assigned device or have `DEVICE_ROLE`.

### Sensor.sol

- `constructor(string memory publicKey)`: Initializes the sensor contract with its public key.
- `getPublicKey() view returns (string)`: Retrieves the public key of the sensor.
- `getReadingCount() view returns (uint)` — Returns the total number of readings.
- `getReading(uint index) view returns (ReadingValue memory)` — Returns a `ReadingValue` struct for the requested index (reverts on out-of-bounds).
- `getLatestReading() view returns (ReadingValue memory)` — Returns the most recent reading (reverts if none).
- `getReadingSince(uint timestamp, uint limit) view returns (ReadingValue[] memory)` — Returns up to `limit` readings with `timestamp >= timestamp`, ordered from latest to oldest.
- `addReading(uint timestamp, uint value, uint8 fixedPoint, bytes memory signature)` — Called by `Network` (onlyNetwork). Accepts submissions when either `msg.sender` is the device or a relayer forwards a valid signature that recovers to the device address. The signature format is a `bytes` payload (65 bytes when using ECDSA r/s/v).
- `validateReading(uint index, bool isValid)` — Marks a reading as valid/invalid and records the validator address (only addresses with `VALIDATOR_ROLE` on the `Network`).
- `resetReadings()` — Clears all stored readings (only sensor owner).

## Events & Errors

- Events emitted by `Network`:
  - `SensorEvent(uint id, SensorEventType eventType)` — join/leave events when sensors are added/removed.
  - `ValidatorAdded(address indexed validator)`
  - `ValidatorRemoved(address indexed validator)`
- Events emitted by `Sensor`:
  - `NewReading(uint timestamp, uint value, bytes signature)`
  - `ReadingValidated(uint index, bool valid, address validator)`
  - `SensorReset()`

- Notable revert messages (helpful for writing tests and SDKs):
  - `addSensor: sensor already exists`
  - `transmitData: sensor not registered`
  - `transmitData: only device can submit readings`
  - `addReading: invalid signature or sender`
  - `getReading: index out of bounds`
  - `getLatestReading: no readings available`
  - `onlyOwner: only network owner can perform this action`
  - `onlyValidator: only network validator can perform this action`

## Assumptions and Constraints

- Devices can create ECDSA signatures over the packed payload `(id, timestamp, value, fixedPoint)` and keep their signing keys secure.

## Possible Enhancements

- **Dashboard for Monitoring/Analytics/System Mocking**: Develop a user-friendly dashboard that allows users to visualize and analyze sensor data in real-time. This dashboard could include features such as data charts, alerts for abnormal readings, and historical data trends.
