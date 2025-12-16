// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title ICertificateOracle
 * @dev Interface for certificate verification oracle
 */
interface ICertificateOracle {
    function requestVerification(uint256 certId, bytes32 certHash) external;
    function submitVerification(uint256 certId, bool isValid, string memory reason) external;
}