const { ethers } = require("hardhat");

async function main() {
    console.log("Deploying DigitalRightsManager contract...");

    // Get the contract factory
    const DigitalRightsManager = await ethers.getContractFactory("DigitalRightsManager");

    // Deployment parameters
    const registrationFee = ethers.parseEther("0.01"); // 0.01 ETH registration fee

    // Deploy the contract
    const drm = await DigitalRightsManager.deploy(registrationFee);
    await drm.waitForDeployment();

    const contractAddress = await drm.getAddress();
    console.log("DigitalRightsManager deployed to:", contractAddress);

    // Get contract owner
    const owner = await drm.owner();
    console.log("Contract owner:", owner);

    // Get registration fee
    const fee = await drm.registrationFee();
    console.log("Registration fee:", ethers.formatEther(fee), "ETH");

    // Save deployment info to file
    const fs = require("fs");
    const deploymentInfo = {
        network: network.name,
        contractAddress: contractAddress,
        owner: owner,
        registrationFee: ethers.formatEther(fee),
        deploymentTime: new Date().toISOString(),
        deployer: (await ethers.getSigners())[0].address
    };

    fs.writeFileSync(
        `deployment-${network.name}.json`,
        JSON.stringify(deploymentInfo, null, 2)
    );

    console.log("Deployment info saved to file.");

    // Verify contract on Etherscan
    if (network.name !== "hardhat" && network.name !== "localhost") {
        console.log("Waiting for block confirmations...");
        await drm.deploymentTransaction().wait(6);

        console.log("Verifying contract on Etherscan...");
        try {
            await hre.run("verify:verify", {
                address: contractAddress,
                constructorArguments: [registrationFee],
            });
            console.log("Contract verified on Etherscan!");
        } catch (error) {
            console.log("Verification failed:", error.message);
        }
    }
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });