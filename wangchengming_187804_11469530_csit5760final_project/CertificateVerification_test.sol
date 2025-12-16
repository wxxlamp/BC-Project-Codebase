// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "../contracts/CertificateVerification.sol";

contract CertificateVerificationTest {
    CertificateVerification certContract;
    
    address admin;
    address institution;
    address verifier;
    address student;
    
    // Setup function
    function beforeAll() public {
        admin = address(this);
        institution = address(0x111);
        verifier = address(0x222);
        student = address(0x333);
        
        // Deploy contract with dummy token address
        address dummyToken = address(0x444);
        certContract = new CertificateVerification(dummyToken);
        
        // Setup roles for testing
        // Note: In Remix, address(this) is the test contract
        certContract.grantRole(certContract.INSTITUTION_ROLE(), institution);
        certContract.grantRole(certContract.VERIFIER_ROLE(), verifier);
    }
    
    // Test deployment
    function testDeployment() public {
        // Test verification fee
        Assert.equal(certContract.verificationFee(), 10 * 10**18, "Verification fee should be 10 EDU");
        
        // Test admin role
        bytes32 adminRole = certContract.DEFAULT_ADMIN_ROLE();
        Assert.ok(certContract.hasRole(adminRole, admin), "Deployer should be admin");
    }
    
    // Test certificate issuance
    function testCertificateIssuance() public {
        string memory certHash = "QmTestCertificateHash123456789";
        
        // Issue certificate (from institution address - this is tricky in Remix)
        // For testing, we'll call directly
        uint256 certId = certContract.issueCertificate(student, certHash);
        
        // Check certificate details
        (string memory hash, address issuer, address owner, bool isValid, ) = 
            certContract.getCertificateDetails(certId);
        
        Assert.equal(hash, certHash, "Certificate hash should match");
        Assert.equal(owner, student, "Student should be owner");
        Assert.equal(isValid, true, "Certificate should be valid");
    }
    
    // Test certificate verification
    function testCertificateVerification() public {
        // First issue a certificate
        string memory certHash = "QmVerifyTestCertificate";
        uint256 certId = certContract.issueCertificate(student, certHash);
        
        // Verify certificate
        bool isValid = certContract.verifyCertificate(certId);
        
        Assert.equal(isValid, true, "Certificate should be valid");
    }
    
    // Test certificate revocation
    function testCertificateRevocation() public {
        // Issue a certificate
        string memory certHash = "QmRevokeTestCertificate";
        uint256 certId = certContract.issueCertificate(student, certHash);
        
        // Get initial state
        (, , , bool initialValid, ) = certContract.getCertificateDetails(certId);
        Assert.equal(initialValid, true, "Certificate should initially be valid");
        
        // Revoke certificate
        certContract.revokeCertificate(certId);
        
        // Check if revoked
        (, , , bool finalValid, ) = certContract.getCertificateDetails(certId);
        Assert.equal(finalValid, false, "Certificate should be invalid after revocation");
    }
    
    // Test multiple certificates
    function testMultipleCertificates() public {
        uint256 initialCount = certContract.getTotalCertificates();
        
        // Issue 3 certificates
        certContract.issueCertificate(student, "QmCertificate1");
        certContract.issueCertificate(student, "QmCertificate2");
        certContract.issueCertificate(student, "QmCertificate3");
        
        uint256 finalCount = certContract.getTotalCertificates();
        Assert.equal(finalCount, initialCount + 3, "Should have 3 more certificates");
    }
    
    // Test invalid certificate ID
    function testInvalidCertificateId() public {
        // Try to get details for non-existent certificate
        try certContract.getCertificateDetails(999) {
            Assert.ok(false, "Should revert for invalid certificate ID");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Invalid certificate ID", "Should revert with correct message");
        }
    }
    
    // Test empty certificate hash
    function testEmptyCertificateHash() public {
        // Try to issue with empty hash
        try certContract.issueCertificate(student, "") {
            Assert.ok(false, "Should revert for empty certificate hash");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Certificate hash cannot be empty", "Should revert with correct message");
        }
    }
}