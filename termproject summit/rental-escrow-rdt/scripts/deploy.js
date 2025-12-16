const hre = require("hardhat");
const { ethers } = hre;

async function main() {
  const [admin] = await ethers.getSigners();

  console.log("Deploying from:", admin.address);

  const Token = await ethers.getContractFactory("RentalDepositToken");
  const token = await Token.deploy("RentalDepositToken", "RDT", admin.address);
  await token.waitForDeployment();

  console.log("Token deployed at:", token.target);

  const Escrow = await ethers.getContractFactory("RentalEscrow");
  const escrow = await Escrow.deploy(admin.address);
  await escrow.waitForDeployment();

  console.log("Escrow deployed at:", escrow.target);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
