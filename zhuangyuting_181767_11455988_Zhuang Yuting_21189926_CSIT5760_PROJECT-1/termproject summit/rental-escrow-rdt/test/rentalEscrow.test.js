const hre = require("hardhat");
const { expect } = require("chai");
const { ethers } = hre;
const { parseUnits } = require("ethers");

describe("RentalEscrow + RDT", function () {
  let Token, token, Escrow, escrow;
  let admin, landlord, tenant, other;

  const NAME = "RentalDepositToken";
  const SYMBOL = "RDT";
  const DECIMALS = 18;

  let initialMint;

  beforeEach(async function () {
    [admin, landlord, tenant, other] = await ethers.getSigners();

    Token = await ethers.getContractFactory("RentalDepositToken");
    token = await Token.deploy(NAME, SYMBOL, admin.address);
    await token.waitForDeployment();

    Escrow = await ethers.getContractFactory("RentalEscrow");
    escrow = await Escrow.deploy(admin.address);
    await escrow.waitForDeployment();

    await escrow.connect(admin).grantLandlordRole(landlord.address);
    await escrow.connect(admin).grantTenantRole(tenant.address);

    initialMint = parseUnits("1000", DECIMALS);
    await token.connect(admin).mint(tenant.address, initialMint);
  });

  it("ERC20: mint / transfer / approve", async function () {
    const mintAmount = parseUnits("10", DECIMALS);

    await token.connect(admin).mint(other.address, mintAmount);
    expect(await token.balanceOf(other.address)).to.equal(mintAmount);

    await token.connect(other).transfer(tenant.address, mintAmount);

    // BigInt 相加
    const expectedTenant = initialMint + mintAmount;
    expect(await token.balanceOf(tenant.address)).to.equal(expectedTenant);

    await token.connect(tenant).approve(escrow.target, parseUnits("5", DECIMALS));
    expect(await token.allowance(tenant.address, escrow.target)).to.equal(
      parseUnits("5", DECIMALS)
    );
  });

  it("Escrow deposit + refund (no dispute)", async function () {
    const deposit = parseUnits("50", DECIMALS);

    // 用链上时间
    const block = await ethers.provider.getBlock("latest");
    const now = block.timestamp;
    const start = now + 1;
    const end = now + 3;

    await escrow.connect(landlord).createLease(
      tenant.address,
      token.target,
      deposit,
      start,
      end
    );

    const leaseId = await escrow.leaseCount();

    await token.connect(tenant).approve(escrow.target, deposit);
    await escrow.connect(tenant).confirmLease(leaseId);

    expect(await token.balanceOf(tenant.address)).to.equal(initialMint - deposit);

    // 时间推进到 leaseEnd+1
    await ethers.provider.send("evm_setNextBlockTimestamp", [Number(end) + 1]);
    await ethers.provider.send("evm_mine");

    await escrow.connect(tenant).requestRefund(leaseId);

    expect(await token.balanceOf(tenant.address)).to.equal(initialMint);
  });

  it("Dispute resolved in favor of landlord", async function () {
    const deposit = parseUnits("30", DECIMALS);

    const block = await ethers.provider.getBlock("latest");
    const now = block.timestamp;
    const start = now + 1;
    const end = now + 1000;

    expect(await token.balanceOf(landlord.address)).to.equal(0n);

    await escrow.connect(landlord).createLease(
      tenant.address,
      token.target,
      deposit,
      start,
      end
    );

    const leaseId = await escrow.leaseCount();

    await token.connect(tenant).approve(escrow.target, deposit);
    await escrow.connect(tenant).confirmLease(leaseId);

    const claim = parseUnits("10", DECIMALS);
    await escrow.connect(landlord).submitViolation(leaseId, claim, "evidenceHash");

    await escrow.connect(admin).resolveDispute(leaseId, true);

    expect(await token.balanceOf(landlord.address)).to.equal(claim);

    const tenantExpected = initialMint - claim;
    expect(await token.balanceOf(tenant.address)).to.equal(tenantExpected);
  });
});
