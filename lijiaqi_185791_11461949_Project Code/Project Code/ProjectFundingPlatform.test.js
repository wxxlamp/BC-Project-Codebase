// test/ProjectFundingPlatform.test.js
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("ProjectFundingPlatform", function () {
  let projectToken;
  let platform;
  let admin, manager, client, auditor, other;
  
  // Role constants
  const ADMIN_ROLE = ethers.keccak256(ethers.toUtf8Bytes("ADMIN_ROLE"));
  const PROJECT_MANAGER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("PROJECT_MANAGER_ROLE"));
  const AUDITOR_ROLE = ethers.keccak256(ethers.toUtf8Bytes("AUDITOR_ROLE"));

  // Constants
  const PROJECT_CREATION_COST = ethers.parseEther("1");
  const COMPLETION_REWARD = ethers.parseEther("5");
  

  beforeEach(async function () {
    [admin, manager, client, auditor, other] = await ethers.getSigners();
    
    // Deploy ProjectToken
    const ProjectToken = await ethers.getContractFactory("ProjectToken");
    projectToken = await ProjectToken.deploy();
    await projectToken.waitForDeployment();
    
    // Deploy ProjectFundingPlatform
    const ProjectFundingPlatform = await ethers.getContractFactory("ProjectFundingPlatform");
    platform = await ProjectFundingPlatform.deploy();
    await platform.waitForDeployment();
    
    // Grant MINTER_ROLE to platform contract
    await projectToken.connect(admin).grantMinterRole(platform.target);
    
    // Set token contract address to platform
    await platform.connect(admin).setProjectToken(projectToken.target);
    
    // Set user roles
    await platform.connect(admin).setUserRole(manager.address, 1); // 1 = ProjectManager
    await platform.connect(admin).setUserRole(auditor.address, 2); // 2 = Auditor
    
    // Allocate tokens to participants for testing
    const initialTokens = ethers.parseEther("1000");
    await projectToken.connect(admin).transfer(manager.address, initialTokens);
    await projectToken.connect(admin).transfer(client.address, initialTokens);
    await projectToken.connect(admin).transfer(auditor.address, initialTokens);
    
    // Participants approve platform contract to use tokens
    await projectToken.connect(manager).approve(platform.target, ethers.parseEther("1000"));
    await projectToken.connect(client).approve(platform.target, ethers.parseEther("1000"));
  });

  describe("Contract Deployment and Initialization", function () {
    it("Should deploy token contract correctly", async function () {
      expect(projectToken.target).to.be.a("string").and.not.empty;
      expect(await projectToken.name()).to.equal("ProjectToken");
      expect(await projectToken.symbol()).to.equal("PTK");
    });

    it("Should deploy platform contract correctly", async function () {
      expect(platform.target).to.be.a("string").and.not.empty;
      expect(await platform.ADMIN_ROLE()).to.equal(ADMIN_ROLE);
      expect(await platform.PROJECT_MANAGER_ROLE()).to.equal(PROJECT_MANAGER_ROLE);
      expect(await platform.AUDITOR_ROLE()).to.equal(AUDITOR_ROLE);
    });

    it("Admin should have ADMIN_ROLE", async function () {
      expect(await platform.hasRole(ADMIN_ROLE, admin.address)).to.be.true;
    });

    it("Platform contract should have MINTER_ROLE", async function () {
      const MINTER_ROLE = await projectToken.MINTER_ROLE();
      const hasMinterRole = await projectToken.hasRole(MINTER_ROLE, platform.target);
      expect(hasMinterRole).to.be.true;
    });
  });

  describe("Role Management", function () {
    it("Only admin can set token contract", async function () {
      await expect(
        platform.connect(manager).setProjectToken(projectToken.target)
      ).to.be.revertedWithCustomError(platform, "AccessControlUnauthorizedAccount");
    });

    it("Only admin can set user roles", async function () {
      await expect(
        platform.connect(manager).setUserRole(other.address, 1)
      ).to.be.revertedWithCustomError(platform, "AccessControlUnauthorizedAccount");
    });

    it("Should set ProjectManager role correctly", async function () {
      expect(await platform.hasRole(PROJECT_MANAGER_ROLE, manager.address)).to.be.true;
    });

    it("Should set Auditor role correctly", async function () {
      expect(await platform.hasRole(AUDITOR_ROLE, auditor.address)).to.be.true;
    });
  });

  describe("Project Registration", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [
      ethers.parseEther("2"),
      ethers.parseEther("3"),
      ethers.parseEther("5")
    ];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);

    it("Only ProjectManager can register project", async function () {
      await expect(
        platform.connect(client).registerProject(
          descriptionUrl,
          totalBudget,
          client.address,
          auditor.address,
          milestonePayments
        )
      ).to.be.revertedWithCustomError(platform, "AccessControlUnauthorizedAccount");
    });

    it("Registering project requires payment of creation fee", async function () {
      const managerBalanceBefore = await projectToken.balanceOf(manager.address);
      const platformBalanceBefore = await projectToken.balanceOf(platform.target);
      
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      const managerBalanceAfter = await projectToken.balanceOf(manager.address);
      const platformBalanceAfter = await projectToken.balanceOf(platform.target);
      
      expect(managerBalanceBefore - managerBalanceAfter).to.equal(PROJECT_CREATION_COST);
      expect(platformBalanceAfter - platformBalanceBefore).to.equal(PROJECT_CREATION_COST);
    });

    it("Should check addresses are distinct", async function () {
      // Manager and client are the same
      await expect(
        platform.connect(manager).registerProject(
          descriptionUrl,
          totalBudget,
          manager.address, // Client address same as manager
          auditor.address,
          milestonePayments
        )
      ).to.be.revertedWith("Addresses must be non-zero and distinct");
    });

    it("Milestone payments sum must equal total budget", async function () {
      const wrongPayments = [
        ethers.parseEther("2"),
        ethers.parseEther("3") // Sum 5, but total budget needs 10
      ];
      
      await expect(
        platform.connect(manager).registerProject(
          descriptionUrl,
          totalBudget, // Total budget 10
          client.address,
          auditor.address,
          wrongPayments // Sum only 5
        )
      ).to.be.revertedWith("Payments must equal total budget");
    });

    it("Should create project correctly", async function () {
      const tx = await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      // Check if event is emitted
      await expect(tx).to.emit(platform, "ProjectRegistered");
      
      // Manually check event parameters
      const receipt = await tx.wait();
      const event = receipt.logs.find(log => 
        log.fragment && log.fragment.name === "ProjectRegistered"
      );
      expect(event).to.not.be.undefined;
      expect(event.args[0]).to.equal(0); // projectId
      expect(event.args[1]).to.equal(manager.address); // manager
      expect(event.args[2]).to.equal(descriptionUrl); // descriptionUrl
      
      // Check project status
      expect(await platform.projectExists(0)).to.be.true;
      expect(await platform.projectFunded(0)).to.be.false;
    });

    it("Should record user's participated projects", async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      // Check project details
      const projectDetails = await platform.getProjectDetails(0);
      expect(projectDetails[0]).to.equal(descriptionUrl);
    });
  });

  describe("Project Funding", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [
      ethers.parseEther("2"),
      ethers.parseEther("3"),
      ethers.parseEther("5")
    ];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);

    beforeEach(async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
    });

    it("Only client can fund project", async function () {
      await expect(
        platform.connect(manager).fundProject(0, { value: totalBudget })
      ).to.be.revertedWith("Only client can fund");
    });

    it("Project cannot be funded twice", async function () {
      await platform.connect(client).fundProject(0, { value: totalBudget });
      
      await expect(
        platform.connect(client).fundProject(0, { value: totalBudget })
      ).to.be.revertedWith("Project already funded");
    });

    it("Funding amount must equal total budget", async function () {
      await expect(
        platform.connect(client).fundProject(0, { value: totalBudget / 2n })
      ).to.be.revertedWith("Funding amount must equal total budget");
    });

    it("Should update project funding status correctly", async function () {
      await platform.connect(client).fundProject(0, { value: totalBudget });
      
      expect(await platform.projectFunded(0)).to.be.true;
      
      const projectDetails = await platform.getProjectDetails(0);
      expect(projectDetails[5]).to.equal(totalBudget); // remainingFunds
    });

    it("Should emit ProjectFunded event", async function () {
      const tx = await platform.connect(client).fundProject(0, { value: totalBudget });
      
      // Check if event is emitted
      await expect(tx).to.emit(platform, "ProjectFunded");
      
      // Manually check event parameters
      const receipt = await tx.wait();
      const event = receipt.logs.find(log => 
        log.fragment && log.fragment.name === "ProjectFunded"
      );
      expect(event).to.not.be.undefined;
      expect(event.args[0]).to.equal(0); // projectId
      expect(event.args[1]).to.equal(totalBudget); // amount
    });
  });

  describe("Milestone Management", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [
      ethers.parseEther("2"),
      ethers.parseEther("3"),
      ethers.parseEther("5")
    ];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);
    const proofUrl = "ipfs://QmMilestoneProof";

    beforeEach(async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      await platform.connect(client).fundProject(0, { value: totalBudget });
    });

    describe("Submit Milestone", function () {
      it("Only manager can submit milestone", async function () {
        await expect(
          platform.connect(client).submitMilestone(0, 0, proofUrl)
        ).to.be.revertedWith("Only manager can submit");
      });

      it("Project must be funded to submit milestone", async function () {
        // Create new project but don't fund it
        await platform.connect(manager).registerProject(
          descriptionUrl,
          totalBudget,
          client.address,
          auditor.address,
          milestonePayments
        );
        
        await expect(
          platform.connect(manager).submitMilestone(1, 0, proofUrl)
        ).to.be.revertedWith("Project not funded");
      });

      it("Should emit MilestoneSubmitted event", async function () {
        const tx = await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        
        // Check if event is emitted
        await expect(tx).to.emit(platform, "MilestoneSubmitted");
        
        // Manually check event parameters
        const receipt = await tx.wait();
        const event = receipt.logs.find(log => 
          log.fragment && log.fragment.name === "MilestoneSubmitted"
        );
        expect(event).to.not.be.undefined;
        expect(event.args[0]).to.equal(0); // projectId
        expect(event.args[1]).to.equal(0); // milestoneIndex
        expect(event.args[2]).to.equal(proofUrl); // proofUrl
      });
    });

    describe("Verify Milestone", function () {
      beforeEach(async function () {
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
      });

      it("Only project participants can verify", async function () {
        await expect(
          platform.connect(other).verifyMilestone(0, 0, true)
        ).to.be.revertedWith("Not project participant");
      });

      it("Cannot verify same milestone twice", async function () {
        await platform.connect(client).verifyMilestone(0, 0, true);
        
        await expect(
          platform.connect(client).verifyMilestone(0, 0, true)
        ).to.be.revertedWith("Already verified this milestone");
      });

      it("Two rejections should lock the milestone", async function () {
        await platform.connect(client).verifyMilestone(0, 0, false);
        
        const tx = await platform.connect(auditor).verifyMilestone(0, 0, false);
        
        // Check if MilestoneLocked event is emitted
        await expect(tx).to.emit(platform, "MilestoneLocked");
        
        // Manually check event parameters
        const receipt = await tx.wait();
        const event = receipt.logs.find(log => 
          log.fragment && log.fragment.name === "MilestoneLocked"
        );
        expect(event).to.not.be.undefined;
        expect(event.args[0]).to.equal(0); // projectId
        expect(event.args[1]).to.equal(0); // milestoneIndex
        
        // Now milestone is locked, manager should not be able to submit again
        await expect(
          platform.connect(manager).submitMilestone(0, 0, proofUrl)
        ).to.be.revertedWith("Milestone is locked, need to resubmit");
      });

      it("Two approvals should trigger payment", async function () {
        const managerBalanceBefore = await ethers.provider.getBalance(manager.address);
        
        await platform.connect(client).verifyMilestone(0, 0, true);
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        const managerBalanceAfter = await ethers.provider.getBalance(manager.address);
        
        // Check if payment occurred (allow some tolerance for gas fees)
        const expectedPayment = milestonePayments[0];
        const balanceChange = managerBalanceAfter - managerBalanceBefore;
        const tolerance = ethers.parseEther("0.1");
        
        expect(balanceChange).to.be.closeTo(expectedPayment, tolerance);
      });
    });

    describe("Resubmit Milestone", function () {
      const newProofUrl = "ipfs://QmNewProof";

      beforeEach(async function () {
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        
        // Lock milestone
        await platform.connect(client).verifyMilestone(0, 0, false);
        await platform.connect(auditor).verifyMilestone(0, 0, false);
      });

      it("Only manager can resubmit", async function () {
        await expect(
          platform.connect(client).resubmitMilestone(0, 0, newProofUrl)
        ).to.be.revertedWith("Only manager can resubmit");
      });

      it("Can only resubmit locked milestones", async function () {
        // Create new milestone but don't lock it
        await platform.connect(manager).submitMilestone(0, 1, proofUrl);
        
        await expect(
          platform.connect(manager).resubmitMilestone(0, 1, newProofUrl)
        ).to.be.revertedWith("Milestone not locked");
      });

      it("Should reset milestone state correctly", async function () {
        // Resubmit
        await platform.connect(manager).resubmitMilestone(0, 0, newProofUrl);
        
        // After resubmission, manager can submit new proof again
        await platform.connect(manager).submitMilestone(0, 0, "another proof");
        
        // Can verify again
        await platform.connect(client).verifyMilestone(0, 0, true);
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        // Check if payment succeeded
        const projectDetails = await platform.getProjectDetails(0);
        expect(projectDetails[4]).to.equal(milestonePayments[0]); // totalPaid
      });

      it("Should emit MilestoneResubmitted event", async function () {
        const tx = await platform.connect(manager).resubmitMilestone(0, 0, newProofUrl);
        
        // Check if event is emitted
        await expect(tx).to.emit(platform, "MilestoneResubmitted");
        
        // Manually check event parameters
        const receipt = await tx.wait();
        const event = receipt.logs.find(log => 
          log.fragment && log.fragment.name === "MilestoneResubmitted"
        );
        expect(event).to.not.be.undefined;
        expect(event.args[0]).to.equal(0); // projectId
        expect(event.args[1]).to.equal(0); // milestoneIndex
        expect(event.args[2]).to.equal(newProofUrl); // newProofUrl
      });
    });
  });

  describe("Project Completion and Rewards", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [
      ethers.parseEther("2"),
      ethers.parseEther("3")
    ];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);
    const proofUrl = "ipfs://QmMilestoneProof";

    beforeEach(async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      await platform.connect(client).fundProject(0, { value: totalBudget });
    });

    it("Completing all milestones should distribute rewards", async function () {
      // Complete first milestone
      await platform.connect(manager).submitMilestone(0, 0, proofUrl);
      await platform.connect(client).verifyMilestone(0, 0, true);
      await platform.connect(auditor).verifyMilestone(0, 0, true);
      
      // Complete second milestone
      await platform.connect(manager).submitMilestone(0, 1, proofUrl);
      await platform.connect(client).verifyMilestone(0, 1, true);
      await platform.connect(auditor).verifyMilestone(0, 1, true);
      
      // Check project status
      const projectDetails = await platform.getProjectDetails(0);
      expect(projectDetails[6]).to.be.true; // isCompleted
      expect(projectDetails[5]).to.equal(0); // remainingFunds
      
      // Check reward tokens
      const managerTokenBalance = await projectToken.balanceOf(manager.address);
      const clientTokenBalance = await projectToken.balanceOf(client.address);
      
      // Manager: initial 1000 - creation fee 1 + reward 5 = 1004
      const expectedManagerBalance = ethers.parseEther("1000") - PROJECT_CREATION_COST + COMPLETION_REWARD;
      
      // Client: initial 1000 + reward 5 = 1005
      const expectedClientBalance = ethers.parseEther("1000") + COMPLETION_REWARD;
      
      expect(managerTokenBalance).to.equal(expectedManagerBalance);
      expect(clientTokenBalance).to.equal(expectedClientBalance);
    });

    it("Should emit TokenRewarded event", async function () {
      // Complete first milestone
      await platform.connect(manager).submitMilestone(0, 0, proofUrl);
      await platform.connect(client).verifyMilestone(0, 0, true);
      await platform.connect(auditor).verifyMilestone(0, 0, true);
      
      // Complete second milestone
      await platform.connect(manager).submitMilestone(0, 1, proofUrl);
      await platform.connect(client).verifyMilestone(0, 1, true);
      
      const tx = await platform.connect(auditor).verifyMilestone(0, 1, true);
      
      // Check TokenRewarded event
      await expect(tx).to.emit(platform, "TokenRewarded");
      
      // Manually check event parameters
      const receipt = await tx.wait();
      const tokenRewardedEvents = receipt.logs.filter(log => 
        log.fragment && log.fragment.name === "TokenRewarded"
      );
      
      expect(tokenRewardedEvents.length).to.be.at.least(2);
      
      // Check manager's reward event
      const managerEvent = tokenRewardedEvents.find(event => 
        event.args[0] === manager.address
      );
      expect(managerEvent).to.not.be.undefined;
      expect(managerEvent.args[1]).to.equal(COMPLETION_REWARD);
      
      // Check client's reward event
      const clientEvent = tokenRewardedEvents.find(event => 
        event.args[0] === client.address
      );
      expect(clientEvent).to.not.be.undefined;
      expect(clientEvent.args[1]).to.equal(COMPLETION_REWARD);
    });
  });

  describe("Project Cancellation", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [
      ethers.parseEther("2"),
      ethers.parseEther("3"),
      ethers.parseEther("5")
    ];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);
    const proofUrl = "ipfs://QmMilestoneProof";
    const cancelUrl = "ipfs://QmCancellationReason";

    beforeEach(async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      await platform.connect(client).fundProject(0, { value: totalBudget });
    });

    it("Only admin can cancel project", async function () {
      await expect(
        platform.connect(manager).cancelProject(0, cancelUrl)
      ).to.be.revertedWithCustomError(platform, "AccessControlUnauthorizedAccount");
    });

    it("Should refund remaining funds to client", async function () {
      // Complete one milestone first
      await platform.connect(manager).submitMilestone(0, 0, proofUrl);
      await platform.connect(client).verifyMilestone(0, 0, true);
      await platform.connect(auditor).verifyMilestone(0, 0, true);
      
      const clientBalanceBefore = await ethers.provider.getBalance(client.address);
      
      await platform.connect(admin).cancelProject(0, cancelUrl);
      
      const clientBalanceAfter = await ethers.provider.getBalance(client.address);
      
      // Remaining funds should be total budget minus first milestone amount
      const remainingFunds = totalBudget - milestonePayments[0];
      const balanceChange = clientBalanceAfter - clientBalanceBefore;
      
      // Allow some tolerance for gas fees
      const tolerance = ethers.parseEther("0.1");
      expect(balanceChange).to.be.closeTo(remainingFunds, tolerance);
    });

    it("Cancelled project should be marked as completed", async function () {
      await platform.connect(admin).cancelProject(0, cancelUrl);
      
      const projectDetails = await platform.getProjectDetails(0);
      expect(projectDetails[6]).to.be.true; // isCompleted should be true
      expect(projectDetails[5]).to.equal(0); // remainingFunds should be 0
    });

    it("Completed project cannot be cancelled again", async function () {
      // Complete project first
      for (let i = 0; i < milestonePayments.length; i++) {
        await platform.connect(manager).submitMilestone(0, i, proofUrl);
        await platform.connect(client).verifyMilestone(0, i, true);
        await platform.connect(auditor).verifyMilestone(0, i, true);
      }
      
      await expect(
        platform.connect(admin).cancelProject(0, cancelUrl)
      ).to.be.revertedWith("Project already completed");
    });

    it("Should emit ProjectCancelled event", async function () {
      const tx = await platform.connect(admin).cancelProject(0, cancelUrl);
      
      // Check if event is emitted
      await expect(tx).to.emit(platform, "ProjectCancelled");
      
      // Manually check event parameters
      const receipt = await tx.wait();
      const event = receipt.logs.find(log => 
        log.fragment && log.fragment.name === "ProjectCancelled"
      );
      expect(event).to.not.be.undefined;
      expect(event.args[0]).to.equal(0); // projectId
      expect(event.args[1]).to.equal(totalBudget); // refundAmount
      expect(event.args[2]).to.equal(cancelUrl); // cancelUrl
    });

    it("Should be able to cancel even with no remaining funds", async function () {
      // Complete all milestones, making remaining funds 0
      for (let i = 0; i < milestonePayments.length; i++) {
        await platform.connect(manager).submitMilestone(0, i, proofUrl);
        await platform.connect(client).verifyMilestone(0, i, true);
        await platform.connect(auditor).verifyMilestone(0, i, true);
      }
      
      // Project should already be automatically completed
      let projectDetails = await platform.getProjectDetails(0);
      expect(projectDetails[6]).to.be.true; // isCompleted
      
      // Completed project cannot be cancelled
      await expect(
        platform.connect(admin).cancelProject(0, cancelUrl)
      ).to.be.revertedWith("Project already completed");
    });

    it("Cannot continue operations after project cancellation", async function () {
      await platform.connect(admin).cancelProject(0, cancelUrl);
      
      // Trying to submit milestone should fail
      await expect(
        platform.connect(manager).submitMilestone(0, 0, proofUrl)
      ).to.be.revertedWith("Project not funded");
      
      // Trying to verify milestone should fail
      await expect(
        platform.connect(client).verifyMilestone(0, 0, true)
      ).to.be.revertedWith("Project not funded");
    });

    it("No token penalty on cancellation", async function () {
      const managerTokenBalanceBefore = await projectToken.balanceOf(manager.address);
      const clientTokenBalanceBefore = await projectToken.balanceOf(client.address);
      
      await platform.connect(admin).cancelProject(0, cancelUrl);
      
      const managerTokenBalanceAfter = await projectToken.balanceOf(manager.address);
      const clientTokenBalanceAfter = await projectToken.balanceOf(client.address);
      
      // Manager and client token balances should remain unchanged (no penalty)
      expect(managerTokenBalanceAfter).to.equal(managerTokenBalanceBefore);
      expect(clientTokenBalanceAfter).to.equal(clientTokenBalanceBefore);
    });
  });

  describe("View Functions", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [
      ethers.parseEther("2"),
      ethers.parseEther("3"),
      ethers.parseEther("5")
    ];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);
    const proofUrl = "ipfs://QmMilestoneProof";

    beforeEach(async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      await platform.connect(client).fundProject(0, { value: totalBudget });
    });

    describe("getProjectDetails", function () {
      it("Should return correct basic project information", async function () {
        const details = await platform.getProjectDetails(0);
        
        // Tuple structure: [descriptionUrl, totalBudget, completedMilestones, 
        //                  milestoneCount, totalPaid, remainingFunds, isCompleted]
        expect(details[0]).to.equal(descriptionUrl);
        expect(details[1]).to.equal(totalBudget);
        expect(details[2]).to.equal(0); // completedMilestones
        expect(details[3]).to.equal(3); // milestoneCount
        expect(details[4]).to.equal(0); // totalPaid
        expect(details[5]).to.equal(totalBudget); // remainingFunds
        expect(details[6]).to.be.false; // isCompleted
      });

      it("Should revert when project doesn't exist", async function () {
        await expect(platform.getProjectDetails(999))
          .to.be.revertedWith("Project does not exist");
      });

      it("Should update completed milestone count correctly", async function () {
        // Submit and verify first milestone
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        await platform.connect(client).verifyMilestone(0, 0, true);
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        const details = await platform.getProjectDetails(0);
        expect(details[2]).to.equal(1); // completedMilestones should be 1
        expect(details[4]).to.equal(milestonePayments[0]); // totalPaid should be first milestone amount
        expect(details[5]).to.equal(totalBudget - milestonePayments[0]); // remainingFunds reduced
        expect(details[6]).to.be.false; // isCompleted still false
      });

      it("Project status should update correctly when completed", async function () {
        // Complete all milestones
        for (let i = 0; i < milestonePayments.length; i++) {
          await platform.connect(manager).submitMilestone(0, i, proofUrl);
          await platform.connect(client).verifyMilestone(0, i, true);
          await platform.connect(auditor).verifyMilestone(0, i, true);
        }
        
        const details = await platform.getProjectDetails(0);
        expect(details[2]).to.equal(3); // completedMilestones should be 3
        expect(details[4]).to.equal(totalBudget); // totalPaid equals total budget
        expect(details[5]).to.equal(0); // remainingFunds should be 0
        expect(details[6]).to.be.true; // isCompleted should be true
      });

      it("Multiple projects should return their own correct details", async function () {
        // Create second project
        const descriptionUrl2 = "ipfs://QmTestDescription2";
        const milestonePayments2 = [ethers.parseEther("10")];
        const totalBudget2 = milestonePayments2.reduce((a, b) => a + b);
        
        await platform.connect(manager).registerProject(
          descriptionUrl2,
          totalBudget2,
          client.address,
          auditor.address,
          milestonePayments2
        );
        
        await platform.connect(client).fundProject(1, { value: totalBudget2 });
        
        // Check first project details
        const details1 = await platform.getProjectDetails(0);
        expect(details1[0]).to.equal(descriptionUrl);
        expect(details1[1]).to.equal(totalBudget);
        expect(details1[3]).to.equal(3); // milestoneCount
        
        // Check second project details
        const details2 = await platform.getProjectDetails(1);
        expect(details2[0]).to.equal(descriptionUrl2);
        expect(details2[1]).to.equal(totalBudget2);
        expect(details2[3]).to.equal(1); // milestoneCount
        expect(details2[5]).to.equal(totalBudget2); // remainingFunds
      });

      it("Should correctly calculate total paid after partial milestone payments", async function () {
        // Only complete first milestone
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        await platform.connect(client).verifyMilestone(0, 0, true);
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        // Submit second milestone but don't verify
        await platform.connect(manager).submitMilestone(0, 1, proofUrl);
        
        const details = await platform.getProjectDetails(0);
        expect(details[4]).to.equal(milestonePayments[0]); // totalPaid only includes first milestone
        expect(details[5]).to.equal(totalBudget - milestonePayments[0]); // remainingFunds
      });

      it("Should update status correctly after resubmission and verification", async function () {
        // Submit first milestone
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        
        // Two rejections lock milestone
        await platform.connect(client).verifyMilestone(0, 0, false);
        await platform.connect(auditor).verifyMilestone(0, 0, false);
        
        // Check status - no payment yet
        let details = await platform.getProjectDetails(0);
        expect(details[2]).to.equal(0); // completedMilestones
        expect(details[4]).to.equal(0); // totalPaid
        
        // Resubmit
        await platform.connect(manager).resubmitMilestone(0, 0, "ipfs://NewProof");
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        
        // Verify and approve
        await platform.connect(client).verifyMilestone(0, 0, true);
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        // Check status - should be paid
        details = await platform.getProjectDetails(0);
        expect(details[2]).to.equal(1); // completedMilestones
        expect(details[4]).to.equal(milestonePayments[0]); // totalPaid
      });

      it("Should return same result when called from different addresses", async function () {
        const details1 = await platform.connect(admin).getProjectDetails(0);
        const details2 = await platform.connect(manager).getProjectDetails(0);
        const details3 = await platform.connect(client).getProjectDetails(0);
        const details4 = await platform.connect(other).getProjectDetails(0);
        
        // All callers should get same result
        expect(details1[0]).to.equal(details2[0]);
        expect(details1[1]).to.equal(details2[1]);
        expect(details1[3]).to.equal(details2[3]);
        expect(details1[5]).to.equal(details2[5]);
        expect(details1[6]).to.equal(details2[6]);
        
        expect(details2[0]).to.equal(details3[0]);
        expect(details2[1]).to.equal(details3[1]);
        expect(details2[3]).to.equal(details3[3]);
        
        expect(details3[0]).to.equal(details4[0]);
        expect(details3[1]).to.equal(details4[1]);
        expect(details3[3]).to.equal(details4[3]);
      });

      it("Cancelled project should be marked as completed", async function () {
        await platform.connect(admin).cancelProject(0, "ipfs://cancel");
        
        const details = await platform.getProjectDetails(0);
        expect(details[6]).to.be.true; // isCompleted
        expect(details[5]).to.equal(0); // remainingFunds
      });
    });

    describe("getMilestoneDetails", function () {
      beforeEach(async function () {
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
      });

      it("Should return correct basic milestone information", async function () {
        const details = await platform.getMilestoneDetails(0, 0);
        
        // Tuple structure: [proofUrl, paymentAmount, managerVerified, clientVerified,
        //                  auditorVerified, paymentReleased, locked]
        expect(details[0]).to.equal(proofUrl); // proofUrl
        expect(details[1]).to.equal(milestonePayments[0]); // paymentAmount
        expect(details[2]).to.be.false; // managerVerified
        expect(details[3]).to.be.false; // clientVerified
        expect(details[4]).to.be.false; // auditorVerified
        expect(details[5]).to.be.false; // payment
        expect(details[6]).to.be.false; // locked
      });

      it("Should revert when project doesn't exist", async function () {
        await expect(platform.getMilestoneDetails(999, 0))
          .to.be.revertedWith("Project does not exist");
      });

      it("Should revert for invalid milestone index", async function () {
        await expect(platform.getMilestoneDetails(0, 999))
          .to.be.revertedWith("Invalid milestone");
      });

      it("Should update verification status after verification", async function () {
        // Manager verifies but rejects
        await platform.connect(manager).verifyMilestone(0, 0, false);
        let details = await platform.getMilestoneDetails(0, 0);
        expect(details[2]).to.be.false; // managerVerified
        
        // Client verifies and approves
        await platform.connect(client).verifyMilestone(0, 0, true);
        details = await platform.getMilestoneDetails(0, 0);
        expect(details[3]).to.be.true; // clientVerified
        
        // Auditor verifies and rejects (so payment won't trigger)
        await platform.connect(auditor).verifyMilestone(0, 0, false);
        details = await platform.getMilestoneDetails(0, 0);
        expect(details[4]).to.be.false; // auditorVerified
        expect(details[5]).to.be.false; // paymentReleased not paid
      });

      it("Two approvals should trigger payment and update paymentReleased status", async function () {
        // Client verifies and approves
        await platform.connect(client).verifyMilestone(0, 0, true);
        
        // Auditor verifies and approves - triggers payment
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        const details = await platform.getMilestoneDetails(0, 0);
        expect(details[3]).to.be.true; // clientVerified
        expect(details[4]).to.be.true; // auditorVerified
        expect(details[5]).to.be.true; // paymentReleased paid
      });

      it("Two rejections should lock milestone", async function () {
        await platform.connect(client).verifyMilestone(0, 0, false);
        await platform.connect(auditor).verifyMilestone(0, 0, false);
        
        const details = await platform.getMilestoneDetails(0, 0);
        expect(details[6]).to.be.true; // locked
      });

      it("Should reset milestone status after resubmission", async function () {
        // Lock milestone
        await platform.connect(client).verifyMilestone(0, 0, false);
        await platform.connect(auditor).verifyMilestone(0, 0, false);
        
        // Resubmit
        const newProofUrl = "ipfs://QmNewProof";
        await platform.connect(manager).resubmitMilestone(0, 0, newProofUrl);
        
        // Check if status is reset
        const details = await platform.getMilestoneDetails(0, 0);
        expect(details[0]).to.equal(newProofUrl); // proofUrl updated
        expect(details[2]).to.be.false; // managerVerified reset
        expect(details[3]).to.be.false; // clientVerified reset
        expect(details[4]).to.be.false; // auditorVerified reset
        expect(details[6]).to.be.false; // locked reset
      });

      it("Multiple milestones should return their own correct details", async function () {
        // Submit second milestone
        await platform.connect(manager).submitMilestone(0, 1, proofUrl);
        
        // Verify first milestone
        await platform.connect(client).verifyMilestone(0, 0, true);
        await platform.connect(auditor).verifyMilestone(0, 0, true);
        
        // Check first milestone
        const details1 = await platform.getMilestoneDetails(0, 0);
        expect(details1[1]).to.equal(milestonePayments[0]); // paymentAmount
        expect(details1[5]).to.be.true; // paymentReleased
        
        // Check second milestone
        const details2 = await platform.getMilestoneDetails(0, 1);
        expect(details2[1]).to.equal(milestonePayments[1]); // paymentAmount
        expect(details2[5]).to.be.false; // paymentReleased not paid
      });

      it("Should return same result when called from different addresses", async function () {
        const details1 = await platform.connect(admin).getMilestoneDetails(0, 0);
        const details2 = await platform.connect(manager).getMilestoneDetails(0, 0);
        const details3 = await platform.connect(client).getMilestoneDetails(0, 0);
        const details4 = await platform.connect(other).getMilestoneDetails(0, 0);
        
        // All callers should get same result
        expect(details1[0]).to.equal(details2[0]); // proofUrl
        expect(details1[1]).to.equal(details2[1]); // paymentAmount
        expect(details1[2]).to.equal(details2[2]); // managerVerified
        expect(details1[6]).to.equal(details2[6]); // locked
        
        expect(details2[0]).to.equal(details3[0]);
        expect(details2[1]).to.equal(details3[1]);
        
        expect(details3[0]).to.equal(details4[0]);
        expect(details3[1]).to.equal(details4[1]);
      });

      it("Unsubmitted milestone should return empty proof URL", async function () {
        // Check third milestone (not submitted)
        const details = await platform.getMilestoneDetails(0, 2);
        expect(details[0]).to.equal(""); // proofUrl empty
        expect(details[1]).to.equal(milestonePayments[2]); // paymentAmount correct
        expect(details[5]).to.be.false; // paymentReleased
        expect(details[6]).to.be.false; // locked
      });
    });

    describe("getPendingVerifications", function () {
      it("Should return pending milestone verifications", async function () {
        await platform.connect(manager).submitMilestone(0, 0, proofUrl);
        await platform.connect(manager).submitMilestone(0, 1, proofUrl);
        
        const [projectIds, milestoneIndices] = await platform.connect(client).getPendingVerifications();
        
        expect(projectIds.length).to.equal(2);
        expect(milestoneIndices.length).to.equal(2);
        expect(projectIds[0]).to.equal(0);
        expect(projectIds[1]).to.equal(0);
        expect(milestoneIndices[0]).to.equal(0);
        expect(milestoneIndices[1]).to.equal(1);
      });
    });
  });

  describe("Edge Cases and Error Handling", function () {
    const descriptionUrl = "ipfs://QmTestDescription";
    const milestonePayments = [ethers.parseEther("2")];
    const totalBudget = milestonePayments.reduce((a, b) => a + b);
    const proofUrl = "ipfs://QmMilestoneProof";

    beforeEach(async function () {
      await platform.connect(manager).registerProject(
        descriptionUrl,
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      await platform.connect(client).fundProject(0, { value: totalBudget });
    });

    it("Cannot register project when token contract not set", async function () {
      // Deploy new platform contract but don't set token
      const ProjectFundingPlatform = await ethers.getContractFactory("ProjectFundingPlatform");
      const newPlatform = await ProjectFundingPlatform.deploy();
      await newPlatform.waitForDeployment();
      
      await newPlatform.connect(admin).setUserRole(manager.address, 1);
      
      await expect(
        newPlatform.connect(manager).registerProject(
          descriptionUrl,
          totalBudget,
          client.address,
          auditor.address,
          milestonePayments
        )
      ).to.be.revertedWith("Token not set");
    });

    it("Should revert for invalid project ID", async function () {
      await expect(
        platform.fundProject(999, { value: ethers.parseEther("1") })
      ).to.be.revertedWith("Project does not exist");
    });

    it("Should handle insufficient token balance correctly", async function () {
      // Create a manager without enough tokens
      const poorManager = other;
      await platform.connect(admin).setUserRole(poorManager.address, 1);
      
      // Give poorManager a small amount of tokens
      await projectToken.connect(admin).transfer(poorManager.address, ethers.parseEther("0.5")); // Less than 1
      await projectToken.connect(poorManager).approve(platform.target, ethers.parseEther("1"));
      
      // Trying to register project should fail (insufficient tokens)
      await expect(
        platform.connect(poorManager).registerProject(
          descriptionUrl,
          totalBudget,
          client.address,
          auditor.address,
          milestonePayments
        )
      ).to.be.reverted; // Token transfer fails
    });
  });

  describe("Critical State Consistency Tests", function () {
    it("Payment status should remain consistent", async function () {
      const milestonePayments = [
        ethers.parseEther("5"),
        ethers.parseEther("5")
      ];
      const totalBudget = milestonePayments.reduce((a, b) => a + b);
      
      await platform.connect(manager).registerProject(
        "ipfs://test",
        totalBudget,
        client.address,
        auditor.address,
        milestonePayments
      );
      
      await platform.connect(client).fundProject(0, { value: totalBudget });
      
      // Submit and verify first milestone
      await platform.connect(manager).submitMilestone(0, 0, "ipfs://proof1");
      await platform.connect(client).verifyMilestone(0, 0, true);
      await platform.connect(auditor).verifyMilestone(0, 0, true);
      
      // Check status
      const details1 = await platform.getProjectDetails(0);
      expect(details1[4]).to.equal(ethers.parseEther("5")); // totalPaid
      expect(details1[5]).to.equal(ethers.parseEther("5")); // remainingFunds
      
      const milestoneDetails1 = await platform.getMilestoneDetails(0, 0);
      expect(milestoneDetails1[5]).to.be.true; // paymentReleased
      
      // Submit and verify second milestone
      await platform.connect(manager).submitMilestone(0, 1, "ipfs://proof2");
      await platform.connect(client).verifyMilestone(0, 1, true);
      await platform.connect(auditor).verifyMilestone(0, 1, true);
      
      // Final status check
      const finalDetails = await platform.getProjectDetails(0);
      expect(finalDetails[4]).to.equal(ethers.parseEther("10")); // totalPaid = totalBudget
      expect(finalDetails[5]).to.equal(0); // remainingFunds = 0
      expect(finalDetails[6]).to.be.true; // isCompleted
      
      const milestoneDetails2 = await platform.getMilestoneDetails(0, 1);
      expect(milestoneDetails2[5]).to.be.true; // paymentReleased
    });
  });
});