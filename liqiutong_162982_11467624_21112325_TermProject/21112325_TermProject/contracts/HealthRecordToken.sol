// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/// @title HealthRecordToken (HRT)
/// @notice ERC20 token used as incentive in the medical record registry.
///         Minting is restricted by MINTER_ROLE.
contract HealthRecordToken is ERC20, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    constructor(
        string memory name_,
        string memory symbol_,
        uint256 initialSupply_
    ) ERC20(name_, symbol_) {
        // Admin is deployer
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);

        if (initialSupply_ > 0) {
            _mint(msg.sender, initialSupply_);
        }
    }

    /// @notice Mint new tokens. Callable only by MINTER_ROLE.
    /// @param to Recipient address.
    /// @param amount Amount (in smallest units).
    function mint(address to, uint256 amount) external onlyRole(MINTER_ROLE) {
        require(to != address(0), "HRT: mint to zero address");
        require(amount > 0, "HRT: amount must be > 0");
        _mint(to, amount);
    }
}
