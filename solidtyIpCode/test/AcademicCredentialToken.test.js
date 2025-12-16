const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("AcademicCredentialToken", function () {
  let token;
  let owner;
  let institution1;
  let institution2;
  let student1;
  let student2;
  let verifier;

  const ISSUANCE_FEE = ethers.parseEther("0.01");
  const VERIFICATION_FEE = ethers.parseEther("0.001");
  const TOKENS_PER_CREDENTIAL = ethers.parseEther("100");

  beforeEach(async function () {
    [owner, institution1, institution2, student1, student2, verifier] = await ethers.getSigners();

    const AcademicCredentialToken = await ethers.getContractFactory("AcademicCredentialToken");
    token = await AcademicCredentialToken.deploy(ISSUANCE_FEE, VERIFICATION_FEE);
    await token.waitForDeployment();
  });

  describe("Deployment", function () {
    it("Should set the right owner with admin role", async function () {
      const ADMIN_ROLE = await token.ADMIN_ROLE();
      expect(await token.hasRole(ADMIN_ROLE, owner.address)).to.be.true;
    });

    it("Should have correct token name and symbol", async function () {
      expect(await token.name()).to.equal("AcademicCredentialToken");
      expect(await token.symbol()).to.equal("ACT");
    });

    it("Should set correct fees", async function () {
      expect(await token.credentialIssuanceFee()).to.equal(ISSUANCE_FEE);
      expect(await token.verificationFee()).to.equal(VERIFICATION_FEE);
    });
  });

  describe("Institution Management", function () {
    it("Should register institution successfully", async function () {
      await token.registerInstitution(
        institution1.address,
        "MIT",
        "REG-001"
      );

      const inst = await token.getInstitutionInfo(institution1.address);
      expect(inst.name).to.equal("MIT");
      expect(inst.isActive).to.be.true;

      const INSTITUTION_ROLE = await token.INSTITUTION_ROLE();
      expect(await token.hasRole(INSTITUTION_ROLE, institution1.address)).to.be.true;
    });

    it("Should fail if non-admin tries to register institution", async function () {
      await expect(
        token.connect(student1).registerInstitution(
          institution1.address,
          "MIT",
          "REG-001"
        )
      ).to.be.reverted;
    });

    it("Should revoke institution successfully", async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      await token.revokeInstitution(institution1.address);

      const inst = await token.getInstitutionInfo(institution1.address);
      expect(inst.isActive).to.be.false;
    });
  });

  describe("Token Minting (ERC20)", function () {
    it("Should mint tokens to address", async function () {
      const mintAmount = ethers.parseEther("1000");
      await token.mint(student1.address, mintAmount);

      expect(await token.balanceOf(student1.address)).to.equal(mintAmount);
    });

    it("Should fail if non-minter tries to mint", async function () {
      await expect(
        token.connect(student1).mint(student2.address, ethers.parseEther("100"))
      ).to.be.reverted;
    });

    it("Should allow burning tokens", async function () {
      const mintAmount = ethers.parseEther("1000");
      await token.mint(student1.address, mintAmount);

      const burnAmount = ethers.parseEther("100");
      await token.connect(student1).burn(burnAmount);

      expect(await token.balanceOf(student1.address)).to.equal(mintAmount - burnAmount);
    });
  });

  describe("Credential Issuance", function () {
    beforeEach(async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
    });

    it("Should issue credential and mint tokens to student", async function () {
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "Computer Science",
        "A",
        { value: ISSUANCE_FEE }
      );

      expect(await token.balanceOf(student1.address)).to.equal(TOKENS_PER_CREDENTIAL);
      expect(await token.getTotalCredentials()).to.equal(1);

      const studentCreds = await token.getStudentCredentials(student1.address);
      expect(studentCreds.length).to.equal(1);
    });

    it("Should fail if insufficient fee paid", async function () {
      await expect(
        token.connect(institution1).issueCredential(
          student1.address,
          "Bachelor",
          "Computer Science",
          "A",
          { value: ethers.parseEther("0.001") }
        )
      ).to.be.revertedWith("Insufficient issuance fee");
    });

    it("Should issue credential with details", async function () {
      const expiryDate = Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60;
      const ipfsHash = "QmTest123";

      await token.connect(institution1).issueCredentialWithDetails(
        student1.address,
        "Master",
        "Data Science",
        "A+",
        expiryDate,
        ipfsHash,
        { value: ISSUANCE_FEE }
      );

      const cred = await token.connect(institution1).getCredentialDetails(1);
      expect(cred.ipfsHash).to.equal(ipfsHash);
      expect(cred.expiryDate).to.equal(expiryDate);
    });

    it("Should track institution statistics", async function () {
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "CS",
        "A",
        { value: ISSUANCE_FEE }
      );

      const inst = await token.getInstitutionInfo(institution1.address);
      expect(inst.credentialsIssued).to.equal(1);
    });
  });

  describe("Credential Verification", function () {
    beforeEach(async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "CS",
        "A",
        { value: ISSUANCE_FEE }
      );
    });

    it("Should verify credential exists and is valid", async function () {
      const [exists, isValid] = await token.verifyCredential(1);
      expect(exists).to.be.true;
      expect(isValid).to.be.true;
    });

    it("Should verify with fee and increment count", async function () {
      const tx = await token.connect(verifier).verifyCredentialWithFee(1, {
        value: VERIFICATION_FEE
      });
      
      await tx.wait();
      
      // Check the credential was verified by checking the event or state
      const cred = await token.connect(institution1).getCredentialDetails(1);
      expect(cred.verificationCount).to.equal(1);
    });

    it("Should fail verification with insufficient fee", async function () {
      await expect(
        token.connect(verifier).verifyCredentialWithFee(1, {
          value: ethers.parseEther("0.0001")
        })
      ).to.be.revertedWith("Insufficient verification fee");
    });
  });

  describe("Permission Management", function () {
    beforeEach(async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "CS",
        "A",
        { value: ISSUANCE_FEE }
      );
    });

    it("Should grant view permission", async function () {
      await token.connect(student1).grantViewPermission(1, verifier.address);
      
      const cred = await token.connect(verifier).getCredentialDetails(1);
      expect(cred.student).to.equal(student1.address);
    });

    it("Should grant temporary access", async function () {
      const duration = 7 * 24 * 60 * 60; // 7 days
      await token.connect(student1).grantTemporaryAccess(1, verifier.address, duration);

      const cred = await token.connect(verifier).getCredentialDetails(1);
      expect(cred.student).to.equal(student1.address);
    });

    it("Should revoke view permission", async function () {
      await token.connect(student1).grantViewPermission(1, verifier.address);
      await token.connect(student1).revokeViewPermission(1, verifier.address);

      await expect(
        token.connect(verifier).getCredentialDetails(1)
      ).to.be.revertedWith("No permission to view credential details");
    });
  });

  describe("Credential Endorsement", function () {
    beforeEach(async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      await token.registerInstitution(institution2.address, "Stanford", "REG-002");
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "CS",
        "A",
        { value: ISSUANCE_FEE }
      );
    });

    it("Should allow institution to endorse credential", async function () {
      await token.connect(institution2).endorseCredential(1);

      const endorsements = await token.getCredentialEndorsements(1);
      expect(endorsements.length).to.equal(1);
      expect(endorsements[0]).to.equal(institution2.address);
    });

    it("Should not allow institution to endorse own credential", async function () {
      await expect(
        token.connect(institution1).endorseCredential(1)
      ).to.be.revertedWith("Cannot endorse own credential");
    });

    it("Should not allow duplicate endorsement", async function () {
      await token.connect(institution2).endorseCredential(1);
      
      await expect(
        token.connect(institution2).endorseCredential(1)
      ).to.be.revertedWith("Already endorsed");
    });
  });

  describe("Credential Revocation", function () {
    beforeEach(async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "CS",
        "A",
        { value: ISSUANCE_FEE }
      );
    });

    it("Should allow institution to revoke credential", async function () {
      await token.connect(institution1).revokeCredential(1);

      const [, isValid] = await token.verifyCredential(1);
      expect(isValid).to.be.false;
    });

    it("Should allow admin to revoke credential", async function () {
      await token.revokeCredential(1);

      const [, isValid] = await token.verifyCredential(1);
      expect(isValid).to.be.false;
    });
  });

  describe("Admin Functions", function () {
    it("Should update issuance fee", async function () {
      const newFee = ethers.parseEther("0.02");
      await token.updateIssuanceFee(newFee);

      expect(await token.credentialIssuanceFee()).to.equal(newFee);
    });

    it("Should update verification fee", async function () {
      const newFee = ethers.parseEther("0.002");
      await token.updateVerificationFee(newFee);

      expect(await token.verificationFee()).to.equal(newFee);
    });

    it("Should pause and unpause contract", async function () {
      await token.pause();

      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      
      await expect(
        token.connect(institution1).issueCredential(
          student1.address,
          "Bachelor",
          "CS",
          "A",
          { value: ISSUANCE_FEE }
        )
      ).to.be.reverted;

      await token.unpause();

      await expect(
        token.connect(institution1).issueCredential(
          student1.address,
          "Bachelor",
          "CS",
          "A",
          { value: ISSUANCE_FEE }
        )
      ).to.not.be.reverted;
    });

    it("Should withdraw funds", async function () {
      await token.registerInstitution(institution1.address, "MIT", "REG-001");
      await token.connect(institution1).issueCredential(
        student1.address,
        "Bachelor",
        "CS",
        "A",
        { value: ISSUANCE_FEE }
      );

      const balanceBefore = await ethers.provider.getBalance(owner.address);
      await token.withdrawFunds();
      const balanceAfter = await ethers.provider.getBalance(owner.address);

      expect(balanceAfter).to.be.gt(balanceBefore);
    });
  });
});
