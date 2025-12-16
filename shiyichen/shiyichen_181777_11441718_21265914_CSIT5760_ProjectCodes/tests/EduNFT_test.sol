// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "remix_tests.sol";      // Remix assertion library
import "../contracts/EduNFT.sol";         // Contract under test

/// @title EduNFT full-featured unit tests (Remix, Scheme C)
/// @notice
///  - No external Buyer contract
///  - Test contract has a constructor
///  - All comments and assert messages in English
///  - All prices/values in wei
///  - Covers:
///       * verifier management
///       * pause / unpause
///       * submit / approve / mint / reject
///       * royalty settings + royaltyInfo
///       * listing + cancel listing
///       * buy() failure paths:
///           - insufficient value
///           - same seller & buyer (cannot buy own NFT)
///           - not listed
///  - Due to Remix limitations (single msg.sender) and the contract
///    restriction `seller != msg.sender`, we cannot test a *successful*
///    buy() without a separate Buyer contract.
contract EduNFTTest {
    /// @dev EduNFT instance under test.
    EduNFT public edunft;

    /// @dev Example content hash reused in tests.
    bytes32 constant SAMPLE_HASH = keccak256("paper1");

    /// @dev Allow this test contract to receive ETH
    ///      (for scenarios where the contract is the seller and buy()
    ///       may attempt to send ETH back).
    receive() external payable {}

    /// @dev Constructor: deploy EduNFT and add this contract as verifier.
    constructor() {
        // Default royalty 5% (500 / 10000)
        edunft = new EduNFT(500);

        // Add this test contract as verifier so it can approve and reject.
        edunft.addVerifier(address(this));
    }

    /// ------------------------------------------------------------
    /// 1. Initial state
    /// ------------------------------------------------------------
    function testInitialState() public {
        Assert.equal(
            edunft.owner(),
            address(this),
            "Owner should be the test contract"
        );
        Assert.equal(
            edunft.paused(),
            false,
            "Contract should not be paused initially"
        );
        Assert.ok(
            edunft.isVerifier(address(this)),
            "Test contract should be a verifier"
        );
    }

    /// ------------------------------------------------------------
    /// 2. Verifier management (add / remove)
    /// ------------------------------------------------------------
    function testAddRemoveVerifier() public {
        address v = address(0x123456);

        // Add new verifier
        edunft.addVerifier(v);
        Assert.ok(edunft.isVerifier(v), "Verifier should be added");

        // Adding zero address should revert
        (bool ok, ) = address(edunft).call(
            abi.encodeWithSignature("addVerifier(address)", address(0))
        );
        Assert.ok(!ok, "Adding zero address as verifier should fail");

        // Remove verifier
        edunft.removeVerifier(v);
        Assert.ok(!edunft.isVerifier(v), "Verifier should be removed");
    }

    /// ------------------------------------------------------------
    /// 3. Pause / unpause + submitWork while paused
    /// ------------------------------------------------------------
    function testPauseAndSubmitFailure() public {
        edunft.pause(true);
        Assert.equal(edunft.paused(), true, "Pause flag should be true");

        // submitWork() should fail when paused
        (bool ok, ) = address(edunft).call(
            abi.encodeWithSignature(
                "submitWork(bytes32,string)",
                SAMPLE_HASH,
                "ipfs://paused_state"
            )
        );
        Assert.ok(!ok, "submitWork should fail when contract is paused");

        edunft.pause(false);
        Assert.equal(edunft.paused(), false, "Pause flag should be false");
    }

    /// ------------------------------------------------------------
    /// 4. Submit work + approveAndMint
    /// ------------------------------------------------------------
    function testSubmitAndApproveMint() public {
        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta1");

        (
            address author,
            bytes32 contentHash,
            string memory uri,
            bool exists,
            bool processed,
            bool approved,
            string memory rejectReason,
            uint256 createdAt,
            address verifier,
            uint256 mintedTokenId
        ) = edunft.submissions(sid);

        // Before approval
        Assert.equal(author, address(this), "Author mismatch");
        Assert.equal(contentHash, SAMPLE_HASH, "Content hash mismatch");
        Assert.equal(uri, "ipfs://meta1", "Initial URI mismatch");
        Assert.ok(exists, "Submission should exist");
        Assert.ok(!processed, "Submission should not be processed yet");
        Assert.ok(!approved, "Submission should not be approved yet");
        Assert.equal(verifier, address(0), "Verifier should be zero initially");
        Assert.equal(mintedTokenId, 0, "TokenId should be zero initially");
        Assert.ok(bytes(rejectReason).length == 0, "Reject reason should be empty");
        Assert.ok(createdAt > 0, "createdAt should be set");

        // Approve and mint, using author=0 (re-use submission author)
        uint256 tid = edunft.approveAndMint(sid, address(0), "ipfs://final1");

        // After approval
        (, , , , processed, approved, , , verifier, mintedTokenId) =
            edunft.submissions(sid);

        Assert.ok(processed, "Submission should be processed");
        Assert.ok(approved, "Submission should be approved");
        Assert.equal(verifier, address(this), "Verifier address mismatch");
        Assert.equal(mintedTokenId, tid, "Minted tokenId mismatch");

        // Check NFT ownership and tokenURI
        Assert.equal(
            edunft.ownerOf(tid),
            address(this),
            "Owner of minted token should be test contract"
        );
        Assert.equal(
            edunft.tokenURI(tid),
            "ipfs://final1",
            "tokenURI mismatch after mint"
        );
    }

    /// ------------------------------------------------------------
    /// 5. Reject submission
    /// ------------------------------------------------------------
    function testRejectSubmission() public {
        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta2");
        edunft.reject(sid, "not acceptable");

        (
            ,
            ,
            ,
            ,
            bool processed,
            bool approved,
            string memory reason,
            ,
            address verifier,
            uint256 tokenId
        ) = edunft.submissions(sid);

        Assert.ok(processed, "Submission should be processed after reject");
        Assert.ok(!approved, "Rejected submission should not be approved");
        Assert.equal(reason,"not acceptable", "Reject reason mismatch");
        Assert.equal(verifier, address(this), "Verifier mismatch");
        Assert.equal(tokenId, 0, "Rejected submission should not have tokenId");
    }

    /// ------------------------------------------------------------
    /// 6. Royalty settings + royaltyInfo
    /// ------------------------------------------------------------
    function testRoyaltySettingsAndInfo() public {
        // Set global default royalty to 8%.
        edunft.setDefaultRoyaltyBps(800);

        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta3");
        uint256 tid = edunft.approveAndMint(sid, address(0), "ipfs://final3");

        // For a sale price of 10000 wei, 8% royalty = 800 wei.
        (address receiver, uint256 amount) = edunft.royaltyInfo(tid, 10000);

        Assert.equal(
            receiver,
            address(this),
            "Royalty receiver should be the author (test contract)"
        );
        Assert.equal(amount, 800, "Royalty amount should be 800 wei");

        // Invalid royalty BPS (>10000) must revert
        (bool ok, ) = address(edunft).call(
            abi.encodeWithSignature(
                "setDefaultRoyaltyBps(uint96)",
                uint96(20000)
            )
        );
        Assert.ok(!ok, "Setting royalty BPS > 10000 should fail");
    }

    /// ------------------------------------------------------------
    /// 7. Listing and cancel listing
    /// ------------------------------------------------------------
    function testListAndCancelListing() public {
        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta4");
        uint256 tid = edunft.approveAndMint(sid, address(0), "ipfs://final4");

        uint256 price = 10; // 10 wei
        edunft.listForSale(tid, price);

        (address seller, uint256 listedPrice, bool active) =
            edunft.listings(tid);

        Assert.equal(seller, address(this), "Seller address mismatch");
        Assert.equal(listedPrice, price, "Listing price mismatch");
        Assert.ok(active, "Listing should be active");

        edunft.cancelListing(tid);

        (, , bool active2) = edunft.listings(tid);
        Assert.ok(!active2, "Listing should be inactive after cancel");
    }

    /// ------------------------------------------------------------
    /// 8. buy() failure: insufficient value
    /// ------------------------------------------------------------
    function testBuyFailsWithInsufficientValue() public {
        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta_buy1");
        uint256 tid = edunft.approveAndMint(sid, address(0), "ipfs://final_buy1");

        uint256 price = 20; // 20 wei
        edunft.listForSale(tid, price);

        // Call buy() with 0 wei => should fail at "insufficient payment".
        (bool ok, ) = address(edunft).call(
            abi.encodeWithSignature("buy(uint256)", tid)
        );
        Assert.ok(!ok, "buy() should fail with insufficient payment");
    }

    /// ------------------------------------------------------------
    /// 9. buy() failure: seller == buyer (cannot buy own NFT)
    /// ------------------------------------------------------------
    /// @notice
    ///  In this test, msg.sender is the test contract which is also
    ///  the token owner (seller). The contract under test has:
    ///      require(seller != msg.sender, "cannot buy own NFT");
    ///  so the call must fail. This gives us coverage of that branch.
    /// #value: 50
    function testBuyFailsWhenSellerIsBuyer() public payable {
        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta_buy2");
        uint256 tid = edunft.approveAndMint(sid, address(0), "ipfs://final_buy2");

        uint256 price = 30; // 30 wei
        edunft.listForSale(tid, price);

        // Here msg.sender is this test contract, which is also the owner.
        // value >= price, but seller == msg.sender → buy must revert.
        (bool ok, ) = address(edunft).call{value: 50}(
            abi.encodeWithSignature("buy(uint256)", tid)
        );
        Assert.ok(!ok, "buy() should fail when seller == msg.sender");
    }

    /// ------------------------------------------------------------
    /// 10. buy() failure: listing cancelled / not listed
    /// ------------------------------------------------------------
    /// #value: 40
    function testBuyFailsWhenNotListed() public payable {
        uint256 sid = edunft.submitWork(SAMPLE_HASH, "ipfs://meta_buy3");
        uint256 tid = edunft.approveAndMint(sid, address(0), "ipfs://final_buy3");

        uint256 price = 25; // 25 wei
        edunft.listForSale(tid, price);

        // Cancel listing first
        edunft.cancelListing(tid);

        // Now the token is not listed. Even with enough value, buy() must fail.
        (bool ok, ) = address(edunft).call{value: 40}(
            abi.encodeWithSignature("buy(uint256)", tid)
        );
        Assert.ok(!ok, "buy() should fail when token is not listed");
    }

    /// ------------------------------------------------------------
    /// 11. supportsInterface
    /// ------------------------------------------------------------
    function testSupportsInterface() public {
        bytes4 ERC721_ID = 0x80ac58cd;
        bytes4 ERC2981_ID = 0x2a55205a;

        Assert.ok(
            edunft.supportsInterface(ERC721_ID),
            "Contract should support ERC721"
        );
        Assert.ok(
            edunft.supportsInterface(ERC2981_ID),
            "Contract should support ERC2981"
        );
    }
}
