// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/security/Pausable.sol";

/**
 * @title Digital Rights Manager
 * @notice A decentralized platform for managing digital copyrights and licenses
 * @dev Implements secure copyright registration, license management, and revenue distribution
 */
contract DigitalRightsManager is Ownable, ReentrancyGuard, Pausable {

    struct Copyright {
        address owner;
        string metadataHash;
        uint256 registrationTime;
        uint256 licensePrice;
        uint256 licenseDuration;
        bool isActive;
    }

    struct License {
        address licensee;
        uint256 purchaseTime;
        uint256 expiryTime;
        bool isValid;
    }

    struct RevenueShare {
        address recipient;
        uint256 percentage; // Basis points (10000 = 100%)
        uint256 accumulated;
    }

    // Constants
    uint256 public constant MAX_PERCENTAGE = 10000; // 100% in basis points
    uint256 public constant MAX_REGISTRATION_FEE = 1 ether; // Maximum registration fee

    // State variables
    uint256 public registrationFee;
    uint256 private copyrightCounter;

    // Mappings
    mapping(uint256 => Copyright) public copyrights;
    mapping(uint256 => mapping(address => License)) public licenses;
    mapping(uint256 => RevenueShare[]) public revenueShares;
    mapping(address => uint256) public earnings;

    // Events
    event CopyrightRegistered(
        uint256 indexed copyrightId,
        address indexed owner,
        string metadataHash,
        uint256 registrationFee
    );

    event LicenseTermsSet(
        uint256 indexed copyrightId,
        uint256 price,
        uint256 duration
    );

    event LicensePurchased(
        uint256 indexed copyrightId,
        address indexed licensee,
        uint256 price,
        uint256 expiryTime
    );

    event CopyrightTransferred(
        uint256 indexed copyrightId,
        address indexed from,
        address indexed to
    );

    event EarningsWithdrawn(
        address indexed recipient,
        uint256 amount
    );

    event RevenueRecipientAdded(
        uint256 indexed copyrightId,
        address indexed recipient,
        uint256 percentage
    );

    event RevenueDistributed(
        uint256 indexed copyrightId,
        address[] recipients,
        uint256[] amounts
    );

    event RegistrationFeeUpdated(
        uint256 oldFee,
        uint256 newFee
    );

    /**
     * @dev Constructor to initialize the contract
     * @param _registrationFee Initial registration fee in wei
     */
    constructor(uint256 _registrationFee) {
        require(_registrationFee <= MAX_REGISTRATION_FEE, "Fee too high");
        registrationFee = _registrationFee;
        copyrightCounter = 0;
    }

    /**
     * @notice Register a new copyright
     * @param _metadataHash IPFS hash of copyright metadata
     * @return copyrightId The ID of the newly registered copyright
     */
    function registerCopyright(string memory _metadataHash)
        external
        payable
        whenNotPaused
        nonReentrant
        returns (uint256)
    {
        require(msg.value >= registrationFee, "Insufficient registration fee");
        require(bytes(_metadataHash).length > 0, "Metadata hash cannot be empty");

        copyrightCounter++;

        copyrights[copyrightCounter] = Copyright({
            owner: msg.sender,
            metadataHash: _metadataHash,
            registrationTime: block.timestamp,
            licensePrice: 0,
            licenseDuration: 0,
            isActive: true
        });

        // Initialize with owner as primary recipient (100%)
        revenueShares[copyrightCounter].push(RevenueShare({
            recipient: msg.sender,
            percentage: MAX_PERCENTAGE,
            accumulated: 0
        }));

        emit CopyrightRegistered(copyrightCounter, msg.sender, _metadataHash, msg.value);

        // Refund excess payment if any
        if (msg.value > registrationFee) {
            payable(msg.sender).transfer(msg.value - registrationFee);
        }

        return copyrightCounter;
    }

    /**
     * @notice Set license terms for a copyright
     * @param _copyrightId ID of the copyright
     * @param _price License price in wei
     * @param _duration License duration in seconds
     */
    function setLicenseTerms(
        uint256 _copyrightId,
        uint256 _price,
        uint256 _duration
    ) external whenNotPaused {
        require(_copyrightId > 0 && _copyrightId <= copyrightCounter, "Invalid copyright ID");
        require(copyrights[_copyrightId].owner == msg.sender, "Not the copyright owner");
        require(copyrights[_copyrightId].isActive, "Copyright not active");

        copyrights[_copyrightId].licensePrice = _price;
        copyrights[_copyrightId].licenseDuration = _duration;

        emit LicenseTermsSet(_copyrightId, _price, _duration);
    }

    /**
     * @notice Purchase a license for a copyright
     * @param _copyrightId ID of the copyright to license
     * @return success True if license purchased successfully
     */
    function purchaseLicense(uint256 _copyrightId)
        external
        payable
        whenNotPaused
        nonReentrant
        returns (bool)
    {
        require(_copyrightId > 0 && _copyrightId <= copyrightCounter, "Invalid copyright ID");
        require(copyrights[_copyrightId].isActive, "Copyright not active");

        Copyright storage copyright = copyrights[_copyrightId];
        require(copyright.licensePrice > 0, "License not available for purchase");
        require(msg.value >= copyright.licensePrice, "Insufficient payment");

        // Check if license already exists and is still valid
        License storage existingLicense = licenses[_copyrightId][msg.sender];
        require(!existingLicense.isValid || block.timestamp > existingLicense.expiryTime,
            "Valid license already exists");

        // Calculate expiry time
        uint256 expiryTime = block.timestamp + copyright.licenseDuration;

        // Create or update license
        licenses[_copyrightId][msg.sender] = License({
            licensee: msg.sender,
            purchaseTime: block.timestamp,
            expiryTime: expiryTime,
            isValid: true
        });

        // Distribute revenue
        _distributeRevenue(_copyrightId, copyright.licensePrice);

        // Refund excess payment
        if (msg.value > copyright.licensePrice) {
            payable(msg.sender).transfer(msg.value - copyright.licensePrice);
        }

        emit LicensePurchased(_copyrightId, msg.sender, copyright.licensePrice, expiryTime);
        return true;
    }

    /**
     * @dev Internal function to distribute revenue to recipients
     * @param _copyrightId ID of the copyright
     * @param _amount Amount to distribute in wei
     */
    function _distributeRevenue(uint256 _copyrightId, uint256 _amount) internal {
        RevenueShare[] storage shares = revenueShares[_copyrightId];
        require(shares.length > 0, "No revenue recipients");

        uint256 totalDistributed = 0;
        address[] memory recipients = new address[](shares.length);
        uint256[] memory amounts = new uint256[](shares.length);

        for (uint256 i = 0; i < shares.length; i++) {
            uint256 shareAmount = (_amount * shares[i].percentage) / MAX_PERCENTAGE;
            shares[i].accumulated += shareAmount;
            earnings[shares[i].recipient] += shareAmount;
            totalDistributed += shareAmount;

            recipients[i] = shares[i].recipient;
            amounts[i] = shareAmount;
        }

        // Handle rounding errors - give remainder to first recipient
        if (totalDistributed < _amount) {
            uint256 remainder = _amount - totalDistributed;
            shares[0].accumulated += remainder;
            earnings[shares[0].recipient] += remainder;
            amounts[0] += remainder;
        }

        emit RevenueDistributed(_copyrightId, recipients, amounts);
    }

    /**
     * @notice Add a revenue recipient for a copyright
     * @param _copyrightId ID of the copyright
     * @param _recipient Address of the recipient
     * @param _percentage Percentage in basis points (100 = 1%)
     */
    function addRevenueRecipient(
        uint256 _copyrightId,
        address _recipient,
        uint256 _percentage
    ) external whenNotPaused {
        require(_copyrightId > 0 && _copyrightId <= copyrightCounter, "Invalid copyright ID");
        require(copyrights[_copyrightId].owner == msg.sender, "Not the copyright owner");
        require(_recipient != address(0), "Invalid recipient address");
        require(_percentage > 0 && _percentage <= MAX_PERCENTAGE, "Invalid percentage");
        require(_recipient != msg.sender, "Cannot add owner as additional recipient");

        RevenueShare[] storage shares = revenueShares[_copyrightId];

        // Check if recipient already exists
        for (uint256 i = 0; i < shares.length; i++) {
            require(shares[i].recipient != _recipient, "Recipient already exists");
        }

        // Calculate total percentage including new recipient
        uint256 totalPercentage = _percentage;
        for (uint256 i = 0; i < shares.length; i++) {
            totalPercentage += shares[i].percentage;
        }
        require(totalPercentage <= MAX_PERCENTAGE, "Total percentage exceeds 100%");

        // Adjust owner's percentage to accommodate new recipient
        uint256 ownerIndex = 0;
        for (uint256 i = 0; i < shares.length; i++) {
            if (shares[i].recipient == msg.sender) {
                ownerIndex = i;
                break;
            }
        }

        require(shares[ownerIndex].percentage >= _percentage, "Insufficient owner percentage");
        shares[ownerIndex].percentage -= _percentage;

        // Add new recipient
        shares.push(RevenueShare({
            recipient: _recipient,
            percentage: _percentage,
            accumulated: 0
        }));

        emit RevenueRecipientAdded(_copyrightId, _recipient, _percentage);
    }

    /**
     * @notice Withdraw accumulated earnings
     * @return success True if withdrawal successful
     */
    function withdrawEarnings() external nonReentrant returns (bool) {
        uint256 amount = earnings[msg.sender];
        require(amount > 0, "No earnings to withdraw");

        // Reset earnings before transfer to prevent reentrancy
        earnings[msg.sender] = 0;

        // Transfer funds
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Transfer failed");

        emit EarningsWithdrawn(msg.sender, amount);
        return true;
    }

    /**
     * @notice Transfer copyright ownership
     * @param _copyrightId ID of the copyright
     * @param _newOwner Address of the new owner
     * @return success True if transfer successful
     */
    function transferCopyright(uint256 _copyrightId, address _newOwner)
        external
        whenNotPaused
        returns (bool)
    {
        require(_copyrightId > 0 && _copyrightId <= copyrightCounter, "Invalid copyright ID");
        require(copyrights[_copyrightId].owner == msg.sender, "Not the copyright owner");
        require(_newOwner != address(0), "Invalid new owner address");
        require(_newOwner != msg.sender, "Cannot transfer to self");

        // Update revenue shares
        RevenueShare[] storage shares = revenueShares[_copyrightId];
        for (uint256 i = 0; i < shares.length; i++) {
            if (shares[i].recipient == msg.sender) {
                shares[i].recipient = _newOwner;
            }
        }

        // Transfer ownership
        address oldOwner = copyrights[_copyrightId].owner;
        copyrights[_copyrightId].owner = _newOwner;

        emit CopyrightTransferred(_copyrightId, oldOwner, _newOwner);
        return true;
    }

    /**
     * @notice Check if a license is valid
     * @param _copyrightId ID of the copyright
     * @param _licensee Address of the licensee
     * @return isValid True if license is valid
     */
    function isLicenseValid(uint256 _copyrightId, address _licensee)
        public
        view
        returns (bool)
    {
        License storage license = licenses[_copyrightId][_licensee];
        return license.isValid && block.timestamp <= license.expiryTime;
    }

    /**
     * @notice Get copyright information
     * @param _copyrightId ID of the copyright
     * @return owner Copyright owner address
     * @return metadataHash IPFS hash of metadata
     * @return registrationTime Registration timestamp
     * @return licensePrice Current license price
     * @return licenseDuration License duration in seconds
     * @return isActive Copyright status
     */
    function getCopyrightInfo(uint256 _copyrightId)
        public
        view
        returns (
            address owner,
            string memory metadataHash,
            uint256 registrationTime,
            uint256 licensePrice,
            uint256 licenseDuration,
            bool isActive
        )
    {
        require(_copyrightId > 0 && _copyrightId <= copyrightCounter, "Invalid copyright ID");

        Copyright storage copyright = copyrights[_copyrightId];
        return (
            copyright.owner,
            copyright.metadataHash,
            copyright.registrationTime,
            copyright.licensePrice,
            copyright.licenseDuration,
            copyright.isActive
        );
    }

    /**
     * @notice Get license information
     * @param _copyrightId ID of the copyright
     * @param _licensee Address of the licensee
     * @return purchaseTime License purchase timestamp
     * @return expiryTime License expiry timestamp
     * @return isValid License validity status
     */
    function getLicenseInfo(uint256 _copyrightId, address _licensee)
        public
        view
        returns (
            uint256 purchaseTime,
            uint256 expiryTime,
            bool isValid
        )
    {
        License storage license = licenses[_copyrightId][_licensee];
        return (
            license.purchaseTime,
            license.expiryTime,
            license.isValid && block.timestamp <= license.expiryTime
        );
    }

    /**
     * @notice Get total earnings for an address
     * @param _address Address to query
     * @return totalEarned Total earnings in wei
     */
    function getTotalEarnings(address _address) public view returns (uint256) {
        return earnings[_address];
    }

    /**
     * @notice Get revenue recipients for a copyright
     * @param _copyrightId ID of the copyright
     * @return recipients Array of recipient addresses
     * @return percentages Array of percentages in basis points
     * @return accumulated Array of accumulated earnings
     */
    function getRevenueRecipients(uint256 _copyrightId)
        public
        view
        returns (
            address[] memory recipients,
            uint256[] memory percentages,
            uint256[] memory accumulated
        )
    {
        require(_copyrightId > 0 && _copyrightId <= copyrightCounter, "Invalid copyright ID");

        RevenueShare[] storage shares = revenueShares[_copyrightId];
        uint256 length = shares.length;

        recipients = new address[](length);
        percentages = new uint256[](length);
        accumulated = new uint256[](length);

        for (uint256 i = 0; i < length; i++) {
            recipients[i] = shares[i].recipient;
            percentages[i] = shares[i].percentage;
            accumulated[i] = shares[i].accumulated;
        }

        return (recipients, percentages, accumulated);
    }

    /**
     * @notice Update registration fee (admin only)
     * @param _newFee New registration fee in wei
     */
    function setRegistrationFee(uint256 _newFee) external onlyOwner {
        require(_newFee <= MAX_REGISTRATION_FEE, "Fee too high");

        uint256 oldFee = registrationFee;
        registrationFee = _newFee;

        emit RegistrationFeeUpdated(oldFee, _newFee);
    }

    /**
     * @notice Withdraw contract balance (admin only)
     * @param _amount Amount to withdraw in wei
     */
    function withdrawContractBalance(uint256 _amount) external onlyOwner nonReentrant {
        require(_amount <= address(this).balance, "Insufficient contract balance");

        (bool success, ) = payable(owner()).call{value: _amount}("");
        require(success, "Transfer failed");
    }

    /**
     * @notice Emergency pause the contract (admin only)
     */
    function emergencyPause() external onlyOwner {
        _pause();
    }

    /**
     * @notice Unpause the contract (admin only)
     */
    function emergencyUnpause() external onlyOwner {
        _unpause();
    }

    /**
     * @notice Get contract statistics
     * @return totalCopyrights Total number of registered copyrights
     * @return totalBalance Current contract balance in wei
     * @return isPaused Contract pause status
     */
    function getContractStats()
        public
        view
        returns (
            uint256 totalCopyrights,
            uint256 totalBalance,
            bool isPaused
        )
    {
        return (
            copyrightCounter,
            address(this).balance,
            paused()
        );
    }

    /**
     * @dev Fallback function to receive Ether
     */
    receive() external payable {}

    /**
     * @dev Fallback function
     */
    fallback() external payable {}
}