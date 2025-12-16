// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";

contract MockNFT is ERC721 {
    uint256 public nextTokenId;

    constructor() ERC721("MockNFT", "MNFT") {}

    function mint() external {
        // Mint a new token to the caller
        nextTokenId += 1;
        _mint(msg.sender, nextTokenId);
    }
}
