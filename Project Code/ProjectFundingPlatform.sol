// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./ProjectToken.sol";

contract ProjectFundingPlatform is AccessControl, ReentrancyGuard {
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PROJECT_MANAGER_ROLE = keccak256("PROJECT_MANAGER_ROLE");
    bytes32 public constant AUDITOR_ROLE = keccak256("AUDITOR_ROLE");
    
    ProjectToken public projectToken;
    uint256 public constant PROJECT_CREATION_COST = 1 * 10**18;
    uint256 public constant COMPLETION_REWARD = 5 * 10**18;
    
    enum UserRole { Client, ProjectManager, Auditor }
    
    struct Milestone {
        string proofUrl;
        uint256 paymentAmount;
        bool managerVerified;
        bool clientVerified;
        bool auditorVerified;
        bool paymentReleased;
        bool locked;
        uint256 rejectionCount;
        mapping(address => bool) hasVerified;
    }
    
    struct Project {
        string descriptionUrl;
        uint256 totalBudget;
        uint256 remainingFunds;
        uint256 completedMilestones;
        address manager;
        address client;
        address auditor;
        uint256 milestoneCount;
        bool isCompleted;
        mapping(uint256 => Milestone) milestones;
    }
    
    mapping(uint256 => Project) public projects;
    mapping(address => uint256[]) public userProjects;
    mapping(uint256 => bool) public projectExists;
    mapping(uint256 => bool) public projectFunded;
    uint256 public projectCount;
    
    event ProjectRegistered(uint256 projectId, address manager, string descriptionUrl, uint256 timestamp);
    event ProjectFunded(uint256 projectId, uint256 amount, uint256 timestamp);
    event MilestoneSubmitted(uint256 projectId, uint256 milestoneIndex, string proofUrl, uint256 timestamp);
    event MilestoneVerified(uint256 projectId, uint256 milestoneIndex, address verifier, bool approved, uint256 timestamp);
    event PaymentReleased(uint256 projectId, uint256 milestoneIndex, uint256 amount, uint256 timestamp);
    event ProjectCancelled(uint256 projectId, uint256 refundAmount, string cancelUrl, uint256 timestamp);
    event ProjectCompleted(uint256 projectId, uint256 timestamp);
    event TokenRewarded(address recipient, uint256 amount, uint256 timestamp);
    event MilestoneResubmitted(uint256 projectId, uint256 milestoneIndex, string newProofUrl, uint256 timestamp);
    event MilestoneLocked(uint256 projectId, uint256 milestoneIndex, uint256 timestamp);
    
    constructor() {
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }
    
    modifier projectExistsCheck(uint256 projectId) {
        require(projectExists[projectId], "Project does not exist");
        _;
    }

    modifier onlyProjectParticipant(uint256 projectId) {
        Project storage project = projects[projectId];
        require(
            msg.sender == project.manager || 
            msg.sender == project.client || 
            msg.sender == project.auditor, 
            "Not project participant"
        );
        _;
    }
    
    function setProjectToken(address tokenAddress) external onlyRole(ADMIN_ROLE) {
        require(address(tokenAddress) != address(0), "Invalid token address");
        projectToken = ProjectToken(tokenAddress);
    }
    
    function setUserRole(address user, UserRole role) external onlyRole(ADMIN_ROLE) {
        require(user != address(0), "Invalid user address");
        
        if (role == UserRole.ProjectManager) {
            _grantRole(PROJECT_MANAGER_ROLE, user);
            _revokeRole(AUDITOR_ROLE, user); 
        } else if (role == UserRole.Auditor) {
            _grantRole(AUDITOR_ROLE, user);
            _revokeRole(PROJECT_MANAGER_ROLE, user); 
        }
    }
    
    function registerProject(
        string memory descriptionUrl,
        uint256 totalBudget,
        address client,
        address auditor,
        uint256[] memory milestonePayments
    ) external onlyRole(PROJECT_MANAGER_ROLE) nonReentrant returns (uint256) {
        require(address(projectToken) != address(0), "Token not set");
        require(
            msg.sender != address(0) && client != address(0) && auditor != address(0) && 
            msg.sender != client && msg.sender != auditor && client != auditor, 
            "Addresses must be non-zero and distinct"
        );
        require(milestonePayments.length > 0, "No milestones");
        require(bytes(descriptionUrl).length > 0, "Project description required");
        require(totalBudget > 0, "Total budget must be greater than 0");
        
        uint256 totalPayments;
        for (uint256 i = 0; i < milestonePayments.length; i++) {
            require(milestonePayments[i] > 0, "Milestone payment must be greater than 0");
            totalPayments += milestonePayments[i];
        }
        require(totalPayments == totalBudget, "Payments must equal total budget");
        
        require(projectToken.transferFrom(msg.sender, address(this), PROJECT_CREATION_COST), "Token transfer failed");
        uint256 projectId = projectCount;
    
        projectCount++;
        Project storage newProject = projects[projectId];
        
        newProject.descriptionUrl = descriptionUrl;
        newProject.totalBudget = totalBudget;
        newProject.remainingFunds = 0;
        newProject.completedMilestones = 0;
        newProject.manager = msg.sender;
        newProject.client = client;
        newProject.auditor = auditor;
        newProject.milestoneCount = milestonePayments.length;
        newProject.isCompleted = false;
        
        for (uint256 i = 0; i < milestonePayments.length; i++) {
            Milestone storage milestone = newProject.milestones[i];
            milestone.paymentAmount = milestonePayments[i];
            milestone.managerVerified = false;
            milestone.clientVerified = false;
            milestone.auditorVerified = false;
            milestone.paymentReleased = false;
            milestone.locked = false;
            milestone.rejectionCount = 0;
        }
        
        projectExists[projectId] = true;
        projectFunded[projectId] = false;

        userProjects[msg.sender].push(projectId);
        userProjects[client].push(projectId);
        userProjects[auditor].push(projectId);
        
        emit ProjectRegistered(projectId, msg.sender, descriptionUrl, block.timestamp);
        
        return projectId;
    }
    

    function fundProject(uint256 projectId) external payable nonReentrant projectExistsCheck(projectId) {
        Project storage project = projects[projectId];
        require(msg.sender == project.client, "Only client can fund");
        require(!projectFunded[projectId], "Project already funded");
        require(msg.value == project.totalBudget, "Funding amount must equal total budget");
        
        project.remainingFunds += msg.value;
        projectFunded[projectId] = true;
        
        emit ProjectFunded(projectId, msg.value, block.timestamp);
    }
    
    function submitMilestone(uint256 projectId, uint256 milestoneIndex, string memory proofUrl) external projectExistsCheck(projectId) {
        Project storage project = projects[projectId];
        require(msg.sender == project.manager, "Only manager can submit");
        require(milestoneIndex < project.milestoneCount, "Invalid milestone");
        require(bytes(proofUrl).length > 0, "Proof URL required");
        require(projectFunded[projectId], "Project not funded");
        
        Milestone storage milestone = project.milestones[milestoneIndex];
        require(!milestone.paymentReleased, "Milestone already paid");
        require(!milestone.locked, "Milestone is locked, need to resubmit");
        
        milestone.proofUrl = proofUrl;
        milestone.managerVerified = false;
        milestone.clientVerified = false;
        milestone.auditorVerified = false;
        milestone.rejectionCount = 0;
        
        delete milestone.hasVerified[project.manager];
        delete milestone.hasVerified[project.client];
        delete milestone.hasVerified[project.auditor];
        
        emit MilestoneSubmitted(projectId, milestoneIndex, proofUrl, block.timestamp);
    }
    
    function verifyMilestone(uint256 projectId, uint256 milestoneIndex, bool approved) external 
        projectExistsCheck(projectId) 
        onlyProjectParticipant(projectId)
        nonReentrant
    {
        Project storage project = projects[projectId];
        require(milestoneIndex < project.milestoneCount, "Invalid milestone");
        require(projectFunded[projectId], "Project not funded");
        
        Milestone storage milestone = project.milestones[milestoneIndex];
        require(!milestone.paymentReleased, "Milestone already paid");
        require(!milestone.locked, "Milestone is locked, need to resubmit");
        require(bytes(milestone.proofUrl).length > 0, "Milestone not submitted");
        require(!milestone.hasVerified[msg.sender], "Already verified this milestone");
        
        milestone.hasVerified[msg.sender] = true;
        
        if (msg.sender == project.manager) {
            milestone.managerVerified = approved;
        } else if (msg.sender == project.client) {
            milestone.clientVerified = approved;
        } else if (msg.sender == project.auditor) {
            milestone.auditorVerified = approved;
        }
        
        if (!approved) {
            milestone.rejectionCount++;
            if (milestone.rejectionCount >= 2) {
                milestone.locked = true;
                emit MilestoneLocked(projectId, milestoneIndex, block.timestamp);
            }
        }
        
        emit MilestoneVerified(projectId, milestoneIndex, msg.sender, approved, block.timestamp);
        
        if (approved) {
            _processMilestonePayment(projectId, milestoneIndex);
        }
    }
    
    function resubmitMilestone(uint256 projectId, uint256 milestoneIndex, string memory newProofUrl) external projectExistsCheck(projectId) {
        Project storage project = projects[projectId];
        require(msg.sender == project.manager, "Only manager can resubmit");
        require(milestoneIndex < project.milestoneCount, "Invalid milestone");
        require(bytes(newProofUrl).length > 0, "New proof URL required");
        require(projectFunded[projectId], "Project not funded");
        
        Milestone storage milestone = project.milestones[milestoneIndex];
        require(!milestone.paymentReleased, "Milestone already paid");
        require(milestone.locked, "Milestone not locked");
        
        milestone.proofUrl = newProofUrl;
        milestone.managerVerified = false;
        milestone.clientVerified = false;
        milestone.auditorVerified = false;
        milestone.locked = false;
        milestone.paymentReleased = false;
        milestone.rejectionCount = 0;
        
        delete milestone.hasVerified[project.manager];
        delete milestone.hasVerified[project.client];
        delete milestone.hasVerified[project.auditor];
        
        emit MilestoneResubmitted(projectId, milestoneIndex, newProofUrl, block.timestamp);
    }
    
    function _processMilestonePayment(uint256 projectId, uint256 milestoneIndex) internal {
        Project storage project = projects[projectId];
        Milestone storage milestone = project.milestones[milestoneIndex];
        
        if (milestone.locked) return;
        if (milestone.paymentReleased) return;
        if (project.remainingFunds < milestone.paymentAmount) return;
        if (bytes(milestone.proofUrl).length == 0) return;
        
        uint256 approvalCount = 0;
        if (milestone.managerVerified) approvalCount++;
        if (milestone.clientVerified) approvalCount++;
        if (milestone.auditorVerified) approvalCount++;
        
        if (approvalCount < 2) return;
        
        uint256 paymentAmount = milestone.paymentAmount;
        if (paymentAmount > project.remainingFunds) {
            paymentAmount = project.remainingFunds;
        }

        address managerAddress = project.manager;
        bool willComplete = (project.remainingFunds - paymentAmount == 0) && !project.isCompleted;
        
        milestone.paymentReleased = true;
        project.remainingFunds -= paymentAmount;
        project.completedMilestones++;
        
        if (willComplete) {
            project.isCompleted = true;
        }
        
        (bool success, ) = payable(managerAddress).call{value: paymentAmount}("");
        require(success, "Payment failed");
        
        emit PaymentReleased(projectId, milestoneIndex, paymentAmount, block.timestamp);
        
        if (willComplete) {
            _rewardProjectCompletion(projectId);
            emit ProjectCompleted(projectId, block.timestamp);
        }
    }
    
    function _rewardProjectCompletion(uint256 projectId) internal {
        Project storage project = projects[projectId];
        address manager = project.manager;
        address client = project.client;
        uint256 reward = COMPLETION_REWARD;
        
        projectToken.mint(manager, reward);
        projectToken.mint(client, reward);
        
        emit TokenRewarded(manager, reward, block.timestamp);
        emit TokenRewarded(client, reward, block.timestamp);
    }
    
    function cancelProject(uint256 projectId, string memory cancelUrl) 
        external 
        onlyRole(ADMIN_ROLE) 
        nonReentrant 
        projectExistsCheck(projectId) 
    {
        Project storage project = projects[projectId];
        require(bytes(cancelUrl).length > 0, "Cancellation URL required");
        require(!project.isCompleted, "Project already completed");
        require(project.remainingFunds > 0, "No funds to refund");
        
        address clientAddress = project.client;
        uint256 refundAmount = project.remainingFunds;
        
        project.remainingFunds = 0;
        project.isCompleted = true;
        projectFunded[projectId] = false;
        
        (bool success, ) = payable(clientAddress).call{value: refundAmount}("");
        require(success, "Refund failed");
        emit ProjectCancelled(projectId, refundAmount, cancelUrl, block.timestamp);
    }
    
    function getPendingVerifications() external view returns (uint256[] memory, uint256[] memory) {
        uint256 totalCount = 0;
        uint256 currentProjectCount = projectCount;
        
        for (uint256 i = 0; i < currentProjectCount; i++) {
            if (!projectExists[i]) continue;
            
            for (uint256 j = 0; j < projects[i].milestoneCount; j++) {
                if (_needsVerification(i, j, msg.sender)) {
                    totalCount++;
                }
            }
        }
        
        uint256[] memory projectIds = new uint256[](totalCount);
        uint256[] memory milestoneIndices = new uint256[](totalCount);
        uint256 currentIndex = 0;
        
        for (uint256 i = 0; i < currentProjectCount; i++) {
            if (!projectExists[i]) continue;
            for (uint256 j = 0; j < projects[i].milestoneCount; j++) {
                if (_needsVerification(i, j, msg.sender)) {
                    projectIds[currentIndex] = i;
                    milestoneIndices[currentIndex] = j;
                    currentIndex++;
                }
            }
        }
        return (projectIds, milestoneIndices);
    }
    
    function _needsVerification(uint256 projectId, uint256 milestoneIndex, address user) internal view returns (bool) {
        Project storage project = projects[projectId];
        Milestone storage milestone = project.milestones[milestoneIndex];
        
        if (milestone.locked) return false;
        if (!milestone.paymentReleased && bytes(milestone.proofUrl).length > 0) {
            if (milestone.hasVerified[user]) return false;
            
            if (user == project.manager && !milestone.managerVerified) return true;
            if (user == project.client && !milestone.clientVerified) return true;
            if (user == project.auditor && !milestone.auditorVerified) return true;
        }
        return false;
    }
    
    function getMilestoneDetails(uint256 projectId, uint256 milestoneIndex) external view projectExistsCheck(projectId) returns (
        string memory proofUrl,
        uint256 paymentAmount,
        bool managerVerified,
        bool clientVerified,
        bool auditorVerified,
        bool paymentReleased,
        bool locked
    ) {
        Project storage project = projects[projectId];
        require(milestoneIndex < project.milestoneCount, "Invalid milestone");
        
        Milestone storage milestone = project.milestones[milestoneIndex];
        proofUrl = milestone.proofUrl;
        paymentAmount = milestone.paymentAmount;
        managerVerified = milestone.managerVerified;
        clientVerified = milestone.clientVerified;
        auditorVerified = milestone.auditorVerified;
        paymentReleased = milestone.paymentReleased;
        locked = milestone.locked;
    }
    
    function getProjectDetails(uint256 projectId) external view projectExistsCheck(projectId) returns (
        string memory descriptionUrl,
        uint256 totalBudget,
        uint256 completedMilestones,
        uint256 milestoneCount,
        uint256 totalPaid,
        uint256 remainingFunds,
        bool isCompleted
    ) {
        Project storage project = projects[projectId];
        uint256 paid = 0;
        for (uint256 i = 0; i < project.milestoneCount; i++) {
            if (project.milestones[i].paymentReleased) {
                paid += project.milestones[i].paymentAmount;
            }
        }
        
        return (
            project.descriptionUrl,
            project.totalBudget,
            project.completedMilestones,
            project.milestoneCount,
            paid,
            project.remainingFunds,
            project.isCompleted
        );
    }

}