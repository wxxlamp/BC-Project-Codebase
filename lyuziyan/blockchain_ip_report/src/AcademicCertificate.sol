// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "./EduToken.sol";
import "./ICertificateOracle.sol";

/**
 * @title AcademicCertificate
 * @dev Manages academic certificate issuance with ERC20 token incentives
 */
contract AcademicCertificate is AccessControl {
    using Counters for Counters.Counter;
    
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");
    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
    
    EduToken public eduToken;
    ICertificateOracle public oracle;
    
    Counters.Counter private _certificateIdCounter;
    
    enum CertificateStatus {
        Pending,      // Waiting for oracle verification
        Verified,     // Verified by oracle
        Revoked,      // Revoked by issuer
        Rejected      // Rejected by oracle
    }
    
    struct Certificate {
        uint256 id;
        address student;
        address issuer;
        string degree;
        string major;
        uint256 graduationYear;
        uint256 issuedDate;
        CertificateStatus status;
        bool tokenRewarded;
    }
    
    // Storage
    mapping(uint256 => Certificate) public certificates;
    mapping(address => uint256[]) public studentCertificates;
    mapping(address => bool) public registeredIssuers;
    mapping(uint256 => bytes32) public certificateHashes; // For oracle verification
    
    // Events
    event IssuerRegistered(address indexed issuer, string institutionName);
    event IssuerRemoved(address indexed issuer);
    event CertificateIssued(
        uint256 indexed certId, 
        address indexed student, 
        address indexed issuer,
        string degree,
        string major
    );
    event CertificateVerified(uint256 indexed certId);
    event CertificateRejected(uint256 indexed certId, string reason);
    event CertificateRevoked(uint256 indexed certId);
    event TokensRewarded(uint256 indexed certId, address indexed student, uint256 amount);
    event OracleUpdated(address indexed newOracle);
    
    constructor(address _eduToken) {
        require(_eduToken != address(0), "Invalid token address");
        
        eduToken = EduToken(_eduToken);
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }
    
    /**
     * @dev Set oracle contract address
     */
    function setOracle(address _oracle) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_oracle != address(0), "Invalid oracle address");
        oracle = ICertificateOracle(_oracle);
        _grantRole(ORACLE_ROLE, _oracle);
        emit OracleUpdated(_oracle);
    }
    
    /**
     * @dev Register a new institution as certificate issuer
     */
    function registerIssuer(address institution, string memory institutionName) 
        external 
        onlyRole(DEFAULT_ADMIN_ROLE) 
    {
        require(institution != address(0), "Invalid institution address");
        require(!registeredIssuers[institution], "Institution already registered");
        
        registeredIssuers[institution] = true;
        _grantRole(ISSUER_ROLE, institution);
        
        emit IssuerRegistered(institution, institutionName);
    }
    
    /**
     * @dev Remove an issuer
     */
    function removeIssuer(address institution) 
        external 
        onlyRole(DEFAULT_ADMIN_ROLE) 
    {
        require(registeredIssuers[institution], "Institution not registered");
        
        registeredIssuers[institution] = false;
        _revokeRole(ISSUER_ROLE, institution);
        
        emit IssuerRemoved(institution);
    }
    
    /**
     * @dev Issue a new certificate (requires oracle verification)
     */
    function issueCertificate(
        address student,
        string memory degree,
        string memory major,
        uint256 graduationYear
    ) external onlyRole(ISSUER_ROLE) returns (uint256) {
        require(student != address(0), "Invalid student address");
        require(bytes(degree).length > 0, "Degree cannot be empty");
        require(bytes(major).length > 0, "Major cannot be empty");
        uint256 currentYear = block.timestamp / 365 days + 1970;
        require(
            graduationYear >= 2000 && graduationYear <= currentYear + 10,
            "Invalid graduation year"
        );
        
        uint256 certId = _certificateIdCounter.current();
        _certificateIdCounter.increment();
        
        Certificate storage cert = certificates[certId];
        cert.id = certId;
        cert.student = student;
        cert.issuer = msg.sender;
        cert.degree = degree;
        cert.major = major;
        cert.graduationYear = graduationYear;
        cert.issuedDate = block.timestamp;
        cert.status = CertificateStatus.Pending;
        cert.tokenRewarded = false;
        
        studentCertificates[student].push(certId);
        
        // Generate hash for oracle verification
        bytes32 certHash = keccak256(abi.encodePacked(
            student,
            msg.sender,
            degree,
            major,
            graduationYear
        ));
        certificateHashes[certId] = certHash;
        
        emit CertificateIssued(certId, student, msg.sender, degree, major);
        
        return certId;
    }
    
    /**
     * @dev Oracle verifies certificate and triggers token reward
     */
    function verifyCertificate(uint256 certId) 
        external 
        onlyRole(ORACLE_ROLE) 
    {
        Certificate storage cert = certificates[certId];
        require(cert.status == CertificateStatus.Pending, "Certificate not pending");
        
        cert.status = CertificateStatus.Verified;
        
        // Reward tokens to student
        if (!cert.tokenRewarded) {
            uint256 rewardAmount = eduToken.CERTIFICATE_REWARD();
            eduToken.mint(cert.student, rewardAmount, "Certificate verification reward");
            cert.tokenRewarded = true;
            emit TokensRewarded(certId, cert.student, rewardAmount);
        }
        
        emit CertificateVerified(certId);
    }
    
    /**
     * @dev Oracle rejects certificate
     */
    function rejectCertificate(uint256 certId, string memory reason) 
        external 
        onlyRole(ORACLE_ROLE) 
    {
        Certificate storage cert = certificates[certId];
        require(cert.status == CertificateStatus.Pending, "Certificate not pending");
        
        cert.status = CertificateStatus.Rejected;
        
        emit CertificateRejected(certId, reason);
    }
    
    /**
     * @dev Revoke a certificate
     */
    function revokeCertificate(uint256 certId) external {
        Certificate storage cert = certificates[certId];
        require(cert.issuer == msg.sender, "Only issuer can revoke");
        require(
            cert.status == CertificateStatus.Verified || 
            cert.status == CertificateStatus.Pending, 
            "Cannot revoke this certificate"
        );
        
        cert.status = CertificateStatus.Revoked;
        
        emit CertificateRevoked(certId);
    }
    
    /**
     * @dev Get certificate details
     */
    function getCertificate(uint256 certId) 
        external 
        view 
        returns (
            uint256 id,
            address student,
            address issuer,
            string memory degree,
            string memory major,
            uint256 graduationYear,
            uint256 issuedDate,
            CertificateStatus status,
            bool tokenRewarded
        ) 
    {
        Certificate storage cert = certificates[certId];
        return (
            cert.id,
            cert.student,
            cert.issuer,
            cert.degree,
            cert.major,
            cert.graduationYear,
            cert.issuedDate,
            cert.status,
            cert.tokenRewarded
        );
    }
    
    /**
     * @dev Get all certificates for a student
     */
    function getStudentCertificates(address student) 
        external 
        view 
        returns (uint256[] memory) 
    {
        return studentCertificates[student];
    }
    
    /**
     * @dev Check if certificate is valid
     */
    function isCertificateValid(uint256 certId) external view returns (bool) {
        return certificates[certId].status == CertificateStatus.Verified;
    }
    
    /**
     * @dev Get total number of certificates issued
     */
    function getTotalCertificates() external view returns (uint256) {
        return _certificateIdCounter.current();
    }
}