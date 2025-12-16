// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/security/Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * Supply Chain Compliance Incentive Token
 * Features role-based minting, burning, and pausable transfers
 */
contract SupplyToken is ERC20, ERC20Burnable, Pausable, AccessControl {
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    
    uint256 public totalMinted;
    uint256 public totalBurned;

    event IssuerRegistered(address indexed issuer, address indexed admin);
    event IssuerRevoked(address indexed issuer, address indexed admin);
    event TokensMinted(address indexed to, uint256 amount, address indexed issuer);
    event TokensBurned(address indexed from, uint256 amount);

    constructor(
        string memory name,
        string memory symbol,
        uint256 initialSupply
    ) ERC20(name, symbol) {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ISSUER_ROLE, msg.sender);
        _grantRole(PAUSER_ROLE, msg.sender);

        if (initialSupply > 0) {
            _mint(msg.sender, initialSupply);
            totalMinted += initialSupply;
        }
    }

    function registerIssuer(address issuer) external onlyRole(DEFAULT_ADMIN_ROLE) {
        grantRole(ISSUER_ROLE, issuer);
        emit IssuerRegistered(issuer, msg.sender);
    }

    function revokeIssuer(address issuer) external onlyRole(DEFAULT_ADMIN_ROLE) {
        revokeRole(ISSUER_ROLE, issuer);
        emit IssuerRevoked(issuer, msg.sender);
    }

    function mintRewards(address to, uint256 amount) external onlyRole(ISSUER_ROLE) {
        _mint(to, amount);
        totalMinted += amount;
        emit TokensMinted(to, amount, msg.sender);
    }

    function mintBatch(
        address[] calldata recipients, 
        uint256[] calldata amounts
    ) external onlyRole(ISSUER_ROLE) {
        require(recipients.length == amounts.length, "Array length mismatch");
        require(recipients.length <= 100, "Batch too large");
        
        uint256 totalAmount;
        for (uint256 i = 0; i < recipients.length; i++) {
            _mint(recipients[i], amounts[i]);
            totalAmount += amounts[i];
            emit TokensMinted(recipients[i], amounts[i], msg.sender);
        }
        
        totalMinted += totalAmount;
    }

    function burn(uint256 amount) public override {
        super.burn(amount);
        totalBurned += amount;
        emit TokensBurned(msg.sender, amount);
    }

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    function getTokenSummary() external view returns (
        string memory,
        string memory, 
        uint8,
        uint256,
        uint256,
        uint256
    ) {
        return (
            name(),
            symbol(),
            decimals(),
            totalSupply(),
            totalMinted,
            totalBurned
        );
    }

    // Override transfer functions to include pausable check
    function _update(
        address from,
        address to, 
        uint256 value
    ) internal override whenNotPaused {
        super._update(from, to, value);
    }
}