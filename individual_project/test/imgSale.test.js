const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("IMGSale", function () {
  let deployer, buyer, other;
  let token, sale;

  beforeEach(async function () {
    [deployer, buyer, other] = await ethers.getSigners();

    const ImgToken = await ethers.getContractFactory("IMGToken");
    token = await ImgToken.deploy("ImageChain Token", "IMG", deployer.address);
    await token.waitForDeployment();

    // Mint liquidity to deployer and fund sale with 1,000 IMG
    const liquidity = ethers.parseEther("1000");
    await token.mint(deployer.address, liquidity);

    const Sale = await ethers.getContractFactory("IMGSale");
    // rate: 100 IMG per ETH
    sale = await Sale.deploy(await token.getAddress(), ethers.parseEther("100"));
    await sale.waitForDeployment();

    await token.transfer(await sale.getAddress(), liquidity);
  });

  it("sells tokens for ETH at fixed rate", async function () {
    const saleAddr = await sale.getAddress();
    const rate = await sale.tokensPerEth(); // 100 IMG per ETH
    const ethToSpend = ethers.parseEther("0.5");
    const expectedTokens = (ethToSpend * rate) / ethers.parseEther("1");

    await expect(
      sale.connect(buyer).buyTokens({ value: ethToSpend })
    ).to.emit(sale, "TokensPurchased");

    const bal = await token.balanceOf(buyer.address);
    expect(bal).to.equal(expectedTokens);

    const saleBal = await ethers.provider.getBalance(saleAddr);
    expect(saleBal).to.equal(ethToSpend);
  });

  it("reverts when no ETH sent or insufficient liquidity", async function () {
    await expect(sale.connect(buyer).buyTokens({ value: 0 })).to.be.revertedWith("no eth sent");

    // withdraw all IMG then try buying
    const saleImgBal = await token.balanceOf(await sale.getAddress());
    await sale.withdraw(deployer.address, 0, saleImgBal);

    await expect(
      sale.connect(buyer).buyTokens({ value: ethers.parseEther("0.1") })
    ).to.be.revertedWith("insufficient IMG liquidity");
  });

  it("owner can update rate and withdraw assets", async function () {
    await expect(sale.connect(other).setTokensPerEth(1)).to.be.revertedWithCustomError(
      sale,
      "OwnableUnauthorizedAccount"
    );

    await expect(sale.setTokensPerEth(0)).to.be.revertedWith("rate zero");
    await expect(sale.setTokensPerEth(ethers.parseEther("50")))
      .to.emit(sale, "TokensPerEthUpdated")
      .withArgs(ethers.parseEther("100"), ethers.parseEther("50"));

    // buy to accumulate some ETH
    await sale.connect(buyer).buyTokens({ value: ethers.parseEther("0.1") });
    const saleEthBal = await ethers.provider.getBalance(await sale.getAddress());

    // owner withdraws ETH and remaining IMG
    const saleImgBal = await token.balanceOf(await sale.getAddress());
    await expect(sale.withdraw(deployer.address, saleEthBal, saleImgBal)).to.emit(sale, "Withdrawn");
    expect(await token.balanceOf(await sale.getAddress())).to.equal(0n);
  });
});
