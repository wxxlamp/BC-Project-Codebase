import { expect } from 'chai';

import hre from 'hardhat';

const { ethers } = await hre.network.connect();

type HardhatEthersSigner = Awaited<ReturnType<(typeof ethers)['getSigners']>>[number];

// Helper to produce EIP-712 signature for Reading struct
async function signReading(signer: HardhatEthersSigner, sensorAddress: string, sensorId: number, sequence: number, timestamp: number, value: number, fixedPoint: number) {
  // Hardhat signers may not expose getChainId; use the provider instead
  const chainId = (await ethers.provider.getNetwork()).chainId;
  const domain = {
    name: 'Sensor',
    version: '1',
    chainId: chainId,
    verifyingContract: sensorAddress,
  };
  const types = {
    Reading: [
      { name: 'id', type: 'uint256' },
      { name: 'sequence', type: 'uint256' },
      { name: 'timestamp', type: 'uint256' },
      { name: 'value', type: 'uint256' },
      { name: 'fixedPoint', type: 'uint8' },
    ],
  };
  const valueObj = {
    id: sensorId,
    sequence: sequence,
    timestamp: timestamp,
    value: value,
    fixedPoint: fixedPoint,
  };
  // ethers v6 signer helper
  return await signer.signTypedData(domain, types, valueObj);
}

describe('Network & Sensor integration', function () {
  it('registers a sensor, accepts signed transmitData, and allows validator validation', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];
    const validator = signers[2];

    if (owner === undefined || device === undefined || validator === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    // Deploy Network with validator as initial validator
    const networkContract = await ethers.deployContract('Network', [1, 'TestNet', [validator.address]]);

    // Add sensor (owner signer)
    const sensorId = 42;
    const txAdd = await networkContract.addSensor?.(device.address, sensorId, 'pubkey-hex');
    await txAdd.wait();

    expect(await networkContract.getSensorCount?.()).to.equal(1);

    const sensorAddr = await networkContract.getSensor?.(0);
    const sensor = await ethers.getContractAt('Sensor', sensorAddr);

    // Prepare a reading and sign it with device
    const timestamp = Math.floor(Date.now() / 1000);
    const value = 123;
    const fixedPoint = 0;
    const sequence = 1;

    // EIP-712 signature using the Sensor domain
    const signature = await signReading(device, sensorAddr, sensorId, sequence, timestamp, value, fixedPoint);

    // Device calls transmitData (device is msg.sender)
    await (networkContract.connect(device) as typeof networkContract).transmitData?.(sensorId, timestamp, value, fixedPoint, sequence, signature);

    expect(await sensor.getReadingCount?.()).to.equal(1);

    const reading = await sensor.getReading?.(0);
    // returned values are BigNumbers; compare numeric values
    expect(Number(reading.timestamp)).to.equal(timestamp);
    expect(Number(reading.value)).to.equal(value);
    // signature stored should match
    expect(reading.signature).to.equal(signature);

    // Validator validates the reading
    await (sensor.connect(validator) as typeof sensor).validateReading?.(0, true);

    const validated = await sensor.getReading?.(0);
    expect(validated.valid).to.equal(true);
    expect(validated.validator).to.equal(validator.address);
  });

  it('adds/removes validators and emits events', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const validator = signers[1];

    if (owner === undefined || validator === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [2, 'ExtraNet', []]);

    // add validator
    await expect(networkContract.addValidator?.(validator.address)).to.emit(networkContract, 'ValidatorAdded').withArgs(validator.address);
    expect(await networkContract.hasRole?.(await networkContract.VALIDATOR_ROLE?.(), validator.address)).to.equal(true);

    // remove validator
    await expect(networkContract.removeValidator?.(validator.address)).to.emit(networkContract, 'ValidatorRemoved').withArgs(validator.address);
    expect(await networkContract.hasRole?.(await networkContract.VALIDATOR_ROLE?.(), validator.address)).to.equal(false);
  });

  it('registers and removes a sensor', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];

    if (device === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [3, 'RemoveNet', []]);

    const sensorId = 7;
    await networkContract.addSensor?.(device.address, sensorId, 'pk');
    expect(await networkContract.getSensorCount?.()).to.equal(1);

    // remove sensor at index 0
    await expect(networkContract.removeSensor?.(0)).to.emit(networkContract, 'SensorEvent');
    expect(await networkContract.getSensorCount?.()).to.equal(0);
  });

  it('sensor resetReadings and validation access control', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];
    const validator = signers[2];
    const stranger = signers[3];

    if (device === undefined || validator === undefined || stranger === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [4, 'ResetNet', [validator.address]]);
    const sensorId = 21;
    await networkContract.addSensor?.(device.address, sensorId, 'pk');
    const sensorAddr = await networkContract.getSensor?.(0);
    const sensor = await ethers.getContractAt('Sensor', sensorAddr);

    // submit a reading from device
    const timestamp = Math.floor(Date.now() / 1000);
    const value = 50;
    const fixedPoint = 0;
    const sequence = 1;
    const signature = await signReading(device, sensorAddr, sensorId, sequence, timestamp, value, fixedPoint);
    await (networkContract.connect(device) as typeof networkContract).transmitData?.(sensorId, timestamp, value, fixedPoint, sequence, signature);

    expect(await sensor.getReadingCount?.()).to.equal(1);

    // only validator can validate (expect revert with modifier message)
    await expect((sensor.connect(stranger) as typeof sensor).validateReading?.(0, true)).to.be.revertedWith(
      'onlyValidator: only network validators can perform this action'
    );
    await (sensor.connect(validator) as typeof sensor).validateReading?.(0, true);
    const r = await sensor.getReading?.(0);
    expect(r.valid).to.equal(true);

    // reset readings by sensor owner (owner was passed as owner when adding sensor)
    await expect(sensor.resetReadings?.()).to.emit(sensor, 'SensorReset');
    expect(await sensor.getReadingCount?.()).to.equal(0);
  });

  it('allows relayer with DEVICE_ROLE to forward signed reading', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];
    const relayer = signers[4];

    if (device === undefined || relayer === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [5, 'RelayNet', []]);
    const sensorId = 99;
    await networkContract.addSensor?.(device.address, sensorId, 'pk');
    const sensorAddr = await networkContract.getSensor?.(0);
    const sensor = await ethers.getContractAt('Sensor', sensorAddr);

    // owner grants DEVICE_ROLE to relayer
    const deviceRole = await networkContract.DEVICE_ROLE?.();
    await networkContract.grantRole?.(deviceRole, relayer.address);

    const timestamp = Math.floor(Date.now() / 1000);
    const value = 77;
    const fixedPoint = 0;
    const sequence = 1;
    const signature = await signReading(device, sensorAddr, sensorId, sequence, timestamp, value, fixedPoint);

    // relayer forwards the signed payload
    await (networkContract.connect(relayer) as typeof networkContract).transmitData?.(sensorId, timestamp, value, fixedPoint, sequence, signature);
    expect(await sensor.getReadingCount?.()).to.equal(1);
  });

  it('rejects addReading with invalid signature or wrong sender', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];
    const stranger = signers[3];

    // relayer with DEVICE_ROLE forwarding a payload with invalid signature should revert inside addReading
    const relayer = signers[4];

    if (owner === undefined || device === undefined || stranger === undefined || relayer === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [6, 'EdgeNet', []]);
    const sensorId = 1234;
    await networkContract.addSensor?.(device.address, sensorId, 'pk');
    const sensorAddr = await networkContract.getSensor?.(0);
    const sensor = await ethers.getContractAt('Sensor', sensorAddr);

    // no readings yet; device not sending and signature empty -> should revert
    await expect((networkContract.connect(stranger) as typeof networkContract).transmitData?.(sensorId, Math.floor(Date.now() / 1000), 1, 0, 1, '0x')).to.be.revertedWith(
      'transmitData: only device can submit readings'
    );

    // craft an invalid signature (wrong signer signs)
    const timestamp = Math.floor(Date.now() / 1000);
    const value = 55;
    const fixedPoint = 0;
    // have owner sign instead of device (EIP-712)
    const badSignature = await signReading(owner, sensorAddr, sensorId, 1, timestamp, value, fixedPoint);

    const deviceRole = await networkContract.DEVICE_ROLE?.();
    await networkContract.grantRole?.(deviceRole, relayer.address);

    await expect((networkContract.connect(relayer) as typeof networkContract).transmitData?.(sensorId, timestamp, value, fixedPoint, 1, badSignature)).to.be.revertedWith(
      'addReading: invalid signature or sender'
    );
  });

  it('getLatestReading and getReading bounds errors', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];

    if (device === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [7, 'BoundsNet', []]);
    const sensorId = 888;
    await networkContract.addSensor?.(device.address, sensorId, 'pk');
    const sensorAddr = await networkContract.getSensor?.(0);
    const sensor = await ethers.getContractAt('Sensor', sensorAddr);

    // getLatestReading should revert when no readings
    await expect(sensor.getLatestReading?.()).to.be.revertedWith('getLatestReading: no readings available');

    // getReading out of bounds
    await expect(sensor.getReading?.(0)).to.be.revertedWith('getReading: index out of bounds');
  });

  it('getReadingSince returns correct readings and network negative branches', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];
    const validator = signers[2];

    // removeValidator for non-validator should revert
    const notVal = signers[5];

    if (device === undefined || validator === undefined || notVal === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [8, 'SinceNet', []]);
    const sensorId = 321;
    await networkContract.addSensor?.(device.address, sensorId, 'pk');
    const sensorAddr = await networkContract.getSensor?.(0);
    const sensor = await ethers.getContractAt('Sensor', sensorAddr);

    // create three readings at different timestamps
    const now = Math.floor(Date.now() / 1000);
    const ts1 = now - 300; // older
    const ts2 = now - 200;
    const ts3 = now - 100; // latest

    const fixedPoint = 0;

    const sig1 = await signReading(device, sensorAddr, sensorId, 1, ts1, 1, fixedPoint);
    await (networkContract.connect(device) as typeof networkContract).transmitData?.(sensorId, ts1, 1, fixedPoint, 1, sig1);

    const sig2 = await signReading(device, sensorAddr, sensorId, 2, ts2, 2, fixedPoint);
    await (networkContract.connect(device) as typeof networkContract).transmitData?.(sensorId, ts2, 2, fixedPoint, 2, sig2);

    const sig3 = await signReading(device, sensorAddr, sensorId, 3, ts3, 3, fixedPoint);
    await (networkContract.connect(device) as typeof networkContract).transmitData?.(sensorId, ts3, 3, fixedPoint, 3, sig3);

    // request readings since ts2 (should return ts3 and ts2 in that order, limited by 2)
    const since = await sensor.getReadingSince?.(ts2, 2);
    expect(since.length).to.equal(2);
    // first returned is latest (ts3)
    expect(Number(since[0].timestamp)).to.equal(ts3);
    expect(Number(since[1].timestamp)).to.equal(ts2);

    // network negative branches
    // transmitData for an unregistered sensor should revert
    await expect(networkContract.transmitData?.(9999, now, 1, 0, 1, '0x')).to.be.revertedWith('transmitData: sensor not registered');

    // addValidator duplicate should revert: add once then adding again fails
    await networkContract.addValidator?.(validator.address);
    await expect(networkContract.addValidator?.(validator.address)).to.be.revertedWith('addValidator: already a validator');

    await expect(networkContract.removeValidator?.(notVal.address)).to.be.revertedWith('removeValidator: not a validator');

    // addSensor duplicate (same sensorId) should revert
    await expect(networkContract.addSensor?.(device.address, sensorId, 'pk')).to.be.revertedWith('addSensor: sensor already exists');
  });

  it('network access control and bounds checks', async function () {
    const signers = await ethers.getSigners();
    const owner = signers[0];
    const device = signers[1];
    const stranger = signers[3];

    if (device === undefined || stranger === undefined) {
      throw new Error('Not enough signers available for the test');
    }

    const networkContract = await ethers.deployContract('Network', [9, 'BoundsNet', []]);

    // only owner can add sensor
    await expect((networkContract.connect(stranger) as typeof networkContract).addSensor?.(device.address, 55, 'pk')).to.be.revertedWith(
      'onlyOwner: only network owner can perform this action'
    );

    // add sensor as owner
    await networkContract.addSensor?.(device.address, 55, 'pk');
    // getSensors returns array containing the sensor address
    const sensors = await networkContract.getSensors?.();
    expect(sensors.length).to.equal(1);

    // getSensor out of bounds
    await expect(networkContract.getSensor?.(5)).to.be.revertedWith('getSensor: index out of bounds');

    // removeSensor out of bounds
    await expect(networkContract.removeSensor?.(5)).to.be.revertedWith('removeSensor: index out of bounds');
  });
});
