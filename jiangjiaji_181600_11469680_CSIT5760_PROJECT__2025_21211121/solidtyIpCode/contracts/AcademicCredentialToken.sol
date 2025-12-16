// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title AcademicCredentialToken
 * @dev Combines ERC20 token with academic credential management system
 * @notice Uses OpenZeppelin libraries for ERC20, AccessControl, and Pausable
 */
contract AcademicCredentialToken is ERC20, AccessControl, Pausable {
    
    // ============ Roles using AccessControl ============
    
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant INSTITUTION_ROLE = keccak256("INSTITUTION_ROLE");
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    
    // ============ State Variables ============
    
    uint256 private credentialCounter;
    uint256 public credentialIssuanceFee;
    uint256 public verificationFee;
    uint256 public constant TOKENS_PER_CREDENTIAL = 100 * 10**18; // 100 tokens per credential
    
    // ============ Structs ============
    
    struct Institution {
        string name;
        string registrationNumber;
        bool isActive;
        uint256 registeredAt;
        uint256 credentialsIssued;
    }
    
    struct Credential {
        uint256 id;
        address institution;
        address student;
        string credentialType;
        string major;
        string grade;
        uint256 issuedDate;
        uint256 expiryDate;
        bool isValid;
        string ipfsHash;
        uint256 verificationCount;
        uint256 tokenReward;
    }
    
    // ============ Mappings ============
    
    mapping(address => Institution) public institutions;
    mapping(uint256 => Credential) public credentials;
    mapping(address => uint256[]) public studentCredentials;
    mapping(uint256 => mapping(address => bool)) public viewPermissions;
    mapping(uint256 => mapping(address => uint256)) public temporaryAccess;
    mapping(uint256 => address[]) public credentialEndorsements;
    mapping(uint256 => mapping(address => bool)) public hasEndorsed;
    mapping(address => uint256) public institutionEarnings;
    
    // ============ Events ============
    
    event InstitutionRegistered(address indexed institutionAddress, string name);
    event InstitutionRevoked(address indexed institutionAddress);
    event CredentialIssued(uint256 indexed credentialId, address indexed student, address indexed institution, uint256 tokenReward);
    event CredentialRevoked(uint256 indexed credentialId);
    event PermissionGranted(uint256 indexed credentialId, address indexed viewer);
    event PermissionRevoked(uint256 indexed credentialId, address indexed viewer);
    event CredentialTransferred(uint256 indexed credentialId, address indexed from, address indexed to);
    event CredentialEndorsed(uint256 indexed credentialId, address indexed endorser);
    event TemporaryAccessGranted(uint256 indexed credentialId, address indexed viewer, uint256 expiryTime);
    event CredentialVerified(uint256 indexed credentialId, address indexed verifier);
    event TokensMinted(address indexed to, uint256 amount, string reason);
    event FeeUpdated(string feeType, uint256 newFee);
    
    // ============ Constructor ============
    
    constructor(
        uint256 _credentialIssuanceFee,
        uint256 _verificationFee
    ) ERC20("AcademicCredentialToken", "ACT") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        
        credentialCounter = 0;
        credentialIssuanceFee = _credentialIssuanceFee;
        verificationFee = _verificationFee;
    }
    
    // ============ Modifiers ============
    
    modifier credentialExists(uint256 _credentialId) {
        require(_credentialId > 0 && _credentialId <= credentialCounter, "Credential does not exist");
        _;
    }
    
    modifier onlyCredentialOwner(uint256 _credentialId) {
        require(credentials[_credentialId].student == msg.sender, "Only credential owner can perform this action");
        _;
    }
    
    // ============ Institution Management Functions (AccessControl) ============
    
    /**
     * @dev Register a new educational institution
     * @param _institutionAddress Address of the institution
     * @param _name Name of the institution
     * @param _registrationNumber Official registration number
     */
    function registerInstitution(
        address _institutionAddress,
        string memory _name,
        string memory _registrationNumber
    ) external onlyRole(ADMIN_ROLE) {
        require(_institutionAddress != address(0), "Invalid institution address");
        require(!institutions[_institutionAddress].isActive, "Institution already registered");
        require(bytes(_name).length > 0, "Institution name cannot be empty");
        
        institutions[_institutionAddress] = Institution({
            name: _name,
            registrationNumber: _registrationNumber,
            isActive: true,
            registeredAt: block.timestamp,
            credentialsIssued: 0
        });
        
        // Grant institution role
        _grantRole(INSTITUTION_ROLE, _institutionAddress);
        
        emit InstitutionRegistered(_institutionAddress, _name);
    }
    
    /**
     * @dev Revoke an institution's permission
     * @param _institutionAddress Address of the institution to revoke
     */
    function revokeInstitution(address _institutionAddress) external onlyRole(ADMIN_ROLE) {
        require(institutions[_institutionAddress].isActive, "Institution not active");
        
        institutions[_institutionAddress].isActive = false;
        _revokeRole(INSTITUTION_ROLE, _institutionAddress);
        
        emit InstitutionRevoked(_institutionAddress);
    }
    
    // ============ Token Minting Functions (ERC20 Standard) ============
    
    /**
     * @dev Mint tokens to an address (demonstration of ERC20 token minting)
     * @param to Address to receive tokens
     * @param amount Amount of tokens to mint
     */
    function mint(address to, uint256 amount) external onlyRole(MINTER_ROLE) {
        require(to != address(0), "Cannot mint to zero address");
        _mint(to, amount);
        emit TokensMinted(to, amount, "Admin minting");
    }
    
    /**
     * @dev Mint tokens as reward for credential issuance
     * @param to Address to receive tokens
     * @param amount Amount of tokens to mint
     */
    function mintCredentialReward(address to, uint256 amount) internal {
        _mint(to, amount);
        emit TokensMinted(to, amount, "Credential reward");
    }
    
    /**
     * @dev Burn tokens from caller's balance
     * @param amount Amount of tokens to burn
     */
    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }
    
    // ============ Credential Issuance Functions ============
    
    /**
     * @dev Issue a new academic credential with token reward
     * @param _student Address of the student receiving the credential
     * @param _credentialType Type of credential
     * @param _major Major or field of study
     * @param _grade Grade or classification
     */
    function issueCredential(
        address _student,
        string memory _credentialType,
        string memory _major,
        string memory _grade
    ) external payable onlyRole(INSTITUTION_ROLE) whenNotPaused returns (uint256) {
        require(_student != address(0), "Invalid student address");
        require(bytes(_credentialType).length > 0, "Credential type cannot be empty");
        require(bytes(_major).length > 0, "Major cannot be empty");
        require(msg.value >= credentialIssuanceFee, "Insufficient issuance fee");
        
        credentialCounter++;
        
        credentials[credentialCounter] = Credential({
            id: credentialCounter,
            institution: msg.sender,
            student: _student,
            credentialType: _credentialType,
            major: _major,
            grade: _grade,
            issuedDate: block.timestamp,
            expiryDate: 0,
            isValid: true,
            ipfsHash: "",
            verificationCount: 0,
            tokenReward: TOKENS_PER_CREDENTIAL
        });
        
        studentCredentials[_student].push(credentialCounter);
        institutions[msg.sender].credentialsIssued++;
        institutionEarnings[msg.sender] += msg.value;
        
        // Mint tokens as reward to student
        mintCredentialReward(_student, TOKENS_PER_CREDENTIAL);
        
        emit CredentialIssued(credentialCounter, _student, msg.sender, TOKENS_PER_CREDENTIAL);
        
        return credentialCounter;
    }
    
    /**
     * @dev Issue credential with additional details
     */
    function issueCredentialWithDetails(
        address _student,
        string memory _credentialType,
        string memory _major,
        string memory _grade,
        uint256 _expiryDate,
        string memory _ipfsHash
    ) external payable onlyRole(INSTITUTION_ROLE) whenNotPaused returns (uint256) {
        require(_student != address(0), "Invalid student address");
        require(bytes(_credentialType).length > 0, "Credential type cannot be empty");
        require(bytes(_major).length > 0, "Major cannot be empty");
        require(msg.value >= credentialIssuanceFee, "Insufficient issuance fee");
        require(_expiryDate == 0 || _expiryDate > block.timestamp, "Invalid expiry date");
        
        credentialCounter++;
        
        credentials[credentialCounter] = Credential({
            id: credentialCounter,
            institution: msg.sender,
            student: _student,
            credentialType: _credentialType,
            major: _major,
            grade: _grade,
            issuedDate: block.timestamp,
            expiryDate: _expiryDate,
            isValid: true,
            ipfsHash: _ipfsHash,
            verificationCount: 0,
            tokenReward: TOKENS_PER_CREDENTIAL
        });
        
        studentCredentials[_student].push(credentialCounter);
        institutions[msg.sender].credentialsIssued++;
        institutionEarnings[msg.sender] += msg.value;
        
        // Mint tokens as reward to student
        mintCredentialReward(_student, TOKENS_PER_CREDENTIAL);
        
        emit CredentialIssued(credentialCounter, _student, msg.sender, TOKENS_PER_CREDENTIAL);
        
        return credentialCounter;
    }
    
    /**
     * @dev Revoke a credential
     * @param _credentialId ID of the credential to revoke
     */
    function revokeCredential(uint256 _credentialId) external credentialExists(_credentialId) {
        require(
            credentials[_credentialId].institution == msg.sender || hasRole(ADMIN_ROLE, msg.sender),
            "Only issuing institution or admin can revoke"
        );
        require(credentials[_credentialId].isValid, "Credential already revoked");
        
        credentials[_credentialId].isValid = false;
        
        emit CredentialRevoked(_credentialId);
    }
    
    // ============ Permission Management Functions ============
    
    function grantViewPermission(uint256 _credentialId, address _viewer) 
        external 
        credentialExists(_credentialId) 
        onlyCredentialOwner(_credentialId) 
    {
        require(_viewer != address(0), "Invalid viewer address");
        require(!viewPermissions[_credentialId][_viewer], "Permission already granted");
        
        viewPermissions[_credentialId][_viewer] = true;
        
        emit PermissionGranted(_credentialId, _viewer);
    }
    
    function revokeViewPermission(uint256 _credentialId, address _viewer) 
        external 
        credentialExists(_credentialId) 
        onlyCredentialOwner(_credentialId) 
    {
        require(viewPermissions[_credentialId][_viewer], "Permission not granted");
        
        viewPermissions[_credentialId][_viewer] = false;
        
        emit PermissionRevoked(_credentialId, _viewer);
    }
    
    function grantTemporaryAccess(uint256 _credentialId, address _viewer, uint256 _duration) 
        external 
        credentialExists(_credentialId) 
        onlyCredentialOwner(_credentialId) 
    {
        require(_viewer != address(0), "Invalid viewer address");
        require(_duration > 0 && _duration <= 365 days, "Invalid duration");
        
        uint256 expiryTime = block.timestamp + _duration;
        temporaryAccess[_credentialId][_viewer] = expiryTime;
        
        emit TemporaryAccessGranted(_credentialId, _viewer, expiryTime);
    }
    
    // ============ Credential Transfer Functions ============
    
    function transferCredential(uint256 _credentialId, address _newOwner) 
        external 
        credentialExists(_credentialId) 
        onlyCredentialOwner(_credentialId) 
    {
        require(_newOwner != address(0), "Invalid new owner address");
        require(_newOwner != msg.sender, "Cannot transfer to yourself");
        
        address oldOwner = credentials[_credentialId].student;
        credentials[_credentialId].student = _newOwner;
        
        studentCredentials[_newOwner].push(_credentialId);
        
        emit CredentialTransferred(_credentialId, oldOwner, _newOwner);
    }
    
    // ============ Endorsement Functions ============
    
    function endorseCredential(uint256 _credentialId) 
        external 
        onlyRole(INSTITUTION_ROLE)
        credentialExists(_credentialId) 
    {
        require(credentials[_credentialId].isValid, "Cannot endorse invalid credential");
        require(!hasEndorsed[_credentialId][msg.sender], "Already endorsed");
        require(credentials[_credentialId].institution != msg.sender, "Cannot endorse own credential");
        
        credentialEndorsements[_credentialId].push(msg.sender);
        hasEndorsed[_credentialId][msg.sender] = true;
        
        emit CredentialEndorsed(_credentialId, msg.sender);
    }
    
    // ============ Verification Functions ============
    
    function verifyCredential(uint256 _credentialId) 
        external 
        view
        returns (bool exists, bool isValid) 
    {
        exists = _credentialId > 0 && _credentialId <= credentialCounter;
        isValid = exists && credentials[_credentialId].isValid &&
                  (credentials[_credentialId].expiryDate == 0 || 
                   credentials[_credentialId].expiryDate > block.timestamp);
    }
    
    function verifyCredentialWithFee(uint256 _credentialId) 
        external 
        payable 
        credentialExists(_credentialId) 
        returns (bool isValid, uint256 verificationCount) 
    {
        require(msg.value >= verificationFee, "Insufficient verification fee");
        
        credentials[_credentialId].verificationCount++;
        
        emit CredentialVerified(_credentialId, msg.sender);
        
        return (credentials[_credentialId].isValid && 
                (credentials[_credentialId].expiryDate == 0 || 
                 credentials[_credentialId].expiryDate > block.timestamp),
                credentials[_credentialId].verificationCount);
    }
    
    // ============ View Functions ============
    
    function getCredentialDetails(uint256 _credentialId) 
        external 
        view 
        credentialExists(_credentialId) 
        returns (Credential memory credential) 
    {
        require(
            msg.sender == credentials[_credentialId].student ||
            viewPermissions[_credentialId][msg.sender] ||
            temporaryAccess[_credentialId][msg.sender] > block.timestamp ||
            hasRole(INSTITUTION_ROLE, msg.sender) ||
            hasRole(ADMIN_ROLE, msg.sender),
            "No permission to view credential details"
        );
        
        return credentials[_credentialId];
    }
    
    function getStudentCredentials(address _student) 
        external 
        view 
        returns (uint256[] memory) 
    {
        return studentCredentials[_student];
    }
    
    function getInstitutionInfo(address _institutionAddress) 
        external 
        view 
        returns (Institution memory institution) 
    {
        return institutions[_institutionAddress];
    }
    
    function getTotalCredentials() external view returns (uint256) {
        return credentialCounter;
    }
    
    function getCredentialEndorsements(uint256 _credentialId) 
        external 
        view 
        credentialExists(_credentialId) 
        returns (address[] memory) 
    {
        return credentialEndorsements[_credentialId];
    }
    
    function isCredentialExpired(uint256 _credentialId) 
        external 
        view 
        credentialExists(_credentialId) 
        returns (bool isExpired) 
    {
        if (credentials[_credentialId].expiryDate == 0) {
            return false;
        }
        return block.timestamp > credentials[_credentialId].expiryDate;
    }
    
    // ============ Admin Functions ============
    
    function updateIssuanceFee(uint256 _newFee) external onlyRole(ADMIN_ROLE) {
        credentialIssuanceFee = _newFee;
        emit FeeUpdated("issuance", _newFee);
    }
    
    function updateVerificationFee(uint256 _newFee) external onlyRole(ADMIN_ROLE) {
        verificationFee = _newFee;
        emit FeeUpdated("verification", _newFee);
    }
    
    function pause() external onlyRole(ADMIN_ROLE) {
        _pause();
    }
    
    function unpause() external onlyRole(ADMIN_ROLE) {
        _unpause();
    }
    
    function withdrawFunds() external onlyRole(ADMIN_ROLE) {
        uint256 balance = address(this).balance;
        require(balance > 0, "No funds to withdraw");
        
        payable(msg.sender).transfer(balance);
    }
    
    function updateCredentialIPFS(uint256 _credentialId, string memory _newIpfsHash) 
        external 
        credentialExists(_credentialId) 
    {
        require(
            credentials[_credentialId].institution == msg.sender || hasRole(ADMIN_ROLE, msg.sender),
            "Only issuing institution or admin can update"
        );
        require(bytes(_newIpfsHash).length > 0, "Invalid IPFS hash");
        
        credentials[_credentialId].ipfsHash = _newIpfsHash;
    }
}
