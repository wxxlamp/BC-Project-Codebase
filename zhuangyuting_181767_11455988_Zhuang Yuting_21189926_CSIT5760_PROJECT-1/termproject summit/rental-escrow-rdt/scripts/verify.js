// scripts/verify.js
const hre = require("hardhat");
require("dotenv").config();
const fs = require("fs");

async function main() {
  const deployed = JSON.parse(fs.readFileSync("deployed-addresses.json", "utf8"));
  const tokenAddress = deployed.RentalDepositToken;
  const escrowAddress = deployed.RentalEscrow;
  const adminAddr = deployed.deployer;

  console.log("Verifying token at", tokenAddress);
  await hre.run("verify:verify", {
    address: tokenAddress,
    constructorArguments: ["RentalDepositToken", "RDT", adminAddr],
  });
  console.log("Token verified");

  console.log("Verifying escrow at", escrowAddress);
  await hre.run("verify:verify", {
    address: escrowAddress,
    constructorArguments: [adminAddr],
  });
  console.log("Escrow verified");
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
