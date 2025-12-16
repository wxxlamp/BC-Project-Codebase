// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title IMGToken
 * @dev Platform ERC20 token used for all image licensing payments.
 *
 * Roles:
 *  - DEFAULT_ADMIN_ROLE: can grant/revoke roles, including MINTER_ROLE
 *  - MINTER_ROLE: can mint new tokens
 *
 * constructor(name, symbol, admin)
 *  - Deploy token with given name/symbol
 *  - Grant DEFAULT_ADMIN_ROLE and MINTER_ROLE to `admin`
 *  - Does NOT mint initial supply; admin can mint later via mint()
 */
contract IMGToken is ERC20, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    constructor(
        string memory name_,
        string memory symbol_,
        address admin_
    ) ERC20(name_, symbol_) {
        require(admin_ != address(0), "admin is zero");
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
        _grantRole(MINTER_ROLE, admin_);
    }

    /**
     * @dev Mint `amount` tokens to `to`. Only MINTER_ROLE can call.
     */
    function mint(address to, uint256 amount) external {
        require(hasRole(MINTER_ROLE, msg.sender), "not minter");
        _mint(to, amount);
    }

    // grantRole / revokeRole / hasRole provided by ERC20
}
