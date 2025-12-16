const hre = require("hardhat");

async function main() {
  console.log("Starting deployment...");

  // Get the deployer account
  const [deployer] = await hre.ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);

  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", hre.ethers.formatEther(balance), "ETH");

  // Set deployment parameters
  const CREDENTIAL_ISSUANCE_FEE = hre.ethers.parseEther("0.01"); // 0.01 ETH
  const VERIFICATION_FEE = hre.ethers.parseEther("0.001"); // 0.001 ETH

  console.log("\nDeployment Parameters:");
  console.log("- Credential Issuance Fee:", hre.ethers.formatEther(CREDENTIAL_ISSUANCE_FEE), "ETH");
  console.log("- Verification Fee:", hre.ethers.formatEther(VERIFICATION_FEE), "ETH");

  // Deploy the contract
  console.log("\nDeploying AcademicCredentialToken...");
  const AcademicCredentialToken = await hre.ethers.getContractFactory("AcademicCredentialToken");
  const token = await AcademicCredentialToken.deploy(
    CREDENTIAL_ISSUANCE_FEE,
    VERIFICATION_FEE
  );

  await token.waitForDeployment();
  const tokenAddress = await token.getAddress();

  console.log("\n AcademicCredentialToken deployed successfully!");
  console.log("Contract address:", tokenAddress);

  // Verify deployment
  console.log("\nVerifying deployment...");
  const name = await token.name();
  const symbol = await token.symbol();
  const totalSupply = await token.totalSupply();
  const issuanceFee = await token.credentialIssuanceFee();
  const verificationFee = await token.verificationFee();

  console.log("- Token Name:", name);
  console.log("- Token Symbol:", symbol);
  console.log("- Total Supply:", hre.ethers.formatEther(totalSupply), "ACT");
  console.log("- Issuance Fee:", hre.ethers.formatEther(issuanceFee), "ETH");
  console.log("- Verification Fee:", hre.ethers.formatEther(verificationFee), "ETH");

  // Check roles
  const ADMIN_ROLE = await token.ADMIN_ROLE();
  const MINTER_ROLE = await token.MINTER_ROLE();
  const hasAdminRole = await token.hasRole(ADMIN_ROLE, deployer.address);
  const hasMinterRole = await token.hasRole(MINTER_ROLE, deployer.address);

  console.log("\nRole Verification:");
  console.log("- Deployer has ADMIN_ROLE:", hasAdminRole);
  console.log("- Deployer has MINTER_ROLE:", hasMinterRole);

  // Save deployment info
  const deploymentInfo = {
    network: hre.network.name,
    contractAddress: tokenAddress,
    deployer: deployer.address,
    deploymentTime: new Date().toISOString(),
    parameters: {
      credentialIssuanceFee: hre.ethers.formatEther(CREDENTIAL_ISSUANCE_FEE),
      verificationFee: hre.ethers.formatEther(VERIFICATION_FEE)
    },
    tokenInfo: {
      name: name,
      symbol: symbol,
      totalSupply: hre.ethers.formatEther(totalSupply)
    }
  };

  console.log("\n Deployment Summary:");
  console.log(JSON.stringify(deploymentInfo, null, 2));

  // Etherscan verification (only on testnets/mainnet)
  if (hre.network.name !== "hardhat" && hre.network.name !== "localhost") {
    console.log("\n Waiting for block confirmations before verification...");
    // Wait for 6 block confirmations
    const deployTx = token.deploymentTransaction();
    if (deployTx) {
      await deployTx.wait(6);
    }

    console.log("\n Verifying contract on Etherscan...");
    try {
      await hre.run("verify:verify", {
        address: tokenAddress,
        constructorArguments: [
          CREDENTIAL_ISSUANCE_FEE,
          VERIFICATION_FEE
        ],
      });
      console.log(" Contract verified on Etherscan!");
    } catch (error) {
      if (error.message.includes("Already Verified")) {
        console.log(" Contract is already verified on Etherscan");
      } else {
        console.error("Verification failed:", error.message);
        console.log("\nManual verification command:");
        console.log(`npx hardhat verify --network ${hre.network.name} ${tokenAddress} "${CREDENTIAL_ISSUANCE_FEE}" "${VERIFICATION_FEE}"`);
      }
    }
  }

  // Instructions for next steps
  console.log("\n Next Steps:");
  console.log("1. Register educational institutions using registerInstitution()");
  console.log("2. Institutions can issue credentials using issueCredential()");
  console.log("3. Students will automatically receive 100 ACT tokens per credential");
  console.log("4. Anyone can verify credentials using verifyCredential()");
  console.log("\n To interact with the contract:");
  console.log(`   const token = await ethers.getContractAt("AcademicCredentialToken", "${tokenAddress}");`);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
