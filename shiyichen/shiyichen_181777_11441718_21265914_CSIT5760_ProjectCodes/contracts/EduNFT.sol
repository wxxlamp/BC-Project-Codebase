// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title EduNFT: Academic Work Certification & Trading
 * @notice
 *  - Author submits an academic work (contentHash + URI).
 *  - Verifier (e.g., university / supervisor) reviews and mints the NFT.
 *  - The chain records author, verifier, timestamp, and work hash.
 *  - Uses ERC2981 for royalty distribution to the author.
 *  - Provides a simple on-chain listing and trading mechanism.
 *
 *  We intentionally use _mint / _transfer instead of _safeMint / _safeTransfer
 *  to keep the logic simple and easier to read and test in Remix.
 */

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/common/ERC2981.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract EduNFT is ERC721, ERC2981, Ownable, ReentrancyGuard {
    // ================================
    // 1. Roles & Configuration
    // ================================

    /// @notice Admin = owner() from Ownable
    /// @notice Verifier whitelist
    mapping(address => bool) public isVerifier;

    /// @notice Default royalty (in BPS, 10000 = 100%)
    uint96 private _defaultRoyaltyBps;

    /// @notice Global pause flag
    bool public paused;

    modifier onlyAdmin() {
        require(msg.sender == owner(), "EduNFT: not admin");
        _;
    }

    modifier onlyVerifier() {
        require(isVerifier[msg.sender], "EduNFT: not verifier");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "EduNFT: paused");
        _;
    }

    // ================================
    // 2. Submission Review Workflow
    // ================================

    struct Submission {
        address author;         // Work author
        bytes32 contentHash;    // Hash of the work
        string initialURI;      // URI at submission time
        bool exists;
        bool processed;
        bool approved;
        string rejectReason;
        uint256 createdAt;
        address verifier;
        uint256 tokenId;        // tokenId minted after approval
    }

    struct Listing {
        address seller;
        uint256 price;
        bool active;
    }

    uint256 private _nextSubmissionId = 1;
    uint256 private _nextTokenId = 1;

    // submissionId => Submission
    mapping(uint256 => Submission) public submissions;
    // tokenId => Listing
    mapping(uint256 => Listing) public listings;
    // tokenId => URI
    mapping(uint256 => string) private _tokenURIs;

    // ================================
    // 3. Events
    // ================================

    event VerifierAdded(address indexed verifier);
    event VerifierRemoved(address indexed verifier);
    event DefaultRoyaltyBpsSet(uint96 oldBps, uint96 newBps);
    event Paused(bool paused);

    event WorkSubmitted(
        uint256 indexed submissionId,
        address indexed author,
        bytes32 indexed contentHash,
        string uri
    );

    event WorkApprovedAndMinted(
        uint256 indexed submissionId,
        uint256 indexed tokenId,
        address indexed author,
        address verifier
    );

    event WorkRejected(
        uint256 indexed submissionId,
        address indexed verifier,
        string reason
    );

    event Listed(
        uint256 indexed tokenId,
        address indexed seller,
        uint256 price
    );

    event ListingCancelled(uint256 indexed tokenId);

    event Bought(
        uint256 indexed tokenId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        uint256 royaltyAmount,
        address royaltyReceiver
    );

    // ================================
    // 4. Constructor
    // ================================

    constructor(uint96 defaultRoyaltyBps_)
        ERC721("EduNFT", "EDU")
        Ownable(msg.sender)
    {
        require(defaultRoyaltyBps_ <= 10_000, "EduNFT: invalid bps");

        _defaultRoyaltyBps = defaultRoyaltyBps_;
        // Set a default royalty as a fallback; token-level royalty will be used in practice
        _setDefaultRoyalty(address(this), defaultRoyaltyBps_);

        emit DefaultRoyaltyBpsSet(0, defaultRoyaltyBps_);
    }

    // ================================
    // 5. Admin Management Functions
    // ================================

    function addVerifier(address v) external onlyAdmin {
        require(v != address(0), "EduNFT: zero address");
        require(!isVerifier[v], "EduNFT: already verifier");
        isVerifier[v] = true;
        emit VerifierAdded(v);
    }

    function removeVerifier(address v) external onlyAdmin {
        require(isVerifier[v], "EduNFT: not verifier");
        isVerifier[v] = false;
        emit VerifierRemoved(v);
    }

    function setDefaultRoyaltyBps(uint96 bps) external onlyAdmin {
        require(bps <= 10_000, "EduNFT: invalid bps");
        uint96 old = _defaultRoyaltyBps;
        _defaultRoyaltyBps = bps;
        _setDefaultRoyalty(address(this), bps);
        emit DefaultRoyaltyBpsSet(old, bps);
    }

    function pause(bool p) external onlyAdmin {
        paused = p;
        emit Paused(p);
    }

    // ================================
    // 6. Submission & Review Flow
    // ================================

    function submitWork(bytes32 contentHash, string calldata uri)
        external
        whenNotPaused
        returns (uint256 submissionId)
    {
        require(contentHash != bytes32(0), "EduNFT: empty hash");

        submissionId = _nextSubmissionId++;
        submissions[submissionId] = Submission({
            author: msg.sender,
            contentHash: contentHash,
            initialURI: uri,
            exists: true,
            processed: false,
            approved: false,
            rejectReason: "",
            createdAt: block.timestamp,
            verifier: address(0),
            tokenId: 0
        });

        emit WorkSubmitted(submissionId, msg.sender, contentHash, uri);
    }

    /**
     * @notice Verifier approves a submission and mints the NFT.
     * @dev Uses _mint instead of _safeMint.
     */
    function approveAndMint(
        uint256 submissionId,
        address author,
        string calldata tokenURI_
    )
        external
        onlyVerifier
        whenNotPaused
        returns (uint256 tokenId)
    {
        Submission storage sub = submissions[submissionId];
        require(sub.exists, "EduNFT: no submission");
        require(!sub.processed, "EduNFT: already processed");

        if (author == address(0)) {
            author = sub.author;
        } else {
            require(author == sub.author, "EduNFT: author mismatch");
        }
        require(author != address(0), "EduNFT: zero author");

        tokenId = _nextTokenId++;

        sub.processed = true;
        sub.approved = true;
        sub.verifier = msg.sender;
        sub.tokenId = tokenId;

        // Direct mint, not using safe variants
        _mint(author, tokenId);
        _setTokenURI(tokenId, tokenURI_);

        // Set token-level royalty with the author as the receiver
        if (_defaultRoyaltyBps > 0) {
            _setTokenRoyalty(tokenId, author, _defaultRoyaltyBps);
        }

        emit WorkApprovedAndMinted(submissionId, tokenId, author, msg.sender);
    }

    function reject(uint256 submissionId, string calldata reason)
        external
        onlyVerifier
        whenNotPaused
    {
        Submission storage sub = submissions[submissionId];
        require(sub.exists, "EduNFT: no submission");
        require(!sub.processed, "EduNFT: already processed");

        sub.processed = true;
        sub.approved = false;
        sub.rejectReason = reason;
        sub.verifier = msg.sender;

        emit WorkRejected(submissionId, msg.sender, reason);
    }

    // ================================
    // 7. Simple Listing Marketplace (_transfer only)
    // ================================

    function listForSale(uint256 tokenId, uint256 price)
        external
        whenNotPaused
    {
        require(ownerOf(tokenId) == msg.sender, "EduNFT: not owner");
        require(price > 0, "EduNFT: price must be > 0");

        listings[tokenId] = Listing({
            seller: msg.sender,
            price: price,
            active: true
        });

        emit Listed(tokenId, msg.sender, price);
    }

    function cancelListing(uint256 tokenId) external {
        Listing storage listing = listings[tokenId];
        require(listing.active, "EduNFT: not listed");

        require(
            msg.sender == listing.seller || msg.sender == owner(),
            "EduNFT: not seller/admin"
        );

        listing.active = false;
        emit ListingCancelled(tokenId);
    }

    function buy(uint256 tokenId) external payable nonReentrant {
        Listing storage listing = listings[tokenId];
        require(listing.active, "EduNFT: not listed");

        address seller = listing.seller;
        uint256 price = listing.price;
        require(msg.value >= price, "EduNFT: insufficient payment");
        require(seller != msg.sender, "EduNFT: cannot buy own NFT");

        // 1) Compute royalty & amounts (no external calls here)
        (address royaltyReceiver, uint256 royaltyAmount) =
            royaltyInfo(tokenId, price);

        uint256 sellerAmount = price - royaltyAmount;
        uint256 refund = msg.value - price;

        // 2) EFFECTS: update state BEFORE any external call
        listing.active = false;
        listing.seller = address(0);
        listing.price = 0;

        // Transfer NFT to buyer (internal state change)
        _transfer(seller, msg.sender, tokenId);

        // 3) INTERACTIONS: perform ETH transfers with low-level call

        // Pay royalty (if any)
        if (royaltyAmount > 0 && royaltyReceiver != address(0)) {
            (bool royaltyOk, ) = payable(royaltyReceiver)
                .call{value: royaltyAmount}("");
            require(royaltyOk, "EduNFT: royalty payment failed");
        }

        // Pay seller
        if (sellerAmount > 0) {
            (bool sellerOk, ) = payable(seller).call{value: sellerAmount}("");
            require(sellerOk, "EduNFT: seller payment failed");
        }

        // Refund extra ETH to buyer (if they overpaid)
        if (refund > 0) {
            (bool refundOk, ) = payable(msg.sender).call{value: refund}("");
            require(refundOk, "EduNFT: refund failed");
        }

        emit Bought(
            tokenId,
            seller,
            msg.sender,
            price,
            royaltyAmount,
            royaltyReceiver
        );
    }

    // ================================
    // 8. Internal URI Logic
    // ================================

    function _setTokenURI(uint256 tokenId, string memory uri_) internal {
        _tokenURIs[tokenId] = uri_;
    }

    function tokenURI(uint256 tokenId)
        public
        view
        override
        returns (string memory)
    {
        address owner_ = _ownerOf(tokenId);
        require(owner_ != address(0), "EduNFT: nonexistent token");
        return _tokenURIs[tokenId];
    }

    // ================================
    // 9. Interface Support
    // ================================

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC2981)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
