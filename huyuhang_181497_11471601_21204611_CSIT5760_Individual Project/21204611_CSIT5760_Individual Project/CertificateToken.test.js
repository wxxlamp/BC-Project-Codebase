// test/CertificateToken.test.js
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("CertificateToken", function () {
  let CertificateToken;
  let token;
  let owner, minter, recipient;
  
  beforeEach(async function () {
    [owner, minter, recipient] = await ethers.getSigners();
    
    CertificateToken = await ethers.getContractFactory("CertificateToken");
    token = await CertificateToken.deploy();
    await token.waitForDeployment();
    
    await token.grantRole(await token.MINTER_ROLE(), minter.address);
  });
  
  describe("Token Properties", function () {
    it("Should have correct name and symbol", async function () {
      expect(await token.name()).to.equal("Certificate Token");
      expect(await token.symbol()).to.equal("CERT");
    });
    
    it("Should have 0 decimals", async function () {
      expect(await token.decimals()).to.equal(0);
    });
  });
  
  describe("Minting", function () {
    it("Should allow minter to mint tokens", async function () {
      await expect(
        token.connect(minter).mint(recipient.address, 100)
      ).to.changeTokenBalance(token, recipient.address, 100);
    });
    
    it("Should not allow non-minter to mint tokens", async function () {
      await expect(
        token.connect(recipient).mint(recipient.address, 100)
      ).to.be.reverted;
    });
  });
  
  describe("Transfer", function () {
    beforeEach(async function () {
      await token.connect(minter).mint(owner.address, 1000);
    });
    
    it("Should allow token transfers", async function () {
      await expect(
        token.connect(owner).transfer(recipient.address, 100)
      ).to.changeTokenBalances(
        token,
        [owner.address, recipient.address],
        [-100, 100]
      );
    });
  });
  
  describe("Burn", function () {
    beforeEach(async function () {
      await token.connect(minter).mint(owner.address, 1000);
    });
    
    it("Should allow token burning", async function () {
      await expect(
        token.connect(owner).burn(100)
      ).to.changeTokenBalance(token, owner.address, -100);
    });
  });
});