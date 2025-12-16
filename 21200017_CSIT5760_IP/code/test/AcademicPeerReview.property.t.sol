// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/AcademicPeerReview.sol";
import "./helpers/TestHelpers.sol";

/**
 * @title AcademicPeerReview Property-Based Tests
 * @dev Property-based tests using Foundry's fuzzing capabilities
 * These tests verify that system invariants hold across many random inputs
 */
contract AcademicPeerReviewPropertyTest is TestHelpers {
    AcademicPeerReview public system;

    function setUp() public {
        setupAddresses();
        system = deployContract();
        fixtureBasicSetup(system);
    }

    // ============================================
    // Access Control Properties
    // ============================================

    /**
     * @dev Property: Only chair can add reviewers
     * Tests that unauthorized addresses cannot add reviewers
     */
    function testProperty_OnlyChairCanAddReviewer(address caller) public {
        vm.assume(caller != chair);
        
        vm.prank(caller);
        vm.expectRevert("Only chair can perform this action");
        system.addReviewer(makeAddr("newReviewer"), "Test");
    }

    /**
     * @dev Property: Only chair can assign reviewers
     * Tests that unauthorized addresses cannot assign reviewers to papers
     */
    function testProperty_OnlyChairCanAssignReviewer(address caller) public {
        vm.assume(caller != chair);
        vm.assume(caller != reviewer1);
        vm.assume(caller != reviewer2);
        vm.assume(caller != reviewer3);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(caller);
        vm.expectRevert("Only chair can perform this action");
        system.assignReviewer(paperId, reviewer1);
    }

    /**
     * @dev Property: Only chair can make decisions
     * Tests that unauthorized addresses cannot make final decisions on papers
     */
    function testProperty_OnlyChairCanMakeDecision(address caller) public {
        vm.assume(caller != chair);
        vm.assume(caller != reviewer1);
        vm.assume(caller != reviewer2);
        vm.assume(caller != reviewer3);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(reviewer1);
        system.submitReview(reviewId, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        
        vm.prank(caller);
        vm.expectRevert("Only chair can perform this action");
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    /**
     * @dev Property: Only chair can reveal author identity
     * Tests that unauthorized addresses cannot reveal author identities
     */
    function testProperty_OnlyChairCanRevealAuthor(address caller) public {
        vm.assume(caller != chair);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(caller);
        vm.expectRevert("Only chair can perform this action");
        system.revealAuthor(paperId);
    }

    /**
     * @dev Property: Only chair can reveal reviewer identity
     * Tests that unauthorized addresses cannot reveal reviewer identities
     */
    function testProperty_OnlyChairCanRevealReviewer(address caller) public {
        vm.assume(caller != chair);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(caller);
        vm.expectRevert("Only chair can perform this action");
        system.revealReviewer(reviewId);
    }

    // ============================================
    // Paper Status Transition Properties
    // ============================================

    /**
     * @dev Property: All submitted papers start with Submitted status
     * Tests that paper status is always initialized correctly
     */
    function testProperty_PapersStartAsSubmitted(
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(paperHash, title, abstractHash);
        
        (,, , AcademicPeerReview.PaperStatus status,,) = system.getPaperDetails(paperId);
        assertEq(uint256(status), uint256(AcademicPeerReview.PaperStatus.Submitted));
    }

    /**
     * @dev Property: Assigning reviewer changes status to UnderReview
     * Tests that paper status transitions correctly when reviewer is assigned
     */
    function testProperty_AssignmentChangesStatusToUnderReview(
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(paperHash, title, abstractHash);
        
        vm.prank(chair);
        system.assignReviewer(paperId, reviewer1);
        
        (,, , AcademicPeerReview.PaperStatus status,,) = system.getPaperDetails(paperId);
        assertEq(uint256(status), uint256(AcademicPeerReview.PaperStatus.UnderReview));
    }

    /**
     * @dev Property: Decision changes paper to final status
     * Tests that making a decision correctly updates paper status
     */
    function testProperty_DecisionChangesToFinalStatus(uint8 decisionSeed) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(reviewer1);
        system.submitReview(reviewId, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        
        AcademicPeerReview.PaperStatus finalStatus;
        if (decisionSeed % 3 == 0) {
            finalStatus = AcademicPeerReview.PaperStatus.Accepted;
        } else if (decisionSeed % 3 == 1) {
            finalStatus = AcademicPeerReview.PaperStatus.Rejected;
        } else {
            finalStatus = AcademicPeerReview.PaperStatus.RevisionNeeded;
        }
        
        vm.prank(chair);
        system.makeDecision(paperId, finalStatus);
        
        (,, , AcademicPeerReview.PaperStatus status,,) = system.getPaperDetails(paperId);
        assertEq(uint256(status), uint256(finalStatus));
    }

    /**
     * @dev Property: Cannot make decision on non-UnderReview papers
     * Tests that decisions can only be made on papers under review
     */
    function testProperty_CannotDecideOnSubmittedPaper(
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(paperHash, title, abstractHash);
        
        vm.prank(chair);
        vm.expectRevert("Paper not under review");
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    // ============================================
    // Double-Blind Privacy Properties
    // ============================================

    /**
     * @dev Property: Author identity hidden from unauthorized callers
     * Tests that author address is not visible to unauthorized users
     */
    function testProperty_AuthorHiddenFromUnauthorized(address caller) public {
        vm.assume(caller != chair);
        vm.assume(caller != author1);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(caller);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, address(0));
    }

    /**
     * @dev Property: Author can always see own identity
     * Tests that authors can view their own address
     */
    function testProperty_AuthorCanSeeOwnIdentity(
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(paperHash, title, abstractHash);
        
        vm.prank(author1);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, author1);
    }

    /**
     * @dev Property: Chair can always see author identity
     * Tests that chair has access to author information
     */
    function testProperty_ChairCanSeeAuthor(
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(paperHash, title, abstractHash);
        
        vm.prank(chair);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, author1);
    }

    /**
     * @dev Property: After revelation, all callers can see author
     * Tests that author identity becomes public after revelation
     */
    function testProperty_AuthorVisibleAfterRevelation(address caller) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        system.revealAuthor(paperId);
        
        vm.prank(caller);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, author1);
    }

    /**
     * @dev Property: Reviewer identity hidden from non-chair
     * Tests that reviewer address is not visible to unauthorized users
     */
    function testProperty_ReviewerHiddenFromUnauthorized(address caller) public {
        vm.assume(caller != chair);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(caller);
        (, address reviewer,,,,) = system.getReviewDetails(reviewId);
        
        assertEq(reviewer, address(0));
    }

    /**
     * @dev Property: Chair can always see reviewer identity
     * Tests that chair has access to reviewer information
     */
    function testProperty_ChairCanSeeReviewer(
        string memory paperHash,
        string memory title,
        string memory abstractHash
    ) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(paperHash, title, abstractHash);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(chair);
        (, address reviewer,,,,) = system.getReviewDetails(reviewId);
        
        assertEq(reviewer, reviewer1);
    }

    // ============================================
    // Review Score Validation Properties
    // ============================================

    /**
     * @dev Property: Valid scores (1-10) are accepted
     * Tests that all scores in valid range are accepted
     */
    function testProperty_ValidScoresAccepted(uint8 score) public {
        vm.assume(score >= 1 && score <= 10);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(reviewer1);
        system.submitReview(reviewId, score, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        
        (,, uint8 storedScore,,,) = system.getReviewDetails(reviewId);
        assertEq(storedScore, score);
    }

    /**
     * @dev Property: Score 0 is rejected
     * Tests that score 0 is not accepted
     */
    function testProperty_ScoreZeroRejected() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(reviewer1);
        vm.expectRevert("Score must be between 1-10");
        system.submitReview(reviewId, 0, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
    }

    /**
     * @dev Property: Scores above 10 are rejected
     * Tests that scores greater than 10 are not accepted
     */
    function testProperty_ScoresAbove10Rejected(uint8 score) public {
        vm.assume(score > 10);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(reviewer1);
        vm.expectRevert("Score must be between 1-10");
        system.submitReview(reviewId, score, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
    }

    // ============================================
    // Review Completion Requirements
    // ============================================

    /**
     * @dev Property: Decision succeeds when all reviews complete
     * Tests that decisions can be made when all reviews are submitted
     */
    function testProperty_DecisionSucceedsWithAllReviewsComplete(uint8 numReviewers) public {
        vm.assume(numReviewers >= 1 && numReviewers <= 3);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        for (uint8 i = 0; i < numReviewers; i++) {
            address reviewer;
            if (i == 0) reviewer = reviewer1;
            else if (i == 1) reviewer = reviewer2;
            else reviewer = reviewer3;
            
            vm.prank(chair);
            uint256 reviewId = system.assignReviewer(paperId, reviewer);
            
            vm.prank(reviewer);
            system.submitReview(reviewId, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        }
        
        vm.prank(chair);
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
        
        (,, , AcademicPeerReview.PaperStatus status,,) = system.getPaperDetails(paperId);
        assertEq(uint256(status), uint256(AcademicPeerReview.PaperStatus.Accepted));
    }

    /**
     * @dev Property: Decision fails with incomplete reviews
     * Tests that decisions cannot be made when reviews are incomplete
     */
    function testProperty_DecisionFailsWithIncompleteReviews() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId1 = system.assignReviewer(paperId, reviewer1);
        vm.prank(chair);
        system.assignReviewer(paperId, reviewer2);
        
        vm.prank(reviewer1);
        system.submitReview(reviewId1, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        
        vm.prank(chair);
        vm.expectRevert("Not all reviews are completed");
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    /**
     * @dev Property: Single reviewer completion is sufficient
     * Tests that papers with one reviewer can be decided after that review
     */
    function testProperty_SingleReviewerSufficient(uint8 score) public {
        vm.assume(score >= 1 && score <= 10);
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);
        
        vm.prank(reviewer1);
        system.submitReview(reviewId, score, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        
        vm.prank(chair);
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
        
        (,, , AcademicPeerReview.PaperStatus status,,) = system.getPaperDetails(paperId);
        assertEq(uint256(status), uint256(AcademicPeerReview.PaperStatus.Accepted));
    }

    /**
     * @dev Property: All decision types require complete reviews
     * Tests that all decision types enforce review completion
     */
    function testProperty_AllDecisionTypesRequireCompletion(uint8 decisionSeed) public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(chair);
        system.assignReviewer(paperId, reviewer1);
        
        AcademicPeerReview.PaperStatus decision;
        if (decisionSeed % 3 == 0) {
            decision = AcademicPeerReview.PaperStatus.Accepted;
        } else if (decisionSeed % 3 == 1) {
            decision = AcademicPeerReview.PaperStatus.Rejected;
        } else {
            decision = AcademicPeerReview.PaperStatus.RevisionNeeded;
        }
        
        vm.prank(chair);
        vm.expectRevert("Not all reviews are completed");
        system.makeDecision(paperId, decision);
    }
}
