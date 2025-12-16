const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("ToolRentalPlatform", function () {
  let ToolRentalPlatform, MockToken;
  let toolRental, mockToken;
  let owner, toolOwner, renter, other;

  // Helper: move time forward in Hardhat (for testing rental duration)
  const timeTravel = async (seconds) => {
    await ethers.provider.send("evm_increaseTime", [seconds]);
    await ethers.provider.send("evm_mine");
  };

  beforeEach(async function () {
    [owner, toolOwner, renter, other] = await ethers.getSigners();

    // Deploy Mock RMB Token (1 token = 1 RMB)
    MockToken = await ethers.getContractFactory("MockToken");
    mockToken = await MockToken.deploy();
    await mockToken.waitForDeployment();

    // Mint tokens to users for testing
    await mockToken.transfer(toolOwner.address, ethers.parseEther("1000"));
    await mockToken.transfer(renter.address, ethers.parseEther("1000"));

    // Deploy Tool Rental Platform
    ToolRentalPlatform = await ethers.getContractFactory("ToolRentalPlatform");
    toolRental = await ToolRentalPlatform.deploy(await mockToken.getAddress(), { from: owner });
    await toolRental.waitForDeployment();
  });

  describe("Deployment", function () {
    it("Should set the correct token address", async function () {
      expect(await toolRental.rentalToken()).to.equal(await mockToken.getAddress());
    });

    it("Should set owner correctly", async function () {
      expect(await toolRental.owner()).to.equal(owner.address);
    });
  });

  describe("Register Tool", function () {
    it("Should allow tool owner to register a tool", async function () {
      await toolRental.connect(toolOwner).registerTool(
        "Electric Drill Model X",
        ethers.parseEther("200"), // deposit = 200 RMB
        ethers.parseEther("10")   // rent = 10 RMB/hour
      );

      const tool = await toolRental.tools(1);
      expect(tool.owner).to.equal(toolOwner.address);
      expect(tool.info).to.equal("Electric Drill Model X");
      expect(tool.depositAmount).to.equal(ethers.parseEther("200"));
      expect(tool.rentPerHour).to.equal(ethers.parseEther("10"));
      expect(tool.exists).to.be.true;
    });

    it("Should revert if deposit or rent is zero", async function () {
      await expect(
        toolRental.connect(toolOwner).registerTool("Bad Tool", 0, ethers.parseEther("10"))
      ).to.be.revertedWith("ToolRentalPlatform: invalid deposit or rent");

      await expect(
        toolRental.connect(toolOwner).registerTool("Bad Tool", ethers.parseEther("100"), 0)
      ).to.be.revertedWith("ToolRentalPlatform: invalid deposit or rent");
    });
  });

  describe("Apply for Rental", function () {
    beforeEach(async function () {
      // Register a tool first
      await toolRental.connect(toolOwner).registerTool(
        "Drill",
        ethers.parseEther("200"),
        ethers.parseEther("10")
      );
    });

    it("Should lock deposit when applying for rental", async function () {
      const initialBalance = await mockToken.balanceOf(renter.address);
      const deposit = ethers.parseEther("200");

      // Approve platform to spend renter's tokens
      await mockToken.connect(renter).approve(await toolRental.getAddress(), deposit);

      // Apply for 5-hour rental
      await toolRental.connect(renter).applyForRental(1, 5);

      // Check deposit was transferred to contract
      const contractBalance = await mockToken.balanceOf(await toolRental.getAddress());
      expect(contractBalance).to.equal(deposit);

      // Check application status
      const app = await toolRental.applications(1);
      expect(app.requester).to.equal(renter.address);
      expect(app.toolId).to.equal(1n);
      expect(app.rentalHours).to.equal(5n);
      expect(app.status).to.equal(0); // Pending = 0
    });

    it("Should revert if tool does not exist", async function () {
      await expect(
        toolRental.connect(renter).applyForRental(999, 1)
      ).to.be.revertedWith("ToolRentalPlatform: tool not registered");
    });

    it("Should revert if rental hours <= 0", async function () {
      await mockToken.connect(renter).approve(await toolRental.getAddress(), ethers.parseEther("200"));
      await expect(
        toolRental.connect(renter).applyForRental(1, 0)
      ).to.be.revertedWith("ToolRentalPlatform: rental duration must be > 0");
    });
  });

  describe("Approve Rental", function () {
    beforeEach(async function () {
      await toolRental.connect(toolOwner).registerTool("Drill", ethers.parseEther("200"), ethers.parseEther("10"));
      await mockToken.connect(renter).approve(await toolRental.getAddress(), ethers.parseEther("200"));
      await toolRental.connect(renter).applyForRental(1, 3);
    });

    it("Should allow only tool owner to approve", async function () {
      await expect(
        toolRental.connect(other).approveRental(1)
      ).to.be.revertedWith("ToolRentalPlatform: not tool owner");

      await toolRental.connect(toolOwner).approveRental(1);
      const rental = await toolRental.rentals(1);
      expect(rental.renter).to.equal(renter.address);
      expect(rental.status).to.equal(0); // Active = 0
      expect(rental.startTime).to.be.gt(0);
    });
  });

  describe("Confirm Return - Normal", function () {
    beforeEach(async function () {
      await toolRental.connect(toolOwner).registerTool("Drill", ethers.parseEther("200"), ethers.parseEther("10"));
      await mockToken.connect(renter).approve(await toolRental.getAddress(), ethers.parseEther("200"));
      await toolRental.connect(renter).applyForRental(1, 2);
      await toolRental.connect(toolOwner).approveRental(1);
    });

    it("Should refund excess deposit and pay rent on normal return", async function () {
      // Wait 1.5 hours → rounded up to 2 hours
      await timeTravel(1.5 * 60 * 60);

      const ownerInitial = await mockToken.balanceOf(toolOwner.address);
      const renterInitial = await mockToken.balanceOf(renter.address);

      // Confirm normal return
      await toolRental.connect(toolOwner).confirmReturn(1, true);

      const ownerFinal = await mockToken.balanceOf(toolOwner.address);
      const renterFinal = await mockToken.balanceOf(renter.address);

      // Rent = 2 hours * 10 = 20 RMB
      // Deposit = 200 → refund = 180
      expect(ownerFinal - ownerInitial).to.equal(ethers.parseEther("20"));
      expect(renterFinal - renterInitial).to.equal(ethers.parseEther("180"));

      const rental = await toolRental.rentals(1);
      expect(rental.status).to.equal(1); // Completed = 1
    });
  });

  describe("Confirm Return - Disputed", function () {
    beforeEach(async function () {
      await toolRental.connect(toolOwner).registerTool("Drill", ethers.parseEther("200"), ethers.parseEther("10"));
      await mockToken.connect(renter).approve(await toolRental.getAddress(), ethers.parseEther("200"));
      await toolRental.connect(renter).applyForRental(1, 2);
      await toolRental.connect(toolOwner).approveRental(1);
      await timeTravel(3 * 60 * 60); // 3 hours used
    });

    it("Should freeze deposit and mark as disputed", async function () {
      await toolRental.connect(toolOwner).confirmReturn(1, false);

      const rental = await toolRental.rentals(1);
      expect(rental.status).to.equal(2); // Disputed = 2

      // Contract still holds full deposit
      const contractBalance = await mockToken.balanceOf(await toolRental.getAddress());
      expect(contractBalance).to.equal(ethers.parseEther("200"));
    });

    it("Only owner can arbitrate dispute", async function () {
      await toolRental.connect(toolOwner).confirmReturn(1, false);

      // Non-owner tries to arbitrate → should revert with custom error
      await expect(
        toolRental.connect(other).arbitrateDispute(1, ethers.parseEther("50"))
      ).to.be.revertedWithCustomError(toolRental, "OwnableUnauthorizedAccount");

      // Record balances BEFORE arbitration
      const ownerInitial = await mockToken.balanceOf(toolOwner.address);
      const renterInitial = await mockToken.balanceOf(renter.address);

      // Owner arbitrates: give 150 to owner, 50 back to renter
      await toolRental.connect(owner).arbitrateDispute(1, ethers.parseEther("150"));

      // Check final balances
      const ownerFinal = await mockToken.balanceOf(toolOwner.address);
      const renterFinal = await mockToken.balanceOf(renter.address);

      // Owner gets +150, renter gets +50 (from the locked 200 deposit)
      expect(ownerFinal - ownerInitial).to.equal(ethers.parseEther("150"));
      expect(renterFinal - renterInitial).to.equal(ethers.parseEther("50"));

      const rental = await toolRental.rentals(1);
      expect(rental.status).to.equal(1); // Completed
    });
  });
});