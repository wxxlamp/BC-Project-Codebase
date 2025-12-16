const { expect } = require("chai");
const { ethers } = require("hardhat");

// Coverage goals (happy path + guards):
// - Token role gating and minting
// - Image registration validation (cid/price uniqueness)
// - Purchase flow: allowance, fee split, records, counters
// - CID lookup helpers (isCidRegistered/getImageIdByCid)
// - Admin controls: platform wallet/fee, fee withdrawal
// - Getter bounds behavior

describe("ImageChain (IMGToken + ImageRegistry)", function () {
  let deployer, platform, creator, buyer, other;
  let token, registry;
  const feeBps = 500; // 5%

  beforeEach(async function () {
    [deployer, platform, creator, buyer, other] = await ethers.getSigners();

    // Deploy token and mint to buyer for testing
    const ImgToken = await ethers.getContractFactory("IMGToken");
    token = await ImgToken.deploy("ImageChain Token", "IMG", deployer.address);
    await token.waitForDeployment();

    const initialBuyerBalance = ethers.parseEther("1000");
    await token.mint(buyer.address, initialBuyerBalance);

    // Deploy registry
    const Registry = await ethers.getContractFactory("ImageRegistry");
    registry = await Registry.deploy(await token.getAddress(), platform.address, feeBps);
    await registry.waitForDeployment();

    // Grant platform role to platform wallet so it can withdraw fees
    const PLATFORM_ROLE = await registry.PLATFORM_ROLE();
    await registry.grantRole(PLATFORM_ROLE, platform.address);
  });

  async function registerSampleImage(cid) {
    const price = ethers.parseEther("100");
    const nextId = await registry.nextImageId();
    const cidToUse = cid || `cid:demo:${nextId}`;
    // Creator registers with unique CID
    await registry.connect(creator).registerImage(cidToUse, price);
    const imageId = nextId;
    return { imageId, price, cid: cidToUse };
  }

  describe("IMGToken roles", function () {
    it("only MINTER_ROLE can mint", async function () {
      await expect(token.connect(other).mint(other.address, 1)).to.be.revertedWith("not minter");
      await expect(token.mint(other.address, 1)).to.not.be.reverted;
    });
  });

  describe("registerImage", function () {
    it("rejects empty CID and zero price", async function () {
      // cid empty
      await expect(registry.connect(creator).registerImage("", 1)).to.be.revertedWith("empty cid");
      // price zero
      await expect(registry.connect(creator).registerImage("cid", 0)).to.be.revertedWith("price is zero");
    });

    it("rejects duplicate CID", async function () {
      // first registration succeeds
      await registry.connect(creator).registerImage("cid:demo", ethers.parseEther("1"));
      // second with same cid reverts
      await expect(registry.connect(other).registerImage("cid:demo", ethers.parseEther("2"))).to.be.revertedWith(
        "cid already registered"
      );
    });

    it("stores creator, cid, price and timestamp", async function () {
      const price = ethers.parseEther("1");
      const nextId = await registry.nextImageId();
      await registry.connect(creator).registerImage("cid:demo", price);
      const imageId = nextId;

      // pull info back
      const [creatorAddr, cid, storedPrice, totalLicenses, registeredAt] = await registry.getImageInfo(imageId);
      expect(creatorAddr).to.equal(creator.address);
      expect(cid).to.equal("cid:demo");
      expect(storedPrice).to.equal(price);
      expect(totalLicenses).to.equal(0n);
      expect(registeredAt).to.be.greaterThan(0n);
    });

    it("increments image ids sequentially", async function () {
      const id1 = (await registerSampleImage()).imageId;
      const id2 = (await registerSampleImage()).imageId;
      expect(id2).to.equal(id1 + 1n);
    });
  });

  describe("buyLicense", function () {
    it("requires sufficient allowance", async function () {
      const { imageId, price } = await registerSampleImage();
      // no allowance -> revert
      await expect(registry.connect(buyer).buyLicense(imageId, 1)).to.be.revertedWithCustomError(
        token,
        "ERC20InsufficientAllowance"
      );
      // approve then succeed
      await token.connect(buyer).approve(registry.target, price);
      await expect(registry.connect(buyer).buyLicense(imageId, 1)).to.not.be.reverted;
    });

    it("rejects zero licenseType", async function () {
      const { imageId, price } = await registerSampleImage();
      await token.connect(buyer).approve(registry.target, price);
      await expect(registry.connect(buyer).buyLicense(imageId, 0)).to.be.revertedWith("licenseType zero");
    });

    it("splits payment, records license, updates counters", async function () {
      const { imageId, price } = await registerSampleImage();
      await token.connect(buyer).approve(registry.target, price);

      const platformFee = (price * BigInt(feeBps)) / 10000n;
      const creatorAmount = price - platformFee;

      // buyer approves and buys
      await expect(registry.connect(buyer).buyLicense(imageId, 2))
        .to.emit(registry, "LicensePurchased")
        .withArgs(imageId, buyer.address, 2, price, creatorAmount, platformFee);

      // balances reflect split
      expect(await token.balanceOf(creator.address)).to.equal(creatorAmount);
      expect(await token.balanceOf(buyer.address)).to.equal(ethers.parseEther("900")); // 1000 - 100
      expect(await token.balanceOf(registry.target)).to.equal(platformFee);
      expect(await registry.platformFeesAccrued()).to.equal(platformFee);

      // license record stored
      const records = await registry.getLicenseRecords(imageId);
      expect(records.length).to.equal(1);
      expect(records[0].buyer).to.equal(buyer.address);
      expect(records[0].licenseType).to.equal(2n);

      // totalLicenses incremented
      const [, , , totalLicenses] = await registry.getImageInfo(imageId);
      expect(totalLicenses).to.equal(1n);
    });
  });

  describe("CID lookup", function () {
    it("returns imageId by cid and boolean checker works", async function () {
      const { imageId, cid } = await registerSampleImage("cid:demo");

      // registered cid returns id
      const [exists, storedId] = await registry.getImageIdByCid(cid);
      expect(exists).to.equal(true);
      expect(storedId).to.equal(imageId);

      expect(await registry.isCidRegistered(cid)).to.equal(true);
      expect(await registry.isCidRegistered("cid:unknown")).to.equal(false);

      // unknown cid -> false/0
      const [existsMissing, storedMissing] = await registry.getImageIdByCid("cid:unknown");
      expect(existsMissing).to.equal(false);
      expect(storedMissing).to.equal(0n);
    });
  });

  describe("platform fee admin", function () {
    it("setPlatformWallet and setPlatformFeeBps only by admin, with bounds", async function () {
      // non-admin blocked
      await expect(registry.connect(other).setPlatformWallet(other.address)).to.be.revertedWith("not admin");
      // admin can update
      await expect(registry.setPlatformWallet(other.address)).to.emit(registry, "PlatformWalletUpdated");

      // non-admin blocked on fee
      await expect(registry.connect(other).setPlatformFeeBps(100)).to.be.revertedWith("not admin");
      // bounds check
      await expect(registry.setPlatformFeeBps(10001)).to.be.revertedWith("fee too high");
      await expect(registry.setPlatformFeeBps(0)).to.emit(registry, "PlatformFeeUpdated").withArgs(feeBps, 0);
    });

    it("withdrawPlatformFees only by platform/admin and zero-check", async function () {
      const { imageId, price } = await registerSampleImage();
      await token.connect(buyer).approve(registry.target, price);
      await registry.connect(buyer).buyLicense(imageId, 1);

      await expect(registry.connect(other).withdrawPlatformFees()).to.be.revertedWith("not platform");

      const before = await token.balanceOf(platform.address);
      await expect(registry.connect(platform).withdrawPlatformFees())
        .to.emit(registry, "PlatformFeesWithdrawn")
        .withArgs(platform.address, (price * BigInt(feeBps)) / 10000n);
      const after = await token.balanceOf(platform.address);
      expect(after - before).to.equal((price * BigInt(feeBps)) / 10000n);

      await expect(registry.connect(platform).withdrawPlatformFees()).to.be.revertedWith("nothing to withdraw");
    });
  });

  describe("license record getters", function () {
    it("getLicenseRecordCount reverts for unknown image", async function () {
      await expect(registry.getLicenseRecordCount(999)).to.be.revertedWith("image not found");
    });

    it("getLicenseRecordAt reverts on out-of-bounds", async function () {
      const { imageId } = await registerSampleImage();
      await expect(registry.getLicenseRecordAt(imageId, 0)).to.be.revertedWith("index out of bounds");
    });
  });

  describe("hasLicense helper", function () {
    it("returns true after purchase and false otherwise", async function () {
      const { imageId, price } = await registerSampleImage();

      // before purchase => false
      const before = await registry.hasLicense(imageId, buyer.address);
      expect(before).to.equal(false);

      await token.connect(buyer).approve(registry.target, price);
      await registry.connect(buyer).buyLicense(imageId, 1);

      const after = await registry.hasLicense(imageId, buyer.address);
      expect(after).to.equal(true);
    });
  });
});
