// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";

contract Endorsement is Ownable {
    struct EndorsementData {
        uint256 count;
        uint256 totalWeight;
    }

    mapping(uint256 => EndorsementData) public endorsements;
    mapping(uint256 => mapping(address => bool)) public hasEndorsed;

    event Endorsed(
        address indexed endorser,
        uint256 certificateId,
        uint256 weight
    );

    constructor() Ownable(msg.sender) {

    }

    function endorse(uint256 certificateId, uint256 weight) external {
        require(!hasEndorsed[certificateId][msg.sender], "Already endorsed");
        require(weight > 0, "Weight must be positive");

        endorsements[certificateId].count++;
        endorsements[certificateId].totalWeight += weight;
        hasEndorsed[certificateId][msg.sender] = true;

        emit Endorsed(msg.sender, certificateId, weight);
    }

    function getEndorsementCount(uint256 certificateId)
        external
        view
        returns (uint256)
    {
        return endorsements[certificateId].count;
    }

    function getTotalWeight(uint256 certificateId)
        external
        view
        returns (uint256)
    {
        return endorsements[certificateId].totalWeight;
    }
}