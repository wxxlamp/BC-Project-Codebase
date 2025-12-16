// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

contract FreelanceMarketplace is ERC20, AccessControl {
    bytes32 public constant FREELANCER_ROLE = keccak256("FREELANCER_ROLE");
    bytes32 public constant ARBITRATOR_ROLE = keccak256("ARBITRATOR_ROLE");

    uint256 public currentPrice;

    struct Task {
        string description;
        uint256 deadline;
        uint256 tokenAmount;
        uint256 escrowedRemaining;
        address client;
        address freelancer;
        uint256 status; // 0: open, 1: in-progress, 2: completed, 3: disputed
        uint256[] milestoneTokens;
        string[] milestoneProofs;
        bool[] milestoneApproved;
        uint256 completedMilestones;
        uint256 disputeEndTime;
    }

    Task[] public tasks;

    mapping(uint256 => mapping(address => bool)) public disputeVotes;
    mapping(uint256 => uint256) public favorClientVotes;
    mapping(uint256 => uint256) public favorFreelancerVotes;

    uint256 public totalTasks;
    uint256 public completedTasks;
    uint256 public disputedTasks;

    uint256 public constant VOTING_BLOCKS = 7200; // Approximate blocks for 1 day (adjust based on chain block time)

    // Initializes the contract with name, symbol, admin, and initial token price.
    constructor(string memory _name, string memory _symbol, address adminAddress, uint256 initialPrice) ERC20(_name, _symbol) {
        _grantRole(DEFAULT_ADMIN_ROLE, adminAddress == address(0) ? msg.sender : adminAddress);
        currentPrice = initialPrice;
    }

    // Mints new tokens, restricted to admin.
    function mintTokens(uint256 amount) public onlyRole(DEFAULT_ADMIN_ROLE) {
        _mint(msg.sender, amount);
    }

    // Registers a freelancer, restricted to admin.
    function registerFreelancer(address freelancer) public onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(FREELANCER_ROLE, freelancer);
    }

    // Registers an arbitrator, restricted to admin.
    function registerArbitrator(address arbitrator) public onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(ARBITRATOR_ROLE, arbitrator);
    }

    // Allows buying tokens with Ether.
    function buyTokens(uint256 amount) public payable {
        require(msg.value >= amount * currentPrice, "Insufficient Ether");
        _mint(msg.sender, amount);
    }

    // Creates a new task with description, deadline, token amount, and optional milestones.
    function createTask(string memory description, uint256 deadline, uint256 tokenAmount, uint256[] memory milestoneTokens) public {
        uint256 totalMilestonesSum = 0;
        for (uint256 i = 0; i < milestoneTokens.length; i++) {
            totalMilestonesSum += milestoneTokens[i];
        }
        require(totalMilestonesSum == tokenAmount || milestoneTokens.length == 0, "Milestones must sum to tokenAmount");

        if (milestoneTokens.length == 0) {
            milestoneTokens = new uint256[](1);
            milestoneTokens[0] = tokenAmount;
        }

        transfer(address(this), tokenAmount);

        Task memory newTask = Task({
            description: description,
            deadline: deadline,
            tokenAmount: tokenAmount,
            escrowedRemaining: tokenAmount,
            client: msg.sender,
            freelancer: address(0),
            status: 0,
            milestoneTokens: milestoneTokens,
            milestoneProofs: new string[](milestoneTokens.length),
            milestoneApproved: new bool[](milestoneTokens.length),
            completedMilestones: 0,
            disputeEndTime: 0
        });

        tasks.push(newTask);
        totalTasks++;
    }

    // Accepts an open task, restricted to freelancers.
    function acceptTask(uint256 taskId) public onlyRole(FREELANCER_ROLE) {
        Task storage task = tasks[taskId];
        require(task.status == 0, "Task not open");
        task.freelancer = msg.sender;
        task.status = 1;
    }

    // Submits proof for a milestone by the freelancer.
    function submitMilestone(uint256 taskId, uint256 milestoneIndex, string memory proof) public {
        Task storage task = tasks[taskId];
        require(msg.sender == task.freelancer, "Only freelancer");
        require(task.status == 1, "Task not in progress");
        require(milestoneIndex < task.milestoneTokens.length, "Invalid index");
        require(bytes(task.milestoneProofs[milestoneIndex]).length == 0, "Proof already submitted");
        task.milestoneProofs[milestoneIndex] = proof;
    }

    // Approves a milestone and releases tokens, by the client.
    function approveMilestone(uint256 taskId, uint256 milestoneIndex) public {
        Task storage task = tasks[taskId];
        require(msg.sender == task.client, "Only client");
        require(task.status == 1, "Task not in progress");
        require(milestoneIndex < task.milestoneTokens.length, "Invalid index");
        require(bytes(task.milestoneProofs[milestoneIndex]).length > 0, "Proof not submitted");
        require(!task.milestoneApproved[milestoneIndex], "Already approved");

        uint256 amount = task.milestoneTokens[milestoneIndex];
        task.milestoneApproved[milestoneIndex] = true;
        task.completedMilestones++;
        task.escrowedRemaining -= amount;
        _transfer(address(this), task.freelancer, amount);

        if (task.completedMilestones == task.milestoneTokens.length) {
            task.status = 2;
            completedTasks++;
        }
    }

    event DisputeInitiated(uint256 taskId, address initiator, string reason);

    // Checks if the task is ready for completion by the freelancer.
    function completeTask(uint256 taskId) public view {
        Task storage task = tasks[taskId];
        require(msg.sender == task.freelancer, "Only freelancer");
        require(task.status == 1, "Task not in progress");
        require(task.completedMilestones == task.milestoneTokens.length - 1, "Not all prior milestones approved");
    }

    // Initiates a dispute on a task by client or freelancer.
    function initiateDispute(uint256 taskId, string memory reason) public {
        Task storage task = tasks[taskId];
        require(msg.sender == task.client || msg.sender == task.freelancer, "Only parties involved");
        require(task.status == 1, "Task not in progress");
        task.status = 3;
        task.disputeEndTime = block.number + VOTING_BLOCKS;
        disputedTasks++;
        emit DisputeInitiated(taskId, msg.sender, reason);
    }

    // Votes on a dispute, restricted to arbitrators.
    function voteOnDispute(uint256 taskId, bool favorClient) public onlyRole(ARBITRATOR_ROLE) {
        Task storage task = tasks[taskId];
        require(task.status == 3, "Not disputed");
        require(block.number < task.disputeEndTime, "Voting period ended");
        require(!disputeVotes[taskId][msg.sender], "Already voted");
        disputeVotes[taskId][msg.sender] = true;
        if (favorClient) {
            favorClientVotes[taskId]++;
        } else {
            favorFreelancerVotes[taskId]++;
        }
    }

    // Resolves a dispute after voting period and distributes remaining tokens.
    function resolveDispute(uint256 taskId) public {
        Task storage task = tasks[taskId];
        require(task.status == 3, "Not disputed");
        require(block.number >= task.disputeEndTime, "Voting period not ended");

        uint256 remaining = task.escrowedRemaining;
        if (favorClientVotes[taskId] > favorFreelancerVotes[taskId]) {
            _transfer(address(this), task.client, remaining);
        } else if (favorFreelancerVotes[taskId] > favorClientVotes[taskId]) {
            _transfer(address(this), task.freelancer, remaining);
        } else {
            _burn(address(this), remaining);
        }
        task.status = 2;
        task.escrowedRemaining = 0;
    }

    // Burns tokens from the contract, restricted to admin or arbitrator.
    function burnTokens(uint256 amount) public {
        require(hasRole(DEFAULT_ADMIN_ROLE, msg.sender) || hasRole(ARBITRATOR_ROLE, msg.sender), "Only admin or arbitrator");
        _burn(address(this), amount);
    }

    // Returns summary details of a task.
    function getTaskSummary(uint256 taskId) public view returns (string memory description, address client, address freelancer, uint256 status, uint256 tokenAmount) {
        Task memory task = tasks[taskId];
        return (task.description, task.client, task.freelancer, task.status, task.tokenAmount);
    }

    // Returns platform summary statistics.
    function getPlatformSummary() public view returns (uint256, uint256, uint256, uint256, uint256) {
        return (totalTasks, completedTasks, disputedTasks, totalSupply(), currentPrice);
    }
}