const hre = require("hardhat");

async function main() {
  console.log("Starting deployment process on Sepolia...\n");
  
  const [deployer] = await ethers.getSigners();
  console.log("Deployer address:", deployer.address);
  

  const balance = await deployer.provider.getBalance(deployer.address);
  console.log("Deployer balance:", ethers.formatEther(balance), "ETH\n");

  if (balance < ethers.parseEther("0.01")) {
    console.warn("Warning: Low Sepolia ETH balance. You might need more for gas.");
    console.log("Get free Sepolia ETH from: https://sepoliafaucet.com\n");
  }

 
  console.log("Step 1: Deploying MockToken (MRMB)...");
  const MockToken = await hre.ethers.getContractFactory("MockToken");
  const token = await MockToken.deploy();
  await token.waitForDeployment();
  const tokenAddress = await token.getAddress();
  console.log("MockToken deployed to:", tokenAddress);
  console.log("Token name:", await token.name());
  console.log("Token symbol:", await token.symbol());
  console.log("Total supply:", ethers.formatUnits(await token.totalSupply(), 18), "MRMB\n");

  
  console.log("Step 2: Deploying ToolRentalPlatform...");
  const ToolRentalPlatform = await hre.ethers.getContractFactory("ToolRentalPlatform");
  const platform = await ToolRentalPlatform.deploy(tokenAddress);
  await platform.waitForDeployment();
  const platformAddress = await platform.getAddress();
  console.log("ToolRentalPlatform deployed to:", platformAddress);
  
  console.log("\nStep 3: Verifying contract interactions...");
  const rentalTokenAddress = await platform.rentalToken();
  console.log("Platform's rentalToken set to:", rentalTokenAddress);
  
  if (rentalTokenAddress.toLowerCase() === tokenAddress.toLowerCase()) {
    console.log("Token address correctly linked!");
  } else {
    console.error("Token address mismatch!");
  }

  console.log("\n====== DEPLOYMENT COMPLETE ======");
  console.log("======================================");
  console.log("Contract Addresses:");
  console.log("   MockToken (MRMB):      ", tokenAddress);
  console.log("   ToolRentalPlatform:    ", platformAddress);
  console.log("\n Next Steps:");
  console.log("   1. Test the deployment with:");
  console.log("      npx hardhat test --network sepolia");
  console.log("   2. Verify contracts on Etherscan:");
  console.log("      npx hardhat verify --network sepolia", tokenAddress);
  console.log("      npx hardhat verify --network sepolia", platformAddress, tokenAddress);
  console.log("   3. Interact with contracts:");
  console.log("      - Users need to approve platform to spend tokens");
  console.log("        await token.approve(platformAddress, amount)");
  console.log("      - Register tools: await platform.registerTool(...)");
  console.log("\n Example commands to copy:");
  console.log(`   // Approve platform to spend 1000 tokens`);
  console.log(`   await token.approve("${platformAddress}", ethers.parseUnits("1000", 18));`);
  console.log(`   `);
  console.log(`   // Register a tool`);
  console.log(`   await platform.registerTool("Drill - Brand new", ethers.parseUnits("100", 18), ethers.parseUnits("10", 18));`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});