// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "./DataStructures.sol";

library DistributionLibrary {
    
    // Calculate payout for a recipient based on severity
    function calculatePayout(
        DataStructures.Severity severity,
        uint256 severeCount,
        uint256 emergencyCount,
        uint256 fairCount,
        uint256 severeTotal,
        uint256 emergencyTotal,
        uint256 fairTotal
    ) internal pure returns (uint256) {
        if (severity == DataStructures.Severity.Severe && severeCount > 0) {
            return severeTotal / severeCount;
        } else if (severity == DataStructures.Severity.Emergency && emergencyCount > 0) {
            return emergencyTotal / emergencyCount;
        } else if (severity == DataStructures.Severity.Fair && fairCount > 0) {
            return fairTotal / fairCount;
        }
        return 0;
    }
    
    // Calculate distribution breakdown
    function calculateDistributionAmounts(
        uint256 totalFunds
    ) internal pure returns (
        uint256 severeTotal,
        uint256 emergencyTotal,
        uint256 fairTotal
    ) {
        severeTotal = (totalFunds * 60) / 100;
        emergencyTotal = (totalFunds * 30) / 100;
        fairTotal = (totalFunds * 10) / 100;
    }
}
