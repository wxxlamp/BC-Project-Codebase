const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("GMCT", function () {
  let gmct;
  let admin, operator, market, buyer, seller, feeRecipient;

  const NAME = "Game Marketplace Credit Token";
  const SYMBOL = "GMCT";
  const INITIAL_FEE_BPS = 250; // 2.5%

  beforeEach(async () => {
    [admin, operator, market, buyer, seller, feeRecipient] =
      await ethers.getSigners();

    const GMCT = await ethers.getContractFactory("GMCT");
    gmct = await GMCT.deploy(
      NAME,
      SYMBOL,
      admin.address,
      INITIAL_FEE_BPS,
      feeRecipient.address
    );
    await gmct.waitForDeployment();

    // grant roles
    await gmct.connect(admin).grantRole(
      await gmct.OPERATOR_ROLE(),
      operator.address
    );
    await gmct.connect(admin).grantRole(
      await gmct.MARKET_ROLE(),
      market.address
    );
  });

  it("has correct name and symbol", async () => {
    expect(await gmct.name()).to.equal(NAME);
    expect(await gmct.symbol()).to.equal(SYMBOL);
  });

  it("operator can topUpAndMint", async () => {
    await gmct.connect(operator).topUpAndMint(buyer.address, 1000, "ref-1");
    expect(await gmct.balanceOf(buyer.address)).to.equal(1000);
  });

  it("non-operator cannot topUpAndMint", async () => {
    await expect(
      gmct.connect(buyer).topUpAndMint(buyer.address, 1000, "ref-1")
    ).to.be.reverted;
  });

  it("market can settleTrade with fee", async () => {
    // mint to buyer
    await gmct.connect(operator).topUpAndMint(buyer.address, 10000, "ref-2");

    const gross = 2000;
    const fee = Math.floor((gross * INITIAL_FEE_BPS) / 10000); // 50
    const net = gross - fee; // 1950

    await gmct.connect(buyer).approve(market.address, gross);
    await gmct.connect(market).settleTrade(buyer.address, seller.address, gross);

    expect(await gmct.balanceOf(seller.address)).to.equal(net);
    expect(await gmct.balanceOf(feeRecipient.address)).to.equal(fee);
    expect(await gmct.balanceOf(buyer.address)).to.equal(10000 - gross);
  });

  it("non-market cannot settleTrade", async () => {
    await expect(
      gmct.connect(buyer).settleTrade(buyer.address, seller.address, 100)
    ).to.be.reverted;
  });

  it("admin can update feeBps and feeRecipient", async () => {
    await gmct.connect(admin).setFeeBps(500);
    expect(await gmct.feeBps()).to.equal(500);

    await gmct.connect(admin).setFeeRecipient(seller.address);
    expect(await gmct.feeRecipient()).to.equal(seller.address);
  });

  it("non-admin cannot update feeBps", async () => {
    await expect(gmct.connect(buyer).setFeeBps(500)).to.be.reverted;
  });
});
