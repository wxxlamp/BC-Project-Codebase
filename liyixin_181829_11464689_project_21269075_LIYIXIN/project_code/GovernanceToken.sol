// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract GovernanceToken is ERC20, Ownable {
    uint256 public constant TOKEN_PRICE = 1 wei;
    uint256 public maxSupply;
    
    event TokensPurchased(address indexed purchaser, uint256 ethAmount, uint256 tokenAmount);
    event MaxSupplyUpdated(uint256 oldMaxSupply, uint256 newMaxSupply);
    
    constructor(
        string memory name,
        string memory symbol,
        uint256 initialSupply,
        uint256 _maxSupply
    ) 
        ERC20(name, symbol) 
        Ownable(msg.sender)
    {
        require(initialSupply <= _maxSupply, "Initial supply exceeds max supply");
        maxSupply = _maxSupply;
        
        // Initial mint to contract deployer
        _mint(msg.sender, initialSupply);
    }
    
    // Purchase tokens
    function purchaseTokens() external payable {
        require(msg.value > 0, "Must send ETH to purchase tokens");
        
        uint256 tokenAmount = (msg.value) / TOKEN_PRICE;
        require(totalSupply() + tokenAmount <= maxSupply, "Exceeds max supply");
        
        // Direct mint to purchaser
        _mint(msg.sender, tokenAmount);
        
        // Send ETH to owner
        (bool success, ) = owner().call{value: msg.value}("");
        require(success, "ETH transfer failed");
        
        emit TokensPurchased(msg.sender, msg.value, tokenAmount);
    }
    
    // Mint function (owner only)
    function mint(address to, uint256 amount) external onlyOwner {
        require(totalSupply() + amount <= maxSupply, "Exceeds max supply");
        _mint(to, amount);
    }
    
    // Burn function
    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }
    
    // Set maximum supply
    function setMaxSupply(uint256 newMaxSupply) external onlyOwner {
        require(newMaxSupply >= totalSupply(), "New max supply must be >= current supply");
        emit MaxSupplyUpdated(maxSupply, newMaxSupply);
        maxSupply = newMaxSupply;
    }
    
    // Withdraw function (withdraw accidentally sent ETH)
    function withdrawETH() external onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No ETH to withdraw");
        
        (bool success, ) = owner().call{value: balance}("");
        require(success, "ETH transfer failed");
    }
    
    // Withdraw mistakenly sent ERC20 tokens
    function withdrawERC20(address tokenAddress, uint256 amount) external onlyOwner {
        IERC20 token = IERC20(tokenAddress);
        require(token.transfer(owner(), amount), "Token transfer failed");
    }
}