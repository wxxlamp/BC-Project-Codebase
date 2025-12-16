// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title TorrentRewardToken
 * @dev Minimal ERC20 token used to fund torrent rewards.
 */
contract TorrentRewardToken is ERC20, Ownable {
    constructor(uint256 initialSupply) ERC20("Torrent Reward Token", "TRT") Ownable(msg.sender) {
        _mint(msg.sender, initialSupply);
    }

    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }
}
