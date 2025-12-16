// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title CarbonOffsetToken (COT)
 * @dev ERC20 token representing carbon credits with AccessControl-based authorization.
 *      Features:
 *      - Minting controlled by ISSUER_ROLE
 *      - Token purchasing with Ether
 *      - Retirement (burning) to offset carbon
 *      - Adjustable token price
 *      - Admin-controlled fund withdrawal
 *      - Market statistics for transparency
 */
contract CarbonOffsetToken is ERC20, ERC20Burnable, AccessControl {
    // Role definitions
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");

    // Token price (in wei per token)
    uint256 public tokenPrice;

    // Market statistics
    uint256 public totalRetired;
    uint256 public totalMinted;
    uint256 public issuerCount;

    // Events
    event TokensPurchased(address indexed buyer, uint256 amount, uint256 cost);
    event TokensRetired(address indexed account, uint256 amount);
    event PriceUpdated(uint256 oldPrice, uint256 newPrice);
    event IssuerAdded(address indexed account);
    event IssuerRemoved(address indexed account);
    event Withdraw(address indexed to, uint256 amount);

    /**
     * @dev Constructor initializes roles and sets initial price.
     * @param initialPrice Price per token in wei.
     *
     * The deployer becomes:
     * - DEFAULT_ADMIN_ROLE
     * - ADMIN_ROLE
     * - ISSUER_ROLE
     */
    constructor(uint256 initialPrice) ERC20("CarbonOffsetToken", "COT") {
        require(initialPrice > 0, "Price must be greater than zero");

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(ISSUER_ROLE, msg.sender);

        tokenPrice = initialPrice;
        issuerCount = 1;
    }

    /**
     * @dev Mint new tokens. Only addresses with ISSUER_ROLE can call this.
     * @param to Recipient address
     * @param amount Number of tokens to mint
     */
    function mint(address to, uint256 amount)
        external
        onlyRole(ISSUER_ROLE)
    {
        require(to != address(0), "Invalid address");
        require(amount > 0, "Amount must be greater than zero");

        _mint(to, amount);
        totalMinted += amount;
    }

    /**
     * @dev Add a new issuer. Only ADMIN_ROLE can call this.
     */
    function addIssuer(address account)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(account != address(0), "Zero address");
        require(!hasRole(ISSUER_ROLE, account), "Already an issuer");

        _grantRole(ISSUER_ROLE, account);
        issuerCount += 1;

        emit IssuerAdded(account);
    }

    /**
     * @dev Remove an issuer. Only ADMIN_ROLE can call this.
     */
    function removeIssuer(address account)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(hasRole(ISSUER_ROLE, account), "Address is not an issuer");

        _revokeRole(ISSUER_ROLE, account);
        issuerCount -= 1;

        emit IssuerRemoved(account);
    }

    /**
     * @dev Buy carbon credits by paying Ether.
     * Tokens must already be stored in the contract's balance.
     */
    function buyCredits(uint256 amount) external payable {
        require(amount > 0, "Amount must be greater than zero");

        uint256 cost = amount * tokenPrice;
        require(msg.value == cost, "Incorrect Ether amount");
        require(balanceOf(address(this)) >= amount, "Insufficient contract tokens");

        _transfer(address(this), msg.sender, amount);

        emit TokensPurchased(msg.sender, amount, cost);
    }

    /**
     * @dev Retire (burn) tokens permanently to offset carbon.
     */
    function retire(uint256 amount) external {
        require(amount > 0, "Amount must be greater than zero");

        _burn(msg.sender, amount);
        totalRetired += amount;

        emit TokensRetired(msg.sender, amount);
    }

    /**
     * @dev Admin can set a new token price.
     */
    function setPrice(uint256 newPrice)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(newPrice > 0, "Price must be greater than zero");

        uint256 oldPrice = tokenPrice;
        tokenPrice = newPrice;

        emit PriceUpdated(oldPrice, newPrice);
    }

    /**
     * @dev Withdraw Ether from the contract. Only ADMIN_ROLE can call this.
     */
    function withdraw(address payable to, uint256 amount)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(to != address(0), "Zero address");
        require(amount <= address(this).balance, "Insufficient contract balance");

        (bool success, ) = to.call{value: amount}("");
        require(success, "Ether transfer failed");

        emit Withdraw(to, amount);
    }

    /**
     * @dev Return market statistics.
     */
    function getMarketStats()
        external
        view
        returns (
            uint256 currentPrice,
            uint256 currentTotalSupply,
            uint256 totalRetiredAmount
        )
    {
        return (tokenPrice, totalSupply(), totalRetired);
    }

    /**
     * @dev Allow the contract to receive Ether.
     */
    receive() external payable {}
}
