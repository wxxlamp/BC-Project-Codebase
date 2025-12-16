const { expect } = require("chai");
const { ethers } = require("hardhat"); 

describe("DeSciMilestoneFunding", function () {
    let FundingContract;
    let funding;
    let admin;
    let researcher;
    let funder;
    let funder2;

    const milestoneAmounts = [ethers.parseEther("0.1"), ethers.parseEther("0.2")]; // BigInt Array
    const milestoneDescriptions = ["Milestone 1: Review", "Milestone 2: Prototype"];
    const totalBudget = milestoneAmounts[0] + milestoneAmounts[1]; 
    
    // Hardhat v6 / Ethers v6 兼容部署
    beforeEach(async function () {
        [admin, researcher, funder, funder2] = await ethers.getSigners();
        FundingContract = await ethers.getContractFactory("DeSciMilestoneFunding");
        
        funding = await FundingContract.deploy(); 
    });

    // TC1: Should create a project and set initial status to Pending (PASS)
    it("TC1: Should create a project and set initial status to Pending", async function () {
        await funding.connect(researcher).createProject("Test Project", milestoneAmounts, milestoneDescriptions);
        const summary = await funding.getProjectSummary(0);
        expect(summary.researcher).to.equal(researcher.address);
        expect(summary.status).to.equal(0); 
    });

    // TC2: Should allow funding and update totalFunded and status (FAILING - FIX HERE)
    it("TC2: Should allow funding and update totalFunded and status", async function () {
        await funding.connect(researcher).createProject("Test Project", milestoneAmounts, milestoneDescriptions);

        // --- 修复点：使用 funding.getAddress() 来确保地址已解析 ---
        const contractAddress = await funding.getAddress();
        const contractBalanceBefore = await ethers.provider.getBalance(contractAddress); // 使用解析后的地址
        // -----------------------------------------------------------

        // 资助 0.15 ETH
        await funding.connect(funder).fundProject(0, { value: ethers.parseEther("0.15") });
        // 资助 0.15 ETH
        await funding.connect(funder2).fundProject(0, { value: ethers.parseEther("0.15") });
        
        const summary = await funding.getProjectSummary(0);

        // --- 修复点：再次使用 funding.getAddress() ---
        const contractBalanceAfter = await ethers.provider.getBalance(contractAddress); 
        // ---------------------------------------------

        // 检查 totalFunded (合约内部状态)
        expect(summary.totalFunded).to.equal(totalBudget); 
        expect(summary.status).to.equal(1); // 1 = Funded
        
        // 检查合约的实际 ETH 余额是否正确增加
        expect(contractBalanceAfter).to.equal(contractBalanceBefore + totalBudget);
    });

    // TC3/TC5: Should block non-researcher/non-admin from key functions (Access Control) (PASS)
    it("TC3/TC5: Should block non-researcher/non-admin from key functions (Access Control)", async function () {
        await funding.connect(researcher).createProject("Test Project", milestoneAmounts, milestoneDescriptions);
        await expect(
            funding.connect(funder).submitMilestone(0, 0, "QmHash")
        ).to.be.revertedWith("Only the project researcher can submit milestones.");
        await expect(
            funding.connect(funder).verifyMilestone(0, 0)
        ).to.be.revertedWith("Only admin can call this function.");
    });

    // TC6 & TC7: Should verify milestone, release funds, and revert on insufficient funds (PASS)
    it("TC6/TC7: Should verify milestone, release funds, and revert on insufficient funds", async function () {
        await funding.connect(researcher).createProject("Test Project", milestoneAmounts, milestoneDescriptions);
        
        // 资助不足 (只资助了 0.1 ETH)
        await funding.connect(funder).fundProject(0, { value: ethers.parseEther("0.1") }); 

        // 提交第一个里程碑 (0.1 ETH)
        await funding.connect(researcher).submitMilestone(0, 0, "QmHash1");

        const milestone1Amount = milestoneAmounts[0];
        
        // 验证第一个里程碑，释放 0.1 ETH
        await expect(
            funding.connect(admin).verifyMilestone(0, 0)
        ).to.changeEtherBalance(researcher, milestone1Amount); 

        // 检查合约中总释放资金
        let summary = await funding.getProjectSummary(0);
        expect(summary.totalReleased).to.equal(milestone1Amount);
        
        // 尝试验证第二个里程碑 (0.2 ETH) - 预期资金不足
        await funding.connect(researcher).submitMilestone(0, 1, "QmHash2");
        await expect(
            funding.connect(admin).verifyMilestone(0, 1)
        ).to.be.revertedWith("Insufficient funds to release this milestone."); 

        // 补足剩余资金 (0.2 ETH)
        await funding.connect(funder).fundProject(0, { value: ethers.parseEther("0.2") }); 
        
        // 再次验证第二个里程碑，应成功释放 0.2 ETH
        await funding.connect(admin).verifyMilestone(0, 1);
        summary = await funding.getProjectSummary(0);
        
        // 检查总释放资金 (0.1 + 0.2 = 0.3 ETH)
        expect(summary.totalReleased).to.equal(totalBudget);
        
        // 检查项目状态是否完成 (TC8)
        expect(summary.status).to.equal(3); // 3 = Completed
    });
});