const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("FreelanceMarketplace", function () {
  let contract;
  let owner, admin, client, freelancer, arbitrator1, arbitrator2;
  const initialPrice = ethers.parseEther("0.001"); // 0.001 ETH per token
  const tokenAmount = 1000n;
  const milestoneTokens = [500n, 500n];

  beforeEach(async function () {
    [owner, admin, client, freelancer, arbitrator1, arbitrator2] = await ethers.getSigners();

    const FreelanceMarketplace = await ethers.getContractFactory("FreelanceMarketplace");
    contract = await FreelanceMarketplace.deploy("Freelance Token", "FLT", admin.address, initialPrice);
    await contract.waitForDeployment();

    await contract.connect(admin).registerFreelancer(freelancer.address);
    await contract.connect(admin).registerArbitrator(arbitrator1.address);
    await contract.connect(admin).registerArbitrator(arbitrator2.address);

    await contract.connect(admin).mintTokens(2000n);
    await contract.connect(admin).transfer(client.address, 2000n);
  });

  it("should deploy with correct initial state", async function () {
    expect(await contract.name()).to.equal("Freelance Token");
    expect(await contract.symbol()).to.equal("FLT");
    expect(await contract.currentPrice()).to.equal(initialPrice);
    expect(await contract.hasRole(await contract.DEFAULT_ADMIN_ROLE(), admin.address)).to.be.true;
  });

  it("should allow admin to mint tokens", async function () {
    const initialSupply = await contract.totalSupply();
    await contract.connect(admin).mintTokens(1000n);
    expect(await contract.totalSupply()).to.equal(initialSupply + 1000n);
  });

  it("should prevent non-admin from minting tokens", async function () {
    await expect(contract.connect(client).mintTokens(1000n)).to.be.revertedWithCustomError(contract, "AccessControlUnauthorizedAccount");
  });

  it("should allow users to buy tokens", async function () {
    const buyAmount = 500n;
    const cost = buyAmount * initialPrice;
    const initialBalance = await contract.balanceOf(client.address);

    await contract.connect(client).buyTokens(buyAmount, { value: cost });
    expect(await contract.balanceOf(client.address)).to.equal(initialBalance + buyAmount);
  });

  it("should revert buyTokens if insufficient Ether", async function () {
    const buyAmount = 500n;
    const insufficientCost = (buyAmount * initialPrice) / 2n;
    await expect(contract.connect(client).buyTokens(buyAmount, { value: insufficientCost })).to.be.revertedWith("Insufficient Ether");
  });

  it("should allow client to create task", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);

    const task = await contract.tasks(0);
    expect(task.client).to.equal(client.address);
    expect(task.tokenAmount).to.equal(tokenAmount);
    expect(task.status).to.equal(0n);
    expect(await contract.balanceOf(contract.target)).to.equal(tokenAmount);
  });

  it("should allow freelancer to accept task", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);

    await contract.connect(freelancer).acceptTask(0);
    const task = await contract.tasks(0);
    expect(task.freelancer).to.equal(freelancer.address);
    expect(task.status).to.equal(1n);
  });

  it("should prevent non-freelancer from accepting task", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);

    await expect(contract.connect(client).acceptTask(0)).to.be.revertedWithCustomError(contract, "AccessControlUnauthorizedAccount");
  });

  it("should allow freelancer to submit and client to approve milestone", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await contract.connect(freelancer).submitMilestone(0, 0, "IPFS hash proof");
    await contract.connect(client).approveMilestone(0, 0);

    const task = await contract.tasks(0);
    expect(task.completedMilestones).to.equal(1n);
    expect(await contract.balanceOf(freelancer.address)).to.equal(milestoneTokens[0]);
    expect(task.escrowedRemaining).to.equal(tokenAmount - milestoneTokens[0]);
  });

  it("should complete task after all milestones approved", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await contract.connect(freelancer).submitMilestone(0, 0, "Proof 1");
    await contract.connect(client).approveMilestone(0, 0);
    await contract.connect(freelancer).submitMilestone(0, 1, "Proof 2");
    await contract.connect(client).approveMilestone(0, 1);

    const task = await contract.tasks(0);
    expect(task.status).to.equal(2n);
    expect(task.completedMilestones).to.equal(2n);
    expect(await contract.completedTasks()).to.equal(1n);
    expect(await contract.balanceOf(freelancer.address)).to.equal(tokenAmount);
  });

  it("should revert completeTask if caller is not freelancer", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await expect(contract.connect(client).completeTask(0)).to.be.revertedWith("Only freelancer");
  });

  it("should revert completeTask if task not in progress", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await contract.connect(freelancer).submitMilestone(0, 0, "Proof 1");
    await contract.connect(client).approveMilestone(0, 0);
    await contract.connect(freelancer).submitMilestone(0, 1, "Proof 2");
    await contract.connect(client).approveMilestone(0, 1);

    await expect(contract.connect(freelancer).completeTask(0)).to.be.revertedWith("Task not in progress");
  });

    it("should revert completeTask if not all prior milestones approved", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await expect(contract.connect(freelancer).completeTask(0)).to.be.revertedWith("Not all prior milestones approved");
  });

  it("should allow initiating dispute and voting", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await contract.connect(client).initiateDispute(0, "Dispute reason");
    const task = await contract.tasks(0);
    expect(task.status).to.equal(3n);
    expect(await contract.disputedTasks()).to.equal(1n);

    await contract.connect(arbitrator1).voteOnDispute(0, true); // favor client
    await contract.connect(arbitrator2).voteOnDispute(0, false); // favor freelancer

    // Simulate advancing blocks instead of time
    for (let i = 0; i < 7201; i++) {
      await ethers.provider.send("evm_mine", []);
    }

    await contract.resolveDispute(0);
    const resolvedTask = await contract.tasks(0);
    expect(resolvedTask.status).to.equal(2n);
    expect(resolvedTask.escrowedRemaining).to.equal(0n);
    expect(await contract.balanceOf(contract.target)).to.equal(0n); // burned
  });

  it("should revert voteOnDispute if not disputed", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await expect(contract.connect(arbitrator1).voteOnDispute(0, true)).to.be.revertedWith("Not disputed");
  });

  it("should revert voteOnDispute if voting period ended", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);
    await contract.connect(client).initiateDispute(0, "Reason");

    // Simulate advancing blocks to end period
    for (let i = 0; i < 7201; i++) {
      await ethers.provider.send("evm_mine", []);
    }

    await expect(contract.connect(arbitrator1).voteOnDispute(0, true)).to.be.revertedWith("Voting period ended");
  });

  it("should revert voteOnDispute if already voted", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);
    await contract.connect(client).initiateDispute(0, "Reason");

    await contract.connect(arbitrator1).voteOnDispute(0, true);
    await expect(contract.connect(arbitrator1).voteOnDispute(0, true)).to.be.revertedWith("Already voted");
  });

  it("should resolve dispute in favor of client", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await contract.connect(client).initiateDispute(0, "Reason");

    await contract.connect(arbitrator1).voteOnDispute(0, true); // favor client
    await contract.connect(arbitrator2).voteOnDispute(0, true); // favor client

    // Simulate advancing blocks
    for (let i = 0; i < 7201; i++) {
      await ethers.provider.send("evm_mine", []);
    }

    const initialClientBalance = await contract.balanceOf(client.address);
    await contract.resolveDispute(0);
    expect(await contract.balanceOf(client.address)).to.equal(initialClientBalance + tokenAmount);
  });

  it("should resolve dispute in favor of freelancer", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await contract.connect(client).initiateDispute(0, "Reason");

    await contract.connect(arbitrator1).voteOnDispute(0, false); // favor freelancer
    await contract.connect(arbitrator2).voteOnDispute(0, false); // favor freelancer

    // Simulate advancing blocks
    for (let i = 0; i < 7201; i++) {
      await ethers.provider.send("evm_mine", []);
    }

    const initialFreelancerBalance = await contract.balanceOf(freelancer.address);
    await contract.resolveDispute(0);
    expect(await contract.balanceOf(freelancer.address)).to.equal(initialFreelancerBalance + tokenAmount);
  });
  
  it("should revert resolveDispute if not disputed", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    await expect(contract.resolveDispute(0)).to.be.revertedWith("Not disputed");
  });

  it("should revert resolveDispute if voting period not ended", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);
    await contract.connect(client).initiateDispute(0, "Reason");
    await expect(contract.resolveDispute(0)).to.be.revertedWith("Voting period not ended");
  });

  it("should allow admin or arbitrator to burn tokens", async function () {
    await contract.connect(admin).mintTokens(1000n); // mint to admin
    await contract.connect(admin).transfer(contract.target, 500n); // transfer to contract for burn

    const initialSupply = await contract.totalSupply();
    await contract.connect(admin).burnTokens(500n);
    expect(await contract.totalSupply()).to.equal(initialSupply - 500n);
  });

  it("should prevent non-admin/arbitrator from burning tokens", async function () {
    await expect(contract.connect(client).burnTokens(100n)).to.be.revertedWith("Only admin or arbitrator");
  });

  it("should return correct task summary", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);
    await contract.connect(freelancer).acceptTask(0);

    const [description, taskClient, taskFreelancer, status, amount] = await contract.getTaskSummary(0);
    expect(description).to.equal("Test Task");
    expect(taskClient).to.equal(client.address);
    expect(taskFreelancer).to.equal(freelancer.address);
    expect(status).to.equal(1n);
    expect(amount).to.equal(tokenAmount);
  });

  it("should return correct platform summary", async function () {
    await contract.connect(client).createTask("Test Task", Math.floor(Date.now() / 1000) + 86400, tokenAmount, milestoneTokens);

    const [totalTasks, completedTasks, disputedTasks, totalSupply, currentPrice] = await contract.getPlatformSummary();
    expect(totalTasks).to.equal(1n);
    expect(completedTasks).to.equal(0n);
    expect(disputedTasks).to.equal(0n);
    expect(currentPrice).to.equal(initialPrice);
  });
});