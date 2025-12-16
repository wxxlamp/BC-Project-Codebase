// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title Academic Peer Review System
 * @dev A decentralized, transparent, and double-blind academic paper review system
 * This contract manages the entire peer review process including paper submission,
 * reviewer assignment, review submission, and final decision making with identity protection
 */
contract AcademicPeerReview {
    // Contract administrator and chairperson address
    address public chair;

    // Counters for tracking papers and reviews
    uint256 public paperCounter;
    uint256 public reviewCounter;

    // Enumeration for paper status throughout the review process
    enum PaperStatus {
        Submitted,
        UnderReview,
        Accepted,
        Rejected,
        RevisionNeeded
    }

    // Enumeration for review status
    enum ReviewStatus {
        Assigned,
        Completed
    }

    // Structure to store paper information
    struct Paper {
        uint256 paperId; // Unique identifier for the paper
        address author; // Author's address (hidden during double-blind phase)
        string paperHash; // IPFS hash or content identifier for the full paper
        string title; // Paper title
        string abstractHash; // IPFS hash for the abstract
        uint256 submissionTime; // Timestamp when paper was submitted
        PaperStatus status; // Current status in the review process
        uint256[] reviewIds; // Array of review IDs assigned to this paper
        bool isAuthorRevealed; // Flag indicating if author identity is revealed
    }

    // Structure to store review information
    struct Review {
        uint256 reviewId; // Unique identifier for the review
        uint256 paperId; // ID of the paper being reviewed
        address reviewer; // Reviewer's address (hidden during double-blind phase)
        uint8 score; // Numerical score (1-10) given by reviewer
        string commentsHash; // IPFS hash for public comments
        string confidentialCommentsHash; // IPFS hash for confidential comments to chair
        uint256 reviewTime; // Timestamp when review was submitted
        ReviewStatus status; // Current status of the review
        bool isReviewerRevealed; // Flag indicating if reviewer identity is revealed
    }

    // Structure to store reviewer information and statistics
    struct ReviewerInfo {
        address reviewerAddress; // Reviewer's Ethereum address
        string areaOfExpertise; // Reviewer's field of expertise
        uint256 assignedPapers; // Number of papers currently assigned to this reviewer
        bool isActive; // Flag indicating if reviewer is active
    }

    // MAPPINGS

    // Main storage mappings
    mapping(uint256 => Paper) public papers; // Paper ID -> Paper details
    mapping(uint256 => Review) public reviews; // Review ID -> Review details
    mapping(address => bool) public reviewers; // Address -> Is reviewer
    mapping(address => ReviewerInfo) public reviewerInfo; // Address -> Reviewer info
    mapping(address => uint256[]) public authorPapers; // Author -> List of paper IDs
    mapping(address => uint256[]) public reviewerAssignments; // Reviewer -> List of review IDs

    // Double-blind review privacy mappings (only chair can access these)
    mapping(uint256 => address) private paperToAuthor; // Paper ID -> Actual author address
    mapping(uint256 => address) private reviewToReviewer; // Review ID -> Actual reviewer address

    // EVENTS

    // Event emitted when a new paper is submitted
    event PaperSubmitted(uint256 paperId, address author, string paperHash);

    // Event emitted when a new reviewer is added to the system
    event ReviewerAdded(address reviewer, string expertise);

    // Event emitted when a review is assigned to a reviewer
    event ReviewAssigned(uint256 paperId, address reviewer, uint256 reviewId);

    // Event emitted when a reviewer submits their review
    event ReviewSubmitted(uint256 reviewId, uint8 score, string comments);

    // Event emitted when chair makes final decision on a paper
    event PaperDecisionMade(uint256 paperId, PaperStatus decision);

    // Event emitted when author identity is revealed after review process
    event AuthorRevealed(uint256 paperId, address author);

    // Event emitted when reviewer identity is revealed after review process
    event ReviewerRevealed(uint256 reviewId, address reviewer);

    // MODIFIERS

    /**
     * @dev Restricts function access to only the chairperson
     */
    modifier onlyChair() {
        require(msg.sender == chair, "Only chair can perform this action");
        _;
    }

    /**
     * @dev Restricts function access to only registered reviewers
     */
    modifier onlyReviewer() {
        require(reviewers[msg.sender], "Only reviewers can perform this action");
        _;
    }

    /**
     * @dev Restricts function access to only the author of the specified paper
     * @param paperId The ID of the paper to check authorship
     */
    modifier onlyPaperAuthor(uint256 paperId) {
        require(paperToAuthor[paperId] == msg.sender, "Only paper author can perform this action");
        _;
    }

    // CONSTRUCTOR

    /**
     * @dev Initializes the contract and sets up initial state
     * The deployer becomes the chair and is automatically registered as a reviewer
     */
    constructor() {
        chair = msg.sender; // Set contract deployer as chair
        paperCounter = 0; // Initialize paper counter
        reviewCounter = 0; // Initialize review counter

        // Automatically register deployer as reviewer for testing convenience
        reviewers[msg.sender] = true;
        reviewerInfo[msg.sender] = ReviewerInfo({
            reviewerAddress: msg.sender,
            areaOfExpertise: "Blockchain",
            assignedPapers: 0,
            isActive: true
        });
    }

    // CHAIR FUNCTIONS

    /**
     * @dev Adds a new reviewer to the system (Chair only)
     * @param reviewerAddress The Ethereum address of the reviewer to add
     * @param expertise The area of expertise of the reviewer
     */
    function addReviewer(address reviewerAddress, string memory expertise) public onlyChair {
        require(!reviewers[reviewerAddress], "Reviewer already exists");

        // Register the reviewer
        reviewers[reviewerAddress] = true;
        reviewerInfo[reviewerAddress] = ReviewerInfo({
            reviewerAddress: reviewerAddress,
            areaOfExpertise: expertise,
            assignedPapers: 0,
            isActive: true
        });

        emit ReviewerAdded(reviewerAddress, expertise);
    }

    /**
     * @dev Deactivates a reviewer (Chair only)
     * @param reviewerAddress The address of the reviewer to deactivate
     */
    function deactivateReviewer(address reviewerAddress) public onlyChair {
        require(reviewers[reviewerAddress], "Reviewer does not exist");
        reviewerInfo[reviewerAddress].isActive = false;
    }

    /**
     * @dev Assigns a reviewer to a paper (Chair only)
     * @param paperId The ID of the paper to assign
     * @param reviewerAddress The address of the reviewer to assign
     * @return The ID of the newly created review assignment
     */
    function assignReviewer(uint256 paperId, address reviewerAddress)
        public
        onlyChair
        returns (uint256)
    {
        require(paperId > 0 && paperId <= paperCounter, "Paper does not exist");
        require(reviewers[reviewerAddress], "Not a valid reviewer");
        require(reviewerInfo[reviewerAddress].isActive, "Reviewer is not active");

        // Create new review assignment
        reviewCounter++;

        Review storage newReview = reviews[reviewCounter];
        newReview.reviewId = reviewCounter;
        newReview.paperId = paperId;
        newReview.reviewer = address(0); // Anonymous during double-blind phase
        newReview.score = 0; // Initialize score
        newReview.commentsHash = ""; // Initialize comments
        newReview.confidentialCommentsHash = ""; // Initialize confidential comments
        newReview.reviewTime = 0; // Initialize review time
        newReview.status = ReviewStatus.Assigned;
        newReview.isReviewerRevealed = false; // Identity hidden initially

        // Store the actual reviewer address in private mapping
        reviewToReviewer[reviewCounter] = reviewerAddress;

        // Update paper with new review assignment
        papers[paperId].reviewIds.push(reviewCounter);
        papers[paperId].status = PaperStatus.UnderReview;

        // Update reviewer assignments and statistics
        reviewerAssignments[reviewerAddress].push(reviewCounter);
        reviewerInfo[reviewerAddress].assignedPapers++;

        emit ReviewAssigned(paperId, reviewerAddress, reviewCounter);
        return reviewCounter;
    }

    /**
     * @dev Makes final decision on a paper (Chair only)
     * @param paperId The ID of the paper to decide on
     * @param decision The final decision (Accepted/Rejected/RevisionNeeded)
     */
    function makeDecision(uint256 paperId, PaperStatus decision) public onlyChair {
        require(paperId > 0 && paperId <= paperCounter, "Paper does not exist");
        require(papers[paperId].status == PaperStatus.UnderReview, "Paper not under review");

        // Verify all reviews are completed before making decision
        bool allReviewsCompleted = true;
        for (uint256 i = 0; i < papers[paperId].reviewIds.length; i++) {
            if (reviews[papers[paperId].reviewIds[i]].status != ReviewStatus.Completed) {
                allReviewsCompleted = false;
                break;
            }
        }

        require(allReviewsCompleted, "Not all reviews are completed");

        // Update paper status with final decision
        papers[paperId].status = decision;
        emit PaperDecisionMade(paperId, decision);
    }

    /**
     * @dev Reveals author identity after review process (Chair only)
     * @param paperId The ID of the paper whose author to reveal
     */
    function revealAuthor(uint256 paperId) public onlyChair {
        papers[paperId].isAuthorRevealed = true;
        papers[paperId].author = paperToAuthor[paperId];
        emit AuthorRevealed(paperId, paperToAuthor[paperId]);
    }

    /**
     * @dev Reveals reviewer identity after review process (Chair only)
     * @param reviewId The ID of the review whose reviewer to reveal
     */
    function revealReviewer(uint256 reviewId) public onlyChair {
        reviews[reviewId].isReviewerRevealed = true;
        reviews[reviewId].reviewer = reviewToReviewer[reviewId];
        emit ReviewerRevealed(reviewId, reviewToReviewer[reviewId]);
    }

    // AUTHOR FUNCTIONS

    /**
     * @dev Submits a new paper to the system
     * @param paperHash IPFS hash of the full paper content
     * @param title Title of the paper
     * @param abstractHash IPFS hash of the paper abstract
     * @return The assigned paper ID
     */
    function submitPaper(string memory paperHash, string memory title, string memory abstractHash)
        public
        returns (uint256)
    {
        paperCounter++;

        // Create new paper with double-blind anonymity
        Paper storage newPaper = papers[paperCounter];
        newPaper.paperId = paperCounter;
        newPaper.author = address(0); // Anonymous during double-blind phase
        newPaper.paperHash = paperHash;
        newPaper.title = title;
        newPaper.abstractHash = abstractHash;
        newPaper.submissionTime = block.timestamp;
        newPaper.status = PaperStatus.Submitted;
        newPaper.isAuthorRevealed = false; // Identity hidden initially

        // Store actual author address in private mapping
        paperToAuthor[paperCounter] = msg.sender;
        authorPapers[msg.sender].push(paperCounter);

        emit PaperSubmitted(paperCounter, msg.sender, paperHash);
        return paperCounter;
    }

    /**
     * @dev Returns all papers submitted by the calling author
     * @return Array of paper IDs submitted by the author
     */
    function getMyPapers() public view returns (uint256[] memory) {
        return authorPapers[msg.sender];
    }

    // REVIEWER FUNCTIONS

    /**
     * @dev Submits a review for an assigned paper (Reviewer only)
     * @param reviewId The ID of the review assignment
     * @param score Numerical score (1-10) for the paper
     * @param commentsHash IPFS hash of public comments
     * @param confidentialCommentsHash IPFS hash of confidential comments for chair
     */
    function submitReview(
        uint256 reviewId,
        uint8 score,
        string memory commentsHash,
        string memory confidentialCommentsHash
    ) public {
        require(reviewToReviewer[reviewId] == msg.sender, "Not assigned to this review");
        require(reviews[reviewId].status == ReviewStatus.Assigned, "Review already completed");
        require(score >= 1 && score <= 10, "Score must be between 1-10");

        // Update review with submitted information
        reviews[reviewId].score = score;
        reviews[reviewId].commentsHash = commentsHash;
        reviews[reviewId].confidentialCommentsHash = confidentialCommentsHash;
        reviews[reviewId].reviewTime = block.timestamp;
        reviews[reviewId].status = ReviewStatus.Completed;

        emit ReviewSubmitted(reviewId, score, commentsHash);
    }

    /**
     * @dev Returns all review assignments for the calling reviewer
     * @return Array of review IDs assigned to the reviewer
     */
    function getMyAssignments() public view returns (uint256[] memory) {
        require(reviewers[msg.sender], "Only reviewers can view assignments");
        return reviewerAssignments[msg.sender];
    }

    // QUERY FUNCTIONS

    /**
     * @dev Returns all reviews for a specific paper
     * @param paperId The ID of the paper to get reviews for
     * @return reviewIds Array of review IDs
     * @return scores Array of review scores (0 for incomplete reviews)
     * @return commentsHashes Array of comment hashes (empty for incomplete reviews)
     * @return completed Array indicating which reviews are completed
     */
    function getPaperReviews(uint256 paperId)
        public
        view
        returns (uint256[] memory, uint8[] memory, string[] memory, bool[] memory)
    {
        require(paperId > 0 && paperId <= paperCounter, "Paper does not exist");

        uint256 reviewCount = papers[paperId].reviewIds.length;
        uint256[] memory reviewIds = new uint256[](reviewCount);
        uint8[] memory scores = new uint8[](reviewCount);
        string[] memory commentsHashes = new string[](reviewCount);
        bool[] memory completed = new bool[](reviewCount);

        // Populate arrays with review data
        for (uint256 i = 0; i < reviewCount; i++) {
            uint256 currentReviewId = papers[paperId].reviewIds[i];
            Review storage review = reviews[currentReviewId];

            reviewIds[i] = review.reviewId;
            if (review.status == ReviewStatus.Completed) {
                scores[i] = review.score;
                commentsHashes[i] = review.commentsHash;
            } else {
                scores[i] = 0; // Incomplete reviews show score 0
                commentsHashes[i] = ""; // Incomplete reviews show empty comments
            }
            completed[i] = (review.status == ReviewStatus.Completed);
        }

        return (reviewIds, scores, commentsHashes, completed);
    }

    /**
     * @dev Returns comprehensive system statistics
     * @return totalPapers Total number of papers submitted
     * @return totalReviews Total number of reviews assigned
     * @return underReviewPapers Number of papers currently under review
     * @return completedReviews Number of reviews completed
     */
    function getSystemStats()
        public
        view
        returns (
            uint256 totalPapers,
            uint256 totalReviews,
            uint256 underReviewPapers,
            uint256 completedReviews
        )
    {
        totalPapers = paperCounter;
        totalReviews = reviewCounter;
        underReviewPapers = 0;
        completedReviews = 0;

        // Count papers currently under review
        for (uint256 i = 1; i <= paperCounter; i++) {
            if (papers[i].status == PaperStatus.UnderReview) {
                underReviewPapers++;
            }
        }

        // Count completed reviews
        for (uint256 i = 1; i <= reviewCounter; i++) {
            if (reviews[i].status == ReviewStatus.Completed) {
                completedReviews++;
            }
        }

        return (totalPapers, totalReviews, underReviewPapers, completedReviews);
    }

    /**
     * @dev Returns detailed information about a specific paper
     * @param paperId The ID of the paper to query
     * @return title Paper title
     * @return abstractHash Abstract content hash
     * @return submissionTime Submission timestamp
     * @return status Current paper status
     * @return reviewCount Number of reviews assigned
     * @return author Author address (only visible after revelation or to authorized parties)
     */
    function getPaperDetails(uint256 paperId)
        public
        view
        returns (
            string memory title,
            string memory abstractHash,
            uint256 submissionTime,
            PaperStatus status,
            uint256 reviewCount,
            address author
        )
    {
        require(paperId > 0 && paperId <= paperCounter, "Paper does not exist");
        Paper storage paper = papers[paperId];

        // Author identity is revealed only under specific conditions:
        // - Identity has been explicitly revealed by chair
        // - Caller is the actual author
        // - Caller is the chair
        if (paper.isAuthorRevealed || msg.sender == paperToAuthor[paperId] || msg.sender == chair) {
            author = paperToAuthor[paperId];
        } else {
            author = address(0); // Return zero address for anonymity
        }

        return (
            paper.title,
            paper.abstractHash,
            paper.submissionTime,
            paper.status,
            paper.reviewIds.length,
            author
        );
    }

    /**
     * @dev Returns detailed information about a specific review
     * @param reviewId The ID of the review to query
     * @return paperId The paper ID being reviewed
     * @return reviewer The reviewer address (only visible after revelation or to chair)
     * @return score The review score
     * @return commentsHash Hash of public comments
     * @return reviewTime Review submission timestamp
     * @return status Current review status
     */
    function getReviewDetails(uint256 reviewId)
        public
        view
        returns (
            uint256 paperId,
            address reviewer,
            uint8 score,
            string memory commentsHash,
            uint256 reviewTime,
            ReviewStatus status
        )
    {
        require(reviewId > 0 && reviewId <= reviewCounter, "Review does not exist");
        Review storage review = reviews[reviewId];

        // Reviewer identity is revealed only under specific conditions:
        // - Identity has been explicitly revealed by chair
        // - Caller is the chair
        if (review.isReviewerRevealed || msg.sender == chair) {
            reviewer = reviewToReviewer[reviewId];
        } else {
            reviewer = address(0); // Return zero address for anonymity
        }

        return (
            review.paperId,
            reviewer,
            review.score,
            review.commentsHash,
            review.reviewTime,
            review.status
        );
    }

    /**
     * @dev Checks if an address is a registered reviewer
     * @param addr The address to check
     * @return True if the address is a registered reviewer, false otherwise
     */
    function isReviewer(address addr) public view returns (bool) {
        return reviewers[addr];
    }
}
