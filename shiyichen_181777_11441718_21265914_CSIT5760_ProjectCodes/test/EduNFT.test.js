const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("EduNFT Integration Flow (Simple Happy Path)", function () {
  let EduNFT;
  let edunft;
  let owner, verifier, author, buyer;

  beforeEach(async () => {
    [owner, verifier, author, buyer] = await ethers.getSigners();

    EduNFT = await ethers.getContractFactory("EduNFT");
    edunft = await EduNFT.deploy(500); // default royalty 5%
    await edunft.deployed();
  });

  it("should run a complete end-to-end flow successfully", async () => {
    // ------------------------------------------------------------
    // 1. owner adds verifier
    // ------------------------------------------------------------
    await edunft.connect(owner).addVerifier(verifier.address);
    expect(await edunft.isVerifier(verifier.address)).to.equal(true);

    // ------------------------------------------------------------
    // 2. author submits work
    // ------------------------------------------------------------
    const hash = ethers.utils.keccak256(
      ethers.utils.toUtf8Bytes("paper1")
    );

    const tx = await edunft
      .connect(author)
      .submitWork(hash, "ipfs://initialMeta");

    const receipt = await tx.wait();

    const submittedEvent = receipt.events.find(
      (e) => e.event === "WorkSubmitted"
    );
    const submissionId = submittedEvent.args.submissionId;

    // ------------------------------------------------------------
    // 3. verifier approves and mints NFT
    // ------------------------------------------------------------
    const mintTx = await edunft
      .connect(verifier)
      .approveAndMint(
        submissionId,
        ethers.constants.AddressZero,
        "ipfs://finalMeta"
      );

    const mintReceipt = await mintTx.wait();
    const mintedEvent = mintReceipt.events.find(
      (e) => e.event === "WorkApprovedAndMinted"
    );

    const tokenId = mintedEvent.args.tokenId;

    expect(await edunft.ownerOf(tokenId)).to.equal(author.address);

    // ------------------------------------------------------------
    // 4. author lists NFT for sale
    // ------------------------------------------------------------
    const price = ethers.utils.parseEther("1"); // 1 ETH
    await edunft.connect(author).listForSale(tokenId, price);

    let listing = await edunft.listings(tokenId);
    expect(listing.active).to.equal(true);

    // ------------------------------------------------------------
    // 5. buyer buys NFT
    // ------------------------------------------------------------
    await edunft.connect(buyer).buy(tokenId, { value: price });

    // Ownership should transfer
    expect(await edunft.ownerOf(tokenId)).to.equal(buyer.address);

    // Listing should be inactive
    listing = await edunft.listings(tokenId);
    expect(listing.active).to.equal(false);
  });
});
