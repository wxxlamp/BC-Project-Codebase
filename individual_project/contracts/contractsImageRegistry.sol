// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title ImageRegistry
 * @dev Image licensing registry.
 *
 * Creators register images by CID + price (IMG token). Buyers pay with approve/transferFrom.
 * Fees split creator/platform, license records stored on-chain, platform fees withdrawable.
 */
contract ImageRegistry is AccessControl, ReentrancyGuard {
    // DEFAULT_ADMIN_ROLE (0x00) comes from AccessControl
    bytes32 public constant PLATFORM_ROLE = keccak256("PLATFORM_ROLE");

    IERC20 public immutable imgToken;      // payment token (IMG)
    address public platformWallet;         // fee receiver
    uint256 public platformFeeBps;         // out of 10_000 (e.g. 500 = 5%)

    uint256 public nextImageId;           // auto-increment image IDs starting from 1
    uint256 public platformFeesAccrued;   // platform cut accumulated in contract

    struct ImageInfo {
        address creator;
        string cid;              // IPFS CID or other off-chain reference
        uint256 priceInIMG;      // price for one license
        uint64 registeredAt;
        uint32 totalLicenses;    // number of licenses sold
        bool exists;
    }

    struct LicenseRecord {
        address buyer;
        uint64 boughtAt;
        uint8 licenseType; // e.g. 1 = personal, 2 = commercial; defined off-chain
    }

    mapping(uint256 => ImageInfo) private _images;

    // CID forward lookup (cid -> imageId, 0 means not registered)
    mapping(string => uint256) private _imageIdByCid;

    mapping(uint256 => LicenseRecord[]) private _licenseRecords; // license list per image

    // quick license existence check: imageId => user => owns
    mapping(uint256 => mapping(address => bool)) private _hasLicense;

    event ImageRegistered(
        uint256 indexed imageId,
        address indexed creator,
        string cid,
        uint256 priceInIMG
    );

    event LicensePurchased(
        uint256 indexed imageId,
        address indexed buyer,
        uint8 licenseType,
        uint256 priceInIMG,
        uint256 creatorAmount,
        uint256 platformFee
    );

    event PlatformWalletUpdated(address indexed oldWallet, address indexed newWallet);
    event PlatformFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    event PlatformFeesWithdrawn(address indexed to, uint256 amount);

    constructor(
        address token,
        address platformWallet_,
        uint256 platformFeeBps_
    ) {
        require(token != address(0), "token is zero");
        require(platformWallet_ != address(0), "platform wallet is zero");
        require(platformFeeBps_ <= 10_000, "fee too high");

        imgToken = IERC20(token);
        platformWallet = platformWallet_;
        platformFeeBps = platformFeeBps_;

        // msg.sender is default admin
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(PLATFORM_ROLE, msg.sender);

        nextImageId = 1;
    }

    // ----------------------
    // Admin / platform setup
    // ----------------------

    /**
     * @dev Update platform wallet. Only DEFAULT_ADMIN_ROLE.
     */
    function setPlatformWallet(address newWallet) external {
        require(hasRole(DEFAULT_ADMIN_ROLE, msg.sender), "not admin");
        require(newWallet != address(0), "wallet is zero");
        address old = platformWallet;
        platformWallet = newWallet;
        emit PlatformWalletUpdated(old, newWallet);
    }

    /**
     * @dev Update platform fee (bps). Only DEFAULT_ADMIN_ROLE.
     */
    function setPlatformFeeBps(uint256 newFeeBps) external {
        require(hasRole(DEFAULT_ADMIN_ROLE, msg.sender), "not admin");
        require(newFeeBps <= 10_000, "fee too high");
        uint256 old = platformFeeBps;
        platformFeeBps = newFeeBps;
        emit PlatformFeeUpdated(old, newFeeBps);
    }

    // ---------------
    // Image lifecycle
    // ---------------

    function registerImage(
        string calldata cid,
        uint256 priceInIMG
    ) external returns (uint256 imageId) {
        require(bytes(cid).length > 0, "empty cid");
        require(priceInIMG > 0, "price is zero");
        require(_imageIdByCid[cid] == 0, "cid already registered"); // enforce CID uniqueness

        imageId = nextImageId;
        nextImageId += 1;

        _images[imageId] = ImageInfo({
            creator: msg.sender,
            cid: cid,
            priceInIMG: priceInIMG,
            registeredAt: uint64(block.timestamp),
            totalLicenses: 0,
            exists: true
        });
        _imageIdByCid[cid] = imageId;

        emit ImageRegistered(imageId, msg.sender, cid, priceInIMG);
    }

    function buyLicense(
        uint256 imageId,
        uint8 licenseType
    ) external nonReentrant {
        ImageInfo storage img = _images[imageId];
        require(img.exists, "image not found");
        require(licenseType != 0, "licenseType zero"); // optional constraint

        uint256 price = img.priceInIMG;
        require(price > 0, "price is zero");

        // Pull payment from buyer (requires prior ERC20 approval)
        require(
            imgToken.transferFrom(msg.sender, address(this), price),
            "transferFrom failed"
        );

        // Calculate fee split (integer math, remainder stays with creator side)
        uint256 platformFee = (price * platformFeeBps) / 10_000;
        uint256 creatorAmount = price - platformFee;

        // Pay creator directly
        if (creatorAmount > 0) {
            require(
                imgToken.transfer(img.creator, creatorAmount),
                "creator transfer failed"
            );
        }

        // Account platform fee (kept in this contract until withdrawn)
        platformFeesAccrued += platformFee;

        // Store license record
        _licenseRecords[imageId].push(
            LicenseRecord({
                buyer: msg.sender,
                boughtAt: uint64(block.timestamp),
                licenseType: licenseType
            })
        );

        // mark license ownership
        _hasLicense[imageId][msg.sender] = true;

        img.totalLicenses += 1;

        emit LicensePurchased(
            imageId,
            msg.sender,
            licenseType,
            price,
            creatorAmount,
            platformFee
        );
    }

    // -------------
    // View helpers
    // -------------

    /**
     * @notice Returns main info about an image.
     * @return creator           Address of image creator.
     * @return cid               Metadata CID.
     * @return priceInIMG        License price in IMG.
     * @return totalLicenses     Number of licenses sold.
     * @return registeredAt      Timestamp of registration.
     */
    function getImageInfo(
        uint256 imageId
    )
        external
        view
        returns (
            address creator,
            string memory cid,
            uint256 priceInIMG,
            uint256 totalLicenses,
            uint256 registeredAt
        )
    {
        ImageInfo storage img = _images[imageId];
        require(img.exists, "image not found");
        return (
            img.creator,
            img.cid,
            img.priceInIMG,
            img.totalLicenses,
            img.registeredAt
        );
    }

    /**
     * @notice Returns all license records for a given image.
     * WARNING: This can be expensive in gas if there are many records;
     * suitable mainly for off-chain calls (eth_call).
     */
    function getLicenseRecords(
        uint256 imageId
    ) external view returns (LicenseRecord[] memory) {
        require(_images[imageId].exists, "image not found");
        return _licenseRecords[imageId];
    }

    /**
     * @notice More granular accessors (optional helpers for frontends).
     */
    function getLicenseRecordCount(
        uint256 imageId
    ) external view returns (uint256) {
        require(_images[imageId].exists, "image not found");
        return _licenseRecords[imageId].length;
    }

    function getLicenseRecordAt(
        uint256 imageId,
        uint256 index
    ) external view returns (LicenseRecord memory) {
        require(index < _licenseRecords[imageId].length, "index out of bounds");
        return _licenseRecords[imageId][index];
    }

    /**
     * @notice Check if a CID has been registered. Returns (exists, imageId).
     */
    function getImageIdByCid(
        string calldata cid
    ) external view returns (bool exists, uint256 imageId) {
        imageId = _imageIdByCid[cid];
        exists = (imageId != 0);
    }

    /**
     * @notice Convenience boolean checker for CID registration.
     */
    function isCidRegistered(string calldata cid) external view returns (bool) {
        return _imageIdByCid[cid] != 0;
    }

    /**
     * @notice Returns true if `user` has purchased a license for `imageId`.
     */
    function hasLicense(uint256 imageId, address user) external view returns (bool) {
        require(_images[imageId].exists, "image not found");
        return _hasLicense[imageId][user];
    }

    // -----------------
    // Platform fee flow
    // -----------------

    /**
     * @notice Withdraw accumulated platform fees to `platformWallet`.
     * Can be called by PLATFORM_ROLE or DEFAULT_ADMIN_ROLE.
     */
    function withdrawPlatformFees() external nonReentrant {
        require(
            hasRole(PLATFORM_ROLE, msg.sender) ||
                hasRole(DEFAULT_ADMIN_ROLE, msg.sender),
            "not platform"
        );
        uint256 balance = imgToken.balanceOf(address(this));
        uint256 amount = platformFeesAccrued;

        if (amount > balance) {
            amount = balance;
        }
        require(amount > 0, "nothing to withdraw");

        platformFeesAccrued -= amount;

        require(
            imgToken.transfer(platformWallet, amount),
            "platform transfer failed"
        );

        emit PlatformFeesWithdrawn(platformWallet, amount);
    }
}
