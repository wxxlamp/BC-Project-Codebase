// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {AcademicPeerReview} from "../src/AcademicPeerReview.sol";

/**
 * @title Deploy Script for Academic Peer Review System
 * @dev Deployment script that validates environment, checks balances, and deploys the contract
 * @notice This script handles deployment to any network configured in foundry.toml
 * 
 * Usage:
 *   forge script script/Deploy.s.sol --rpc-url $RPC_URL --broadcast --verify
 * 
 * Requirements:
 *   - RPC_URL environment variable must be set
 *   - PRIVATE_KEY environment variable must be set
 *   - Deployer must have at least 0.01 ETH for gas costs
 * 
 * The script will:
 *   1. Validate environment variables
 *   2. Check deployer balance
 *   3. Deploy AcademicPeerReview contract
 *   4. Log deployment details
 *   5. Validate deployment success
 *   6. Save artifacts to broadcast/ directory (automatic)
 */
contract Deploy is Script {
    // Minimum balance required for deployment (0.01 ETH)
    uint256 constant MIN_BALANCE = 0.01 ether;

    /**
     * @dev Main deployment function
     * @notice Validates environment, checks deployer balance, deploys contract, and logs details
     */
    function run() external returns (AcademicPeerReview) {
        // Validate environment variables
        validateEnvironment();

        // Get deployer address from private key
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("=== Academic Peer Review System Deployment ===");
        console2.log("Deployer address:", deployer);

        // Check deployer balance
        checkBalance(deployer);

        // Record gas before deployment
        uint256 gasStart = gasleft();

        // Start broadcasting transactions
        vm.startBroadcast(deployerPrivateKey);

        // Deploy the AcademicPeerReview contract
        AcademicPeerReview academicPeerReview = new AcademicPeerReview();

        // Stop broadcasting
        vm.stopBroadcast();

        // Calculate gas used (approximate)
        uint256 gasUsed = gasStart - gasleft();

        // Log deployment details
        logDeploymentDetails(address(academicPeerReview), deployer, gasUsed);

        // Validate deployment
        validateDeployment(academicPeerReview, deployer);

        console2.log("=== Deployment Complete ===");

        return academicPeerReview;
    }

    /**
     * @dev Validates that all required environment variables are set
     * @notice Checks for RPC_URL and PRIVATE_KEY
     */
    function validateEnvironment() internal view {
        // Check RPC_URL is set
        string memory rpcUrl = vm.envString("RPC_URL");
        require(bytes(rpcUrl).length > 0, "RPC_URL not set in .env file");

        // Check PRIVATE_KEY is set
        string memory privateKeyStr = vm.envString("PRIVATE_KEY");
        require(bytes(privateKeyStr).length > 0, "PRIVATE_KEY not set in .env file");

        console2.log("Environment validation: PASSED");
        console2.log("RPC URL configured:", rpcUrl);
    }

    /**
     * @dev Checks if deployer has sufficient balance for deployment
     * @param deployer The address that will deploy the contract
     * @notice Requires at least MIN_BALANCE (0.01 ETH) for gas costs
     */
    function checkBalance(address deployer) internal view {
        uint256 balance = deployer.balance;
        console2.log("Deployer balance:", balance);

        require(balance >= MIN_BALANCE, "Insufficient balance for deployment. Need at least 0.01 ETH");

        console2.log("Balance check: PASSED");
    }

    /**
     * @dev Logs comprehensive deployment details
     * @param contractAddress The deployed contract address
     * @param deployer The deployer address
     * @param gasUsed Approximate gas used for deployment
     */
    function logDeploymentDetails(address contractAddress, address deployer, uint256 gasUsed)
        internal
        view
    {
        console2.log("\n=== Deployment Details ===");
        console2.log("Contract Address:", contractAddress);
        console2.log("Deployer Address:", deployer);
        console2.log("Approximate Gas Used:", gasUsed);
        console2.log("Chain ID:", block.chainid);
        console2.log("Block Number:", block.number);
        console2.log("Block Timestamp:", block.timestamp);
    }

    /**
     * @dev Validates that the contract was deployed successfully
     * @param academicPeerReview The deployed contract instance
     * @param deployer The expected chair address
     * @notice Verifies contract is accessible and chair is set correctly
     */
    function validateDeployment(AcademicPeerReview academicPeerReview, address deployer)
        internal
        view
    {
        console2.log("\n=== Post-Deployment Validation ===");

        // Verify contract address is not zero
        require(address(academicPeerReview) != address(0), "Contract deployment failed");
        console2.log("Contract address validation: PASSED");

        // Verify chair is set to deployer
        address chair = academicPeerReview.chair();
        require(chair == deployer, "Chair not set correctly");
        console2.log("Chair address:", chair);
        console2.log("Chair validation: PASSED");

        // Verify initial counters are zero
        uint256 paperCounter = academicPeerReview.paperCounter();
        uint256 reviewCounter = academicPeerReview.reviewCounter();
        require(paperCounter == 0, "Paper counter should be 0");
        require(reviewCounter == 0, "Review counter should be 0");
        console2.log("Paper counter:", paperCounter);
        console2.log("Review counter:", reviewCounter);
        console2.log("Counter validation: PASSED");

        // Verify deployer is registered as reviewer
        bool isReviewerRegistered = academicPeerReview.isReviewer(deployer);
        require(isReviewerRegistered, "Deployer should be registered as reviewer");
        console2.log("Deployer registered as reviewer: PASSED");

        console2.log("\nAll validations: PASSED");
    }
}
