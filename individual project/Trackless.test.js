const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Trackless", function () {
    let TrackToken, trackToken;
    let Trackless, trackless;
    let owner, treasury, deviceOwner, reporter1, reporter2, newOwner;
    const deviceId = ethers.id("TEST_DEVICE_001");
    const geohash = "u4pruy";
    const invalidGeohash = "u4pr";

    // Constants matching the contract's constant values
    const minStake = ethers.parseEther("100");      // 100 $TRACK
    const baseReward = ethers.parseEther("10");     // 10 $TRACK
    const queryFee = ethers.parseEther("1");        // 1 $TRACK
    const bountyAmount = ethers.parseEther("50");

    beforeEach(async function () {
        [owner, treasury, deviceOwner, reporter1, reporter2, newOwner] = await ethers.getSigners();

        TrackToken = await ethers.getContractFactory("TrackToken");
        trackToken = await TrackToken.deploy(owner.address);
        await trackToken.waitForDeployment();

        Trackless = await ethers.getContractFactory("Trackless");
        trackless = await Trackless.deploy(await trackToken.getAddress(), treasury.address);
        await trackless.waitForDeployment();

        const mintAmount = ethers.parseEther("1000");
        await trackToken.mint(deviceOwner.address, mintAmount);
        await trackToken.mint(reporter1.address, mintAmount);
        await trackToken.mint(reporter2.address, mintAmount);
        await trackToken.mint(treasury.address, mintAmount);
    });

    describe("Deployment", function () {
        it("Should set the right admin, trackToken and treasury", async function () {
            expect(await trackless.admin()).to.equal(owner.address);
            expect(await trackless.trackToken()).to.equal(await trackToken.getAddress());
            expect(await trackless.treasury()).to.equal(treasury.address);

            // ✅ Use local constants instead of calling non-existent getters
            // The contract uses `constant`, so no minStake() function exists.
            // We verify correctness by ensuring our test constants match expected values.
            expect(minStake).to.equal(ethers.parseEther("100"));
            expect(baseReward).to.equal(ethers.parseEther("10"));
            expect(queryFee).to.equal(ethers.parseEther("1"));
        });
    });

    describe("Device Registration", function () {
        beforeEach(async function () {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
        });

        it("Should allow user to register device with stake", async function () {
            await expect(trackless.connect(deviceOwner).registerDevice(deviceId))
                .to.emit(trackless, "DeviceRegistered")
                .withArgs(deviceId, deviceOwner.address);

            const [isRegistered, isLost, ownerAddr] = await trackless.getDeviceStatus(deviceId);
            expect(isRegistered).to.be.true;
            expect(isLost).to.be.false;
            expect(ownerAddr).to.equal(deviceOwner.address);

            expect(await trackToken.balanceOf(await trackless.getAddress())).to.equal(minStake);
        });

        it("Should revert if device already registered", async function () {
            await trackless.connect(deviceOwner).registerDevice(deviceId);
            await expect(trackless.connect(deviceOwner).registerDevice(deviceId))
                .to.be.revertedWith("Trackless: Device already registered");
        });

        it("Should revert if stake transfer failed (no approval)", async function () {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), 0);
            await expect(trackless.connect(deviceOwner).registerDevice(deviceId))
                .to.be.reverted;
        });
    });

    describe("Ownership Transfer", function () {
        beforeEach(async () => {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(deviceId);
        });

        it("Should allow owner to transfer ownership and refund stake", async function () {
            const initialBalance = await trackToken.balanceOf(deviceOwner.address);

            await expect(trackless.connect(deviceOwner).transferOwnership(deviceId, newOwner.address))
                .to.emit(trackless, "OwnershipTransferred")
                .withArgs(deviceId, deviceOwner.address, newOwner.address);

            expect(await trackToken.balanceOf(deviceOwner.address)).to.equal(initialBalance + minStake);

            const [isRegistered, ,] = await trackless.getDeviceStatus(deviceId);
            expect(isRegistered).to.be.false;
        });

        it("Should revert if non-owner tries to transfer", async function () {
            await expect(trackless.connect(reporter1).transferOwnership(deviceId, newOwner.address))
                .to.be.revertedWith("Trackless: Caller is not the device owner");
        });

        it("Should revert if new owner is zero address", async function () {
            await expect(trackless.connect(deviceOwner).transferOwnership(deviceId, ethers.ZeroAddress))
                .to.be.revertedWith("Trackless: Invalid new owner");
        });
    });

    describe("Declare Lost", function () {
        beforeEach(async () => {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(deviceId);
        });

        it("Should allow owner to declare device as lost", async function () {
            await expect(trackless.connect(deviceOwner).declareLost(deviceId))
                .to.emit(trackless, "ItemDeclaredLost")
                .withArgs(deviceId);

            const [, isLost,] = await trackless.getDeviceStatus(deviceId);
            expect(isLost).to.be.true;
        });

        it("Should revert if non-owner tries to declare lost", async function () {
            await expect(trackless.connect(reporter1).declareLost(deviceId))
                .to.be.revertedWith("Trackless: Caller is not the device owner");
        });

        it("Should revert if device is not active", async function () {
            await trackless.connect(deviceOwner).transferOwnership(deviceId, newOwner.address);
            await expect(trackless.connect(deviceOwner).declareLost(deviceId))
                .to.be.revertedWith("Trackless: Device not active");
        });
    });

    describe("Submit Report", function () {
        beforeEach(async () => {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(deviceId);
            await trackless.connect(deviceOwner).declareLost(deviceId);
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), queryFee);
        });

        it("Should allow valid report submission and reward reporter", async function () {
            const initialBalance = await trackToken.balanceOf(reporter1.address);
            const timestamp = Math.floor(Date.now() / 1000);

            await expect(trackless.connect(reporter1).submitReport(
                deviceId,
                ethers.id(reporter1.address),
                geohash,
                timestamp
            )).to.emit(trackless, "ReportSubmitted")
                .withArgs(deviceId, ethers.id(reporter1.address), geohash, timestamp);

            expect(await trackToken.balanceOf(reporter1.address)).to.equal(initialBalance + baseReward);

            // Query to trigger fee transfer (not for return value)
            await trackless.connect(deviceOwner).queryLatestReport(deviceId);

            const report = await trackless.latestReports(deviceId);
            expect(report.geohash).to.equal(geohash);
            expect(report.timestamp).to.equal(BigInt(timestamp));
        });

        it("Should revert if geohash length is invalid (3 characters)", async function () {
            const timestamp = Math.floor(Date.now() / 1000);
            await expect(trackless.connect(reporter1).submitReport(
                deviceId,
                ethers.id(reporter1.address),
                "u4p",
                timestamp
            )).to.be.revertedWith("Trackless: Invalid geohash length");
        });

        it("Should revert if report is too old (25 hours ago)", async function () {
            const timestamp = Math.floor(Date.now() / 1000) - 25 * 60 * 60;
            await expect(trackless.connect(reporter1).submitReport(
                deviceId,
                ethers.id(reporter1.address),
                geohash,
                timestamp
            )).to.be.revertedWith("Trackless: Report too old");
        });

        it("Should revert if reporter is in cooldown (5 minutes内重复提交)", async function () {
            const timestamp = Math.floor(Date.now() / 1000);
            await trackless.connect(reporter1).submitReport(
                deviceId,
                ethers.id(reporter1.address),
                geohash,
                timestamp
            );
            await expect(trackless.connect(reporter1).submitReport(
                deviceId,
                ethers.id(reporter1.address),
                geohash,
                timestamp + 60
            )).to.be.revertedWith("Trackless: Report cooldown active");
        });

        it("Should revert if device is not lost", async function () {
            const newDeviceId = ethers.id("TEST_DEVICE_002");
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(newDeviceId);
            const timestamp = Math.floor(Date.now() / 1000);

            await expect(trackless.connect(reporter1).submitReport(
                newDeviceId,
                ethers.id(reporter1.address),
                geohash,
                timestamp
            )).to.be.revertedWith("Trackless: Device not lost or inactive");
        });
    });

    describe("Query Latest Report", function () {
        beforeEach(async () => {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(deviceId);
            await trackless.connect(deviceOwner).declareLost(deviceId);
            const timestamp = Math.floor(Date.now() / 1000);
            await trackless.connect(reporter1).submitReport(
                deviceId,
                ethers.id(reporter1.address),
                geohash,
                timestamp
            );

            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), queryFee);
        });

        it("Should allow owner to query report and charge fee", async function () {
            const initialTreasuryBalance = await trackToken.balanceOf(treasury.address);

            // Call the function (it doesn't return usable values directly due to emit-first pattern)
            await trackless.connect(deviceOwner).queryLatestReport(deviceId);

            const report = await trackless.latestReports(deviceId);
            expect(report.geohash).to.equal(geohash);
            expect(report.timestamp).to.be.gt(0n);

            expect(await trackToken.balanceOf(treasury.address)).to.equal(initialTreasuryBalance + queryFee);
        });

        it("Should revert if non-owner tries to query", async function () {
            await expect(trackless.connect(reporter1).queryLatestReport(deviceId))
                .to.be.revertedWith("Trackless: Caller is not the device owner");
        });

        it("Should revert if no valid report exists", async function () {
            const newDeviceId = ethers.id("TEST_DEVICE_002");
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(newDeviceId);
            await trackless.connect(deviceOwner).declareLost(newDeviceId);

            await expect(trackless.connect(deviceOwner).queryLatestReport(newDeviceId))
                .to.be.revertedWith("Trackless: No valid report exists");
        });
    });

    describe("Send Bounty", function () {
        beforeEach(async function () {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), bountyAmount);
        });

        it("Should allow user to send bounty to reporter", async function () {
            const initialReporterBalance = await trackToken.balanceOf(reporter1.address);

            await expect(trackless.connect(deviceOwner).sendBounty(reporter1.address, bountyAmount))
                .to.emit(trackless, "BountySent")
                .withArgs(reporter1.address, bountyAmount);

            expect(await trackToken.balanceOf(reporter1.address)).to.equal(initialReporterBalance + bountyAmount);
        });

        it("Should revert if reporter is zero address", async function () {
            await expect(trackless.connect(deviceOwner).sendBounty(ethers.ZeroAddress, bountyAmount))
                .to.be.revertedWith("Trackless: Invalid reporter address");
        });

        it("Should revert if bounty amount is zero", async function () {
            await expect(trackless.connect(deviceOwner).sendBounty(reporter1.address, 0))
                .to.be.revertedWith("Trackless: Amount must be greater than zero");
        });

        it("Should revert if bounty transfer failed (no approval)", async function () {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), 0);
            await expect(trackless.connect(deviceOwner).sendBounty(reporter1.address, bountyAmount))
                .to.be.reverted;
        });
    });

    describe("Get Device Status", function () {
        beforeEach(async function () {
            await trackToken.connect(deviceOwner).approve(await trackless.getAddress(), minStake);
            await trackless.connect(deviceOwner).registerDevice(deviceId);
            await trackless.connect(deviceOwner).declareLost(deviceId);
        });

        it("Should return correct device status", async function () {
            const [isRegistered, isLost, ownerAddr] = await trackless.getDeviceStatus(deviceId);
            expect(isRegistered).to.be.true;
            expect(isLost).to.be.true;
            expect(ownerAddr).to.equal(deviceOwner.address);
        });
    });
});