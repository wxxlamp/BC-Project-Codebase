const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("CrowdfundingMain", function () {
  let CrowdfundingMain;
  let crowdfunding;
  let owner, donor1, donor2, approver1, approver2, feeManager, treasury;
  
  // test constants
  const MIN_DURATION = 7 * 24 * 60 * 60; //sec
  const MAX_DURATION = 365 * 24 * 60 * 60; //
  const FUNDING_GOAL = ethers.utils.parseEther("10");
  const DONATION_AMOUNT = ethers.utils.parseEther("1");
  const BASIS_POINTS = 10000;
  const PLATFORM_FEE = 50; // 0.5%

  before(async function () {
    [owner, donor1, donor2, approver1, approver2, feeManager, treasury] = await ethers.getSigners();
  });

  beforeEach(async function () {
    //deploy contract
    const approvers = [approver1.address, approver2.address];
    const requiredApprovals = 2;
    
    CrowdfundingMain = await ethers.getContractFactory("CrowdfundingMain");
    crowdfunding = await CrowdfundingMain.deploy(
      treasury.address,
      feeManager.address,
      approvers,
      requiredApprovals
    );
    await crowdfunding.deployed();
  });

  describe("create project", function () {
    it("creator should create project successfully", async function () {
      //project duration
      const duration = MIN_DURATION + 86400; //
      
      const projectId = await crowdfunding.callStatic.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test prject"),
        ethers.utils.id("test description"),
        true
      );
      
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test prject"),
        ethers.utils.id("test description"),
        true
      );
      
      await tx.wait();
      
      //test event emission
      await expect(tx)
        .to.emit(crowdfunding, "ProjectCreated")
        .withArgs(projectId, owner.address, FUNDING_GOAL, anyValue);
      
      //check info
      const projectInfo = await crowdfunding.getProjectInfo(projectId);
      expect(projectInfo.creator).to.equal(owner.address);
      expect(projectInfo.fundingGoal).to.equal(FUNDING_GOAL);
      expect(projectInfo.amountRaised).to.equal(0);
      expect(projectInfo.donorCount).to.equal(0);
      expect(projectInfo.allowAnonymous).to.be.true;
      
      //check info
      const projectCount = await crowdfunding.projectCount();
      expect(projectCount).to.equal(1);
    });

    it("project goal shouldnt be 0", async function () {
      const duration = MIN_DURATION + 86400;
      
      await expect(
        crowdfunding.createProject(
          0,
          duration,
          ethers.utils.id("test prject"),
          ethers.utils.id("test description"),
          false
        )
      ).to.be.revertedWith("invalid goal");
    });

    it("project duration shoudnt be less than min duration", async function () {
      //equal to min, should fail
      await expect(
        crowdfunding.createProject(
          FUNDING_GOAL,
          MIN_DURATION-1,
          ethers.utils.id("test prject"),
          ethers.utils.id("test description"),
          false
        )
      ).to.be.revertedWith("invalid duration");
    });


    it("project duartion shouldnt be larger than max duration", async function () {
      await expect(
        crowdfunding.createProject(
          FUNDING_GOAL,
          MAX_DURATION+1,
          ethers.utils.id("test prject"),
          ethers.utils.id("test description"),
          false
        )
      ).to.be.revertedWith("invalid duration");
    });
  });

  describe("constructor and initialization test", function () {
    it("constructor should set correct parameters", async function () {
      const approvers = [approver1.address, approver2.address, donor1.address];
      const requiredApprovals = 2;
      
      const CrowdfundingMain = await ethers.getContractFactory("CrowdfundingMain");
      const newCrowdfunding = await CrowdfundingMain.deploy(
        treasury.address,
        feeManager.address,
        approvers,
        requiredApprovals
      );
      await newCrowdfunding.deployed();
      
      expect(await newCrowdfunding.treasury()).to.equal(treasury.address);
      expect(await newCrowdfunding.feeManager()).to.equal(feeManager.address);
      expect(await newCrowdfunding.requiredApprovals()).to.equal(requiredApprovals);
      expect(await newCrowdfunding.platformFee()).to.equal(PLATFORM_FEE);
    });

    it("constructor should reject invalid address", async function () {
      const approvers = [approver1.address, approver2.address];
      const requiredApprovals = 2;
      
      const CrowdfundingMain = await ethers.getContractFactory("CrowdfundingMain");
      
      await expect(
        CrowdfundingMain.deploy(
          ethers.constants.AddressZero,
          feeManager.address,
          approvers,
          requiredApprovals
        )
      ).to.be.revertedWith("invalid address");
    });

  });

  describe("donation test", function () {
    let projectId;
    
    beforeEach(async function () {
      const duration = MIN_DURATION + 86400; //8 days
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test donation"),
        ethers.utils.id("test description"),
        true
      );
      await tx.wait();
      projectId = 0;
    });

    it("donors can donate to project", async function () {
      const tx = await crowdfunding.connect(donor1).donate(projectId, {
        value: DONATION_AMOUNT
      });
      
      //check envents emitted
      await expect(tx)
        .to.emit(crowdfunding, "DonationMade")
        .withArgs(projectId, donor1.address, DONATION_AMOUNT, false);
      
      //check infos
      const projectInfo = await crowdfunding.getProjectInfo(projectId);
      expect(projectInfo.amountRaised).to.equal(DONATION_AMOUNT);
      expect(projectInfo.donorCount).to.equal(1);
      
      //check state
      const donorTotal = await crowdfunding.getDonorTotal(projectId, donor1.address);
      expect(donorTotal).to.equal(DONATION_AMOUNT);
    });

    it("donors can anonymously donate", async function () {
      const tx = await crowdfunding.connect(donor1).anonymousDonate(projectId, {
        value: DONATION_AMOUNT
      });
      
      await expect(tx)
        .to.emit(crowdfunding, "DonationMade")
        .withArgs(projectId, ethers.constants.AddressZero, DONATION_AMOUNT, true);
      
      const projectInfo = await crowdfunding.getProjectInfo(projectId);
      expect(projectInfo.amountRaised).to.equal(DONATION_AMOUNT);
      expect(projectInfo.donorCount).to.equal(0); //anonymous donation does not count
    });

    it("0 amount is not allowed", async function () {
      await expect(
        crowdfunding.connect(donor1).donate(projectId, { value: 0 })
      ).to.be.revertedWith("zero donation");
    });

    it("not allow anonymous donaton", async function () {
      //create a project that does not allows anonymous donation
      const duration = MIN_DURATION + 86400;
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test project"),
        ethers.utils.id("description"),
        false
      );
      await tx.wait();
      const noAnonymousProjectId = 1;
      
      await expect(
        crowdfunding.connect(donor1).anonymousDonate(noAnonymousProjectId, {
          value: DONATION_AMOUNT
        })
      ).to.be.revertedWith("anonymous donation not allowed");
    });

    it("can get donation info", async function () {
      await crowdfunding.connect(donor1).donate(projectId, {
        value: DONATION_AMOUNT
      });
      
      await crowdfunding.connect(donor2).donate(projectId, {
        value: DONATION_AMOUNT
      });
      
      const donations = await crowdfunding.getDonations(projectId, 0, 10);
      expect(donations.length).to.equal(2);
      expect(donations[0].donor).to.equal(donor1.address);
      expect(donations[0].amount).to.equal(DONATION_AMOUNT);
      expect(donations[1].donor).to.equal(donor2.address);
    });
  });


  describe("project state management test", function () {
    let projectId;
    
    beforeEach(async function () {
      const duration = MIN_DURATION + 86400;
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("state test"),
        ethers.utils.id("description"),
        false
      );
      await tx.wait();
      projectId = 0;
    });

    it("can extend duration", async function () {
      const additionalTime = 15 * 24 * 60 * 60; // 15 days
      const initialDeadline = (await crowdfunding.getProjectInfo(projectId)).deadline;
      
      const tx = await crowdfunding.extendFundingPeriod(projectId, additionalTime);
      
      await expect(tx)
        .to.emit(crowdfunding, "ProjectExtended")
        .withArgs(projectId, initialDeadline + additionalTime);
      
      const newDeadline = (await crowdfunding.getProjectInfo(projectId)).deadline;
      expect(newDeadline).to.equal(initialDeadline + additionalTime);
    });

    it("cannot exceed 30 days", async function () {
      const additionalTime = 31 * 24 * 60 * 60; // 31 days
      
      await expect(
        crowdfunding.extendFundingPeriod(projectId, additionalTime)
      ).to.be.revertedWith("invalid duration");
    });


    it("cannot mark active project failed", async function () {
      await expect(
        crowdfunding.connect(approver1).markProjectFailed(projectId)
      ).to.be.revertedWith("deadline not passed");
    });


    it("approver can freeze project when emergent", async function () {
      const tx = await crowdfunding.connect(approver1).emergencyFreeze(projectId);
      
      await expect(tx)
        .to.emit(crowdfunding, "ProjectFrozen")
        .withArgs(projectId, approver1.address);
      
      const projectInfo = await crowdfunding.getProjectInfo(projectId);
      expect(projectInfo.status).to.equal(3); // ProjectStatus.Frozen
      expect(await crowdfunding.frozenProjects(projectId)).to.be.true;
    });

    it("approver can unfreeze project", async function () {
      // freeze
      await crowdfunding.connect(approver1).emergencyFreeze(projectId);
      
      // unfreeze
      await crowdfunding.connect(approver1).unfreezeProject(projectId);
      
      const projectInfo = await crowdfunding.getProjectInfo(projectId);
      expect(projectInfo.status).to.equal(0); // ProjectStatus.Active
      expect(await crowdfunding.frozenProjects(projectId)).to.be.false;
    });

    it("not approver cannot freeze project", async function () {
      await expect(
        crowdfunding.connect(donor1).emergencyFreeze(projectId)
      ).to.be.revertedWith("not approver");
    });
  });

  describe("test platform management", function () {
    beforeEach(async function () {
      const duration = MIN_DURATION + 86400;
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test project"),
        ethers.utils.id("des"),
        false
      );
      await tx.wait();
    });

    it("manager can update platform fee", async function () {
      const newFee = 100; // 1%
      
      const tx = await crowdfunding.connect(feeManager).updatePlatformFee(newFee);
      
      await expect(tx)
        .to.emit(crowdfunding, "PlatformFeeUpdated")
        .withArgs(newFee);
      
      expect(await crowdfunding.platformFee()).to.equal(newFee);
    });

    it("fee cannot past 1%", async function () {
      const invalidFee = 101; // >1%
      
      await expect(
        crowdfunding.connect(feeManager).updatePlatformFee(invalidFee)
      ).to.be.revertedWith("Max 1%");
    });

    it("not fee maanger cannot manage", async function () {
      await expect(
        crowdfunding.connect(owner).updatePlatformFee(100)
      ).to.be.revertedWith("not fee manager");
    });

    it("fee manager can add institution", async function () {
      const testInstitution = donor1.address;
      
      const tx = await crowdfunding.connect(feeManager).setVerifiedInstitution(testInstitution, true);
      
      await expect(tx)
        .to.emit(crowdfunding, "InstitutionVerified")
        .withArgs(testInstitution, true);
      
      expect(await crowdfunding.verifiedInstitutions(testInstitution)).to.be.true;
    });

    it("manager can remove institution", async function () {
      const testInstitution = donor1.address;
      
      // add
      await crowdfunding.connect(feeManager).setVerifiedInstitution(testInstitution, true);
      
      // delete
      const tx = await crowdfunding.connect(feeManager).setVerifiedInstitution(testInstitution, false);
      
      await expect(tx)
        .to.emit(crowdfunding, "InstitutionVerified")
        .withArgs(testInstitution, false);
      
      expect(await crowdfunding.verifiedInstitutions(testInstitution)).to.be.false;
    });

     it("manager can add approver", async function () {
       const newApprover = donor1.address;
       
       const tx = await crowdfunding.connect(feeManager).addApprover(newApprover);
       
       await expect(tx)
         .to.emit(crowdfunding, "ApproverAdded")
         .withArgs(newApprover);
       
       //
       const addedApprover = await crowdfunding.approvers(2);
       expect(addedApprover).to.equal(newApprover);
     });

    it("manager can remove approver", async function () {
      const approverToRemove = approver1.address;
      
      const tx = await crowdfunding.connect(feeManager).removeApprover(approverToRemove);
      
      await expect(tx)
        .to.emit(crowdfunding, "ApproverRemoved")
        .withArgs(approverToRemove);
      
      //check state
      const approverArray = await crowdfunding.approvers(0);
      expect(approverArray).to.not.include(approverToRemove);
    });

    it("manager can set required approval", async function () {
      const newRequiredApprovals = 3;
      
      await crowdfunding.connect(feeManager).setRequiredApprovals(newRequiredApprovals);
      
      expect(await crowdfunding.requiredApprovals()).to.equal(newRequiredApprovals);
    });
  });

  describe("set env for direct payment to institutions", function () {
    let projectId;
    
    beforeEach(async function () {
      const duration = MIN_DURATION + 86400;
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test project"),
        ethers.utils.id("des"),
        false
      );
      await tx.wait();
      projectId = 0;
      
      await crowdfunding.connect(donor1).donate(projectId, {
        value: FUNDING_GOAL
      });
      
      await crowdfunding.connect(feeManager).setVerifiedInstitution(donor2.address, true);
    });

    it("directly pay", async function () {
      const institution = donor2.address;
      const paymentAmount = ethers.utils.parseEther("3");
      const initialInstitutionBalance = await ethers.provider.getBalance(institution);
      const initialTreasuryBalance = await ethers.provider.getBalance(treasury.address);
      
      const tx = await crowdfunding.directPayment(projectId, institution, paymentAmount);
      const receipt = await tx.wait();
      
      await expect(tx)
        .to.emit(crowdfunding, "DirectPaymentExecuted")
        .withArgs(projectId, institution, paymentAmount);
      
      // check balacne reduced
      const projectInfo = await crowdfunding.getProjectInfo(projectId);
      expect(projectInfo.amountRaised).to.equal(FUNDING_GOAL.sub(paymentAmount));
      
      //fee calculation
      const expectedFee = paymentAmount.mul(PLATFORM_FEE).div(BASIS_POINTS);
      const expectedNetAmount = paymentAmount.sub(expectedFee);
      
      const finalInstitutionBalance = await ethers.provider.getBalance(institution);
      
      expect(finalInstitutionBalance.sub(initialInstitutionBalance)).to.be.closeTo(
        expectedNetAmount,
        ethers.utils.parseEther("0.01")
      );
      
      const finalTreasuryBalance = await ethers.provider.getBalance(treasury.address);
      expect(finalTreasuryBalance).to.equal(initialTreasuryBalance.add(expectedFee));
    });

    it("cannot pay to not verified institution", async function () {
      const unverifiedInstitution = donor1.address; // 未验证
      
      await expect(
        crowdfunding.directPayment(projectId, unverifiedInstitution, ethers.utils.parseEther("1"))
      ).to.be.revertedWith("not verified institution");
    });

    it("only creator can directly pay", async function () {
      const institution = donor2.address;
      
      await expect(
        crowdfunding.connect(donor1).directPayment(projectId, institution, ethers.utils.parseEther("1"))
      ).to.be.revertedWith("not creator");
    });

  });

  describe("some operations that ensure transparency", function () {
    let projectId;
    
    beforeEach(async function () {
      const duration = MIN_DURATION + 86400;
      const tx = await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("test proj"),
        ethers.utils.id("des"),
        false
      );
      await tx.wait();
      projectId = 0;
    });

    it("creator update proejct info", async function () {
      const updatesHash = ethers.utils.id("update info");
      
      const tx = await crowdfunding.updateProjectInfo(projectId, updatesHash);
      
      await expect(tx)
        .to.emit(crowdfunding, "ProjectUpdated")
        .withArgs(projectId, updatesHash);
    });

    it("creator can record expense", async function () {
      const expenseTypeHash = String("hello");
      const amount = ethers.utils.parseEther("2");
      const receiptHash = ethers.utils.id("receipt123");
      
      const tx = await crowdfunding.recordExpense(projectId, expenseTypeHash, amount, receiptHash);
      
      await expect(tx)
        .to.emit(crowdfunding, "ExpenseRecorded")
        .withArgs(projectId, expenseTypeHash, amount, receiptHash);
      
      // check hash used
      expect(await crowdfunding.usedHashes(receiptHash)).to.be.true;
    });

    it("cannot use used hash", async function () {
      const expenseTypeHash = ethers.utils.id("expense 1");
      const amount = ethers.utils.parseEther("2");
      const receiptHash = ethers.utils.id("receipt123");
      
      //first
      await crowdfunding.recordExpense(projectId, expenseTypeHash, amount, receiptHash);
      
      // second revert
      await expect(
        crowdfunding.recordExpense(projectId, expenseTypeHash, amount, receiptHash)
      ).to.be.revertedWith("receipt used");
    });

    it("creator finalize project", async function () {
    
      await crowdfunding.connect(donor1).donate(projectId, {
        value: FUNDING_GOAL
      });
      
      await expect(
        crowdfunding.finalizeProject(projectId)
      ).to.be.revertedWith("deadline not passed");
    });

    it("check project expense", async function () {
      // record expenses
      const receiptHash1 = ethers.utils.id("receipt1");
      const receiptHash2 = ethers.utils.id("receipt2");
      
      await crowdfunding.recordExpense(projectId, ethers.utils.id("test1"), ethers.utils.parseEther("1"), receiptHash1);
      await crowdfunding.recordExpense(projectId, ethers.utils.id("test2"), ethers.utils.parseEther("2"), receiptHash2);
      
      const expenses = await crowdfunding.getProjectExpenses(projectId);
      expect(expenses.length).to.equal(2);
    });
  });

  describe("multi projects test", function () {
    it("can create multiple projects", async function () {
      const duration = MIN_DURATION + 86400;
      
      // first project
      await crowdfunding.createProject(
        FUNDING_GOAL,
        duration,
        ethers.utils.id("p1"),
        ethers.utils.id("d1"),
        true
      );
      
      // second project
      await crowdfunding.createProject(
        FUNDING_GOAL.mul(2),
        duration,
        ethers.utils.id("p2"),
        ethers.utils.id("d2"),
        false
      );
      
      expect(await crowdfunding.projectCount()).to.equal(2);
      
      const project1Info = await crowdfunding.getProjectInfo(0);
      const project2Info = await crowdfunding.getProjectInfo(1);
      
      expect(project1Info.fundingGoal).to.equal(FUNDING_GOAL);
      expect(project2Info.fundingGoal).to.equal(FUNDING_GOAL.mul(2));
      expect(project1Info.allowAnonymous).to.be.true;
      expect(project2Info.allowAnonymous).to.be.false;
    });

  });

  function anyValue() {
    return true;
  }
});