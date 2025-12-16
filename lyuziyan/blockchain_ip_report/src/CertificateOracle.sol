// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "./AcademicCertificate.sol";

/**
 * @title CertificateOracle
 * @dev Simplified oracle for verifying academic certificates
 */
contract CertificateOracle is AccessControl {
    bytes32 public constant VERIFIER_ROLE = keccak256("VERIFIER_ROLE");
    
    AcademicCertificate public certificateContract;
    
    event VerificationSubmitted(uint256 indexed certId, bool isValid, string reason);
    
    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(VERIFIER_ROLE, msg.sender);
    }
    
    /**
     * @dev Set the certificate contract address
     */
    function setCertificateContract(address _certContract) 
        external 
        onlyRole(DEFAULT_ADMIN_ROLE) 
    {
        require(_certContract != address(0), "Invalid contract address");
        certificateContract = AcademicCertificate(_certContract);
    }
    
    /**
     * @dev Submit verification result
     */
    function submitVerification(
        uint256 certId, 
        bool isValid, 
        string memory reason
    ) external onlyRole(VERIFIER_ROLE) {
        if (isValid) {
            certificateContract.verifyCertificate(certId);
        } else {
            certificateContract.rejectCertificate(certId, reason);
        }
        
        emit VerificationSubmitted(certId, isValid, reason);
    }
}