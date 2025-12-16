// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/*
 * EduCred — Decentralized Learning Credit Token (ERC-20)
 * Features:
 * - ERC20 token with role-based admin (AccessControl)
 * - Registrar-minting, paid purchases at fixed wei price
 * - Redemption (burn) to record consumption/completion
 * - Pausable operations by admin
 * - Treasury payouts with non-reentrant withdrawals
 *
 * Notes:
 * - Token has 18 decimals. "amount" parameters are in the smallest unit.
 *   To buy/redeem 1 whole token, use amount = 1e18.
 */

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";           // <-- was security/
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";    // <-- was security/

contract EduCred is ERC20, ERC20Burnable, AccessControl, Pausable, ReentrancyGuard {
    // ===== Roles =====
    bytes32 public constant REGISTRAR_ROLE = keccak256("REGISTRAR_ROLE");
    bytes32 public constant TREASURER_ROLE = keccak256("TREASURER_ROLE");

    // ===== Pricing / Treasury =====
    uint256 public priceWei;          // price per 1 token unit (1e18 = 1 whole token)
    address public payout;            // ETH treasury address
    uint256 public totalRedeemed;     // cumulative redeemed (burned via redeem())

    // ===== Events =====
    event PriceUpdated(uint256 oldPriceWei, uint256 newPriceWei);
    event PayoutChanged(address indexed oldPayout, address indexed newPayout);
    event TokensPurchased(address indexed buyer, uint256 amount, uint256 value);
    event Redeemed(address indexed account, uint256 amount);

    constructor(uint256 initialPriceWei, address payoutTreasury)
        ERC20("EduCred", "EDC")
    {
        require(payoutTreasury != address(0), "Payout is zero");
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        priceWei = initialPriceWei;
        payout = payoutTreasury;
    }

    // ===== Admin helpers for roles =====
    function grantRegistrar(address account) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(REGISTRAR_ROLE, account);
    }

    function revokeRegistrar(address account) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _revokeRole(REGISTRAR_ROLE, account);
    }

    function grantTreasurer(address account) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(TREASURER_ROLE, account);
    }

    function revokeTreasurer(address account) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _revokeRole(TREASURER_ROLE, account);
    }

    // ===== Minting by registrar =====
    function mint(address to, uint256 amount) external whenNotPaused onlyRole(REGISTRAR_ROLE) {
        require(to != address(0), "Mint to zero");
        require(amount > 0, "Zero amount");
        _mint(to, amount);
    }

    // ===== Public purchase (exact ETH required) =====
    function buyTokens(uint256 amount) external payable whenNotPaused nonReentrant {
        require(amount > 0, "Zero amount");
        uint256 cost = amount * priceWei;
        require(msg.value == cost, "Incorrect ETH sent");
        _mint(msg.sender, amount);
        emit TokensPurchased(msg.sender, amount, msg.value);
        // ETH remains in contract until withdrawn by admin to payout
    }

    // (Convenience) Buy whole tokens by count (e.g., whole=1 => 1e18)
    function buyWholeTokens(uint256 whole) external payable whenNotPaused nonReentrant {
        require(whole > 0, "Zero whole");
        uint256 amount = whole * (10 ** decimals());
        uint256 cost = amount * priceWei;
        require(msg.value == cost, "Incorrect ETH sent");
        _mint(msg.sender, amount);
        emit TokensPurchased(msg.sender, amount, msg.value);
    }

    // ===== Redemption (burn) =====
    function redeem(uint256 amount) external whenNotPaused {
        require(amount > 0, "Zero amount");
        _burn(msg.sender, amount);
        totalRedeemed += amount;
        emit Redeemed(msg.sender, amount);
    }

    // ===== Treasurer price control =====
    function setPrice(uint256 newPriceWei) external onlyRole(TREASURER_ROLE) {
        uint256 old = priceWei;
        priceWei = newPriceWei;
        emit PriceUpdated(old, newPriceWei);
    }

    // ===== Admin treasury controls =====
    function setPayout(address newPayout) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newPayout != address(0), "Payout is zero");
        address old = payout;
        payout = newPayout;
        emit PayoutChanged(old, newPayout);
    }

    function withdraw(uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        require(amount > 0, "Zero amount");
        require(address(this).balance >= amount, "Insufficient balance");
        (bool ok, ) = payable(payout).call{value: amount}("");
        require(ok, "Withdraw failed");
    }

    function withdrawAll() external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        uint256 bal = address(this).balance;
        if (bal == 0) return;
        (bool ok, ) = payable(payout).call{value: bal}("");
        require(ok, "Withdraw failed");
    }

    // ===== Pause controls =====
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) { _pause(); }
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) { _unpause(); }

    // ===== View helpers (dashboards) =====
    function getTokenSummary()
        external
        view
        returns (uint256 _priceWei, uint256 _totalSupply, uint256 _totalRedeemed, address _payout)
    {
        return (priceWei, totalSupply(), totalRedeemed, payout);
    }

    // ===== ERC20 / Pausable integration =====
    function _update(address from, address to, uint256 value)
        internal
        override(ERC20)
        whenNotPaused
    {
        super._update(from, to, value);
    }

    // ===== Interface introspection =====
    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(AccessControl)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }

    // Accept ETH sent directly (not recommended, but allowed)
    receive() external payable {}
}
