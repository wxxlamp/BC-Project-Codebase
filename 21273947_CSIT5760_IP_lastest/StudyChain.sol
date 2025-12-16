/**
* Name: LI, Jingxian
* Student ID: 21273947
*/

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title StudyChain 
 * @dev A decentralized learning commitment platform with time simulation for demonstrations
 */
contract StudyChain {
    // ===== STRUCT DEFINITIONS =====
    
    struct StudyGroup {
        address creator;
        uint256 cycleDays;
        uint256 requiredDailyMinutes;
        uint256 stakeAmount;
        uint256 startTime;
        uint256 totalMembers;
        uint256 successfulMembers;
        bool isSettled;
        address[] memberAddresses;
        mapping(address => bool) members;
    }
    
    struct MemberStatus {
        bool isRegistered;
        uint256 completedDays;
        uint256 lastSubmitDay;
        uint256 healthPoints;
        bool hasWithdrawn;
    }
    
    // ===== STATE VARIABLES =====
    
    address public immutable admin;
    uint256 public groupCounter;
    uint256 public testTimestamp; // For time simulation in demonstrations
    
    mapping(uint256 => StudyGroup) public groups;
    mapping(uint256 => mapping(address => MemberStatus)) public memberStatus;
    mapping(address => uint256) public pendingWithdrawals;
    
    // ===== EVENTS =====
    
    event GroupCreated(uint256 indexed groupId, address indexed creator);
    event MemberJoined(uint256 indexed groupId, address indexed member);
    event StudyProofSubmitted(uint256 indexed groupId, address indexed member, uint256 day);
    event GroupSettled(uint256 indexed groupId, uint256 totalReward, uint256 successfulMembers);
    event EarningsWithdrawn(address indexed member, uint256 amount);
    event TestTimeUpdated(uint256 newTimestamp);
    
    // ===== MODIFIERS =====
    
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can call this function");
        _;
    }
    
    modifier groupExists(uint256 _groupId) {
        require(_groupId < groupCounter, "Group does not exist");
        _;
    }
    
    modifier groupNotSettled(uint256 _groupId) {
        require(!groups[_groupId].isSettled, "Group already settled");
        _;
    }
    
    modifier onlyGroupMember(uint256 _groupId) {
        require(groups[_groupId].members[msg.sender], "Not a group member");
        _;
    }
    
    // ===== CONSTRUCTOR =====
    
    constructor() {
        admin = msg.sender;
    }
    
    // ===== TIME SIMULATION FUNCTIONS =====
    
    /**
     * @dev Set test timestamp for demonstration purposes
     * @param _timestamp The timestamp to set for testing
     */
    function setTestTime(uint256 _timestamp) external onlyAdmin {
        testTimestamp = _timestamp;
        emit TestTimeUpdated(_timestamp);
    }
    
    /**
     * @dev Get current time (uses test timestamp if set, otherwise real block timestamp)
     * @return Current timestamp for demonstration
     */
    function getCurrentTime() public view returns (uint256) {
        return testTimestamp > 0 ? testTimestamp : block.timestamp;
    }
    
    /**
     * @dev Reset test time to use real block timestamp
     */
    function resetTestTime() external onlyAdmin {
        testTimestamp = 0;
        emit TestTimeUpdated(0);
    }
    
    // ===== CORE FUNCTIONS =====
    
    /**
     * @dev Create a new study group
     * @param _cycleDays Duration of study cycle in days (1-30)
     * @param _requiredDailyMinutes Required daily study minutes (15-120)
     */
    function createStudyGroup(
        uint256 _cycleDays, 
        uint256 _requiredDailyMinutes
    ) external payable returns (uint256) {
        require(_cycleDays > 0 && _cycleDays <= 30, "Cycle days should be 1-30");
        require(_requiredDailyMinutes >= 15 && _requiredDailyMinutes <= 120, "15-120 minutes required");
        require(msg.value == 10000000000000000, "Stake amount must be 0.01 ETH");
        
        uint256 groupId = groupCounter;
        groupCounter++;
        
        StudyGroup storage newGroup = groups[groupId];
        newGroup.creator = msg.sender;
        newGroup.cycleDays = _cycleDays;
        newGroup.requiredDailyMinutes = _requiredDailyMinutes;
        newGroup.stakeAmount = msg.value;
        newGroup.startTime = getCurrentTime(); // Use simulated time
        newGroup.totalMembers = 1;
        newGroup.isSettled = false;
        newGroup.memberAddresses.push(msg.sender);
        newGroup.members[msg.sender] = true;
        
        memberStatus[groupId][msg.sender] = MemberStatus({
            isRegistered: true,
            completedDays: 0,
            lastSubmitDay: 0,
            healthPoints: 3,
            hasWithdrawn: false
        });
        
        emit GroupCreated(groupId, msg.sender);
        return groupId;
    }
    
    /**
     * @dev Join an existing study group
     * @param _groupId ID of the group to join
     */
    function joinGroup(uint256 _groupId) 
        external 
        payable 
        groupExists(_groupId) 
        groupNotSettled(_groupId) 
    {
        StudyGroup storage group = groups[_groupId];
        
        require(!group.members[msg.sender], "Already joined this group");
        require(msg.value == group.stakeAmount, "Incorrect stake amount");
        require(getCurrentTime() < group.startTime + 1 days, "Joining period ended");
        
        group.members[msg.sender] = true;
        group.memberAddresses.push(msg.sender);
        group.totalMembers++;
        
        memberStatus[_groupId][msg.sender] = MemberStatus({
            isRegistered: true,
            completedDays: 0,
            lastSubmitDay: 0,
            healthPoints: 3,
            hasWithdrawn: false
        });
        
        emit MemberJoined(_groupId, msg.sender);
    }
    
    /**
     * @dev Submit proof of study for current day
     * @param _groupId ID of the study group
     */
    function submitStudyProof(uint256 _groupId) 
        external 
        groupExists(_groupId) 
        groupNotSettled(_groupId) 
        onlyGroupMember(_groupId) 
    {
        uint256 currentDay = getCurrentDay(_groupId);
        MemberStatus storage status = memberStatus[_groupId][msg.sender];
        
        require(currentDay > 0 && currentDay <= groups[_groupId].cycleDays, "Outside study period");
        require(currentDay != status.lastSubmitDay, "Already submitted today");
        
        // Check for missed days and deduct health points
        if (status.lastSubmitDay > 0 && currentDay > status.lastSubmitDay + 1) {
            uint256 missedDays = currentDay - status.lastSubmitDay - 1;
            if (status.healthPoints > missedDays) {
                status.healthPoints -= missedDays;
            } else {
                status.healthPoints = 0;
            }
        }
        
        status.completedDays++;
        status.lastSubmitDay = currentDay;
        
        emit StudyProofSubmitted(_groupId, msg.sender, currentDay);
    }
    
    /**
     * @dev Settle the group and distribute rewards
     * @param _groupId ID of the group to settle
     */
    function settleGroup(uint256 _groupId) 
        external 
        groupExists(_groupId) 
        groupNotSettled(_groupId) 
    {
        StudyGroup storage group = groups[_groupId];
        
        require(
            getCurrentTime() >= group.startTime + (group.cycleDays * 1 days), 
            "Study cycle not ended yet"
        );
        
        uint256 requiredSuccessDays = (group.cycleDays * 7) / 10; // 70% completion rate
        uint256 totalStake = group.stakeAmount * group.totalMembers;
        
        // Count successful members
        for (uint256 i = 0; i < group.totalMembers; i++) {
            address member = group.memberAddresses[i];
            MemberStatus storage status = memberStatus[_groupId][member];
            
            if (status.completedDays >= requiredSuccessDays && status.healthPoints > 0) {
                group.successfulMembers++;
            }
        }
        
        // Distribute rewards to successful members
        if (group.successfulMembers > 0) {
            uint256 rewardPerSuccess = totalStake / group.successfulMembers;
            
            for (uint256 i = 0; i < group.totalMembers; i++) {
                address member = group.memberAddresses[i];
                MemberStatus storage status = memberStatus[_groupId][member];
                
                if (status.completedDays >= requiredSuccessDays && status.healthPoints > 0) {
                    pendingWithdrawals[member] += rewardPerSuccess;
                }
            }
        }
        
        group.isSettled = true;
        emit GroupSettled(_groupId, totalStake, group.successfulMembers);
    }
    
    /**
     * @dev Withdraw accumulated earnings
     */
    function withdrawEarnings() external {
        uint256 amount = pendingWithdrawals[msg.sender];
        require(amount > 0, "No earnings to withdraw");
        
        pendingWithdrawals[msg.sender] = 0;
        payable(msg.sender).transfer(amount);
        
        emit EarningsWithdrawn(msg.sender, amount);
    }
    
    // ===== VIEW FUNCTIONS =====
    
    /**
     * @dev Get current day of study cycle
     * @param _groupId ID of the study group
     * @return Current day number
     */
    function getCurrentDay(uint256 _groupId) 
        public 
        view 
        groupExists(_groupId) 
        returns (uint256) 
    {
        StudyGroup storage group = groups[_groupId];
        uint256 currentTime = getCurrentTime();
        if (currentTime < group.startTime) return 0;
        return (currentTime - group.startTime) / 1 days + 1;
    }
    
    /**
     * @dev Get group information
     * @param _groupId ID of the study group
     */
    function getGroupInfo(uint256 _groupId) 
        external 
        view 
        groupExists(_groupId) 
        returns (
            address creator,
            uint256 cycleDays,
            uint256 totalMembers,
            uint256 successfulMembers,
            bool isSettled,
            uint256 currentDay
        ) 
    {
        StudyGroup storage group = groups[_groupId];
        return (
            group.creator,
            group.cycleDays,
            group.totalMembers,
            group.successfulMembers,
            group.isSettled,
            getCurrentDay(_groupId)
        );
    }
    
    /**
     * @dev Get member status
     * @param _groupId ID of the study group
     * @param _member Member address
     */
    function getMemberStatus(uint256 _groupId, address _member) 
        external 
        view 
        returns (
            bool isRegistered,
            uint256 completedDays,
            uint256 healthPoints,
            bool hasWithdrawn
        ) 
    {
        MemberStatus storage status = memberStatus[_groupId][_member];
        return (
            status.isRegistered,
            status.completedDays,
            status.healthPoints,
            status.hasWithdrawn
        );
    }
    
    /**
     * @dev Get pending earnings for address
     * @param _member Address to check
     * @return Pending withdrawal amount
     */
    function getPendingEarnings(address _member) external view returns (uint256) {
        return pendingWithdrawals[_member];
    }
    
    /**
     * @dev Get current test timestamp
     * @return Current test timestamp (0 if using real time)
     */
    function getTestTime() external view returns (uint256) {
        return testTimestamp;
    }
}