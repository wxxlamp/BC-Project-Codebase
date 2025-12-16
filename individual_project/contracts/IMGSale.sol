// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title IMGSale
 * @dev Simple fixed-rate sale: buyers send ETH and receive IMG tokens.
 * - tokensPerEth: how many IMG (18 decimals) per 1 ETH
 * - Contract must be pre-funded with IMG tokens
 * - Owner can withdraw remaining IMG or collected ETH, and update rate
 */
contract IMGSale is Ownable, ReentrancyGuard {
    IERC20 public immutable imgToken;
    uint256 public tokensPerEth; // IMG per 1 ETH (1 ETH = 1e18 wei)

    event TokensPurchased(address indexed buyer, uint256 ethSpent, uint256 tokensBought);
    event TokensPerEthUpdated(uint256 oldRate, uint256 newRate);
    event Withdrawn(address indexed to, uint256 ethAmount, uint256 imgAmount);

    constructor(address token_, uint256 tokensPerEth_) Ownable(msg.sender) {
        require(token_ != address(0), "token zero");
        require(tokensPerEth_ > 0, "rate zero");
        imgToken = IERC20(token_);
        tokensPerEth = tokensPerEth_;
    }

    /**
     * @dev Buy IMG with ETH at fixed rate. Requires contract to have sufficient IMG balance.
     */
    function buyTokens() external payable nonReentrant {
        require(msg.value > 0, "no eth sent");
        uint256 tokens = (msg.value * tokensPerEth) / 1e18;
        require(tokens > 0, "tokens zero");
        uint256 bal = imgToken.balanceOf(address(this));
        require(bal >= tokens, "insufficient IMG liquidity");
        require(imgToken.transfer(msg.sender, tokens), "transfer failed");
        emit TokensPurchased(msg.sender, msg.value, tokens);
    }

    /**
     * @dev Owner updates sale rate.
     */
    function setTokensPerEth(uint256 newRate) external onlyOwner {
        require(newRate > 0, "rate zero");
        uint256 old = tokensPerEth;
        tokensPerEth = newRate;
        emit TokensPerEthUpdated(old, newRate);
    }

    /**
     * @dev Owner withdraws collected ETH and/or remaining IMG.
     */
    function withdraw(address to, uint256 ethAmount, uint256 imgAmount) external onlyOwner nonReentrant {
        require(to != address(0), "to zero");
        if (ethAmount > 0) {
            require(address(this).balance >= ethAmount, "not enough eth");
            (bool ok, ) = to.call{value: ethAmount}("");
            require(ok, "eth withdraw failed");
        }
        if (imgAmount > 0) {
            require(imgToken.balanceOf(address(this)) >= imgAmount, "not enough img");
            require(imgToken.transfer(to, imgAmount), "img withdraw failed");
        }
        emit Withdrawn(to, ethAmount, imgAmount);
    }
}
