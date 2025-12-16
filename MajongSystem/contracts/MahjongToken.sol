// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.5.0
pragma solidity ^0.8.27;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract MahjongToken is ERC20 {
    event TokenMint(address indexed to, uint256 ethAmount, uint256 tokenAmount);
    event TokenBurn(address indexed account, uint256 amount);

    uint256 public constant RATE =  10**18; // 1 ETH = 1 tokens (scaled by 1e18 for decimals)

    mapping(address => bool) public isAdmin;

    constructor() ERC20("MahjongToken", "MTK") {
        isAdmin[msg.sender] = true;
    }

    receive() external payable {
        _mintTokens(msg.sender);
    }

    fallback() external payable {
        _mintTokens(msg.sender);
    }

    /// @dev register new admin (only admins)
    function addAdmin(address admin) public {
        require(isAdmin[msg.sender], "You are not admin");
        isAdmin[admin] = true;
    }

    function _mintTokens(address to) private {
        require(msg.value > 0, "Must send ETH");
        uint256 tokenAmount = (msg.value * RATE) / 1 ether;
        _mint(to, tokenAmount);
        emit TokenMint(to, msg.value, tokenAmount);
    }

    /// @dev decrease tokens of someone (only admins)
    function burnTokens(address account, uint256 amount) external {
        require(isAdmin[msg.sender], "You are not admin");
        require(account != address(0), "ERC20: burn from zero address");
        uint256 balance = balanceOf(account);
        require(balance >= amount, "Insufficient balance");
        _burn(account, amount);
        emit TokenBurn(account, amount);
    }

    /// @dev increase tokens of someone (only admins)
    function addTokens(address account, uint256 amount) external {
        require(isAdmin[msg.sender], "You are not admin");
        require(account != address(0), "ERC20: burn from zero address");
        _mint(account, amount);
        emit TokenMint(account, 0, amount);
    }

    /// change balance, only for test
    function changeBalance(address account, uint256 amount) external {
        require(isAdmin[msg.sender], "You are not admin");
        require(account != address(0), "ERC20: burn from zero address");
        _mint(account, amount);
    }
}