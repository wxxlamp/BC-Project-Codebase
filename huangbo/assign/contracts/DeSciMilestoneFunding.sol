// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract DeSciMilestoneFunding {
    address public admin; 
    uint256 public nextProjectId; 

    // 定义项目状态
    enum ProjectStatus { Pending, Funded, InProgress, Completed, Cancelled }

    // 定义里程碑结构
    struct Milestone {
        string description; 
        uint256 fundingAmount; 
        bool completed; 
        bool verified; 
        string evidenceHash; 
    }

    // 定义项目结构
    struct Project {
        address payable researcher; 
        string title; 
        uint256 totalFunded; 
        uint256 totalReleased; 
        ProjectStatus status; 
        Milestone[] milestones; 
    }

    // 存储所有项目的映射
    mapping(uint256 => Project) public projects;

    // 事件
    event ProjectCreated(uint256 projectId, address indexed researcher, string title);
    event ProjectFunded(uint256 indexed projectId, address indexed funder, uint256 amount);
    event MilestoneSubmitted(uint256 indexed projectId, uint256 indexed milestoneIndex, string evidenceHash);
    event MilestoneVerified(uint256 indexed projectId, uint256 indexed milestoneIndex);
    event FundsReleased(uint256 indexed projectId, uint256 indexed milestoneIndex, uint256 amount);

    // 构造函数：部署时设置管理员
    constructor() {
        admin = msg.sender;
        nextProjectId = 0;
    }

    // 只有管理员可以调用
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can call this function.");
        _;
    }

    /**
     * @dev 创建一个新研究项目及其里程碑
     * @param _title 项目标题
     * @param _milestoneAmounts 每个里程碑对应的资金数组
     * @param _milestoneDescriptions 每个里程碑的描述数组
     */
    function createProject(
        string memory _title,
        uint256[] memory _milestoneAmounts,
        string[] memory _milestoneDescriptions
    ) public {
        require(_milestoneAmounts.length == _milestoneDescriptions.length, "Amounts and descriptions must match.");
        require(_milestoneAmounts.length > 0, "Project must have at least one milestone.");

        // 计算项目总预算 (可选，但保留)
        uint256 totalBudget = 0;
        Milestone[] memory newMilestones = new Milestone[](_milestoneAmounts.length);
        for (uint256 i = 0; i < _milestoneAmounts.length; i++) {
            require(_milestoneAmounts[i] > 0, "Milestone funding amount must be greater than zero.");
            newMilestones[i] = Milestone({
                description: _milestoneDescriptions[i],
                fundingAmount: _milestoneAmounts[i],
                completed: false,
                verified: false,
                evidenceHash: ""
            });
            totalBudget += _milestoneAmounts[i];
        }

        projects[nextProjectId] = Project({
            researcher: payable(msg.sender),
            title: _title,
            totalFunded: 0, 
            totalReleased: 0, 
            status: ProjectStatus.Pending, 
            milestones: newMilestones
        });

        emit ProjectCreated(nextProjectId, msg.sender, _title);
        nextProjectId++;
    }

    /**
     * @dev 资助一个项目
     * @param _projectId 要资助的项目ID
     */
    function fundProject(uint256 _projectId) public payable {
        Project storage project = projects[_projectId];
        require(project.researcher != address(0), "Project does not exist."); 
        require(project.status != ProjectStatus.Cancelled, "Project is cancelled.");
        require(msg.value > 0, "Funding amount must be greater than zero.");

        project.totalFunded += msg.value;
        if (project.status == ProjectStatus.Pending) {
            project.status = ProjectStatus.Funded; 
        }

        emit ProjectFunded(_projectId, msg.sender, msg.value);
    }

    /**
     * @dev 研究人员提交已完成的里程碑证据
     * @param _projectId 项目ID
     * @param _milestoneIndex 里程碑索引
     * @param _evidenceHash 证据的哈希值（例如IPFS哈希）
     */
    function submitMilestone(uint256 _projectId, uint256 _milestoneIndex, string memory _evidenceHash) public {
        Project storage project = projects[_projectId];
        require(project.researcher == msg.sender, "Only the project researcher can submit milestones.");
        require(_milestoneIndex < project.milestones.length, "Invalid milestone index.");
        require(!project.milestones[_milestoneIndex].completed, "Milestone already completed.");

        project.milestones[_milestoneIndex].completed = true;
        project.milestones[_milestoneIndex].evidenceHash = _evidenceHash;

        // 如果项目状态为已资助，但还没开始进展，则更新为进行中
        if (project.status == ProjectStatus.Funded) {
             project.status = ProjectStatus.InProgress;
        }

        emit MilestoneSubmitted(_projectId, _milestoneIndex, _evidenceHash);
    }

    /**
     * @dev 管理员验证一个里程碑，如果验证通过则释放资金
     * @param _projectId 项目ID
     * @param _milestoneIndex 里程碑索引
     */
    function verifyMilestone(uint256 _projectId, uint256 _milestoneIndex) public onlyAdmin {
        Project storage project = projects[_projectId];
        require(project.researcher != address(0), "Project does not exist.");
        require(_milestoneIndex < project.milestones.length, "Invalid milestone index.");
        require(project.milestones[_milestoneIndex].completed, "Milestone not yet completed by researcher.");
        require(!project.milestones[_milestoneIndex].verified, "Milestone already verified.");
        // 添加对 Cancelled 状态的检查 (SC-3 建议)
        require(project.status != ProjectStatus.Cancelled, "Cannot verify milestones for a cancelled project.");


        Milestone storage milestone = project.milestones[_milestoneIndex];
        milestone.verified = true;

        // 检查是否有足够的资金来支付这个里程碑
        require(project.totalFunded >= project.totalReleased + milestone.fundingAmount, "Insufficient funds to release this milestone.");

        // 释放资金给研究人员 (Interaction)
        project.totalReleased += milestone.fundingAmount;
        (bool sent, ) = project.researcher.call{value: milestone.fundingAmount}("");
        require(sent, "Failed to send Ether to researcher."); // 检查外部调用是否成功

        emit MilestoneVerified(_projectId, _milestoneIndex);
        emit FundsReleased(_projectId, _milestoneIndex, milestone.fundingAmount);

        // 检查是否所有里程碑都已完成并验证
        bool allMilestonesVerified = true;
        for (uint256 i = 0; i < project.milestones.length; i++) {
            if (!project.milestones[i].verified) {
                allMilestonesVerified = false;
                break;
            }
        }

        if (allMilestonesVerified) {
            project.status = ProjectStatus.Completed;
        }
    }

    // ... (Getter functions remain the same)
    
    function getProjectSummary(uint256 _projectId)
        public
        view
        returns (
            address researcher,
            string memory title,
            uint256 totalFunded,
            uint256 totalReleased,
            ProjectStatus status,
            uint256 milestoneCount
        )
    {
        Project storage project = projects[_projectId];
        require(project.researcher != address(0), "Project does not exist.");

        return (
            project.researcher,
            project.title,
            project.totalFunded,
            project.totalReleased,
            project.status,
            project.milestones.length
        );
    }

    function getMilestoneDetails(uint256 _projectId, uint256 _milestoneIndex)
        public
        view
        returns (
            string memory description,
            uint256 fundingAmount,
            bool completed,
            bool verified,
            string memory evidenceHash
        )
    {
        Project storage project = projects[_projectId];
        require(project.researcher != address(0), "Project does not exist.");
        require(_milestoneIndex < project.milestones.length, "Invalid milestone index.");

        Milestone storage milestone = project.milestones[_milestoneIndex];
        return (
            milestone.description,
            milestone.fundingAmount,
            milestone.completed,
            milestone.verified,
            milestone.evidenceHash
        );
    }

    // 回退函数
    receive() external payable {
        revert("Direct ETH transfers not allowed. Please use fundProject function.");
    }
}