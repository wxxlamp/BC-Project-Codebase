// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/// @title RentalDepositToken (RDT)
/// @notice ERC20 token with AccessControl-based MINTER_ROLE for minting demonstration.
contract RentalDepositToken is ERC20, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    constructor(string memory name_, string memory symbol_, address admin) ERC20(name_, symbol_) {
        // Grant admin roles using _grantRole (new OZ versions)
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
    }

    /// @notice Mint tokens to an address. Only accounts with MINTER_ROLE can call.
    function mint(address to, uint256 amount) external {
        require(hasRole(MINTER_ROLE, msg.sender), "RDT: must have minter role");
        _mint(to, amount);
    }
}
