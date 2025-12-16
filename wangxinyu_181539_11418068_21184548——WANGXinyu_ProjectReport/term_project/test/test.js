const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("HealthRewardToken", function () {
  let Token, token;
  let admin, hospital, patient, stranger;
  const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

  beforeEach(async function () {
    [admin, hospital, patient, stranger] = await ethers.getSigners();
    Token = await ethers.getContractFactory("HealthRewardToken");
    token = await Token.deploy();
    await token.waitForDeployment();
  });

  //  Access Control
  it("Should set default admin role", async function () {
    const DEFAULT_ADMIN_ROLE = await token.DEFAULT_ADMIN_ROLE();
    expect(await token.hasRole(DEFAULT_ADMIN_ROLE, admin.address)).to.be.true;
  });

  it("Should allow admin to grant MINTER_ROLE to hospital", async function () {
    await token.grantRole(MINTER_ROLE, hospital.address);
    expect(await token.hasRole(MINTER_ROLE, hospital.address)).to.be.true;
  });

  //  Minting & Permission
  it("Should allow hospital to mint tokens to patient", async function () {
    
    await token.grantRole(MINTER_ROLE, hospital.address);
    
    // give patient 100 coins
    await expect(token.connect(hospital).mintReward(patient.address, 100n, "Vaccination"))
      .to.emit(token, "RewardMinted")
      .withArgs(patient.address, 100n, "Vaccination");
      
    expect(await token.balanceOf(patient.address)).to.equal(100n);
  });

  it("Should FAIL if stranger tries to mint", async function () {
    await expect(
      token.connect(stranger).mintReward(patient.address, 100n, "Hacking")
    ).to.be.reverted; // AccessControl will revert
  });

  //  ERC20 Standard (Transfer)
  it("Should allow patient to transfer tokens", async function () {
    await token.mintReward(patient.address, 100n, "Checkup");
    await token.connect(patient).transfer(stranger.address, 50n);
    expect(await token.balanceOf(stranger.address)).to.equal(50n);
  });
});
