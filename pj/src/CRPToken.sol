// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/// @title CrowdRewardPoint (CRP)
/// @notice Mintable ERC20 token used in the crowdfunding platform.
contract CRPToken is ERC20, Ownable {
    /// @notice Address allowed to mint new CRP tokens (the crowdfunding platform)
    address public minter;

    event MinterUpdated(address indexed previousMinter, address indexed newMinter);

    constructor(address initialOwner) ERC20("CrowdRewardPoint", "CRP") Ownable(initialOwner) {}

    /// @notice Sets the contract allowed to mint tokens
    function setMinter(address _minter) external onlyOwner {
        require(_minter != address(0), "Invalid minter");
        emit MinterUpdated(minter, _minter);
        minter = _minter;
    }

    modifier onlyMinter() {
        require(msg.sender == minter, "CRPToken: caller is not the minter");
        _;
    }

    /// @notice Mint CRP to a specified address
    function mint(address to, uint256 amount) external onlyMinter {
        _mint(to, amount);
    }
}
