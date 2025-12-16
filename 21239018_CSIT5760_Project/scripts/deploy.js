const hre = require("hardhat");
const dotenv = require("dotenv");
dotenv.config();

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying TieredMembershipToken with deployer:", deployer.address);
  
  const tierNames = ["Bronze", "Silver", "Gold"];
  const tierMinBalances = [100n, 500n, 1000n];
  const tokenPrice = ethers.parseEther("0.01");  // 0.01 ETH per token
  const maxSupply = 20000n;
  
  const adminAddress = deployer.address; 
  const minterWallet = new ethers.Wallet(process.env.PRIVATE_KEY_2, hre.ethers.provider);
  const minterAddress = minterWallet.address;          

  console.log("\nDeployment Parameters:");
  console.log("Tier Names:", tierNames.join(", "));
  console.log("Tier Min Balances:", tierMinBalances.toString());
  console.log("Token Price:", ethers.formatEther(tokenPrice), "ETH");
  console.log("Max Supply:", maxSupply.toString());
  console.log("Admin Address:", adminAddress);
  console.log("Minter Address:", minterAddress);
  console.log("");

  const TieredMembershipToken = await hre.ethers.getContractFactory("TieredMembershipToken");
  const contract = await TieredMembershipToken.deploy(
    tierNames,
    tierMinBalances,
    tokenPrice,
    maxSupply,
    adminAddress,    
    minterAddress   
  );

  await contract.waitForDeployment();
  const contractAddress = await contract.getAddress();
  
  console.log("\nDeployment Successful!");
  console.log("Contract Address:", contractAddress);
  console.log("Transaction:", contract.deploymentTransaction().hash);
  console.log("Deployer:", deployer.address);
  console.log("Admin:", adminAddress);
  console.log("Minter:", minterAddress);
  console.log("\nSepolia Etherscan: https://sepolia.etherscan.io/address/" + contractAddress);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
