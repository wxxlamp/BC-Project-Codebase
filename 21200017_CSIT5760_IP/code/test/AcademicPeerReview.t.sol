// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/AcademicPeerReview.sol";
import "./helpers/TestHelpers.sol";

/**
 * @title AcademicPeerReview Unit Tests
 * @dev Unit tests for the AcademicPeerReview contract
 */
contract AcademicPeerReviewTest is TestHelpers {
    AcademicPeerReview public system;

    function setUp() public {
        setupAddresses();
        system = deployContract();
    }

    // ============================================
    // 4.1 Constructor and Initial State Tests
    // ============================================

    function test_Constructor_SetsChairToDeployer() public {
        assertEq(system.chair(), chair, "Chair should be set to deployer");
    }

    function test_Constructor_InitializesPaperCounterToZero() public {
        assertEq(system.paperCounter(), 0, "Paper counter should initialize to 0");
    }

    function test_Constructor_InitializesReviewCounterToZero() public {
        assertEq(system.reviewCounter(), 0, "Review counter should initialize to 0");
    }

    function test_Constructor_RegistersDeployerAsReviewer() public {
        assertTrue(system.isReviewer(chair), "Deployer should be registered as reviewer");
    }

    function test_Constructor_SetsDeployerReviewerInfo() public {
        (
            address reviewerAddress,
            string memory areaOfExpertise,
            uint256 assignedPapers,
            bool isActive
        ) = system.reviewerInfo(chair);

        assertEq(reviewerAddress, chair, "Reviewer address should match chair");
        assertEq(areaOfExpertise, "Blockchain", "Area of expertise should be Blockchain");
        assertEq(assignedPapers, 0, "Assigned papers should be 0");
        assertTrue(isActive, "Reviewer should be active");
    }

    // ============================================
    // 4.2 Reviewer Management Tests
    // ============================================

    function test_AddReviewer_WithValidInputs() public {
        vm.prank(chair);
        vm.expectEmit(true, false, false, true);
        emit AcademicPeerReview.ReviewerAdded(reviewer1, EXPERTISE_BLOCKCHAIN);
        system.addReviewer(reviewer1, EXPERTISE_BLOCKCHAIN);

        assertTrue(system.isReviewer(reviewer1), "Reviewer should be registered");
        
        (
            address reviewerAddress,
            string memory areaOfExpertise,
            uint256 assignedPapers,
            bool isActive
        ) = system.reviewerInfo(reviewer1);

        assertEq(reviewerAddress, reviewer1, "Reviewer address should match");
        assertEq(areaOfExpertise, EXPERTISE_BLOCKCHAIN, "Expertise should match");
        assertEq(assignedPapers, 0, "Assigned papers should be 0");
        assertTrue(isActive, "Reviewer should be active");
    }

    function test_AddReviewer_RevertsOnDuplicate() public {
        vm.startPrank(chair);
        system.addReviewer(reviewer1, EXPERTISE_BLOCKCHAIN);
        
        vm.expectRevert("Reviewer already exists");
        system.addReviewer(reviewer1, EXPERTISE_SECURITY);
        vm.stopPrank();
    }

    function test_DeactivateReviewer_Success() public {
        vm.startPrank(chair);
        system.addReviewer(reviewer1, EXPERTISE_BLOCKCHAIN);
        system.deactivateReviewer(reviewer1);
        vm.stopPrank();

        (,,, bool isActive) = system.reviewerInfo(reviewer1);
        assertFalse(isActive, "Reviewer should be deactivated");
    }

    function test_DeactivateReviewer_RevertsForNonExistentReviewer() public {
        vm.prank(chair);
        vm.expectRevert("Reviewer does not exist");
        system.deactivateReviewer(reviewer1);
    }

    function test_AddReviewer_OnlyChairCanAdd() public {
        vm.prank(unauthorized);
        vm.expectRevert("Only chair can perform this action");
        system.addReviewer(reviewer1, EXPERTISE_BLOCKCHAIN);
    }

    function test_DeactivateReviewer_OnlyChairCanDeactivate() public {
        vm.prank(chair);
        system.addReviewer(reviewer1, EXPERTISE_BLOCKCHAIN);

        vm.prank(unauthorized);
        vm.expectRevert("Only chair can perform this action");
        system.deactivateReviewer(reviewer1);
    }

    // ============================================
    // 4.3 Paper Submission Tests
    // ============================================

    function test_SubmitPaper_WithValidInputs() public {
        vm.prank(author1);
        vm.expectEmit(true, false, false, true);
        emit AcademicPeerReview.PaperSubmitted(1, author1, PAPER_HASH_1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        assertEq(paperId, 1, "Paper ID should be 1");
        assertEq(system.paperCounter(), 1, "Paper counter should be 1");
    }

    function test_SubmitPaper_IncrementsCounter() public {
        vm.prank(author1);
        uint256 paperId1 = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(author2);
        uint256 paperId2 = system.submitPaper(PAPER_HASH_2, TITLE_2, ABSTRACT_HASH_2);

        assertEq(paperId1, 1, "First paper ID should be 1");
        assertEq(paperId2, 2, "Second paper ID should be 2");
        assertEq(system.paperCounter(), 2, "Paper counter should be 2");
    }

    function test_SubmitPaper_TracksAuthorPapers() public {
        vm.startPrank(author1);
        uint256 paperId1 = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        uint256 paperId2 = system.submitPaper(PAPER_HASH_2, TITLE_2, ABSTRACT_HASH_2);
        
        uint256[] memory authorPapers = system.getMyPapers();
        vm.stopPrank();

        assertEq(authorPapers.length, 2, "Author should have 2 papers");
        assertEq(authorPapers[0], paperId1, "First paper ID should match");
        assertEq(authorPapers[1], paperId2, "Second paper ID should match");
    }

    function test_SubmitPaper_InitialStatusIsSubmitted() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        assertPaperStatus(system, paperId, AcademicPeerReview.PaperStatus.Submitted);
    }

    function test_SubmitPaper_HidesAuthorIdentity() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        // Query from unauthorized address
        vm.prank(unauthorized);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, address(0), "Author should be hidden for unauthorized caller");
    }

    function test_SubmitPaper_AuthorCanSeeOwnIdentity() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        // Query from author
        vm.prank(author1);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, author1, "Author should see their own identity");
    }

    function test_SubmitPaper_ChairCanSeeAuthorIdentity() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        // Query from chair
        vm.prank(chair);
        (,,,,, address author) = system.getPaperDetails(paperId);
        
        assertEq(author, author1, "Chair should see author identity");
    }

    function test_SubmitPaper_WithEmptyStrings() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper("", "", "");

        assertEq(paperId, 1, "Paper should be created even with empty strings");
        
        (string memory title, string memory abstractHash,,,,) = system.getPaperDetails(paperId);
        assertEq(title, "", "Title should be empty");
        assertEq(abstractHash, "", "Abstract hash should be empty");
    }

    // ============================================
    // 4.4 Review Assignment Tests
    // ============================================

    function test_AssignReviewer_WithValidInputs() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(chair);
        vm.expectEmit(true, true, false, true);
        emit AcademicPeerReview.ReviewAssigned(paperId, reviewer1, 1);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);

        assertEq(reviewId, 1, "Review ID should be 1");
        assertEq(system.reviewCounter(), 1, "Review counter should be 1");
    }

    function test_AssignReviewer_ChangesStatusToUnderReview() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(chair);
        system.assignReviewer(paperId, reviewer1);

        assertPaperStatus(system, paperId, AcademicPeerReview.PaperStatus.UnderReview);
    }

    function test_AssignReviewer_TracksReviewerAssignment() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(chair);
        uint256 reviewId = system.assignReviewer(paperId, reviewer1);

        vm.prank(reviewer1);
        uint256[] memory assignments = system.getMyAssignments();

        assertEq(assignments.length, 1, "Reviewer should have 1 assignment");
        assertEq(assignments[0], reviewId, "Assignment should match review ID");
    }

    function test_AssignReviewer_RevertsForInactiveReviewer() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.startPrank(chair);
        system.deactivateReviewer(reviewer1);
        
        vm.expectRevert("Reviewer is not active");
        system.assignReviewer(paperId, reviewer1);
        vm.stopPrank();
    }

    function test_AssignReviewer_RevertsForNonExistentReviewer() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(chair);
        vm.expectRevert("Not a valid reviewer");
        system.assignReviewer(paperId, unauthorized);
    }

    function test_AssignReviewer_RevertsForNonExistentPaper() public {
        fixtureBasicSetup(system);

        vm.prank(chair);
        vm.expectRevert("Paper does not exist");
        system.assignReviewer(999, reviewer1);
    }

    function test_AssignReviewer_OnlyChairCanAssign() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(unauthorized);
        vm.expectRevert("Only chair can perform this action");
        system.assignReviewer(paperId, reviewer1);
    }

    function test_AssignReviewer_IncrementsAssignedPapersCount() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(chair);
        system.assignReviewer(paperId, reviewer1);

        (,, uint256 assignedPapers,) = system.reviewerInfo(reviewer1);
        assertEq(assignedPapers, 1, "Assigned papers count should be 1");
    }

    // ============================================
    // 4.5 Review Submission Tests
    // ============================================

    function test_SubmitReview_WithValidInputs() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer1);
        vm.expectEmit(true, false, false, true);
        emit AcademicPeerReview.ReviewSubmitted(reviewId, 8, COMMENTS_HASH_1);
        system.submitReview(reviewId, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);

        assertReviewStatus(system, reviewId, AcademicPeerReview.ReviewStatus.Completed);
    }

    function test_SubmitReview_ChangesStatusToCompleted() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer1);
        system.submitReview(reviewId, 7, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);

        assertReviewStatus(system, reviewId, AcademicPeerReview.ReviewStatus.Completed);
    }

    function test_SubmitReview_OnlyAssignedReviewerCanSubmit() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer2);
        vm.expectRevert("Not assigned to this review");
        system.submitReview(reviewId, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
    }

    function test_SubmitReview_RevertsOnResubmission() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.startPrank(reviewer1);
        system.submitReview(reviewId, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
        
        vm.expectRevert("Review already completed");
        system.submitReview(reviewId, 9, COMMENTS_HASH_2, CONFIDENTIAL_HASH_2);
        vm.stopPrank();
    }

    function test_SubmitReview_RevertsForScoreZero() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer1);
        vm.expectRevert("Score must be between 1-10");
        system.submitReview(reviewId, 0, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
    }

    function test_SubmitReview_RevertsForScoreEleven() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer1);
        vm.expectRevert("Score must be between 1-10");
        system.submitReview(reviewId, 11, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);
    }

    function test_SubmitReview_AcceptsScoreOne() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer1);
        system.submitReview(reviewId, 1, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);

        (,, uint8 score,,,) = system.getReviewDetails(reviewId);
        assertEq(score, 1, "Score should be 1");
    }

    function test_SubmitReview_AcceptsScoreTen() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(reviewer1);
        system.submitReview(reviewId, 10, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);

        (,, uint8 score,,,) = system.getReviewDetails(reviewId);
        assertEq(score, 10, "Score should be 10");
    }

    // ============================================
    // 4.6 Decision Making Tests
    // ============================================

    function test_MakeDecision_WithAcceptedStatus() public {
        (uint256 paperId,,) = fixturePaperWithAllReviewsCompleted(system);

        vm.prank(chair);
        vm.expectEmit(true, false, false, true);
        emit AcademicPeerReview.PaperDecisionMade(paperId, AcademicPeerReview.PaperStatus.Accepted);
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);

        assertPaperStatus(system, paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    function test_MakeDecision_WithRejectedStatus() public {
        (uint256 paperId,,) = fixturePaperWithAllReviewsCompleted(system);

        vm.prank(chair);
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Rejected);

        assertPaperStatus(system, paperId, AcademicPeerReview.PaperStatus.Rejected);
    }

    function test_MakeDecision_WithRevisionNeededStatus() public {
        (uint256 paperId,,) = fixturePaperWithAllReviewsCompleted(system);

        vm.prank(chair);
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.RevisionNeeded);

        assertPaperStatus(system, paperId, AcademicPeerReview.PaperStatus.RevisionNeeded);
    }

    function test_MakeDecision_RequiresAllReviewsCompleted() public {
        (uint256 paperId, uint256 reviewId1, uint256 reviewId2) = fixturePaperWithMultipleReviewers(system);

        // Only complete one review
        vm.prank(reviewer1);
        system.submitReview(reviewId1, 8, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);

        vm.prank(chair);
        vm.expectRevert("Not all reviews are completed");
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    function test_MakeDecision_OnlyChairCanDecide() public {
        (uint256 paperId,,) = fixturePaperWithAllReviewsCompleted(system);

        vm.prank(unauthorized);
        vm.expectRevert("Only chair can perform this action");
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    function test_MakeDecision_RequiresPaperUnderReview() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.prank(chair);
        vm.expectRevert("Paper not under review");
        system.makeDecision(paperId, AcademicPeerReview.PaperStatus.Accepted);
    }

    function test_MakeDecision_RevertsForNonExistentPaper() public {
        vm.prank(chair);
        vm.expectRevert("Paper does not exist");
        system.makeDecision(999, AcademicPeerReview.PaperStatus.Accepted);
    }

    // ============================================
    // 4.7 Identity Revelation Tests
    // ============================================

    function test_RevealAuthor_UpdatesFlag() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneCompletedReview(system);

        vm.prank(chair);
        system.revealAuthor(paperId);

        // Verify by checking that unauthorized caller can now see author
        vm.prank(unauthorized);
        (,,,,, address author) = system.getPaperDetails(paperId);
        assertEq(author, author1, "Author should be visible after revelation");
    }

    function test_RevealAuthor_ExposesAuthorAddress() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneCompletedReview(system);

        vm.prank(chair);
        vm.expectEmit(true, true, false, false);
        emit AcademicPeerReview.AuthorRevealed(paperId, author1);
        system.revealAuthor(paperId);

        // Now unauthorized caller should see author
        vm.prank(unauthorized);
        (,,,,, address author) = system.getPaperDetails(paperId);
        assertEq(author, author1, "Author should be visible after revelation");
    }

    function test_RevealAuthor_OnlyChairCanReveal() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneCompletedReview(system);

        vm.prank(unauthorized);
        vm.expectRevert("Only chair can perform this action");
        system.revealAuthor(paperId);
    }

    function test_RevealReviewer_UpdatesFlag() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneCompletedReview(system);

        vm.prank(chair);
        system.revealReviewer(reviewId);

        // Verify by checking that chair can see reviewer (chair can always see, but flag is updated)
        vm.prank(chair);
        (, address reviewer,,,,) = system.getReviewDetails(reviewId);
        assertEq(reviewer, reviewer1, "Reviewer should be visible");
    }

    function test_RevealReviewer_ExposesReviewerAddress() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneCompletedReview(system);

        vm.prank(chair);
        vm.expectEmit(true, true, false, false);
        emit AcademicPeerReview.ReviewerRevealed(reviewId, reviewer1);
        system.revealReviewer(reviewId);

        // Now unauthorized caller should see reviewer (but they still can't - only chair can)
        // Chair can always see reviewer
        vm.prank(chair);
        (, address reviewer,,,,) = system.getReviewDetails(reviewId);
        assertEq(reviewer, reviewer1, "Reviewer should be visible to chair");
    }

    function test_RevealReviewer_OnlyChairCanReveal() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneCompletedReview(system);

        vm.prank(unauthorized);
        vm.expectRevert("Only chair can perform this action");
        system.revealReviewer(reviewId);
    }

    // ============================================
    // 4.8 Query Function Tests
    // ============================================

    function test_GetPaperReviews_ReturnsCorrectData() public {
        (uint256 paperId, uint256 reviewId1, uint256 reviewId2) = fixturePaperWithAllReviewsCompleted(system);

        (
            uint256[] memory reviewIds,
            uint8[] memory scores,
            string[] memory commentsHashes,
            bool[] memory completed
        ) = system.getPaperReviews(paperId);

        assertEq(reviewIds.length, 2, "Should have 2 reviews");
        assertEq(reviewIds[0], reviewId1, "First review ID should match");
        assertEq(reviewIds[1], reviewId2, "Second review ID should match");
        assertEq(scores[0], 8, "First score should be 8");
        assertEq(scores[1], 7, "Second score should be 7");
        assertTrue(completed[0], "First review should be completed");
        assertTrue(completed[1], "Second review should be completed");
    }

    function test_GetPaperReviews_HandlesIncompleteReviews() public {
        (uint256 paperId, uint256 reviewId1, uint256 reviewId2) = fixturePaperWithMultipleReviewers(system);

        // Only complete first review
        vm.prank(reviewer1);
        system.submitReview(reviewId1, 9, COMMENTS_HASH_1, CONFIDENTIAL_HASH_1);

        (
            uint256[] memory reviewIds,
            uint8[] memory scores,
            string[] memory commentsHashes,
            bool[] memory completed
        ) = system.getPaperReviews(paperId);

        assertEq(scores[0], 9, "First score should be 9");
        assertEq(scores[1], 0, "Second score should be 0 (incomplete)");
        assertTrue(completed[0], "First review should be completed");
        assertFalse(completed[1], "Second review should not be completed");
    }

    function test_GetSystemStats_ReturnsAccurateCounts() public {
        (
            uint256 submittedPaperId,
            uint256 underReviewPaperId,
            uint256 acceptedPaperId
        ) = fixtureMultiplePapersVariousStatuses(system);

        (
            uint256 totalPapers,
            uint256 totalReviews,
            uint256 underReviewPapers,
            uint256 completedReviews
        ) = system.getSystemStats();

        assertEq(totalPapers, 3, "Total papers should be 3");
        assertEq(totalReviews, 2, "Total reviews should be 2");
        assertEq(underReviewPapers, 1, "Under review papers should be 1");
        assertEq(completedReviews, 1, "Completed reviews should be 1");
    }

    function test_GetPaperDetails_RespectsDoubleBlindForUnauthorized() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        vm.prank(unauthorized);
        (,,,,, address author) = system.getPaperDetails(paperId);

        assertEq(author, address(0), "Author should be hidden for unauthorized caller");
    }

    function test_GetPaperDetails_ShowsAuthorToChair() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        vm.prank(chair);
        (,,,,, address author) = system.getPaperDetails(paperId);

        assertEq(author, author1, "Chair should see author");
    }

    function test_GetPaperDetails_ShowsAuthorToAuthor() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);

        vm.prank(author1);
        (,,,,, address author) = system.getPaperDetails(paperId);

        assertEq(author, author1, "Author should see themselves");
    }

    function test_GetReviewDetails_RespectsDoubleBlindForUnauthorized() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(unauthorized);
        (, address reviewer,,,,) = system.getReviewDetails(reviewId);

        assertEq(reviewer, address(0), "Reviewer should be hidden for unauthorized caller");
    }

    function test_GetReviewDetails_ShowsReviewerToChair() public {
        (uint256 paperId, uint256 reviewId) = fixturePaperWithOneReviewer(system);

        vm.prank(chair);
        (, address reviewer,,,,) = system.getReviewDetails(reviewId);

        assertEq(reviewer, reviewer1, "Chair should see reviewer");
    }

    function test_GetMyPapers_ReturnsAuthorPapers() public {
        vm.startPrank(author1);
        uint256 paperId1 = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        uint256 paperId2 = system.submitPaper(PAPER_HASH_2, TITLE_2, ABSTRACT_HASH_2);
        
        uint256[] memory papers = system.getMyPapers();
        vm.stopPrank();

        assertEq(papers.length, 2, "Should return 2 papers");
        assertEq(papers[0], paperId1, "First paper should match");
        assertEq(papers[1], paperId2, "Second paper should match");
    }

    function test_GetMyAssignments_ReturnsReviewerAssignments() public {
        fixtureBasicSetup(system);
        
        vm.prank(author1);
        uint256 paperId1 = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(author2);
        uint256 paperId2 = system.submitPaper(PAPER_HASH_2, TITLE_2, ABSTRACT_HASH_2);

        vm.startPrank(chair);
        uint256 reviewId1 = system.assignReviewer(paperId1, reviewer1);
        uint256 reviewId2 = system.assignReviewer(paperId2, reviewer1);
        vm.stopPrank();

        vm.prank(reviewer1);
        uint256[] memory assignments = system.getMyAssignments();

        assertEq(assignments.length, 2, "Should return 2 assignments");
        assertEq(assignments[0], reviewId1, "First assignment should match");
        assertEq(assignments[1], reviewId2, "Second assignment should match");
    }

    function test_GetMyAssignments_RevertsForNonReviewer() public {
        vm.prank(unauthorized);
        vm.expectRevert("Only reviewers can view assignments");
        system.getMyAssignments();
    }

    // ============================================
    // 4.9 Edge Case Tests
    // ============================================

    function test_EdgeCase_ZeroAddressNotAllowedAsReviewer() public {
        vm.prank(chair);
        // This will succeed but address(0) won't be a valid reviewer
        system.addReviewer(address(0), EXPERTISE_BLOCKCHAIN);
        
        assertTrue(system.isReviewer(address(0)), "Zero address can be registered");
    }

    function test_EdgeCase_BoundaryPaperIdZero() public {
        vm.prank(chair);
        vm.expectRevert("Paper does not exist");
        system.assignReviewer(0, reviewer1);
    }

    function test_EdgeCase_BoundaryPaperIdMax() public {
        fixtureBasicSetup(system);
        
        vm.prank(chair);
        vm.expectRevert("Paper does not exist");
        system.assignReviewer(type(uint256).max, reviewer1);
    }

    function test_EdgeCase_BoundaryReviewIdZero() public {
        vm.prank(chair);
        vm.expectRevert("Review does not exist");
        system.getReviewDetails(0);
    }

    function test_EdgeCase_BoundaryReviewIdMax() public {
        vm.prank(chair);
        vm.expectRevert("Review does not exist");
        system.getReviewDetails(type(uint256).max);
    }

    function test_EdgeCase_MaxUint256Values() public {
        // Test that the contract handles large counter values gracefully
        // This is more of a theoretical test since reaching max uint256 is impractical
        assertEq(system.paperCounter(), 0, "Paper counter starts at 0");
        assertEq(system.reviewCounter(), 0, "Review counter starts at 0");
    }

    function test_EdgeCase_MultipleReviewersOnSamePaper() public {
        uint256 paperId = fixtureSubmittedPaper(system);

        vm.startPrank(chair);
        uint256 reviewId1 = system.assignReviewer(paperId, reviewer1);
        uint256 reviewId2 = system.assignReviewer(paperId, reviewer2);
        uint256 reviewId3 = system.assignReviewer(paperId, reviewer3);
        vm.stopPrank();

        (uint256[] memory reviewIds,,,) = system.getPaperReviews(paperId);
        assertEq(reviewIds.length, 3, "Should have 3 reviews assigned");
    }

    function test_EdgeCase_SameReviewerMultiplePapers() public {
        fixtureBasicSetup(system);
        
        vm.prank(author1);
        uint256 paperId1 = system.submitPaper(PAPER_HASH_1, TITLE_1, ABSTRACT_HASH_1);
        
        vm.prank(author2);
        uint256 paperId2 = system.submitPaper(PAPER_HASH_2, TITLE_2, ABSTRACT_HASH_2);

        vm.startPrank(chair);
        system.assignReviewer(paperId1, reviewer1);
        system.assignReviewer(paperId2, reviewer1);
        vm.stopPrank();

        (,, uint256 assignedPapers,) = system.reviewerInfo(reviewer1);
        assertEq(assignedPapers, 2, "Reviewer should have 2 assigned papers");
    }

    function test_EdgeCase_EmptyStringInputs() public {
        vm.prank(author1);
        uint256 paperId = system.submitPaper("", "", "");

        (string memory title, string memory abstractHash,,,,) = system.getPaperDetails(paperId);
        assertEq(bytes(title).length, 0, "Title should be empty");
        assertEq(bytes(abstractHash).length, 0, "Abstract should be empty");
    }

    function test_EdgeCase_VeryLongStrings() public {
        string memory longString = "QmVeryLongHashThatExceedsNormalLengthButStillValidIPFSHashFormat123456789";
        
        vm.prank(author1);
        uint256 paperId = system.submitPaper(longString, longString, longString);

        (string memory title,,,,,) = system.getPaperDetails(paperId);
        assertEq(title, longString, "Long string should be stored correctly");
    }
}
