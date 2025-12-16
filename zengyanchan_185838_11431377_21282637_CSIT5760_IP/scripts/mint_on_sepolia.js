// scripts/mint_on_sepolia.js
const { ethers } = require("hardhat");

async function main() {
    const contractAddress = "0x3B0aF1c5A740644E3420279b5c1FC38e1832F070";

    const [owner] = await ethers.getSigners();
    console.log("Using signer:", owner.address);

    const Token = await ethers.getContractFactory("ScholarshipToken");
    const token = Token.attach(contractAddress);

    let tx = await token.grantOfficer(owner.address);
    await tx.wait();
    console.log("grantOfficer tx:", tx.hash);

    const amount = ethers.parseUnits("10", 18);
    tx = await token.mintScholarship(owner.address, amount, "Test mint");
    await tx.wait();
    console.log("mintScholarship tx:", tx.hash);
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
