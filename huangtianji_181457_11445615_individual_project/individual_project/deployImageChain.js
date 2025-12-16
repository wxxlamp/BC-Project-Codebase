const { ethers } = require("hardhat");

/**
 * Deploy IMGToken + ImageRegistry
 * - Deploy IMGToken with given name/symbol, grant roles to deployer
 * - Mint an initial supply to deployer (adjust as needed)
 * - Deploy ImageRegistry with platform wallet + fee bps
 * - Grant PLATFORM_ROLE to platform wallet
 */
async function main() {
  const signers = await ethers.getSigners();
  const deployer = signers[0];
  const platformWalletFallback = signers[1] ? signers[1].address : deployer.address;
  console.log("Deployer:", deployer.address);

  // ---- configurable parameters ----
  const TOKEN_NAME = "ImageChain Token";
  const TOKEN_SYMBOL = "IMG";
  const INITIAL_SUPPLY = ethers.parseEther("20000000"); // 20,000,000 IMG

  const PLATFORM_WALLET = process.env.PLATFORM_WALLET || platformWalletFallback;
  const PLATFORM_FEE_BPS = 500; // 5% fee; change as needed (max 10000)
  const TOKENS_PER_ETH = ethers.parseEther("100000"); // IMGSale rate: 100,000 IMG per 1 ETH
  const SALE_LIQUIDITY = ethers.parseEther("10000000"); // fund sale with 10,000,000 IMG
  // ---------------------------------

  // Deploy IMGToken
  const ImgToken = await ethers.getContractFactory("IMGToken");
  const imgToken = await ImgToken.deploy(TOKEN_NAME, TOKEN_SYMBOL, deployer.address);
  await imgToken.waitForDeployment();
  console.log("IMGToken deployed at:", await imgToken.getAddress());

  // Mint initial supply to deployer (demo)
  const mintTx = await imgToken.mint(deployer.address, INITIAL_SUPPLY);
  await mintTx.wait();
  console.log("Minted", ethers.formatEther(INITIAL_SUPPLY), TOKEN_SYMBOL, "to", deployer.address);

  // Deploy ImageRegistry
  const ImageRegistry = await ethers.getContractFactory("ImageRegistry");
  const registry = await ImageRegistry.deploy(await imgToken.getAddress(), PLATFORM_WALLET, PLATFORM_FEE_BPS);
  await registry.waitForDeployment();
  console.log("ImageRegistry deployed at:", await registry.getAddress());

  // Grant platform role to platform wallet
  const PLATFORM_ROLE = await registry.PLATFORM_ROLE();
  const grantTx = await registry.grantRole(PLATFORM_ROLE, PLATFORM_WALLET);
  await grantTx.wait();
  console.log("Granted PLATFORM_ROLE to:", PLATFORM_WALLET);

  // Deploy IMGSale (ETH -> IMG) and fund it with IMG liquidity
  const IMGSale = await ethers.getContractFactory("IMGSale");
  const sale = await IMGSale.deploy(await imgToken.getAddress(), TOKENS_PER_ETH);
  await sale.waitForDeployment();
  console.log("IMGSale deployed at:", await sale.getAddress());

  // Fund sale contract with IMG
  const fundTx = await imgToken.transfer(await sale.getAddress(), SALE_LIQUIDITY);
  await fundTx.wait();
  console.log("Funded IMGSale with", ethers.formatEther(SALE_LIQUIDITY), TOKEN_SYMBOL);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
