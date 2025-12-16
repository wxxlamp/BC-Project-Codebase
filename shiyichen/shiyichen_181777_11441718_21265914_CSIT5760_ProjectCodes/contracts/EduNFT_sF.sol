// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title EduNFT: Academic Work Certification & Trading
 * @notice
 *  - Authors submit academic works (contentHash + URI).
 *  - Verifiers (e.g., universities/supervisors) review and mint NFTs.
 *  - On-chain record of author, verifier, timestamp, and work hash.
 *  - ERC2981 is used for royalties (paid to the author).
 *  - A simple listing / buying marketplace is included.
 *
 *  For simplicity and easier testing, this contract uses _mint and _transfer
 *  (no _safeMint / _safeTransfer).
 */

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/common/ERC2981.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract EduNFT is ERC721, ERC2981, Ownable, ReentrancyGuard {
    // ================================
    // 1. Roles and global parameters
    // ================================

    /// @notice Admin is the owner() from Ownable.
    mapping(address => bool) public isVerifier;

    /// @notice Default royalty in basis points (BPS), 10000 = 100%.
    uint96 private _defaultRoyaltyBps;

    /// @notice Global pause flag for submission and trading.
    bool public paused;

    /// @notice Pull payment balances: ETH owed to each address.
    mapping(address => uint256) public pendingBalances;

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
    // 2. Submission and review process
    // ================================

    struct Submission {
        address author;         // Work author (who submitted)
        bytes32 contentHash;    // Hash of the work
        string initialURI;      // URI at submission time
        bool exists;
        bool processed;
        bool approved;
        string rejectReason;
        uint256 createdAt;
        address verifier;
        uint256 tokenId;        // tokenId after approval & mint
    }

    struct Listing {
        address seller;
        uint256 price;
        bool active;
    }

    uint256 private _nextSubmissionId = 1;
    uint256 private _nextTokenId = 1;

    mapping(uint256 => Submission) public submissions; // submissionId => Submission
    mapping(uint256 => Listing) public listings;       // tokenId => Listing
    mapping(uint256 => string) private _tokenURIs;     // tokenId => URI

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

    /**
     * @notice Emitted when a buy() call succeeds.
     * @param tokenId        The NFT being bought.
     * @param buyer          The buyer address.
     * @param seller         The seller address.
     * @param price          The listing price (in wei).
     * @param royaltyAmount  The royalty amount (in wei) accounted.
     * @param royaltyReceiver The address that will receive the royalty.
     *
     * Note: In pull-payment mode, ETH is not paid immediately here.
     * Amounts are credited to pendingBalances and must be withdrawn.
     */
    event Bought(
        uint256 indexed tokenId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        uint256 royaltyAmount,
        address royaltyReceiver
    );

    event Withdrawn(address indexed account, uint256 amount);

    // ================================
    // 4. Constructor
    // ================================

    constructor(uint96 defaultRoyaltyBps_)
        ERC721("EduNFT", "EDU")
        Ownable(msg.sender)
    {
        require(defaultRoyaltyBps_ <= 10_000, "EduNFT: invalid bps");

        _defaultRoyaltyBps = defaultRoyaltyBps_;
        // Set a default royalty receiver; will be overridden per-token on mint.
        _setDefaultRoyalty(address(this), defaultRoyaltyBps_);

        emit DefaultRoyaltyBpsSet(0, defaultRoyaltyBps_);
    }

    // ================================
    // 5. Admin management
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
    // 6. Submission and review flow
    // ================================

    /**
     * @notice Authors submit a work with a content hash and an initial URI.
     */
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
     * @notice Verifier approves a submission and mints an NFT.
     * @dev Uses _mint (not _safeMint) for simplicity.
     *      If `author` is zero, falls back to the original submission author.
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

        // Resolve author
        if (author == address(0)) {
            author = sub.author;
        } else {
            require(author == sub.author, "EduNFT: author mismatch");
        }
        require(author != address(0), "EduNFT: zero author");

        tokenId = _nextTokenId++;

        // Mark submission as processed & approved
        sub.processed = true;
        sub.approved = true;
        sub.verifier = msg.sender;
        sub.tokenId = tokenId;

        // Mint NFT to the author (no safeMint for simplicity)
        _mint(author, tokenId);
        _setTokenURI(tokenId, tokenURI_);

        // Configure per-token royalty for the author
        if (_defaultRoyaltyBps > 0) {
            _setTokenRoyalty(tokenId, author, _defaultRoyaltyBps);
        }

        emit WorkApprovedAndMinted(submissionId, tokenId, author, msg.sender);
    }

    /**
     * @notice Verifier rejects a submission with a reason.
     */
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
    // 7. Simple marketplace (listing / buying)
    // ================================

    /**
     * @notice Owner of a token can list it for sale at a fixed price.
     */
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

    /**
     * @notice Seller or admin can cancel a listing.
     */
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

    /**
     * @notice Buyer purchases a listed NFT.
     * @dev Pull-payment pattern:
     *      - Funds are not immediately sent to seller/royaltyReceiver.
     *      - Instead, they are credited to `pendingBalances`.
     *      - Recipients must call withdraw() to claim their ETH.
     *
     *      This greatly reduces reentrancy risk and separates
     *      token logic from payment logic.
     */
    function buy(uint256 tokenId) external payable whenNotPaused nonReentrant {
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

        // 2) EFFECTS: update listing state and transfer NFT BEFORE payments
        listing.active = false;
        listing.seller = address(0);
        listing.price = 0;

        // Transfer NFT to buyer (internal state change)
        _transfer(seller, msg.sender, tokenId);

        // 3) Pull-payment accounting: credit balances instead of sending ETH now

        if (royaltyAmount > 0 && royaltyReceiver != address(0)) {
            pendingBalances[royaltyReceiver] += royaltyAmount;
        }

        if (sellerAmount > 0) {
            pendingBalances[seller] += sellerAmount;
        }

        if (refund > 0) {
            pendingBalances[msg.sender] += refund;
        }

        emit Bought(
            tokenId,
            msg.sender,        // buyer
            seller,            // seller
            price,
            royaltyAmount,
            royaltyReceiver
        );
    }

    /**
     * @notice Withdraw accumulated ETH from pull-payment balances.
     * @dev Uses nonReentrant and low-level call with a require check.
     */
    function withdraw() external nonReentrant {
        uint256 amount = pendingBalances[msg.sender];
        require(amount > 0, "EduNFT: nothing to withdraw");

        pendingBalances[msg.sender] = 0;

        (bool ok, ) = payable(msg.sender).call{value: amount}("");
        require(ok, "EduNFT: withdraw failed");

        emit Withdrawn(msg.sender, amount);
    }

    // ================================
    // 8. Internal token URI management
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
    // 9. Interface support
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
