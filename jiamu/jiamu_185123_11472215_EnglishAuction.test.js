const { loadFixture, time } = require("@nomicfoundation/hardhat-toolbox/network-helpers");
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("AuctionPlatform - English Auction", function () {
  // Deploy contracts and prepare one NFT for the seller
  async function deployEnglishFixture() {
    const [seller, bidder1, bidder2, other] = await ethers.getSigners();

    const MockNFT = await ethers.getContractFactory("MockNFT");
    const mockNft = await MockNFT.connect(seller).deploy();
    await mockNft.waitForDeployment();

    const AuctionPlatform = await ethers.getContractFactory("AuctionPlatform");
    const platform = await AuctionPlatform.connect(seller).deploy();
    await platform.waitForDeployment();

    // Mint one NFT to seller
    const mintTx = await mockNft.connect(seller).mint();
    await mintTx.wait();
    const tokenId = await mockNft.nextTokenId();

    // Approve platform to transfer this NFT
    await mockNft.connect(seller).approve(await platform.getAddress(), tokenId);

    return { seller, bidder1, bidder2, other, mockNft, platform, tokenId };
  }

  it("should create an English auction correctly", async function () {
    const { seller, mockNft, platform, tokenId } = await loadFixture(deployEnglishFixture);

    const startingBid = ethers.parseEther("1");
    const duration = 60; // 60 seconds

    const tx = await platform
      .connect(seller)
      .createEnglishAuction(await mockNft.getAddress(), tokenId, startingBid, duration);
    await tx.wait();

    const info = await platform.getAuctionInfo(1);

    expect(info.seller).to.equal(seller.address);
    expect(info.nftAddress).to.equal(await mockNft.getAddress());
    expect(info.tokenId).to.equal(tokenId);
    expect(info.isDutch).to.equal(false);
    expect(info.isActive).to.equal(true);

    // NFT should now be owned by the platform
    expect(await mockNft.ownerOf(tokenId)).to.equal(await platform.getAddress());
  });

  it("should reject bids below minimum or below current highest", async function () {
    const { seller, bidder1, bidder2, mockNft, platform, tokenId } =
      await loadFixture(deployEnglishFixture);

    const startingBid = ethers.parseEther("1");
    const duration = 60;

    await platform
      .connect(seller)
      .createEnglishAuction(await mockNft.getAddress(), tokenId, startingBid, duration);

    // Bid lower than minBid
    await expect(
      platform.connect(bidder1).bid(1, { value: ethers.parseEther("0.5") })
    ).to.be.revertedWith("Below min");

    // Valid first bid
    await platform.connect(bidder1).bid(1, { value: ethers.parseEther("1.5") });

    // Bid that is not higher than current highest
    await expect(
      platform.connect(bidder2).bid(1, { value: ethers.parseEther("1.5") })
    ).to.be.revertedWith("Not higher");
  });

  it("should track highest bid and pendingReturns correctly", async function () {
    const { seller, bidder1, bidder2, mockNft, platform, tokenId } =
      await loadFixture(deployEnglishFixture);

    const startingBid = ethers.parseEther("1");
    const duration = 60;

    await platform
      .connect(seller)
      .createEnglishAuction(await mockNft.getAddress(), tokenId, startingBid, duration);

    // First bid
    await platform.connect(bidder1).bid(1, { value: ethers.parseEther("2") });

    let info = await platform.getAuctionInfo(1);
    expect(info.highestBid).to.equal(ethers.parseEther("2"));
    expect(info.highestBidder).to.equal(bidder1.address);

    // Second bid, higher
    await platform.connect(bidder2).bid(1, { value: ethers.parseEther("3") });

    info = await platform.getAuctionInfo(1);
    expect(info.highestBid).to.equal(ethers.parseEther("3"));
    expect(info.highestBidder).to.equal(bidder2.address);

    // Bidder1 should now have refundable balance
    const pending = await platform.pendingReturns(1, bidder1.address);
    expect(pending).to.equal(ethers.parseEther("2"));
  });

  it("should allow non-winning bidder to withdraw", async function () {
    const { seller, bidder1, bidder2, mockNft, platform, tokenId } =
      await loadFixture(deployEnglishFixture);

    const startingBid = ethers.parseEther("1");
    const duration = 60;

    await platform
      .connect(seller)
      .createEnglishAuction(await mockNft.getAddress(), tokenId, startingBid, duration);

    await platform.connect(bidder1).bid(1, { value: ethers.parseEther("2") });
    await platform.connect(bidder2).bid(1, { value: ethers.parseEther("3") });

    const pendingBefore = await platform.pendingReturns(1, bidder1.address);
    expect(pendingBefore).to.equal(ethers.parseEther("2"));

    const balanceBefore = await ethers.provider.getBalance(bidder1.address);

    const tx = await platform.connect(bidder1).withdrawBid(1);
    const receipt = await tx.wait();
    const gasUsed = receipt.gasUsed * receipt.gasPrice;

    const balanceAfter = await ethers.provider.getBalance(bidder1.address);

    // balanceAfter ≈ balanceBefore + 2 ETH - gas
    expect(balanceAfter + gasUsed).to.equal(balanceBefore + ethers.parseEther("2"));

    const pendingAfter = await platform.pendingReturns(1, bidder1.address);
    expect(pendingAfter).to.equal(0n);
  });

  it("should finalize English auction: no bids -> return NFT", async function () {
    const { seller, mockNft, platform, tokenId } =
      await loadFixture(deployEnglishFixture);

    const startingBid = ethers.parseEther("1");
    const duration = 10;

    await platform
      .connect(seller)
      .createEnglishAuction(await mockNft.getAddress(), tokenId, startingBid, duration);

    // Move forward in time past auction end
    await time.increase(20);

    await platform.finalizeAuction(1);

    // NFT should return to seller
    expect(await mockNft.ownerOf(tokenId)).to.equal(seller.address);

    const info = await platform.getAuctionInfo(1);
    expect(info.isActive).to.equal(false);
  });

  it("should finalize English auction: with winner -> transfer NFT and funds", async function () {
    const { seller, bidder1, mockNft, platform, tokenId } =
      await loadFixture(deployEnglishFixture);

    const startingBid = ethers.parseEther("1");
    const duration = 10;

    await platform
      .connect(seller)
      .createEnglishAuction(await mockNft.getAddress(), tokenId, startingBid, duration);

    const bidAmount = ethers.parseEther("2");
    await platform.connect(bidder1).bid(1, { value: bidAmount });

    const sellerBalanceBefore = await ethers.provider.getBalance(seller.address);

    await time.increase(20);

    const tx = await platform.finalizeAuction(1);
    const receipt = await tx.wait();
    const gasUsed = receipt.gasUsed * receipt.gasPrice;

    // NFT should go to bidder1
    expect(await mockNft.ownerOf(tokenId)).to.equal(bidder1.address);

    const sellerBalanceAfter = await ethers.provider.getBalance(seller.address);

    // sellerAfter ≈ sellerBefore + bidAmount - gas
    expect(sellerBalanceAfter + gasUsed).to.equal(sellerBalanceBefore + bidAmount);

    const info = await platform.getAuctionInfo(1);
    expect(info.isActive).to.equal(false);
    expect(info.highestBidder).to.equal(bidder1.address);
  });
});
