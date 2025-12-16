// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../../src/AcademicPeerReview.sol";

/**
 * @title TestHelpers
 * @dev Common test utilities and fixtures for AcademicPeerReview testing
 */
contract TestHelpers is Test {
    // Test addresses
    address public chair;
    address public reviewer1;
    address public reviewer2;
    address public reviewer3;
    address public author1;
    address public author2;
    address public author3;
    address public unauthorized;

    // Test data constants
    string constant PAPER_HASH_1 = "QmPaperHash1";
    string constant PAPER_HASH_2 = "QmPaperHash2";
    string constant PAPER_HASH_3 = "QmPaperHash3";
    string constant TITLE_1 = "Blockchain Consensus Mechanisms";
    string constant TITLE_2 = "Smart Contract Security Analysis";
    string constant TITLE_3 = "Decentralized Identity Systems";
    string constant ABSTRACT_HASH_1 = "QmAbstractHash1";
    string constant ABSTRACT_HASH_2 = "QmAbstractHash2";
    string constant ABSTRACT_HASH_3 = "QmAbstractHash3";
    string constant COMMENTS_HASH_1 = "QmCommentsHash1";
    string constant COMMENTS_HASH_2 = "QmCommentsHash2";
    string constant CONFIDENTIAL_HASH_1 = "QmConfidentialHash1";
    string constant CONFIDENTIAL_HASH_2 = "QmConfidentialHash2";
    string constant EXPERTISE_BLOCKCHAIN = "Blockchain";
    string constant EXPERTISE_SECURITY = "Security";
    string constant EXPERTISE_CRYPTOGRAPHY = "Cryptography";

    /**
     * @dev Sets up common test addresses
     * Call this in setUp() of test contracts
     */
    function setupAddresses() internal {
        chair = makeAddr("chair");
        reviewer1 = makeAddr("reviewer1");
        reviewer2 = makeAddr("reviewer2");
        reviewer3 = makeAddr("reviewer3");
        author1 = makeAddr("author1");
        author2 = makeAddr("author2");
        author3 = makeAddr("author3");
        unauthorized = makeAddr("unauthorized");
    }

    /**
     * @dev Creates and returns a new AcademicPeerReview contract instance
     * @return The deployed contract instance
     */
    function deployContract() internal returns (AcademicPeerReview) {
        vm.prank(chair);
        return new AcademicPeerReview();
    }

    /**
     * @dev Adds a reviewer to the contract
     * @param system The contract instance
     * @param reviewerAddr The address of the reviewer to add
     * @param expertise The area of expertise
     */
    function addReviewer(
        AcademicPeerReview system,
        address reviewerAddr,
        string memory expertise
    ) internal {
        vm.prank(chair);
        system.addReviewer(reviewerAddr, expertise);
    }

    /**
     * @dev Submits a paper as the specified author
     * @param system The contract instance
     * @param authorAddr The author's address
     * @param paperHash IPFS hash of the paper
     * @param title Paper title
     * @param abstractHash IPFS hash of the abstract
     * @return The paper ID
     */
    function submitPaper(
        AcademicPeerReview system,
        address authorAddr,
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) internal returns (uint256) {
        vm.prank(authorAddr);
        return system.submitPaper(paperHash, title, abstractHash);
    }

    /**
     * @dev Assigns a reviewer to a paper
     * @param system The contract instance
     * @param paperId The paper ID
     * @param reviewerAddr The reviewer's address
     * @return The review ID
     */
    function assignReviewer(
        AcademicPeerReview system,
        uint256 paperId,
        address reviewerAddr
    ) internal returns (uint256) {
        vm.prank(chair);
        return system.assignReviewer(paperId, reviewerAddr);
    }

    /**
     * @dev Submits a review
     * @param system The contract instance
     * @param reviewerAddr The reviewer's address
     * @param reviewId The review ID
     * @param score The review score (1-10)
     * @param commentsHash IPFS hash of comments
     * @param confidentialHash IPFS hash of confidential comments
     */
    function submitReview(
        AcademicPeerReview system,
        address reviewerAddr,
        uint256 reviewId,
        uint8 score,
        string memory commentsHash,
        string memory confidentialHash
    ) internal {
        vm.prank(reviewerAddr);
        system.submitReview(reviewId, score, commentsHash, confidentialHash);
    }

    /**
     * @dev Makes a decision on a paper
     * @param system The contract instance
     * @param paperId The paper ID
     * @param decision The decision status
     */
    function makeDecision(
        AcademicPeerReview system,
        uint256 paperId,
        AcademicPeerReview.PaperStatus decision
    ) internal {
        vm.prank(chair);
        system.makeDecision(paperId, decision);
    }

    // FIXTURE FUNCTIONS

    /**
     * @dev Fixture: Creates a basic setup with reviewers registered
     * @param system The contract instance
     */
    function fixtureBasicSetup(AcademicPeerReview system) internal {
        addReviewer(system, reviewer1, EXPERTISE_BLOCKCHAIN);
        addReviewer(system, reviewer2, EXPERTISE_SECURITY);
        addReviewer(system, reviewer3, EXPERTISE_CRYPTOGRAPHY);
    }

    /**
     * @dev Fixture: Creates a paper with no reviews
     * @param system The contract instance
     * @return paperId The created paper ID
     */
    function fixtureSubmittedPaper(AcademicPeerReview system)
        internal
        returns (uint256 paperId)
    {
        fixtureBasicSetup(system);
        paperId = submitPaper(
            system,
            author1,
            PAPER_HASH_1,
            TITLE_1,
            ABSTRACT_HASH_1
        );
    }

    /**
     * @dev Fixture: Creates a paper with one reviewer assigned
     * @param system The contract instance
     * @return paperId The paper ID
     * @return reviewId The review ID
     */
    function fixturePaperWithOneReviewer(AcademicPeerReview system)
        internal
        returns (uint256 paperId, uint256 reviewId)
    {
        paperId = fixtureSubmittedPaper(system);
        reviewId = assignReviewer(system, paperId, reviewer1);
    }

    /**
     * @dev Fixture: Creates a paper with multiple reviewers assigned
     * @param system The contract instance
     * @return paperId The paper ID
     * @return reviewId1 The first review ID
     * @return reviewId2 The second review ID
     */
    function fixturePaperWithMultipleReviewers(AcademicPeerReview system)
        internal
        returns (uint256 paperId, uint256 reviewId1, uint256 reviewId2)
    {
        paperId = fixtureSubmittedPaper(system);
        reviewId1 = assignReviewer(system, paperId, reviewer1);
        reviewId2 = assignReviewer(system, paperId, reviewer2);
    }

    /**
     * @dev Fixture: Creates a paper with one completed review
     * @param system The contract instance
     * @return paperId The paper ID
     * @return reviewId The review ID
     */
    function fixturePaperWithOneCompletedReview(AcademicPeerReview system)
        internal
        returns (uint256 paperId, uint256 reviewId)
    {
        (paperId, reviewId) = fixturePaperWithOneReviewer(system);
        submitReview(
            system,
            reviewer1,
            reviewId,
            8,
            COMMENTS_HASH_1,
            CONFIDENTIAL_HASH_1
        );
    }

    /**
     * @dev Fixture: Creates a paper with all reviews completed
     * @param system The contract instance
     * @return paperId The paper ID
     * @return reviewId1 The first review ID
     * @return reviewId2 The second review ID
     */
    function fixturePaperWithAllReviewsCompleted(AcademicPeerReview system)
        internal
        returns (uint256 paperId, uint256 reviewId1, uint256 reviewId2)
    {
        (paperId, reviewId1, reviewId2) = fixturePaperWithMultipleReviewers(system);
        
        submitReview(
            system,
            reviewer1,
            reviewId1,
            8,
            COMMENTS_HASH_1,
            CONFIDENTIAL_HASH_1
        );
        
        submitReview(
            system,
            reviewer2,
            reviewId2,
            7,
            COMMENTS_HASH_2,
            CONFIDENTIAL_HASH_2
        );
    }

    /**
     * @dev Fixture: Creates a paper that has been accepted
     * @param system The contract instance
     * @return paperId The paper ID
     */
    function fixtureAcceptedPaper(AcademicPeerReview system)
        internal
        returns (uint256 paperId)
    {
        (paperId,,) = fixturePaperWithAllReviewsCompleted(system);
        makeDecision(system, paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    /**
     * @dev Fixture: Creates a paper that has been rejected
     * @param system The contract instance
     * @return paperId The paper ID
     */
    function fixtureRejectedPaper(AcademicPeerReview system)
        internal
        returns (uint256 paperId)
    {
        (paperId,,) = fixturePaperWithAllReviewsCompleted(system);
        makeDecision(system, paperId, AcademicPeerReview.PaperStatus.Rejected);
    }

    /**
     * @dev Fixture: Creates a paper that needs revision
     * @param system The contract instance
     * @return paperId The paper ID
     */
    function fixtureRevisionNeededPaper(AcademicPeerReview system)
        internal
        returns (uint256 paperId)
    {
        (paperId,,) = fixturePaperWithAllReviewsCompleted(system);
        makeDecision(system, paperId, AcademicPeerReview.PaperStatus.RevisionNeeded);
    }

    /**
     * @dev Fixture: Creates multiple papers with various statuses
     * @param system The contract instance
     * @return submittedPaperId Paper in Submitted status
     * @return underReviewPaperId Paper in UnderReview status
     * @return acceptedPaperId Paper in Accepted status
     */
    function fixtureMultiplePapersVariousStatuses(AcademicPeerReview system)
        internal
        returns (
            uint256 submittedPaperId,
            uint256 underReviewPaperId,
            uint256 acceptedPaperId
        )
    {
        fixtureBasicSetup(system);
        
        // Submitted paper
        submittedPaperId = submitPaper(
            system,
            author1,
            PAPER_HASH_1,
            TITLE_1,
            ABSTRACT_HASH_1
        );
        
        // Under review paper
        underReviewPaperId = submitPaper(
            system,
            author2,
            PAPER_HASH_2,
            TITLE_2,
            ABSTRACT_HASH_2
        );
        assignReviewer(system, underReviewPaperId, reviewer1);
        
        // Accepted paper
        acceptedPaperId = submitPaper(
            system,
            author3,
            PAPER_HASH_3,
            TITLE_3,
            ABSTRACT_HASH_3
        );
        uint256 reviewId = assignReviewer(system, acceptedPaperId, reviewer2);
        submitReview(
            system,
            reviewer2,
            reviewId,
            9,
            COMMENTS_HASH_1,
            CONFIDENTIAL_HASH_1
        );
        makeDecision(system, acceptedPaperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    /**
     * @dev Fixture: Creates a scenario with revealed identities
     * @param system The contract instance
     * @return paperId The paper ID
     * @return reviewId The review ID
     */
    function fixtureRevealedIdentities(AcademicPeerReview system)
        internal
        returns (uint256 paperId, uint256 reviewId)
    {
        (paperId, reviewId) = fixturePaperWithOneCompletedReview(system);
        
        vm.prank(chair);
        system.revealAuthor(paperId);
        
        vm.prank(chair);
        system.revealReviewer(reviewId);
    }

    // ASSERTION HELPERS

    /**
     * @dev Asserts that a paper has the expected status
     * @param system The contract instance
     * @param paperId The paper ID
     * @param expectedStatus The expected status
     */
    function assertPaperStatus(
        AcademicPeerReview system,
        uint256 paperId,
        AcademicPeerReview.PaperStatus expectedStatus
    ) internal {
        (,, , AcademicPeerReview.PaperStatus status,,) = system.getPaperDetails(paperId);
        assertEq(uint256(status), uint256(expectedStatus), "Paper status mismatch");
    }

    /**
     * @dev Asserts that a review has the expected status
     * @param system The contract instance
     * @param reviewId The review ID
     * @param expectedStatus The expected status
     */
    function assertReviewStatus(
        AcademicPeerReview system,
        uint256 reviewId,
        AcademicPeerReview.ReviewStatus expectedStatus
    ) internal {
        (,,,, , AcademicPeerReview.ReviewStatus status) = system.getReviewDetails(reviewId);
        assertEq(uint256(status), uint256(expectedStatus), "Review status mismatch");
    }

    /**
     * @dev Asserts that an address is a registered reviewer
     * @param system The contract instance
     * @param addr The address to check
     */
    function assertIsReviewer(AcademicPeerReview system, address addr) internal {
        assertTrue(system.isReviewer(addr), "Address should be a reviewer");
    }

    /**
     * @dev Asserts that an address is not a registered reviewer
     * @param system The contract instance
     * @param addr The address to check
     */
    function assertIsNotReviewer(AcademicPeerReview system, address addr) internal {
        assertFalse(system.isReviewer(addr), "Address should not be a reviewer");
    }
}
