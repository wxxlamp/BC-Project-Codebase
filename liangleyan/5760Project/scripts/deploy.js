const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  console.log("Deployer:", deployer.address);

  const GMCT = await hre.ethers.getContractFactory("GMCT");

  // constructor params
  const name = "Game Marketplace Credit Token";
  const symbol = "GMCT";
  const admin = deployer.address;
  const initialFeeBps = 250; // 2.5%
  const feeRecipient = deployer.address;

  const gmct = await GMCT.deploy(
    name,
    symbol,
    admin,
    initialFeeBps,
    feeRecipient
  );
  await gmct.waitForDeployment();

  console.log("GMCT deployed to:", await gmct.getAddress());
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
