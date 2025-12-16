const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("TieredMembershipToken", function () {
  let token, admin, minter, passenger1, passenger2, hacker;
  const tierNames = ["Bronze", "Silver", "Gold"];
  const tierMinBalances = [100n, 500n, 1000n];
  const tokenPrice = ethers.parseEther("0.01");
  const maxSupply = 20000n;

  beforeEach(async function () {
    [admin, minter, passenger1, passenger2, hacker] = await ethers.getSigners();

    const Token = await ethers.getContractFactory("TieredMembershipToken");
    token = await Token.deploy(
      tierNames,
      tierMinBalances,
      tokenPrice,
      maxSupply,
      admin.address,
      minter.address
    );
    await token.waitForDeployment();
  });

  describe("Deployment", function () {
    it("Should set correct tiers and initial state", async function () {
      const tier0 = await token.getTierInfo(0);
      expect(tier0.name).to.equal("Bronze");
      expect(tier0.minBalance).to.equal(100n);

      expect(await token.tokenPrice()).to.equal(tokenPrice);
      expect(await token.maxSupply()).to.equal(maxSupply);
      expect(await token.totalSupply()).to.equal(0n);
    });

    it("Should assign correct roles", async function () {
      expect(await token.hasRole(await token.ADMIN_ROLE(), admin.address)).to.be.true;
      expect(await token.hasRole(await token.MINTER_ROLE(), minter.address)).to.be.true;
      expect(await token.hasRole(await token.ADMIN_ROLE(), passenger1.address)).to.be.false;
    });
  });

  describe("buyTokens", function () {
    it("Should let passenger buy tokens at fixed price", async function () {
      const amount = 10n;
      const cost = tokenPrice * amount;
      
      await expect(token.connect(passenger1).buyTokens(amount, { value: cost }))
        .to.emit(token, "TokensPurchased")
        .withArgs(passenger1.address, amount, cost);
      
      expect(await token.balanceOf(passenger1.address)).to.equal(amount);
    });

    it("Should revert insufficient ETH", async function () {
      const amount = 100n;
      const cost = tokenPrice * amount;
      
      await expect(
        token.connect(passenger1).buyTokens(amount, { value: cost / 2n })
      ).to.be.revertedWith("Insufficient ETH sent");
    });
  });

  describe("mintTokens", function () {
    it("Should let minter mint tokens", async function () {
      const amount = 50n;
      
      await expect(token.connect(minter).mintTokens(passenger1.address, amount))
        .to.emit(token, "TokensMinted")
        .withArgs(minter.address, passenger1.address, amount);
      
      expect(await token.balanceOf(passenger1.address)).to.equal(amount);
    });

    it("Non-minter cannot mint", async function () {
      await expect(
        token.connect(passenger1).mintTokens(passenger1.address, 10n)
      ).to.be.revertedWithCustomError(token, "AccessControlUnauthorizedAccount");
    });

    it("Should revert max supply exceeded", async function () {
      await token.connect(minter).mintTokens(passenger1.address, maxSupply);
      await expect(
        token.connect(minter).mintTokens(passenger1.address, 1n)
      ).to.be.revertedWith("Exceeds max supply");
    });
  });

  describe("burnTokens", function () {
    it("Should let minter burn tokens", async function () {
      const amount = 20n;
      await token.connect(minter).mintTokens(passenger1.address, amount);
      
      await expect(token.connect(minter).burnTokens(passenger1.address, 10n))
        .to.emit(token, "TokensBurned")
        .withArgs(minter.address, passenger1.address, 10n);
      
      expect(await token.balanceOf(passenger1.address)).to.equal(10n);
    });

    it("Should revert insufficient balance", async function () {
      await expect(
        token.connect(minter).burnTokens(passenger1.address, 10n)
      ).to.be.revertedWith("Insufficient balance");
    });

    it("Non-minter cannot burn", async function () {
      await token.connect(minter).mintTokens(passenger1.address, 10n);
      await expect(
        token.connect(passenger1).burnTokens(passenger1.address, 5n)
      ).to.be.revertedWithCustomError(token, "AccessControlUnauthorizedAccount");
    });
  });

  describe("Tier Access", function () {
    it("Should correctly report tier access based on balance", async function () {
      await token.connect(minter).mintTokens(passenger1.address, 600n);
      
      expect(await token.hasTierAccess(passenger1.address, 0)).to.be.true;  // Bronze ✓
      expect(await token.hasTierAccess(passenger1.address, 1)).to.be.true;  // Silver ✓
      expect(await token.hasTierAccess(passenger1.address, 2)).to.be.false; // Gold ✗
    });

    it("Should revert invalid tier ID", async function () {
      await expect(
        token.hasTierAccess(passenger1.address, 3)
      ).to.be.revertedWith("Invalid tier");
    });
  });

  describe("Admin Functions", function () {
    it("Admin can update token price", async function () {
      const newPrice = ethers.parseEther("0.02");
      
      await expect(token.connect(admin).updateTokenPrice(newPrice))
        .to.emit(token, "TierPriceUpdated")
        .withArgs(admin.address, tokenPrice, newPrice);
      
      expect(await token.tokenPrice()).to.equal(newPrice);
    });

    it("Non-admin cannot update price", async function () {
      const newPrice = ethers.parseEther("0.02");
      await expect(
        token.connect(passenger1).updateTokenPrice(newPrice)
      ).to.be.revertedWithCustomError(token, "AccessControlUnauthorizedAccount");
    });
  });

  describe("Transfer", function () {
    it("Should emit transfer event", async function () {
      await token.connect(minter).mintTokens(passenger1.address, 100n);
      
      await expect(token.connect(passenger1).transfer(passenger2.address, 50n))
        .to.emit(token, "TokensTransferred")
        .withArgs(passenger1.address, passenger2.address, 50n);
      
      expect(await token.balanceOf(passenger2.address)).to.equal(50n);
    });
  });
});
