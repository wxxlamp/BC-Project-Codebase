// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

contract TieredMembershipToken is ERC20, AccessControl {
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    
    struct Tier {
        string name;
        uint256 minBalance; // Min tokens needed for tier qualification
    }
    
    Tier[] public tiers;
    uint256 public tokenPrice;    // Price per token in wei
    uint256 public maxSupply;     // Global max supply cap
    
    event AdminRoleGranted(address indexed admin);
    event MinterRoleGranted(address indexed minter);
    event TokensPurchased(address indexed buyer, uint256 amount, uint256 ethPaid);
    event TokensMinted(address indexed minter, address indexed to, uint256 amount);
    event TokensBurned(address indexed burner, address indexed from, uint256 amount);
    event TierPriceUpdated(address indexed admin, uint256 oldPrice, uint256 newPrice);
    event TokensTransferred(address indexed from, address indexed to, uint256 amount);
    
    constructor(
        string[] memory tierNames,
        uint256[] memory tierMinBalances,
        uint256 _tokenPrice,
        uint256 _maxSupply,
        address adminAddress,
        address minterAddress
    ) ERC20("AirlineMembershipToken", "AMT") {
        require(adminAddress != address(0) && minterAddress != address(0), "Invalid addresses");
        require(tierNames.length == tierMinBalances.length, "Tier data mismatch");
        require(_tokenPrice > 0, "Price must be > 0");
        require(_maxSupply > 0, "Max supply must be > 0");

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, adminAddress);
        _grantRole(MINTER_ROLE, minterAddress);

        emit AdminRoleGranted(adminAddress);
        emit MinterRoleGranted(minterAddress);

        // Set tiers, enforce ascending minBalances
        for(uint i = 0; i < tierNames.length; i++) {
            if(i > 0) {
                require(tierMinBalances[i] > tierMinBalances[i-1], "Tier minBalance must increase");
            }
            tiers.push(Tier(tierNames[i], tierMinBalances[i]));
        }

        tokenPrice = _tokenPrice;
        maxSupply = _maxSupply;
    }
    
    function buyTokens(uint256 amount) external payable {
        require(amount > 0, "Amount must be > 0");
        require(totalSupply() + amount <= maxSupply, "Exceeds max supply");
        uint256 totalCost = tokenPrice * amount;
        require(msg.value >= totalCost, "Insufficient ETH sent");

        _mint(msg.sender, amount);
        emit TokensPurchased(msg.sender, amount, totalCost);

        if(msg.value > totalCost) {
            payable(msg.sender).transfer(msg.value - totalCost);
        }
    }

    function mintTokens(address to, uint256 amount) external onlyRole(MINTER_ROLE) {
        require(to != address(0), "Invalid address");
        require(amount > 0, "Amount must be > 0");
        require(totalSupply() + amount <= maxSupply, "Exceeds max supply");

        _mint(to, amount);
        emit TokensMinted(msg.sender, to, amount);
    }

    function burnTokens(address from, uint256 amount) external onlyRole(MINTER_ROLE) {
        require(from != address(0), "Invalid address");
        require(amount > 0, "Amount > 0");
        require(balanceOf(from) >= amount, "Insufficient balance");

        _burn(from, amount);
        emit TokensBurned(msg.sender, from, amount);
    }

    function hasTierAccess(address user, uint8 tierId) external view returns (bool) {
        require(tierId < tiers.length, "Invalid tier");
        return balanceOf(user) >= tiers[tierId].minBalance;
    }

    function getTierInfo(uint8 tierId) external view returns (string memory name, uint256 minBalance) {
        require(tierId < tiers.length, "Invalid tier");
        Tier memory t = tiers[tierId];
        return (t.name, t.minBalance);
    }

    function updateTokenPrice(uint256 newPrice) external onlyRole(ADMIN_ROLE) {
        require(newPrice > 0, "Price must be > 0");
        uint256 oldPrice = tokenPrice;
        tokenPrice = newPrice;
        emit TierPriceUpdated(msg.sender, oldPrice, newPrice);
    }

    function transfer(address to, uint256 amount) public virtual override returns (bool) {
        emit TokensTransferred(msg.sender, to, amount);
        return super.transfer(to, amount);
    }
}
