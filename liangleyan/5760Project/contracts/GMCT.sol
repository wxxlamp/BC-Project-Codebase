// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * Game Marketplace Credit Token (GMCT)
 * - ERC20 settlement token for game P2P marketplace
 * - Role-based minting and trade settlement with fee
 */
contract GMCT is ERC20, AccessControl {
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant MARKET_ROLE   = keccak256("MARKET_ROLE");

    // fee in basis points (bps). 10000 = 100%
    uint256 public feeBps;
    address public feeRecipient;

    event TopUpAndMint(
        address indexed operator,
        address indexed player,
        uint256 amount,
        string ref   // ✅ 改名：reference -> ref
    );

    event TradeSettled(
        address indexed marketplace,
        address indexed buyer,
        address indexed seller,
        uint256 grossAmount,
        uint256 feeAmount,
        uint256 netAmount
    );

    event FeeBpsUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    event FeeRecipientUpdated(address oldRecipient, address newRecipient);

    constructor(
        string memory name_,
        string memory symbol_,
        address admin_,
        uint256 initialFeeBps_,
        address feeRecipient_
    ) ERC20(name_, symbol_) {
        require(admin_ != address(0), "admin=0");
        require(feeRecipient_ != address(0), "feeRecipient=0");
        require(initialFeeBps_ <= 10000, "fee too high");

        _grantRole(DEFAULT_ADMIN_ROLE, admin_);

        feeBps = initialFeeBps_;
        feeRecipient = feeRecipient_;
    }

    /**
     * Operator mints tokens to player after off-chain top-up.
     */
    function topUpAndMint(
        address player,
        uint256 amount,
        string calldata ref   // ✅ 改名
    ) external onlyRole(OPERATOR_ROLE) {
        require(player != address(0), "player=0");
        require(amount > 0, "amount=0");

        _mint(player, amount);
        emit TopUpAndMint(msg.sender, player, amount, ref);
    }

    /**
     * Marketplace settles a P2P trade.
     * Buyer must approve marketplace for grossAmount before settlement.
     */
    function settleTrade(
        address buyer,
        address seller,
        uint256 grossAmount
    ) external onlyRole(MARKET_ROLE) {
        require(buyer != address(0), "buyer=0");
        require(seller != address(0), "seller=0");
        require(grossAmount > 0, "gross=0");
        require(feeRecipient != address(0), "feeRecipient=0");

        uint256 feeAmount = (grossAmount * feeBps) / 10000;
        uint256 netAmount = grossAmount - feeAmount;

        // Spend allowance and transfer net to seller
        _spendAllowance(buyer, msg.sender, netAmount);
        _transfer(buyer, seller, netAmount);

        // Spend allowance and transfer fee to feeRecipient
        if (feeAmount > 0) {
            _spendAllowance(buyer, msg.sender, feeAmount);
            _transfer(buyer, feeRecipient, feeAmount);
        }

        emit TradeSettled(msg.sender, buyer, seller, grossAmount, feeAmount, netAmount);
    }

    /**
     * Admin updates fee BPS.
     */
    function setFeeBps(uint256 newFeeBps)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
    {
        require(newFeeBps <= 10000, "fee too high");
        uint256 old = feeBps;
        feeBps = newFeeBps;
        emit FeeBpsUpdated(old, newFeeBps);
    }

    /**
     * Admin updates fee recipient.
     */
    function setFeeRecipient(address newRecipient)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
    {
        require(newRecipient != address(0), "recipient=0");
        address old = feeRecipient;
        feeRecipient = newRecipient;
        emit FeeRecipientUpdated(old, newRecipient);
    }
}
