// test/CertificateRegistry.test.js
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("CertificateRegistry", function () {
  let CertificateRegistry;
  let registry;
  let owner, admin, issuer, recipient, other;
  
  beforeEach(async function () {
    [owner, admin, issuer, recipient, other] = await ethers.getSigners();
    
    CertificateRegistry = await ethers.getContractFactory("CertificateRegistry");
    registry = await CertificateRegistry.deploy();
    await registry.waitForDeployment();
    
    await registry.grantRole(await registry.ADMIN_ROLE(), admin.address);
  });
  
  describe("Role Management", function () {
    it("Should set deployer as admin", async function () {
      expect(await registry.hasRole(await registry.DEFAULT_ADMIN_ROLE(), owner.address)).to.be.true;
    });
    
    it("Should allow admin to register issuers", async function () {
      await registry.connect(admin).registerIssuer(issuer.address);
      expect(await registry.hasRole(await registry.ISSUER_ROLE(), issuer.address)).to.be.true;
    });
    
    it("Should not allow non-admin to register issuers", async function () {
      await expect(
        registry.connect(other).registerIssuer(issuer.address)
      ).to.be.reverted;
    });
  });
  
  describe("Certificate Issuance", function () {
    beforeEach(async function () {
      await registry.connect(admin).registerIssuer(issuer.address);
    });
    
    it("Should issue certificate successfully", async function () {
      const certificateHash = "QmXyz123...";
      const expiryDate = Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60; // 1 year
      
      await expect(
        registry.connect(issuer).issueCertificate(
          recipient.address,
          certificateHash,
          expiryDate
        )
      ).to.emit(registry, "CertificateIssued");
    });
    
    it("Should reject invalid recipient address", async function () {
      await expect(
        registry.connect(issuer).issueCertificate(
          ethers.ZeroAddress,
          "QmXyz123...",
          0
        )
      ).to.be.revertedWith("Invalid recipient address");
    });
  });
  
  describe("Certificate Verification", function () {
    let certificateId;
    const certificateHash = "QmXyz123...";
    const expiryDate = Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60;
    
    beforeEach(async function () {
      await registry.connect(admin).registerIssuer(issuer.address);
      
      const tx = await registry.connect(issuer).issueCertificate(
        recipient.address,
        certificateHash,
        expiryDate
      );
      const receipt = await tx.wait();
      certificateId = 1;
    });
    
    it("Should verify valid certificate", async function () {
      const verification = await registry.verifyCertificate(certificateId);
      
      expect(verification.valid).to.be.true;
      expect(verification.issuer).to.equal(issuer.address);
      expect(verification.recipient).to.equal(recipient.address);
      expect(verification.hash).to.equal(certificateHash);
      expect(verification.revoked).to.be.false;
    });
    
    it("Should show revoked certificate as invalid", async function () {
      await registry.connect(issuer).revokeCertificate(certificateId, "Fraud detected");
      
      const verification = await registry.verifyCertificate(certificateId);
      expect(verification.valid).to.be.false;
      expect(verification.revoked).to.be.true;
    });
  });
  
  describe("Certificate Revocation", function () {
    let certificateId;
    
    beforeEach(async function () {
      await registry.connect(admin).registerIssuer(issuer.address);
      
      await registry.connect(issuer).issueCertificate(
        recipient.address,
        "QmXyz123...",
        0
      );
      certificateId = 1;
    });
    
    it("Should allow issuer to revoke certificate", async function () {
      await expect(
        registry.connect(issuer).revokeCertificate(certificateId, "Error in issuance")
      ).to.emit(registry, "CertificateRevoked");
    });
    
    it("Should allow admin to revoke certificate", async function () {
      await expect(
        registry.connect(admin).revokeCertificate(certificateId, "Admin revocation")
      ).to.emit(registry, "CertificateRevoked");
    });
    
    it("Should not allow unauthorized revocation", async function () {
      await expect(
        registry.connect(other).revokeCertificate(certificateId, "Unauthorized")
      ).to.be.revertedWith("Not authorized to revoke");
    });
  });
  
  describe("Holder Functions", function () {
    beforeEach(async function () {
      await registry.connect(admin).registerIssuer(issuer.address);
      
      for (let i = 0; i < 3; i++) {
        await registry.connect(issuer).issueCertificate(
          recipient.address,
          `QmHash${i}`,
          0
        );
      }
    });
    
    it("Should return all certificates for a holder", async function () {
      const certificates = await registry.getCertificatesByHolder(recipient.address);
      expect(certificates).to.have.lengthOf(3);
    });
  });
});