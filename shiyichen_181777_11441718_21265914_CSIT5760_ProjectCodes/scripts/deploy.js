// scripts/deploy_edunft.js
// npx hardhat run scripts/deploy_edunft.js --network sepolia

const hre = require("hardhat");

async function main() {
  // ================================
  // 1. Config: default royalty bps
  // ================================
  // 500 = 5%, 1000 = 10%, etc.
  const defaultRoyaltyBps = 500;

  console.log("Deploying EduNFT with defaultRoyaltyBps =", defaultRoyaltyBps);

  // Get deployer (first signer)
  const [deployer] = await hre.ethers.getSigners();

  console.log("Deployer address:", deployer.address);
  const balance = await deployer.getBalance();
  console.log("Deployer balance:", hre.ethers.formatEther(balance), "ETH");

  // ================================
  // 2. Deploy contract
  // ================================
  const EduNFT = await hre.ethers.getContractFactory("EduNFT");
  const edunft = await EduNFT.deploy(defaultRoyaltyBps);

  console.log(" Waiting for deployment...");
  await edunft.deployed();

  console.log(" EduNFT deployed to:", edunft.address);
  console.log(" Network:", hre.network.name);
  console.log(" Constructor args: defaultRoyaltyBps =", defaultRoyaltyBps);

  // ================================
  // 3. Etherscan verify hint
  // ================================
  console.log("\nTo verify on Etherscan (after a few minutes):");
  console.log(
    `npx hardhat verify --network ${hre.network.name} ${edunft.address} ${defaultRoyaltyBps}`
  );
}

// Standard Hardhat pattern
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(" Deployment failed:", error);
    process.exit(1);
  });
