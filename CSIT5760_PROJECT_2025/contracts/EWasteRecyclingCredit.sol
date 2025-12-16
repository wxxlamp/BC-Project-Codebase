// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract EWasteRecyclingCredit is ERC20, AccessControl, ReentrancyGuard {
    bytes32 public constant RECYCLER_ROLE = keccak256("RECYCLER_ROLE");
    uint256 public immutable perCreditPrice; // 0.001 ETH = 1e15 wei
    uint256 public totalProcessedKg;
    uint256 public totalBurnedCredits;
    uint256 public totalMintedCredits;
    mapping(address => uint8) public recyclerRatings;
    mapping(address => mapping(bytes32 => bool)) public usedProofHashes;

    // Event Definitions
    event CreditsBought(address indexed buyer, uint256 amount, uint256 ethPaid, uint256 refund);
    event RecyclerRegistered(address indexed recycler);
    event CreditsMinted(address indexed recycler, uint256 kgProcessed, bytes32 proofHash);
    event RecyclerRated(address indexed recycler, uint8 rating);
    event CreditsRedeemed(address indexed user, uint256 amount);

    constructor() ERC20("E-Waste Recycling Credit", "EWC") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        perCreditPrice = 1e15; // 0.001 ETH per credit (no overflow risk in 0.8.30)
    }

    // Admin: Register Recycler
    function registerRecycler(address recycler) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(recycler != address(0), "Error: Invalid recycler address");
        require(!hasRole(RECYCLER_ROLE, recycler), "Error: Already a registered recycler");
        _grantRole(RECYCLER_ROLE, recycler);
        emit RecyclerRegistered(recycler);
    }

    // Admin: Rate Recycler
    function rateRecycler(address recycler, uint8 rating) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(hasRole(RECYCLER_ROLE, recycler), "Error: Not a registered recycler");
        require(rating >= 1 && rating <= 5, "Error: Rating must be 1-5");
        recyclerRatings[recycler] = rating;
        emit RecyclerRated(recycler, rating);
    }

    // Recycler: Mint Credits
    function mintCredits(uint256 kgProcessed, bytes32 proofHash) external onlyRole(RECYCLER_ROLE) {
        require(kgProcessed > 0, "Error: Processed weight must be positive");
        require(proofHash != bytes32(0), "Error: Proof hash is required");
        require(!usedProofHashes[msg.sender][proofHash], "Error: Proof hash already used");
        
        uint256 mintAmount = kgProcessed;
        _mint(msg.sender, mintAmount);
        totalProcessedKg += kgProcessed;
        totalMintedCredits += mintAmount;
        usedProofHashes[msg.sender][proofHash] = true;
        
        emit CreditsMinted(msg.sender, kgProcessed, proofHash);
    }

    // User: Buy Credits (Non-Reentrant)
    function buyCredits(uint256 amount) external payable nonReentrant {
        require(amount > 0, "Error: Amount must be positive");
        uint256 requiredETH = amount * perCreditPrice;
        require(msg.value >= requiredETH, "Error: Insufficient ETH sent");
        
        _mint(msg.sender, amount);
        totalMintedCredits += amount;
        
        // Refund Logic
        uint256 refund = msg.value - requiredETH;
        if (refund > 0) {
            (bool success, ) = payable(msg.sender).call{value: refund}("");
            require(success, "Error: ETH refund failed");
        }
        
        emit CreditsBought(msg.sender, amount, msg.value, refund);
    }

    // User: Transfer Credits
    function transferCredits(address to, uint256 amount) external returns (bool) {
        require(to != address(0), "Error: Invalid recipient address");
        require(balanceOf(msg.sender) >= amount, "Error: Insufficient balance");
        return transfer(to, amount);
    }

    // User: Redeem Credits (Burn)
    function redeemCredits(uint256 amount) external {
        require(amount > 0, "Error: Amount must be positive");
        require(balanceOf(msg.sender) >= amount, "Error: Insufficient balance");
        
        _burn(msg.sender, amount);
        totalBurnedCredits += amount;
        emit CreditsRedeemed(msg.sender, amount);
    }

    // Market Summary
    function getMarketSummary() external view returns (
        uint256 price, uint256 totalProcessed, uint256 totalMinted, uint256 totalBurned, uint256 circulating
    ) {
        price = perCreditPrice;
        totalProcessed = totalProcessedKg;
        totalMinted = totalMintedCredits;
        totalBurned = totalBurnedCredits;
        circulating = totalMinted - totalBurned;
    }

    // Reject Direct ETH Transfers
    receive() external payable {
        revert("Error: Do not send ETH directly. Use buyCredits() instead.");
    }
}