// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../contracts/InventoryLoanPlatform.sol";

contract MockLender {
    InventoryLoanPlatform public platform;

    constructor(address platformAddress) {
        platform = InventoryLoanPlatform(platformAddress);
    }

    // Accept ETH and forward to platform.fundLoan as this contract
    function fundLoan(uint256 loanId) public payable {
        platform.fundLoan{value: msg.value}(loanId);
    }

    // Allow receiving ETH
    receive() external payable {}
}
