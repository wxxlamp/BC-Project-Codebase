// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

interface ICertificateNFT {
    function getMetadata(uint256 tokenId) external view returns (string memory);
    function ownerOf(uint256 tokenId) external view returns (address);
    function isValid(uint256 tokenId) external view returns (bool);
    function institution() external view returns (address);
}

interface IInstitutionRegistry {
    function getInstitution(address institution)
        external
        view
        returns (
            uint256 stakeAmount,
            bool isActive,
            uint256 reputationScore,
            uint256 certificatesIssued
        );

    function isRegistered(address institution) external view returns (bool);
}

interface IFeeManager {
    function collectFeeFrom(address payer, uint256 certificateId) external;
}

contract ZKVerifier is Ownable, ReentrancyGuard {
    bytes public verificationKey;
    mapping(uint256 => bool) public verifiedProofs;

    ICertificateNFT public immutable certificateNFT;
    IInstitutionRegistry public immutable institutionRegistry;
    IFeeManager public immutable feeManager;

    event ProofVerified(
        address indexed requester,
        uint256 certificateId,
        bool result
    );

    constructor(
        address _certificateNFT,
        address _institutionRegistry,
        address _feeManager,
        bytes memory _verificationKey
    ) Ownable(msg.sender) {
        require(_certificateNFT != address(0), "Zero certificateNFT");
        require(_institutionRegistry != address(0), "Zero institutionRegistry");
        require(_feeManager != address(0), "Zero feeManager");

        certificateNFT = ICertificateNFT(_certificateNFT);
        institutionRegistry = IInstitutionRegistry(_institutionRegistry);
        feeManager = IFeeManager(_feeManager);
        verificationKey = _verificationKey;
    }

    // Simplified on-chain "verification":
    // - Check metadata matches certificate on-chain
    // - Check student is the owner
    // - Check certificate is valid (not revoked)
    // - Check issuing institution is registered and has sufficient reputation
    // - Collect fee from verifier (msg.sender) via FeeManager.collectFeeFrom
    // Ordering: Checks -> Effects (mark verified) -> Interactions (collect fee).
    // nonReentrant protects against reentrancy during external calls.
    function verifyProof(
        uint256 certificateId,
        address student,
        string calldata metadata
    ) external nonReentrant returns (bool) {
        require(bytes(metadata).length > 0, "Invalid metadata");

        // Check certificate metadata matches
        string memory onchainMetadata = certificateNFT.getMetadata(certificateId);
        require(
            keccak256(bytes(onchainMetadata)) == keccak256(bytes(metadata)),
            "Metadata mismatch"
        );

        // Check ownership
        require(
            certificateNFT.ownerOf(certificateId) == student,
            "Student does not own certificate"
        );

        // Check certificate validity (e.g., not revoked)
        require(certificateNFT.isValid(certificateId), "Certificate invalid");

        // Check issuing institution
        address issuer = certificateNFT.institution();
        (
            ,
            bool isActive,
            uint256 reputation,
            
        ) = institutionRegistry.getInstitution(issuer);

        require(isActive, "Issuer not registered");
        require(reputation >= 50, "Issuer reputation too low");

        // EFFECTS: mark verified before external interactions (CEI style).
        verifiedProofs[certificateId] = true;

        // INTERACTIONS: collect fee from caller. If this reverts, the state change above reverts as well.
        feeManager.collectFeeFrom(msg.sender, certificateId);

        emit ProofVerified(msg.sender, certificateId, true);
        return true;
    }

    function getVerificationKey() external view returns (bytes memory) {
        return verificationKey;
    }

    function updateVerificationKey(bytes calldata newKey) external onlyOwner {
        verificationKey = newKey;
    }
}