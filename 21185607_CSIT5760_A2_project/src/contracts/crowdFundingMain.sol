// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./crowdFundingGovernance.sol";
/*
this contract is the top level contract that inherits all the contents
*/
contract CrowdfundingMain is CrowdfundingGovernance {

    constructor(
        address _treasury,
        address _feeManager,
        address[] memory _approvers,
        uint256 _requiredApprovals
    ) CrowdfundingCore(_treasury, _feeManager, _approvers, _requiredApprovals) {

    }
}
