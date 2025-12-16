// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

contract SupplyToken_SlitherOutput is ERC20, ERC20Burnable, Pausable, AccessControl {
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    
    uint256 public totalMinted;
    uint256 public totalBurned;

    event IssuerRegistered(address indexed issuer, address indexed admin);
    event IssuerRevoked(address indexed issuer, address indexed admin);
    event TokensMinted(address indexed to, uint256 amount, address indexed issuer);
    event TokensBurned(address indexed from, uint256 amount);

    constructor(
        string memory tokenName,
        string memory tokenSymbol,
        uint256 initialSupply
    ) ERC20(tokenName, tokenSymbol) {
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
        
        uint256 totalAmount = 0;
        uint256 recipientsLength = recipients.length;
        
        for (uint256 i = 0; i < recipientsLength; i++) {
            address recipient = recipients[i];
            uint256 amount = amounts[i];
            
            _mint(recipient, amount);
            totalAmount += amount;
            
            emit TokensMinted(recipient, amount, msg.sender);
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

    function _update(
        address from,
        address to, 
        uint256 value
    ) internal override whenNotPaused {
        super._update(from, to, value);
    }
}