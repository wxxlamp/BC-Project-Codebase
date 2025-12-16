// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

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

contract CertificateNFT is ERC721, Ownable, ReentrancyGuard {
    address public immutable institution;
    uint256 private tokenIdCounter = 1;

    mapping(uint256 => string) private tokenMetadata;
    mapping(uint256 => bool) private revokedCertificates;
    mapping(address => uint256) public studentReputation; // Student reputation score
    mapping(address => uint256) public studentCertificateCount; // Certificate count

    // store certificates per student
    mapping(address => uint256[]) private studentCertificates;
    // Map tokenId to issuer (for extensibility)
    mapping(uint256 => address) public tokenIssuer;

    IInstitutionRegistry public immutable institutionRegistry;
    IFeeManager public immutable feeManager;

    event CertificateIssued(
        address indexed institution,
        address indexed student,
        uint256 tokenId,
        string metadataHash
    );
    event CertificateRevoked(uint256 tokenId);
    event ReputationUpdated(address indexed student, uint256 newScore);

    constructor(
        address _institution,
        address _institutionRegistry,
        address _feeManager
    ) ERC721("AcademicCertificate", "ACERT") Ownable(msg.sender) {
        require(_institution != address(0), "Zero institution");
        require(_institutionRegistry != address(0), "Zero registry");
        require(_feeManager != address(0), "Zero feeManager");

        institution = _institution;
        institutionRegistry = IInstitutionRegistry(_institutionRegistry);
        feeManager = IFeeManager(_feeManager);
    }

    modifier onlyInstitution() {
        require(msg.sender == institution, "Only institution");
        _;
    }

    // Use nonReentrant and Checks-Effects-Interactions to avoid reentrancy issues:
    // 1) perform checks
    // 2) update internal state (effects)
    // 3) perform external interactions (fee collection, safeMint)
    function mint(address student, string calldata metadataHash)
        external
        onlyInstitution
        nonReentrant
        returns (uint256)
    {
        // Check institution is registered and has sufficient reputation
        (
            ,
            bool isActive,
            uint256 reputation,
            
        ) = institutionRegistry.getInstitution(institution);

        require(isActive, "Institution not registered");
        // Example reputation threshold; adjust as needed
        require(reputation >= 50, "Institution reputation too low");

        uint256 tokenId = tokenIdCounter++;

        // EFFECTS: update internal state BEFORE any external calls
        tokenMetadata[tokenId] = metadataHash;
        tokenIssuer[tokenId] = msg.sender;

        studentReputation[student] += 50; // Base reputation per certificate
        studentCertificateCount[student]++;
        studentCertificates[student].push(tokenId);

        // INTERACTIONS: collect fee and mint (both external)
        // If collectFeeFrom reverts, state changes are reverted due to nonReentrant + tx semantics
        feeManager.collectFeeFrom(msg.sender, tokenId);

        // _safeMint may call external onERC721Received on `student` if student is a contract,
        // but we've already updated internal state (Checks-Effects-Interactions).
        _safeMint(student, tokenId);

        // Emit events after successful external interactions
        emit CertificateIssued(institution, student, tokenId, metadataHash);
        emit ReputationUpdated(student, studentReputation[student]);

        return tokenId;
    }

    function revoke(uint256 tokenId) external onlyInstitution {
        require(ownerOf(tokenId) != address(0), "Token does not exist");
        revokedCertificates[tokenId] = true;
        emit CertificateRevoked(tokenId);
    }

    function isValid(uint256 tokenId) external view returns (bool) {
        return ownerOf(tokenId) != address(0) && !revokedCertificates[tokenId];
    }

    function getMetadata(uint256 tokenId)
        external
        view
        returns (string memory)
    {
        require(ownerOf(tokenId) != address(0), "Token does not exist");
        return tokenMetadata[tokenId];
    }

    function getStudentReputation(address student)
        external
        view
        returns (uint256)
    {
        return studentReputation[student];
    }

    function getStudentCertificateCount(address student)
        external
        view
        returns (uint256)
    {
        return studentCertificateCount[student];
    }

    function getStudentCertificates(address student)
        external
        view
        returns (uint256[] memory)
    {
        return studentCertificates[student];
    }

    // Use _update to enforce soulbound tokens (newer OZ versions removed _beforeTokenTransfer)
    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override returns (address) {
        address from = _ownerOf(tokenId);
        require(
            from == address(0) || to == address(0),
            "Soulbound: non-transferable"
        );
        return super._update(to, tokenId, auth);
    }
}