// test/StudyChain.test.js
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("StudyChain", function () {
  let StudyChain;
  let studyChain;
  let owner;
  let addr1;
  let addr2;
  let addr3;
  let addrs;

  const stakeAmount = ethers.parseEther("0.01");
  const cycleDays = 7;
  const requiredDailyMinutes = 30;

  beforeEach(async function () {
    StudyChain = await ethers.getContractFactory("StudyChain");
    [owner, addr1, addr2, addr3, ...addrs] = await ethers.getSigners();
    studyChain = await StudyChain.deploy();
  });

  describe("Contract Deployment", function () {
    it("Should set the deployer as admin", async function () {
      expect(await studyChain.admin()).to.equal(owner.address);
    });

    it("Initial groupCounter should be 0", async function () {
      const counter = await studyChain.groupCounter();
      expect(counter.toString()).to.equal("0");
    });

    it("Initial testTimestamp should be 0", async function () {
      const testTime = await studyChain.getTestTime();
      expect(testTime.toString()).to.equal("0");
    });
  });

  describe("Time Simulation Functions", function () {
    it("Only admin can set test time", async function () {
      try {
        await studyChain.connect(addr1).setTestTime(1000);
        expect.fail("Expected revert not received");
      } catch (error) {
        expect(error.message).to.include("Only admin can call this function");
      }

      const testTime = Math.floor(Date.now() / 1000);
      await studyChain.setTestTime(testTime);
      const storedTime = await studyChain.getTestTime();
      expect(Number(storedTime)).to.equal(testTime);
    });

    it("getCurrentTime should use test time if set", async function () {
      const testTime = 1234567890;
      await studyChain.setTestTime(testTime);
      const currentTime = await studyChain.getCurrentTime();
      expect(Number(currentTime)).to.equal(testTime);
    });

    it("resetTestTime should reset to real time", async function () {
      await studyChain.setTestTime(1000);
      await studyChain.resetTestTime();
      const testTime = await studyChain.getTestTime();
      expect(testTime.toString()).to.equal("0");
    });
  });

  describe("Creating Study Groups", function () {
    it("Should create a group correctly and deduct deposit", async function () {
      const initialBalance = await ethers.provider.getBalance(owner.address);
      
      const tx = await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
      await tx.wait();

      const finalBalance = await ethers.provider.getBalance(owner.address);
      
      const counter = await studyChain.groupCounter();
      expect(counter.toString()).to.equal("1");
      
      const groupInfo = await studyChain.getGroupInfo(0);
      expect(groupInfo.creator).to.equal(owner.address);
      expect(Number(groupInfo.cycleDays)).to.equal(cycleDays);
      expect(Number(groupInfo.totalMembers)).to.equal(1);
      expect(groupInfo.isSettled).to.be.false;

      // Fix: Use numeric comparison instead of BigInt comparison
      const balanceChange = initialBalance - finalBalance;
      const stakeAmountWei = Number(ethers.formatUnits(stakeAmount, "wei"));
      const balanceChangeWei = Number(ethers.formatUnits(balanceChange, "wei"));
      
      // Balance change should be at least the stake amount (in wei)
      expect(balanceChangeWei).to.be.at.least(stakeAmountWei);
      
      // Balance change should not exceed stake amount + 0.001 ETH (gas cost)
      const maxAllowedWei = stakeAmountWei + Number(ethers.parseUnits("0.001", "ether").toString());
      expect(balanceChangeWei).to.be.at.most(maxAllowedWei);
    });

    it("Should reject invalid study cycle length", async function () {
      // Test 0 days
      let errorOccurred = false;
      try {
        await studyChain.createStudyGroup(0, requiredDailyMinutes, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Cycle days should be 1-30");
      }
      expect(errorOccurred).to.be.true;

      // Test 31 days
      errorOccurred = false;
      try {
        await studyChain.createStudyGroup(31, requiredDailyMinutes, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Cycle days should be 1-30");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should reject invalid daily study time", async function () {
      // Test 14 minutes (below minimum)
      let errorOccurred = false;
      try {
        await studyChain.createStudyGroup(cycleDays, 14, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("15-120 minutes required");
      }
      expect(errorOccurred).to.be.true;

      // Test 121 minutes (above maximum)
      errorOccurred = false;
      try {
        await studyChain.createStudyGroup(cycleDays, 121, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("15-120 minutes required");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should reject incorrect deposit amount", async function () {
      // Test 0.005 ETH (below required)
      let errorOccurred = false;
      try {
        await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
          value: ethers.parseEther("0.005")
        });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Stake amount must be 0.01 ETH");
      }
      expect(errorOccurred).to.be.true;

      // Test 0.02 ETH (above required)
      errorOccurred = false;
      try {
        await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
          value: ethers.parseEther("0.02")
        });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Stake amount must be 0.01 ETH");
      }
      expect(errorOccurred).to.be.true;
    });
  });

  describe("Joining Study Groups", function () {
    beforeEach(async function () {
      await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
    });

    it("Should allow new members to join", async function () {
      await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
      
      const groupInfo = await studyChain.getGroupInfo(0);
      expect(Number(groupInfo.totalMembers)).to.equal(2);

      const memberStatus = await studyChain.getMemberStatus(0, addr1.address);
      expect(memberStatus.isRegistered).to.be.true;
      expect(Number(memberStatus.healthPoints)).to.equal(3);
    });

    it("Should reject duplicate join", async function () {
      await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
      
      let errorOccurred = false;
      try {
        await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Already joined this group");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should reject incorrect deposit amount", async function () {
      let errorOccurred = false;
      try {
        await studyChain.connect(addr1).joinGroup(0, { value: ethers.parseEther("0.005") });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Incorrect stake amount");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should reject joining a settled group", async function () {
      // First, ensure we use the correct time
      const initialTime = Number(await studyChain.getCurrentTime());
      
      // Create group (this sets startTime to current time)
      await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
      
      // Get group info
      const groupInfo = await studyChain.getGroupInfo(0);
      
      // Complete required study days
      const requiredDays = Math.ceil(cycleDays * 0.7);
      
      for (let i = 1; i <= requiredDays; i++) {
        // Set to first hour of day i
        const dayTime = initialTime + (i * 86400);
        await studyChain.setTestTime(dayTime);
        await studyChain.submitStudyProof(0);
      }
      
      // Set time to after the cycle ends (cycleDays days later)
      const endTime = initialTime + (cycleDays * 86400) + 86400; // Add one extra day to be sure
      await studyChain.setTestTime(endTime);
      
      // Wait a bit to ensure time is set
      const currentTime = Number(await studyChain.getCurrentTime());
      console.log(`End time needed: ${initialTime + (cycleDays * 86400)}`);
      console.log(`Current time: ${currentTime}`);
      
      // Now should be able to settle
      await studyChain.settleGroup(0);
      
      // Verify group is settled
      const updatedGroupInfo = await studyChain.getGroupInfo(0);
      expect(updatedGroupInfo.isSettled).to.be.true;
      
      // Try to join a settled group
      let errorOccurred = false;
      try {
        await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Group already settled");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should reject joining after join period ends", async function () {
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + 86401);
      
      let errorOccurred = false;
      try {
        await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Joining period ended");
      }
      expect(errorOccurred).to.be.true;
    });
  });

  describe("Submitting Study Proof", function () {
    beforeEach(async function () {
      await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
      await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
    });

    it("Should allow members to submit daily proof", async function () {
      await studyChain.connect(addr1).submitStudyProof(0);
      
      const memberStatus = await studyChain.getMemberStatus(0, addr1.address);
      expect(Number(memberStatus.completedDays)).to.equal(1);
    });

    it("Should reject duplicate submission on the same day", async function () {
      await studyChain.connect(addr1).submitStudyProof(0);
      
      let errorOccurred = false;
      try {
        await studyChain.connect(addr1).submitStudyProof(0);
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Already submitted today");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should deduct health points when skipping days", async function () {
      await studyChain.connect(addr1).submitStudyProof(0);
      
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + 2 * 86400);
      
      await studyChain.connect(addr1).submitStudyProof(0);
      
      const memberStatus = await studyChain.getMemberStatus(0, addr1.address);
      expect(Number(memberStatus.healthPoints)).to.equal(2);
      expect(Number(memberStatus.completedDays)).to.equal(2);
    });

    it("Health points should not go below 0", async function () {
      await studyChain.connect(addr1).submitStudyProof(0);
      
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + 4 * 86400);
      
      await studyChain.connect(addr1).submitStudyProof(0);
      
      const memberStatus = await studyChain.getMemberStatus(0, addr1.address);
      expect(Number(memberStatus.healthPoints)).to.equal(0);
    });
  });

  describe("Settling Groups", function () {
    beforeEach(async function () {
      await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
      await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
      await studyChain.connect(addr2).joinGroup(0, { value: stakeAmount });
    });

    it("Should settle after study cycle ends", async function () {
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      
      for (let i = 0; i < cycleDays; i++) {
        await studyChain.setTestTime(currentTime + i * 86400 + 3600);
        await studyChain.submitStudyProof(0);
        await studyChain.connect(addr1).submitStudyProof(0);
        await studyChain.connect(addr2).submitStudyProof(0);
      }
      
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      await studyChain.settleGroup(0);
      
      const groupInfo = await studyChain.getGroupInfo(0);
      expect(groupInfo.isSettled).to.be.true;
      expect(Number(groupInfo.successfulMembers)).to.equal(3);
    });

    it("Should reject settling before cycle ends", async function () {
      let errorOccurred = false;
      try {
        await studyChain.settleGroup(0);
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("Study cycle not ended yet");
      }
      expect(errorOccurred).to.be.true;
    });

    it("Should distribute rewards correctly to successful members", async function () {
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      
      const requiredDays = Math.ceil(cycleDays * 0.7);
      for (let i = 0; i < requiredDays; i++) {
        await studyChain.setTestTime(currentTime + i * 86400 + 3600);
        await studyChain.submitStudyProof(0);
        await studyChain.connect(addr1).submitStudyProof(0);
      }
      
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      await studyChain.settleGroup(0);
      
      const expectedReward = (stakeAmount * 3n) / 2n;
      
      const ownerEarnings = await studyChain.getPendingEarnings(owner.address);
      const addr1Earnings = await studyChain.getPendingEarnings(addr1.address);
      const addr2Earnings = await studyChain.getPendingEarnings(addr2.address);
      
      expect(ownerEarnings.toString()).to.equal(expectedReward.toString());
      expect(addr1Earnings.toString()).to.equal(expectedReward.toString());
      expect(addr2Earnings.toString()).to.equal("0");
    });

    it("Failed members' deposits should be distributed to successful members", async function () {
      const currentTime = Number(await studyChain.getCurrentTime());
      const requiredDays = Math.ceil(cycleDays * 0.7);
      
      for (let i = 0; i < requiredDays; i++) {
        await studyChain.setTestTime(currentTime + i * 86400 + 3600);
        await studyChain.submitStudyProof(0);
      }
      
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      await studyChain.settleGroup(0);
      
      const expectedReward = stakeAmount * 3n;
      const ownerEarnings = await studyChain.getPendingEarnings(owner.address);
      expect(ownerEarnings.toString()).to.equal(expectedReward.toString());
    });
  });

  describe("Withdrawing Earnings", function () {
    it("Should allow successful members to withdraw earnings", async function () {
      await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
      
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      
      const requiredDays = Math.ceil(cycleDays * 0.7);
      for (let i = 0; i < requiredDays; i++) {
        await studyChain.setTestTime(currentTime + i * 86400 + 3600);
        await studyChain.submitStudyProof(0);
      }
      
      await studyChain.setTestTime(currentTime + cycleDays * 86400 + 1);
      await studyChain.settleGroup(0);
      
      const initialBalance = await ethers.provider.getBalance(owner.address);
      const pendingEarnings = await studyChain.getPendingEarnings(owner.address);
      
      const tx = await studyChain.withdrawEarnings();
      await tx.wait();
      
      const finalBalance = await ethers.provider.getBalance(owner.address);
      
      const initialBalanceWei = Number(ethers.formatUnits(initialBalance, "wei"));
      const finalBalanceWei = Number(ethers.formatUnits(finalBalance, "wei"));
      
      expect(finalBalanceWei).to.be.gt(initialBalanceWei);
      
      const newPendingEarnings = await studyChain.getPendingEarnings(owner.address);
      expect(newPendingEarnings.toString()).to.equal("0");
    });

    it("Should reject withdrawal with no earnings", async function () {
      let errorOccurred = false;
      try {
        await studyChain.withdrawEarnings();
      } catch (error) {
        errorOccurred = true;
        expect(error.message).to.include("No earnings to withdraw");
      }
      expect(errorOccurred).to.be.true;
    });
  });

  describe("View Functions", function () {
    beforeEach(async function () {
      await studyChain.createStudyGroup(cycleDays, requiredDailyMinutes, {
        value: stakeAmount
      });
      await studyChain.connect(addr1).joinGroup(0, { value: stakeAmount });
    });

    it("getCurrentDay should return correct current day", async function () {
      const currentDay = await studyChain.getCurrentDay(0);
      expect(Number(currentDay)).to.equal(1);
      
      const currentTime = Number(await studyChain.getCurrentTime());
      await studyChain.setTestTime(currentTime + 2 * 86400);
      const newCurrentDay = await studyChain.getCurrentDay(0);
      expect(Number(newCurrentDay)).to.equal(3);
    });

    it("getGroupInfo should return complete group information", async function () {
      const info = await studyChain.getGroupInfo(0);
      
      expect(info.creator).to.equal(owner.address);
      expect(Number(info.cycleDays)).to.equal(cycleDays);
      expect(Number(info.totalMembers)).to.equal(2);
      expect(Number(info.successfulMembers)).to.equal(0);
      expect(info.isSettled).to.be.false;
      expect(Number(info.currentDay)).to.equal(1);
    });

    it("getMemberStatus should return correct member status", async function () {
      const status = await studyChain.getMemberStatus(0, addr1.address);
      
      expect(status.isRegistered).to.be.true;
      expect(Number(status.completedDays)).to.equal(0);
      expect(Number(status.healthPoints)).to.equal(3);
      expect(status.hasWithdrawn).to.be.false;
    });
  });
});