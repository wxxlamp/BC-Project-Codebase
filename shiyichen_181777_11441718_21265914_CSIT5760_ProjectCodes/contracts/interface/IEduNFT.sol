// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title IEduNFT
 * @dev Interface for the EduNFT contract to support future extensions and
 *      interaction from other contracts or off-chain services.
 *
 *      It extends IERC721 and IERC2981 to expose standard NFT and royalty
 *      interfaces, and adds EduNFT-specific functions for submissions,
 *      verification, and marketplace operations.
 */
interface IEduNFT{
    // ================================
    // Read-only views
    // ================================

    /// @notice Returns true if the given address is a whitelisted verifier.
    function isVerifier(address account) external view returns (bool);

    /// @notice Returns whether the contract is globally paused.
    function paused() external view returns (bool);

    /// @notice Returns public listing info for a given tokenId.
    /// @dev Mirrors: mapping(uint256 => Listing) public listings;
    function listings(uint256 tokenId)
        external
        view
        returns (
            address seller,
            uint256 price,
            bool active
        );

    /// @notice Returns public submission info for a given submissionId.
    /// @dev Mirrors: mapping(uint256 => Submission) public submissions;
    function submissions(uint256 submissionId)
        external
        view
        returns (
            address author,
            bytes32 contentHash,
            string memory initialURI,
            bool exists,
            bool processed,
            bool approved,
            string memory rejectReason,
            uint256 createdAt,
            address verifier,
            uint256 tokenId
        );

    /// @notice Returns the metadata URI for a given tokenId.
    function tokenURI(uint256 tokenId)
        external
        view
        returns (string memory);

    // ================================
    // Admin / configuration
    // ================================

    /// @notice Admin adds a new verifier.
    function addVerifier(address v) external;

    /// @notice Admin removes an existing verifier.
    function removeVerifier(address v) external;

    /// @notice Admin updates the default royalty in basis points (BPS).
    function setDefaultRoyaltyBps(uint96 bps) external;

    /// @notice Admin pauses or unpauses the contract.
    function pause(bool p) external;

    // ================================
    // Submission & review workflow
    // ================================

    /**
     * @notice Author submits a work with a content hash and initial metadata URI.
     * @return submissionId Newly created submission ID.
     */
    function submitWork(bytes32 contentHash, string calldata uri)
        external
        returns (uint256 submissionId);

    /**
     * @notice Verifier approves a submission and mints the NFT to the author.
     * @param submissionId ID of the submission to approve.
     * @param author Address of the author (must match stored author or be zero).
     * @param tokenURI_ Final token metadata URI.
     * @return tokenId Newly minted NFT token ID.
     */
    function approveAndMint(
        uint256 submissionId,
        address author,
        string calldata tokenURI_
    ) external returns (uint256 tokenId);

    /**
     * @notice Verifier rejects a submission with a reason string.
     */
    function reject(uint256 submissionId, string calldata reason) external;

    // ================================
    // Marketplace operations
    // ================================

    /**
     * @notice Owner of the token lists it for sale at a given price.
     */
    function listForSale(uint256 tokenId, uint256 price) external;

    /**
     * @notice Seller or admin can cancel an active listing.
     */
    function cancelListing(uint256 tokenId) external;

    /**
     * @notice Buyer purchases a listed token by paying at least the asking price.
     *         Handles royalty and seller payouts internally.
     */
    function buy(uint256 tokenId) external payable;
}
