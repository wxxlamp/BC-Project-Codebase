const { loadFixture, time } = require("@nomicfoundation/hardhat-toolbox/network-helpers");
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("AuctionPlatform - Dutch Auction", function () {
  async function deployDutchFixture() {
    const [seller, buyer, other] = await ethers.getSigners();

    const MockNFT = await ethers.getContractFactory("MockNFT");
    const mockNft = await MockNFT.connect(seller).deploy();
    await mockNft.waitForDeployment();

    const AuctionPlatform = await ethers.getContractFactory("AuctionPlatform");
    const platform = await AuctionPlatform.connect(seller).deploy();
    await platform.waitForDeployment();

    // Mint NFT to seller
    await (await mockNft.connect(seller).mint()).wait();
    const tokenId = await mockNft.nextTokenId();

    // Approve platform
    await mockNft.connect(seller).approve(await platform.getAddress(), tokenId);

    return { seller, buyer, other, mockNft, platform, tokenId };
  }

  it("should create a Dutch auction correctly", async function () {
    const { seller, mockNft, platform, tokenId } = await loadFixture(deployDutchFixture);

    const initialPrice = ethers.parseEther("5");
    const finalPrice = ethers.parseEther("1");
    const duration = 300;

    await platform
      .connect(seller)
      .createDutchAuction(
        await mockNft.getAddress(),
        tokenId,
        initialPrice,
        finalPrice,
        duration
      );

    const info = await platform.getAuctionInfo(1);
    expect(info.seller).to.equal(seller.address);
    expect(info.isDutch).to.equal(true);
    expect(info.isActive).to.equal(true);

    // NFT should be held by platform
    expect(await mockNft.ownerOf(tokenId)).to.equal(await platform.getAddress());

    const currentPrice = await platform.getCurrentDutchPrice(1);
    expect(currentPrice).to.equal(initialPrice);
  });

  it("should decrease price over time", async function () {
    const { seller, mockNft, platform, tokenId } = await loadFixture(deployDutchFixture);

    const initialPrice = ethers.parseEther("5");
    const finalPrice = ethers.parseEther("1");
    const duration = 100;

    await platform
      .connect(seller)
      .createDutchAuction(
        await mockNft.getAddress(),
        tokenId,
        initialPrice,
        finalPrice,
        duration
      );

    const priceAtStart = await platform.getCurrentDutchPrice(1);
    await time.increase(50); // half duration
    const priceMid = await platform.getCurrentDutchPrice(1);

    // price should go down but not below final price
    expect(priceMid).to.be.lt(priceAtStart);
    expect(priceMid).to.be.gt(finalPrice);

    await time.increase(60); // go past end
    const priceAtEnd = await platform.getCurrentDutchPrice(1);
    expect(priceAtEnd).to.equal(finalPrice);
  });

  it("should revert if buyer pays less than current price", async function () {
    const { seller, buyer, mockNft, platform, tokenId } =
      await loadFixture(deployDutchFixture);

    const initialPrice = ethers.parseEther("5");
    const finalPrice = ethers.parseEther("1");
    const duration = 100;

    await platform
      .connect(seller)
      .createDutchAuction(
        await mockNft.getAddress(),
        tokenId,
        initialPrice,
        finalPrice,
        duration
      );

    const currentPrice = await platform.getCurrentDutchPrice(1);
    const lowValue = currentPrice - ethers.parseEther("1");

    await expect(
      platform.connect(buyer).bid(1, { value: lowValue })
    ).to.be.revertedWith("Insufficient");
  });

  it("should complete Dutch auction when buyer accepts price", async function () {
    const { seller, buyer, mockNft, platform, tokenId } =
      await loadFixture(deployDutchFixture);

    const initialPrice = ethers.parseEther("5");
    const finalPrice = ethers.parseEther("1");
    const duration = 100;

    await platform
      .connect(seller)
      .createDutchAuction(
        await mockNft.getAddress(),
        tokenId,
        initialPrice,
        finalPrice,
        duration
      );

    // Move a bit forward so price < initial
    await time.increase(20);
    const currentPrice = await platform.getCurrentDutchPrice(1);

    const sellerBalanceBefore = await ethers.provider.getBalance(seller.address);
    const buyerBalanceBefore = await ethers.provider.getBalance(buyer.address);

    const tx = await platform.connect(buyer).bid(1, { value: currentPrice });
    const receipt = await tx.wait();
    const gasUsed = receipt.gasUsed * receipt.gasPrice;

    // NFT should now belong to buyer
    expect(await mockNft.ownerOf(tokenId)).to.equal(buyer.address);

    const sellerBalanceAfter = await ethers.provider.getBalance(seller.address);
    const buyerBalanceAfter = await ethers.provider.getBalance(buyer.address);

    // Actual price paid to seller (on-chain Dutch price at tx time)
    const sellerDelta = sellerBalanceAfter - sellerBalanceBefore;
    const buyerDelta = buyerBalanceBefore - buyerBalanceAfter;

    // Seller must get a positive amount
    expect(sellerDelta).to.be.gt(0n);
    // Dutch price should never exceed the currentPrice we sent
    expect(sellerDelta).to.be.lte(currentPrice);
    // And should not go below finalPrice
    expect(sellerDelta).to.be.gte(finalPrice);

    // Buyer cost = seller received + gas
    const totalCost = sellerDelta + gasUsed;
    expect(buyerDelta).to.equal(totalCost);

    const info = await platform.getAuctionInfo(1);
    expect(info.isActive).to.equal(false);
  });


  it("should allow seller to reclaim NFT if Dutch auction ends with no buyer", async function () {
    const { seller, mockNft, platform, tokenId } = await loadFixture(deployDutchFixture);

    const initialPrice = ethers.parseEther("5");
    const finalPrice = ethers.parseEther("1");
    const duration = 10;

    await platform
      .connect(seller)
      .createDutchAuction(
        await mockNft.getAddress(),
        tokenId,
        initialPrice,
        finalPrice,
        duration
      );

    await time.increase(20);

    await platform.finalizeAuction(1);

    // NFT should go back to seller
    expect(await mockNft.ownerOf(tokenId)).to.equal(seller.address);

    const info = await platform.getAuctionInfo(1);
    expect(info.isActive).to.equal(false);
  });
});
