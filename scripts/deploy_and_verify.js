
const { ethers, run } = require("hardhat");
const fs = require("fs");

async function main() {
    const [deployer] = await ethers.getSigners();
    console.log("🚀 Deploying contracts with account:", deployer.address);
    const balance = await ethers.provider.getBalance(deployer.address);
    console.log("💰 Account balance:", ethers.formatEther(balance), "SepETH\n");

    // === 1️⃣ Deploy ScholarshipToken ===
    console.log("📦 Deploying ScholarshipToken...");

    const name = "Scholarship Token";
    const symbol = "SCH";
    const cap = ethers.parseUnits("1000000000", 18); // 1 billion SCH

    const Token = await ethers.getContractFactory("ScholarshipToken");
    const token = await Token.deploy(name, symbol, cap);
    await token.waitForDeployment();

    const tokenAddr = token.target;
    console.log("✅ ScholarshipToken deployed to:", tokenAddr, "\n");

    console.log("🎉 All contracts deployed successfully!");
    console.log("⏳ Waiting 60 seconds before verification...");
    await new Promise((r) => setTimeout(r, 60000));

    console.log("\n🔍 Starting Etherscan verification...\n");

    async function verifyContract(name, address, args) {
        try {
            await run("verify:verify", { address, constructorArguments: args });
            console.log(`✅ ${name} verified!`);
        } catch (e) {
            console.log(`⚠️ ${name} verify skipped:`, e.message);
        }
    }

    // === Verify ===
    await verifyContract("ScholarshipToken", tokenAddr, [name, symbol, cap]);

    // === Write output to file ===
    const output = `
=== Decentralized Scholarship Fund (Sepolia) ===

ScholarshipToken:  https://sepolia.etherscan.io/address/${tokenAddr}#code

--------------------------------------------
Deployer: ${deployer.address}
Network: Sepolia
Generated at: ${new Date().toLocaleString()}
--------------------------------------------
`;

    fs.writeFileSync("etherscan_urls_scholarship.txt", output.trim() + "\n", "utf-8");
    console.log("📝 Saved etherscan_urls_scholarship.txt\n");
    console.log(output);
}

// === Run ===
main().catch((err) => {
    console.error(err);
    process.exitCode = 1;
});
