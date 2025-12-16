# Network Package — TODO

-------

This file lists missing or incorrect items in the current `packages/network` contracts and recommends concrete fixes and follow-up tasks. Use these as the canonical checklist when updating the codebase.

## Immediate problems (blockers)

- [x] **Constructor mismatch**: `Network.addSensor` calls `new Sensor(...)` with 4 arguments but `Sensor`'s constructor expects 5. This prevented compilation and has been fixed by passing the `owner` through from `Network`.

## Missing or incorrect features (functional)

- [x] **Signature verification missing**: signatures were stored as `uint256[8]` and not verified on-chain. The code now stores signatures as `bytes` and uses OpenZeppelin `ECDSA` in `Sensor.addReading` to accept either a direct device transaction or a relayer-submitted ECDSA signature that recovers to the device address.
- [x] **No device→network→sensor submit path**: added `transmitData` in `Network.sol`. Devices (or relayers) can submit readings to `Network.transmitData`, which forwards to the `Sensor` contract.
- [x] **Access control differs from README**: migrated `Network` to use OpenZeppelin `AccessControl`. Roles added: `DEFAULT_ADMIN_ROLE` (owner/admin), `VALIDATOR_ROLE`, and `DEVICE_ROLE`. `addSensor` grants `DEVICE_ROLE` to the registered device.
- [x] **Events are incomplete**: `Sensor.resetReadings()` now emits `SensorReset`. `addValidator`/`removeValidator` emit `ValidatorAdded`/`ValidatorRemoved` (with `indexed` fields). `SensorEvent` remains for sensor join/leave.

## Bugs and consistency issues

- [x] **Event emission**: `Sensor.resetReadings()` now emits `SensorReset()`.
- [x] **API/README mismatch**: the contracts now include `transmitData` and `AccessControl` roles; README should be updated to reflect these changes (see "Next steps").
- [x] **Ambiguous roles and callers**: clarified flow — devices submit to `Network.transmitData` (or call `Sensor.addReading` via the network) and validators are enforced via `VALIDATOR_ROLE` in `Network` and checked by `Sensor`.

## Recommended concrete changes (high priority)

1. Fix constructor mismatch (blocker)
   - Completed: `Network.addSensor` now passes the `owner` into `Sensor` and compilation succeeds.
   - Acceptance: project compiles (`npx hardhat compile` inside `packages/network`).

2. Add or document the submit path for readings
   - Completed: `Network.transmitData(sensorId, timestamp, value, fixedPoint, signature)` forwards submissions to the `Sensor` contract. The system accepts either a direct device tx or a signed payload.

3. Implement signature verification
   - Completed: `Sensor.addReading` uses OpenZeppelin `ECDSA` and expects the canonical hash `keccak256(abi.encodePacked(sensorId, timestamp, value, fixedPoint))` (the contract uses `id` as `sensorId`). A 65-byte ECDSA signature recovers to the device address to be accepted.
   - Next: add unit tests to demonstrate valid/invalid signatures.

4. Align access control with README (or update README)
   - Completed: migrated to OpenZeppelin `AccessControl`. Roles: `DEFAULT_ADMIN_ROLE` (owner), `VALIDATOR_ROLE`, `DEVICE_ROLE`.

5. Improve events and logging
   - Completed: `SensorReset()` emitted. Added `ValidatorAdded`/`ValidatorRemoved` (indexed).

6. Tests & TypeChain
   - Remaining: add tests under `packages/network/test/` for registration, reading submission, signature verification, `validateReading`, `resetReadings`, and role checks.
   - After tests, regenerate TypeChain artifacts and update `packages/network/types/`.

7. Scripts & docs
   - Remaining: add example scripts in `packages/network/scripts/` showing how to sign readings off-chain and submit them to the network.
   - Update `packages/network/README.md` to document the signing format, the `transmitData` flow, and role management commands.

## Suggested small workflow to finish remaining work

- Step 1: Add unit tests under `packages/network/test/` covering:
   - sensor registration and that `DEVICE_ROLE` is granted
   - `transmitData` direct TX and relayer-signed payloads (valid and invalid signatures)
   - `validateReading` only callable by addresses with `VALIDATOR_ROLE`
   - `resetReadings` and event emission
- Step 2: Regenerate TypeChain types (if your workflow uses them) and update `packages/network/types/`.
- Step 3: Add example scripts in `packages/network/scripts/` demonstrating how to sign and submit a reading off-chain and how to grant/revoke roles via `AccessControl`.
- Step 4: Update `packages/network/README.md` documenting the new role model and signing format.

Helpful commands

```bash
cd packages/network
pnpm install
npx hardhat compile
pnpm test
```
