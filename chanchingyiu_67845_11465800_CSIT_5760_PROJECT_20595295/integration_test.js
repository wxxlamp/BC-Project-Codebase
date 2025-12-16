const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Academic Certificate System - Integration Tests", function () {
  let deployer, institution, student, verifier, other;
  let GovernanceToken, governanceToken;
  let FeeManager, feeManager;
  let InstitutionRegistry, institutionRegistry;
  let CertificateNFT, certificateNFT;
  let ZKVerifier, zkVerifier;
  let Endorsement, endorsement;
  const initialSupply = ethers.utils.parseEther("1000000"); // 1,000,000 tokens

  beforeEach(async function () {
    [deployer, institution, student, verifier, other] = await ethers.getSigners();

    // Deploy GovernanceToken
    GovernanceToken = await ethers.getContractFactory("GovernanceToken", deployer);
    governanceToken = await GovernanceToken.deploy(ethers.utils.parseEther("1000000"));
    await governanceToken.deployed();

    // Deploy FeeManager
    FeeManager = await ethers.getContractFactory("FeeManager", deployer);
    feeManager = await FeeManager.deploy(governanceToken.address);
    await feeManager.deployed();

    // Deploy InstitutionRegistry
    InstitutionRegistry = await ethers.getContractFactory("InstitutionRegistry", deployer);
    institutionRegistry = await InstitutionRegistry.deploy(governanceToken.address);
    await institutionRegistry.deployed();

    // Deploy CertificateNFT with 'institution' address as the institution
    CertificateNFT = await ethers.getContractFactory("CertificateNFT", deployer);
    certificateNFT = await CertificateNFT.deploy(institution.address, institutionRegistry.address, feeManager.address);
    await certificateNFT.deployed();

    // Deploy ZKVerifier
    ZKVerifier = await ethers.getContractFactory("ZKVerifier", deployer);
    const dummyKey = ethers.utils.toUtf8Bytes("verification-key");
    zkVerifier = await ZKVerifier.deploy(certificateNFT.address, institutionRegistry.address, feeManager.address, dummyKey);
    await zkVerifier.deployed();

    // Deploy Endorsement
    Endorsement = await ethers.getContractFactory("Endorsement", deployer);
    endorsement = await Endorsement.deploy();
    await endorsement.deployed();

    // Mint governance tokens to institution, verifier and student (deployer is owner so can mint)
    const mintToInstitution = ethers.utils.parseEther("5000");
    const mintToVerifier = ethers.utils.parseEther("2000");
    const mintToStudent = ethers.utils.parseEther("1000");
    await governanceToken.connect(deployer).mint(institution.address, mintToInstitution);
    await governanceToken.connect(deployer).mint(verifier.address, mintToVerifier);
    await governanceToken.connect(deployer).mint(student.address, mintToStudent);
  });

  it("happy path: register institution, mint certificate, verify proof, fees collected, soulbound enforced", async function () {
    const minimumStake = await institutionRegistry.minimumStake();
    // Approve and register institution (institution must approve registry to pull stake)
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await expect(institutionRegistry.connect(institution).register(minimumStake))
      .to.emit(institutionRegistry, "InstitutionRegistered")
      .withArgs(institution.address, minimumStake);

    expect(await institutionRegistry.isRegistered(institution.address)).to.equal(true);

    // Institution approves FeeManager to collect fee for mint
    const feeAmount = await feeManager.getFeeAmount();
    await governanceToken.connect(institution).approve(feeManager.address, feeAmount);

    // Mint certificate to student
    const metadata = "ipfs://QmStudentCertificateMetadataHash";
    const tx = await certificateNFT.connect(institution).mint(student.address, metadata);
    await tx.wait();

    // The first tokenId minted should be 1 (tokenIdCounter started at 1)
    const tokenId = 1;
    expect(await certificateNFT.ownerOf(tokenId)).to.equal(student.address);
    expect(await certificateNFT.getMetadata(tokenId)).to.equal(metadata);

    const studentReputation = await certificateNFT.getStudentReputation(student.address);
    expect(studentReputation).to.equal(50); // minted adds 50

    const certCount = await certificateNFT.getStudentCertificateCount(student.address);
    expect(certCount).to.equal(1);

    // FeeManager should have collected one fee (from mint)
    let totalFees = await feeManager.totalFeesCollected();
    expect(totalFees).to.equal(feeAmount);

    // Soulbound: student cannot transfer certificate
    await expect(
      certificateNFT.connect(student)["safeTransferFrom(address,address,uint256)"](student.address, other.address, tokenId)
    ).to.be.revertedWith("Soulbound: non-transferable");

    // Setup verifier to pay fee for verification: approve FeeManager
    await governanceToken.connect(verifier).approve(feeManager.address, feeAmount);

    // Verify proof (simplified): verifier calls verifyProof with certificateId, student address and metadata
    await expect(zkVerifier.connect(verifier).verifyProof(tokenId, student.address, metadata))
      .to.emit(zkVerifier, "ProofVerified")
      .withArgs(verifier.address, tokenId, true);

    // Check verified mapping
    expect(await zkVerifier.verifiedProofs(tokenId)).to.equal(true);

    // FeeManager should have collected another fee (one at mint, one at verify)
    totalFees = await feeManager.totalFeesCollected();
    expect(totalFees).to.equal(feeAmount.mul(2));
  });

  it("mint should fail when institution reputation is too low", async function () {
    // First register institution normally
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);

    // Lower institution reputation (only deployer / owner can call updateReputation)
    await institutionRegistry.connect(deployer).updateReputation(institution.address, 10);

    // Approve FeeManager
    const feeAmount = await feeManager.getFeeAmount();
    await governanceToken.connect(institution).approve(feeManager.address, feeAmount);

    // Attempt to mint should revert due to reputation threshold
    await expect(certificateNFT.connect(institution).mint(student.address, "meta"))
      .to.be.revertedWith("Institution reputation too low");
  });

  it("verifyProof should fail on metadata mismatch", async function () {
    // Register institution and mint a certificate first
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);

    // Approve fee manager and mint
    const feeAmount = await feeManager.getFeeAmount();
    await governanceToken.connect(institution).approve(feeManager.address, feeAmount);
    const metadata = "ipfs://QmCorrectMetadata";
    await certificateNFT.connect(institution).mint(student.address, metadata);
    const tokenId = 1;

    // Verifier approves fee manager so fee could be collected if reached that point
    await governanceToken.connect(verifier).approve(feeManager.address, feeAmount);

    // Try to verify with wrong metadata
    await expect(zkVerifier.connect(verifier).verifyProof(tokenId, student.address, "ipfs://WRONG"))
      .to.be.revertedWith("Metadata mismatch");
  });

  it("verifyProof should fail when caller hasn't approved FeeManager (insufficient allowance)", async function () {
    // Register institution and mint certificate
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);

    const feeAmount = await feeManager.getFeeAmount();
    await governanceToken.connect(institution).approve(feeManager.address, feeAmount);
    const metadata = "ipfs://QmMeta";
    await certificateNFT.connect(institution).mint(student.address, metadata);
    const tokenId = 1;

    // Verifier DID NOT approve FeeManager (no allowance)
    // Attempting to verify should revert when FeeManager.transferFrom is called
    await expect(zkVerifier.connect(verifier).verifyProof(tokenId, student.address, metadata))
      .to.be.reverted; // generic revert; underlying ERC20 transferFrom will revert due to insufficient allowance
  });

  // --- Additional tests from more.integration.test.js ---

  it("distribute rewards and withdraw fees (owner flows)", async function () {
    // Register institution
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);
    expect(await institutionRegistry.isRegistered(institution.address)).to.equal(true);

    // Approve FeeManager and mint certificate
    const feeAmount = await feeManager.getFeeAmount();
    await governanceToken.connect(institution).approve(feeManager.address, feeAmount);
    const metadata = "ipfs://reward-test-meta";
    await certificateNFT.connect(institution).mint(student.address, metadata);
    const tokenId = 1;

    // Verifier approves and verifies (collects another fee)
    await governanceToken.connect(verifier).approve(feeManager.address, feeAmount);
    await zkVerifier.connect(verifier).verifyProof(tokenId, student.address, metadata);

    // At this point FeeManager.totalFeesCollected == feeAmount * 2
    const totalFeesBefore = await feeManager.totalFeesCollected();
    expect(totalFeesBefore).to.equal(feeAmount.mul(2));

    // Owner distributes a reward to student of feeAmount
    await expect(
      feeManager.connect(deployer).distributeRewards(
        [student.address],
        [feeAmount]
      )
    ).to.emit(feeManager, "RewardDistributed").withArgs(student.address, feeAmount);

    // Student should have received tokens from FeeManager
    const studentBalance = await governanceToken.balanceOf(student.address);
    // student had initial mintToStudent, and then received reward feeAmount
    expect(studentBalance).to.equal(ethers.utils.parseEther("1000").add(feeAmount));

    // totalFeesCollected decreased by feeAmount
    expect(await feeManager.totalFeesCollected()).to.equal(feeAmount);

    // Now owner withdraws remaining fees
    const ownerBalanceBefore = await governanceToken.balanceOf(deployer.address);
    await feeManager.connect(deployer).withdrawFees();
    const ownerBalanceAfter = await governanceToken.balanceOf(deployer.address);
    expect(ownerBalanceAfter.sub(ownerBalanceBefore)).to.equal(feeAmount);

    // totalFeesCollected should now be zero
    expect(await feeManager.totalFeesCollected()).to.equal(0);
  });

  it("revoked certificate cannot be verified", async function () {
    // Register institution and mint certificate
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);

    const feeAmount = await feeManager.getFeeAmount();
    await governanceToken.connect(institution).approve(feeManager.address, feeAmount);
    const metadata = "ipfs://revoke-test-meta";
    await certificateNFT.connect(institution).mint(student.address, metadata);
    const tokenId = 1;

    // Revoke certificate
    await certificateNFT.connect(institution).revoke(tokenId);
    expect(await certificateNFT.isValid(tokenId)).to.equal(false);

    // verifier approves FeeManager so that fee collection would be attempted if other checks passed
    await governanceToken.connect(verifier).approve(feeManager.address, feeAmount);

    // Attempt to verify should revert with "Certificate invalid"
    await expect(
      zkVerifier.connect(verifier).verifyProof(tokenId, student.address, metadata)
    ).to.be.revertedWith("Certificate invalid");
  });

  it("slashing deactivates institution and prevents minting afterwards", async function () {
    // Register institution with minimumStake
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);
    const instBefore = await institutionRegistry.getInstitution(institution.address);
    expect(instBefore.isActive).to.equal(true);

    // Owner slashes full stake => institution becomes deactivated
    await expect(
      institutionRegistry.connect(deployer).slash(institution.address, minimumStake)
    ).to.emit(institutionRegistry, "InstitutionSlashed");

    const instAfter = await institutionRegistry.getInstitution(institution.address);
    expect(instAfter.isActive).to.equal(false);

    // Now institution tries to mint and should revert due to not registered
    await governanceToken.connect(institution).approve(feeManager.address, await feeManager.getFeeAmount());
    await expect(
      certificateNFT.connect(institution).mint(student.address, "meta-after-slash")
    ).to.be.revertedWith("Institution not registered");
  });

  it("endorsement flow: endorse, counts, and single-endorsement restriction", async function () {
    // Two different endorsers endorse certificateId 42
    const certId = 42;
    const weightA = 10;
    const weightB = 5;

    // Endorser A endorses
    await expect(endorsement.connect(institution).endorse(certId, weightA))
      .to.emit(endorsement, "Endorsed")
      .withArgs(institution.address, certId, weightA);

    // Endorser B endorses
    await expect(endorsement.connect(student).endorse(certId, weightB))
      .to.emit(endorsement, "Endorsed")
      .withArgs(student.address, certId, weightB);

    // Validate counts and total weight
    expect(await endorsement.getEndorsementCount(certId)).to.equal(2);
    expect(await endorsement.getTotalWeight(certId)).to.equal(weightA + weightB);

    // institution cannot endorse again
    await expect(endorsement.connect(institution).endorse(certId, 1)).to.be.revertedWith("Already endorsed");
  });

  it("governance token burn reduces caller balance", async function () {
    // student has some initial tokens from setup
    const initial = await governanceToken.balanceOf(student.address);
    const burnAmount = ethers.utils.parseEther("100");

    // student burns tokens
    await governanceToken.connect(student).burn(burnAmount);

    const after = await governanceToken.balanceOf(student.address);
    expect(after).to.equal(initial.sub(burnAmount));
  });

  it("incrementCertificates (owner-only) updates institution struct", async function () {
    // Check initial certificatesIssued (default struct)
    let inst = await institutionRegistry.getInstitution(institution.address);
    expect(inst.certificatesIssued).to.equal(0);

    // only owner can call incrementCertificates
    await expect(institutionRegistry.connect(deployer).incrementCertificates(institution.address))
      .to.not.be.reverted;

    inst = await institutionRegistry.getInstitution(institution.address);
    expect(inst.certificatesIssued).to.equal(1);

    // non-owner cannot call
    await expect(institutionRegistry.connect(institution).incrementCertificates(institution.address))
      .to.be.reverted;
  });

  it("vote: only registered institution may vote; others rejected", async function () {
    // Unregistered student tries to vote => revert
    await expect(institutionRegistry.connect(student).vote(other.address, true)).to.be.revertedWith("Not an institution");

    // Register institution and then vote succeeds
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);

    await expect(institutionRegistry.connect(institution).vote(other.address, true))
      .to.emit(institutionRegistry, "VoteCast")
      .withArgs(institution.address, other.address, true);
  });

  it("getStudentCertificates returns correct array after multiple mints", async function () {
    // Register institution
    const minimumStake = await institutionRegistry.minimumStake();
    await governanceToken.connect(institution).approve(institutionRegistry.address, minimumStake);
    await institutionRegistry.connect(institution).register(minimumStake);

    const feeAmount = await fee_manager_or_feeAmount();

    // Approve fee manager for multiple mints
    await governance_token_approve_multiple(institution, feeAmount.mul(3));

    // Mint three certificates
    const meta1 = "meta1";
    const meta2 = "meta2";
    const meta3 = "meta3";
    await certificateNFT.connect(institution).mint(student.address, meta1); // id 1
    await certificateNFT.connect(institution).mint(student.address, meta2); // id 2
    await certificateNFT.connect(institution).mint(student.address, meta3); // id 3

    const list = await certificateNFT.getStudentCertificates(student.address);
    expect(list.length).to.equal(3);
    expect(list[0]).to.equal(1);
    expect(list[1]).to.equal(2);
    expect(list[2]).to.equal(3);

    const count = await certificateNFT.getStudentCertificateCount(student.address);
    expect(count).to.equal(3);
  });
});

// Helper functions used in tests where we prefer call wrappers (defined outside describe for clarity)
async function fee_manager_or_feeAmount() {
  // This placeholder will be replaced by calling the feeManager instance within tests.
  // Kept here so test file remains a single combined file; tests call actual feeManager directly in other cases.
  throw new Error("Helper placeholder should not be called directly");
}

// These helper placeholders are kept for readability but actual tests prefer direct calls in the describe block.
// If you want to refactor tests to use helpers, move helper implementations inside the describe scope and reference local variables.
async function governance_token_approve_multiple(_account, _amount) {
  throw new Error("Helper placeholder should not be called directly");
}