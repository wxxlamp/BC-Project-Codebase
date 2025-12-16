const hre = require("hardhat");

async function main() {
  const [admin, operator, buyer, seller] = await hre.ethers.getSigners();
  const market = admin
  const GMCT_ADDR = "0xd9320290188D9bb1392Be27753F95150a16aBe88";
  const gmct = await hre.ethers.getContractAt("GMCT", GMCT_ADDR);

  const OPERATOR_ROLE = await gmct.OPERATOR_ROLE();
  const MARKET_ROLE = await gmct.MARKET_ROLE();

  console.log("Admin:", admin.address);
  console.log("Operator:", operator.address);
  console.log("Market:", market.address);
  console.log("Buyer:", buyer.address);
  console.log("Seller:", seller.address);

  // Flow A: grant OPERATOR_ROLE + mint
  let tx = await gmct.connect(admin).grantRole(OPERATOR_ROLE, operator.address);
  console.log("grant OPERATOR_ROLE tx:", tx.hash);
  await tx.wait();

  tx = await gmct.connect(operator).topUpAndMint(buyer.address, 10000, "ref-demo");
  console.log("topUpAndMint tx:", tx.hash);
  await tx.wait();

  // Flow B: grant MARKET_ROLE
  tx = await gmct.connect(admin).grantRole(MARKET_ROLE, market.address);
  console.log("grant MARKET_ROLE tx:", tx.hash);
  await tx.wait();

  // ✅ 给 buyer 转 0.02 Sepolia ETH 付 gas
  tx = await admin.sendTransaction({
    to: buyer.address,
    value: hre.ethers.parseEther("0.005"),
  });
  console.log("fund buyer tx:", tx.hash);
  await tx.wait();

  // approve + settleTrade
  const gross = 2000;

  tx = await gmct.connect(buyer).approve(market.address, gross);
  console.log("approve tx:", tx.hash);
  await tx.wait();

  tx = await gmct.connect(market).settleTrade(buyer.address, seller.address, gross);
  console.log("settleTrade tx:", tx.hash);
  await tx.wait();

  console.log("Done.");
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
