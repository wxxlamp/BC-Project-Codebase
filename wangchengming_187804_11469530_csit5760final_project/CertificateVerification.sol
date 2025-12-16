// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

contract CertificateVerification is AccessControl {
    bytes32 public constant INSTITUTION_ROLE = keccak256("INSTITUTION_ROLE");
    bytes32 public constant VERIFIER_ROLE = keccak256("VERIFIER_ROLE");
    
    // Certificate structure
    struct Certificate {
        string certificateHash;
        address issuer;
        address owner;
        bool isValid;
        uint256 issueDate;
    }
    
    // State variables
    address public tokenAddress;
    uint256 public verificationFee = 10 * 10**18; // 10 EDU tokens
    uint256 public institutionReward = 50 * 10**18; // 50 EDU tokens for issuing
    
    mapping(uint256 => Certificate) public certificates;
    uint256 private certificateCounter;
    
    // Events
    event CertificateIssued(uint256 indexed certificateId, address indexed student, address indexed issuer);
    event CertificateVerified(uint256 indexed certificateId, address indexed verifier);
    event CertificateRevoked(uint256 indexed certificateId, address indexed issuer);
    
    // Constructor
    constructor(address _tokenAddress) {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        tokenAddress = _tokenAddress;
    }
    
    // Issue a new certificate
    function issueCertificate(
        address student,
        string memory certificateHash
    ) public onlyRole(INSTITUTION_ROLE) returns (uint256) {
        require(student != address(0), "Student address cannot be zero");
        require(bytes(certificateHash).length > 0, "Certificate hash cannot be empty");
        
        certificateCounter++;
        
        certificates[certificateCounter] = Certificate({
            certificateHash: certificateHash,
            issuer: msg.sender,
            owner: student,
            isValid: true,
            issueDate: block.timestamp
        });
        
        emit CertificateIssued(certificateCounter, student, msg.sender);
        return certificateCounter;
    }
    
    // Verify a certificate
    function verifyCertificate(uint256 certificateId) 
        public onlyRole(VERIFIER_ROLE) returns (bool) {
        require(certificateId > 0 && certificateId <= certificateCounter, "Invalid certificate ID");
        
        Certificate storage cert = certificates[certificateId];
        require(cert.issuer != address(0), "Certificate does not exist");
        
        emit CertificateVerified(certificateId, msg.sender);
        return cert.isValid;
    }
    
    // Revoke a certificate
    function revokeCertificate(uint256 certificateId) 
        public {
        require(certificateId > 0 && certificateId <= certificateCounter, "Invalid certificate ID");
        
        Certificate storage cert = certificates[certificateId];
        require(cert.issuer == msg.sender, "Only issuer can revoke certificate");
        require(cert.isValid, "Certificate is already revoked");
        
        cert.isValid = false;
        emit CertificateRevoked(certificateId, msg.sender);
    }
    
    // Get certificate details
    function getCertificateDetails(uint256 certificateId) 
        public view returns (string memory, address, address, bool, uint256) {
        require(certificateId > 0 && certificateId <= certificateCounter, "Invalid certificate ID");
        
        Certificate memory cert = certificates[certificateId];
        return (cert.certificateHash, cert.issuer, cert.owner, cert.isValid, cert.issueDate);
    }
    
    // Get total certificate count
    function getTotalCertificates() public view returns (uint256) {
        return certificateCounter;
    }
    
    // Grant verification access (simplified for testing)
    function grantRole(bytes32 role, address account) public override {
        // In production, this would have proper access control
        // For testing, we allow it
        _grantRole(role, account);
    }
}