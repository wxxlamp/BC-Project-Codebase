// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/// @title Rental Deposit Token (RDT)
/// @notice ERC20 token used as the medium of deposit in the rental escrow system.
/// @dev Implements ERC20 with role-based access control. Only accounts with MINTER_ROLE can mint new tokens.
contract RentalDepositToken is ERC20, AccessControl {
    /// @notice Role identifier for accounts allowed to mint new tokens.
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /// @notice Initializes the token and grants the deployer both admin and minter roles.
    /// @dev The deployer receives DEFAULT_ADMIN_ROLE and MINTER_ROLE.
    constructor() ERC20("Rental Deposit Token", "RDT") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
    }

    /// @notice Mints new tokens to the specified address.
    /// @dev Only accounts with MINTER_ROLE can call this function.
    /// @param to The address that will receive the newly minted tokens.
    /// @param amount The amount of tokens to mint (including decimals).
    function mint(address to, uint256 amount)
        external
        onlyRole(MINTER_ROLE)
    {
        _mint(to, amount);
    }
}
