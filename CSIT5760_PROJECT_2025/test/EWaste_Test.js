const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("EWasteRecyclingCredit", function () {
    let ewasteContract;
    let admin, recycler1, manufacturer1, consumer1;
    const MINT_KG = 200n;
    const BUY_AMOUNT = 50n;
    const PER_CREDIT_PRICE = ethers.parseUnits("0.001", "ether");
    const PROOF_HASH = ethers.hexlify(ethers.randomBytes(32));

    beforeEach(async function () {
        [admin, recycler1, manufacturer1, consumer1] = await ethers.getSigners();
        const EWasteFactory = await ethers.getContractFactory("EWasteRecyclingCredit");
        ewasteContract = await EWasteFactory.deploy();
        await ewasteContract.waitForDeployment();
    });

    // Test 1: Initialization (Passed)
    it("should initialize with correct params", async function () {
        expect(await ewasteContract.name()).to.equal("E-Waste Recycling Credit");
        expect(await ewasteContract.symbol()).to.equal("EWC");
        
        const defaultAdminRole = await ewasteContract.DEFAULT_ADMIN_ROLE();
        expect(await ewasteContract.hasRole(defaultAdminRole, admin.address)).to.be.true;
        
        expect(await ewasteContract.perCreditPrice()).to.equal(PER_CREDIT_PRICE);
        expect(await ewasteContract.totalProcessedKg()).to.equal(0n);
        expect(await ewasteContract.totalMintedCredits()).to.equal(0n);
        expect(await ewasteContract.totalBurnedCredits()).to.equal(0n);
    });

    // [Fixed 1] Test 2: Admin can register recycler (reject non-admin)
    it("should allow admin to register recycler (reject non-admin)", async function () {
        const recyclerRole = await ewasteContract.RECYCLER_ROLE();
        const defaultAdminRole = await ewasteContract.DEFAULT_ADMIN_ROLE();

        // Normal registration: Verify event
        const tx = await ewasteContract.registerRecycler(recycler1.address);
        const receipt = await tx.wait();
        const event = receipt.logs.find(log => log.fragment.name === "RecyclerRegistered");
        expect(event.args.recycler).to.equal(recycler1.address);
        expect(await ewasteContract.hasRole(recyclerRole, recycler1.address)).to.be.true;

        // Exception 1: Duplicate registration (string error, normal match)
        await expect(ewasteContract.registerRecycler(recycler1.address))
            .to.be.revertedWith("Error: Already a registered recycler");

        // Exception 2: Non-admin registration (core fix: match OpenZeppelin 5.x custom error)
        await expect(
            ewasteContract.connect(manufacturer1).registerRecycler(recycler1.address)
        ).to.be.revertedWithCustomError(
            ewasteContract, // Contract instance
            "AccessControlUnauthorizedAccount" // Custom error name (fixed for OpenZeppelin 5.x)
        ).withArgs(
            manufacturer1.address, // First param: Unauthorized account
            defaultAdminRole // Second param: Missing role
        );
    });

    // [Fixed 2] Test 3: Recycler can mint credits (reject duplicate proof)
    it("should allow recycler to mint credits (reject duplicate proof)", async function () {
        const recyclerRole = await ewasteContract.RECYCLER_ROLE();
        // First register recycler
        await ewasteContract.registerRecycler(recycler1.address);

        const initialRecyclerBal = await ewasteContract.balanceOf(recycler1.address);

        // Normal minting: Verify event and state
        const tx = await ewasteContract.connect(recycler1).mintCredits(MINT_KG, PROOF_HASH);
        const receipt = await tx.wait();
        const event = receipt.logs.find(log => log.fragment.name === "CreditsMinted");
        expect(event.args.recycler).to.equal(recycler1.address);
        expect(event.args.kgProcessed).to.equal(MINT_KG);
        expect(event.args.proofHash).to.equal(PROOF_HASH);

        expect(await ewasteContract.balanceOf(recycler1.address)).to.equal(initialRecyclerBal + MINT_KG);
        expect(await ewasteContract.totalProcessedKg()).to.equal(MINT_KG);
        expect(await ewasteContract.totalMintedCredits()).to.equal(MINT_KG);
        expect(await ewasteContract.usedProofHashes(recycler1.address, PROOF_HASH)).to.be.true;

        // Exception 1: Duplicate proof (string error, normal match)
        await expect(
            ewasteContract.connect(recycler1).mintCredits(MINT_KG, PROOF_HASH)
        ).to.be.revertedWith("Error: Proof hash already used");

        // Exception 2: Non-recycler minting (core fix: match custom error)
        await expect(
            ewasteContract.connect(consumer1).mintCredits(MINT_KG, PROOF_HASH)
        ).to.be.revertedWithCustomError(
            ewasteContract,
            "AccessControlUnauthorizedAccount"
        ).withArgs(
            consumer1.address, // Unauthorized account (consumer)
            recyclerRole // Missing role (recycler role)
        );
    });

    // Test 4: Users can buy credits (with excess ETH refund) (Passed)
    it("should allow users to buy credits (with excess ETH refund)", async function () {
        const requiredETH = PER_CREDIT_PRICE * BUY_AMOUNT;
        const excessETH = ethers.parseUnits("0.02", "ether");
        const totalSentETH = requiredETH + excessETH;

        // Scenario 1: Exact payment
        const initialConsumerETH1 = await ethers.provider.getBalance(consumer1.address);
        const initialContractETH1 = await ethers.provider.getBalance(await ewasteContract.getAddress());

        const tx1 = await ewasteContract.connect(consumer1).buyCredits(BUY_AMOUNT, { value: requiredETH });
        const receipt1 = await tx1.wait();
        const gasUsed1 = receipt1.gasUsed * receipt1.gasPrice;

        const finalContractETH1 = await ethers.provider.getBalance(await ewasteContract.getAddress());
        const finalConsumerETH1 = await ethers.provider.getBalance(consumer1.address);
        expect(finalContractETH1 - initialContractETH1).to.equal(requiredETH);
        expect(initialConsumerETH1 - finalConsumerETH1).to.be.closeTo(
            requiredETH + gasUsed1,
            ethers.parseUnits("0.0001", "ether")
        );
        expect(await ewasteContract.balanceOf(consumer1.address)).to.equal(BUY_AMOUNT);

        // Scenario 2: Overpayment with refund
        const initialConsumerETH2 = await ethers.provider.getBalance(consumer1.address);
        const initialContractETH2 = await ethers.provider.getBalance(await ewasteContract.getAddress());

        const tx2 = await ewasteContract.connect(consumer1).buyCredits(BUY_AMOUNT, { value: totalSentETH });
        const receipt2 = await tx2.wait();
        const gasUsed2 = receipt2.gasUsed * receipt2.gasPrice;

        const finalContractETH2 = await ethers.provider.getBalance(await ewasteContract.getAddress());
        const finalConsumerETH2 = await ethers.provider.getBalance(consumer1.address);
        expect(finalContractETH2 - initialContractETH2).to.equal(requiredETH);
        expect(initialConsumerETH2 - finalConsumerETH2).to.be.closeTo(
            totalSentETH + gasUsed2 - excessETH,
            ethers.parseUnits("0.0001", "ether")
        );
        expect(await ewasteContract.balanceOf(consumer1.address)).to.equal(BUY_AMOUNT * 2n);

        // Exception: Insufficient ETH
        await expect(
            ewasteContract.connect(consumer1).buyCredits(BUY_AMOUNT, { value: requiredETH - 1n })
        ).to.be.revertedWith("Error: Insufficient ETH sent");
    });

    // Test 5: Users can redeem credits (burn tokens) (Passed)
    it("should allow users to redeem credits (burn tokens)", async function () {
        const requiredETH = PER_CREDIT_PRICE * BUY_AMOUNT;
        await ewasteContract.connect(consumer1).buyCredits(BUY_AMOUNT, { value: requiredETH });
        
        const redeemAmount = 30n;
        const initialBurned = await ewasteContract.totalBurnedCredits();
        const initialConsumerBal = await ewasteContract.balanceOf(consumer1.address);

        const tx = await ewasteContract.connect(consumer1).redeemCredits(redeemAmount);
        const receipt = await tx.wait();
        const event = receipt.logs.find(log => log.fragment.name === "CreditsRedeemed");
        expect(event.args.user).to.equal(consumer1.address);
        expect(event.args.amount).to.equal(redeemAmount);

        expect(await ewasteContract.balanceOf(consumer1.address)).to.equal(initialConsumerBal - redeemAmount);
        expect(await ewasteContract.totalBurnedCredits()).to.equal(initialBurned + redeemAmount);

        // Exception: Insufficient balance
        await expect(
            ewasteContract.connect(consumer1).redeemCredits(BUY_AMOUNT)
        ).to.be.revertedWith("Error: Insufficient balance");
    });

    // Test 6: Should return correct market summary (Passed)
    it("should return correct market summary", async function () {
        const recyclerRole = await ewasteContract.RECYCLER_ROLE();
        await ewasteContract.registerRecycler(recycler1.address);
        await ewasteContract.connect(recycler1).mintCredits(MINT_KG, PROOF_HASH);
        await ewasteContract.connect(manufacturer1).buyCredits(BUY_AMOUNT, { value: PER_CREDIT_PRICE * BUY_AMOUNT });
        await ewasteContract.connect(manufacturer1).redeemCredits(20n);

        const summary = await ewasteContract.getMarketSummary();
        expect(summary.price).to.equal(PER_CREDIT_PRICE);
        expect(summary.totalProcessed).to.equal(MINT_KG);
        expect(summary.totalMinted).to.equal(MINT_KG + BUY_AMOUNT);
        expect(summary.totalBurned).to.equal(20n);
        expect(summary.circulating).to.equal(MINT_KG + BUY_AMOUNT - 20n);
    });

    // Test 7: Should reject direct ETH transfer (Passed)
    it("should reject direct ETH transfer", async function () {
        await expect(
            consumer1.sendTransaction({
                to: await ewasteContract.getAddress(),
                value: ethers.parseUnits("0.1", "ether")
            })
        ).to.be.revertedWith("Error: Do not send ETH directly. Use buyCredits() instead.");
    });
});