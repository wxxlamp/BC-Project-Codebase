// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./crowdFundingStorage.sol";
import "./libraries/ApprovalVerifier.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/*
this contract covers core functions of fund raising
*/
abstract contract CrowdfundingCore is CrowdfundingStorage, ReentrancyGuard {
    using ECDSA for bytes32;
    using ApprovalVerifier for bytes32;
    
    // events
    event ProjectCreated(uint256 indexed projectId, address indexed creator, uint96 fundingGoal, uint40 deadline);
    event DonationMade(uint256 indexed projectId, address indexed donor, uint96 amount, bool ifAnonymous);
    event WithdrawalExecuted(uint256 indexed projectId, address indexed recipient, uint96 amount, bytes32 receiptHash);
    event DirectPaymentExecuted(uint256 indexed projectId, address indexed institution, uint96 amount);
    event ExpenseRecorded(uint256 indexed projectId, string indexed  expenseType, uint96 amount, bytes32 receiptHash);
    event ProjectCompleted(uint256 indexed projectId);
    event ProjectExtended(uint256 indexed projectId, uint40 newDeadline);
    event ProjectUpdated(uint256 indexed projectId, bytes32 updatesHash);
    
    // modifier
    //only project creator
    modifier onlyCreator(uint256 projectId) {
        require(msg.sender == projects[projectId].creator,"not creator");
        _;
    }
     //only people in approval committee
    modifier projectActive(uint256 projectId) {
        require(projects[projectId].status == ProjectStatus.Active,"project not active");
        require(!frozenProjects[projectId],"project frozen");
        _;
    }
    
    // constructor
    constructor(
        address _treasury,
        address _feeManager,
        address[] memory _approvers,
        uint256 _requiredApprovals
    ) {
        require(_treasury != address(0) && _feeManager != address(0),"invalid address");
        require(_approvers.length >= _requiredApprovals,"not enough approvers");
        
        treasury = _treasury;
        feeManager = _feeManager;
        approvers = _approvers;
        requiredApprovals = _requiredApprovals;
    }
    
    /*  
    purpose: create crowdfund project for proposers
    args:   fundingGoal:  needed money amount
            duration: time of this project last
            titleHash: hash value of project title
            descriptionHash: hash value of project description
            allowAnonymous: if anonymous donation is allowed
    returns: projectId  
    */
    function createProject(
        uint96 fundingGoal,
        uint40 duration,
        bytes32 titleHash,
        bytes32 descriptionHash,
        bool allowAnonymous
    ) external returns (uint256) {
        require(fundingGoal != 0,"invalid goal");
        require(duration > MIN_DURATION && duration < MAX_DURATION,"invalid duration");
        
        uint256 projectId = projectCount++;
        uint40 deadline = uint40(block.timestamp + duration);
        //create project struct
        projects[projectId] = Project({
            creator: msg.sender,
            fundingGoal: fundingGoal,
            amountRaised: 0,
            deadline: deadline,
            createdAt: uint40(block.timestamp),
            donorCount: 0,
            status: ProjectStatus.Active,
            allowAnonymous: allowAnonymous
        });
        //store project documents
        projectDocuments[projectId].push(titleHash);
        projectDocuments[projectId].push(descriptionHash);
        
        emit ProjectCreated(projectId, msg.sender, fundingGoal, deadline);
        return projectId;
    }
    //update some files, documents and proofs
    function updateProjectInfo(uint256 projectId, bytes32 updatesHash) external onlyCreator(projectId) {
        projectDocuments[projectId].push(updatesHash);
        emit ProjectUpdated(projectId, updatesHash);
    }
    //want to extend fund raising period
    function extendFundingPeriod(uint256 projectId, uint40 additionalTime) external onlyCreator(projectId) {
        require(additionalTime <= 30 days,"invalid duration");
        projects[projectId].deadline += additionalTime;
        emit ProjectExtended(projectId, projects[projectId].deadline);
    }
    //for creator to finalize project if amount is met and deadline is passed, which means the project is completed
    //need to handle some status remained
    function finalizeProject(uint256 projectId) external onlyCreator(projectId) nonReentrant {
        Project storage project = projects[projectId];
        //check if active project
        require(project.status == ProjectStatus.Active,"project not active");
         //check if amount goal is met
        require(project.amountRaised >= project.fundingGoal,"goal not met");
        require(block.timestamp >= project.deadline,"deadline not passed");
        
        project.status = ProjectStatus.Completed;
        uint96 remainingBalance = project.amountRaised;
        //handle remaining balance
        if (remainingBalance > 0) {
            uint96 fee = uint96((remainingBalance * platformFee) / BASIS_POINTS);
            uint96 netAmount = remainingBalance - fee;
            
            project.amountRaised = 0;
            bool success;
            (success, ) = payable(project.creator).call{value: netAmount}("");
	    require(success,"unsuccessful transfer");
            if (fee > 0) {
                (success, ) = payable(treasury).call{value: fee}("");
	        require(success,"unsuccessful transfer");
            }
        }
        
        emit ProjectCompleted(projectId);
    }
    
    /*
    purpose:        for donors to donate money
    args:           projectId: project to which the donor donate money
    returns:        none 
    requirements:   no reentrancy check
                    project is active
    */
    function donate(uint256 projectId) external payable nonReentrant projectActive(projectId) {
        //0 amount is not allowed
        require(msg.value != 0,"zero donation");
        //project's already ended
        require(block.timestamp <= projects[projectId].deadline,"deadline passed");
        require(msg.value <= type(uint96).max,"donation too large");
        
        Project storage project = projects[projectId];
        uint96 amount = uint96(msg.value);
        //change state
        project.amountRaised += amount;
        
        if (donorTotalByProject[projectId][msg.sender] == 0) {
            project.donorCount++;
        }
        donorTotalByProject[projectId][msg.sender] += amount;
        
        projectDonations[projectId].push(Donation({
            amount: amount,
            timestamp: uint32(block.timestamp),
            donor: msg.sender
        }));
        
        emit DonationMade(projectId, msg.sender, amount, false);
    }
    /*
    purpose:        for donors to donate money anonymously
    args:           projectId: project to which the donor donate money
    returns:        none 
    requirements:   no reentrancy check
                    project is active
    */
    function anonymousDonate(uint256 projectId) external payable nonReentrant projectActive(projectId) {
        //0 amount is not allowed
        require(msg.value != 0,"zero donation");
        // project is not allowed to be donated anonymously
        require(projects[projectId].allowAnonymous,"anonymous donation not allowed");
        //project's already ended
        require(block.timestamp <= projects[projectId].deadline,"deadline passed");
        require(msg.value <= type(uint96).max,"donation too large");
        
        Project storage project = projects[projectId];
        uint96 amount = uint96(msg.value);
        
        project.amountRaised += amount;
        
        projectDonations[projectId].push(Donation({
            amount: amount,
            timestamp: uint32(block.timestamp),
            donor: address(0)
        }));
        
        emit DonationMade(projectId, address(0), amount, true);
    }
    
    /*
    purpose:        for creator to withdral funds early
    args:           projectId: project created
                    amount: amount to withdraw
                    approverIndexes[]: 
    requirements:   only creator of the project can withdraw
                    no reentrancy check
    */
    function withdrawWithApproval(uint256 projectId, uint96 amount, bytes32 receiptHash, bytes[] calldata signatures) 
        external onlyCreator(projectId) nonReentrant {
        Project storage project = projects[projectId];
        //require funds larger than withdraw amount
        require(project.amountRaised >= amount, "Insufficient funds");
        require(!frozenProjects[projectId], "Project frozen");
        //require enough approval number
        require(signatures.length >= requiredApprovals, "Insufficient signatures");
        // check if hash is used before
        require(!usedHashes[receiptHash],"receipt used");
        usedHashes[receiptHash] = true;
        
        //record
        projectExpenses[projectId].push(Expense({
            receiptHash: receiptHash,
            amount: amount,
            timestamp: uint32(block.timestamp),
            recipient: msg.sender
        }));
        // construct unique message hash for this request,
        // here we use message hash to ensure the authority of the approvers
        // approvers sign the data with his private key to hash([chainid=1, address=0x合约..., projectId=1, amount=15 ETH, nonce=0])
        // creator with these signed hashes call the function
        // in the function the hash of these data is computed again
        // then we use the recomputed hash and signature to get the address
        // then compare the approver's address with the one in the signed data. 
        // 
        bytes32 messageHash = keccak256(abi.encodePacked(
            block.chainid,
            address(this),
            projectId,
            amount,
            withdrawalNonce[projectId]
        ));
        
        // library to verify signatures
        messageHash.verifySignatures(signatures, approvers, requiredApprovals);

        //pass
        withdrawalNonce[projectId]++;
        project.amountRaised -= amount;
        //platform fee
        uint96 fee = uint96((amount * platformFee) / BASIS_POINTS);
        uint96 netAmount = amount - fee;

        emit WithdrawalExecuted(projectId, project.creator, amount, receiptHash);
	bool success;
        (success, ) = payable(project.creator).call{value: netAmount}("");
	require(success,"unsuccessful transfer");
        if (fee > 0) {
            (success, ) = payable(treasury).call{value: fee}("");
	    require(success,"unsuccessful transfer");
        }
        
        
    }
    //direct payment to institutions like hospital, school...
    function directPayment(uint256 projectId, address payable institution, uint96 amount) 
        external onlyCreator(projectId) nonReentrant 
    {
         //check if verified institution
         require(verifiedInstitutions[institution],"not verified institution");
        
        //check amount
        Project storage project = projects[projectId];
        require(project.amountRaised >= amount,"insufficient funds");
        
        project.amountRaised -= amount;
        //platform fee
        uint96 fee = uint96((amount * platformFee) / BASIS_POINTS);
        uint96 netAmount = amount - fee;
        //add an item of expense, to the institution
        projectExpenses[projectId].push(Expense({
            receiptHash: keccak256(abi.encodePacked(institution, amount)),
            amount: amount,
            timestamp: uint32(block.timestamp),
            recipient: institution
        }));
        //transfer
        bool success;
        (success, ) = institution.call{value: netAmount}("");
	require(success,"unsuccessful transfer");
        if (fee > 0) {
	    (success, ) = payable(treasury).call{value: fee}("");
	    require(success,"unsuccessful transfer");
        }
        
        emit DirectPaymentExecuted(projectId, institution, amount);
    }
    //project creator record the expense of withdrawn money
    function recordExpense(uint256 projectId, string calldata expenseType, uint96 amount, bytes32 receiptHash) 
        external onlyCreator(projectId) 
    {
        //check using used receipt to record again
        require(!usedHashes[receiptHash],"receipt used");
        
        usedHashes[receiptHash] = true;
        
        projectExpenses[projectId].push(Expense({
            receiptHash: keccak256(abi.encodePacked(receiptHash, expenseType)),
            amount: amount,
            timestamp: uint32(block.timestamp),
            recipient: msg.sender
        }));

        emit ExpenseRecorded(projectId, expenseType, amount, receiptHash);
    }
    
    // get proejct info
    function getProjectInfo(uint256 projectId) external view returns (
        address creator,
        uint96 fundingGoal,
        uint96 amountRaised,
        uint40 deadline,
        uint16 donorCount,
        uint8 status,
        bool allowAnonymous
    ) {
        Project storage p = projects[projectId];
        return (
            p.creator,
            p.fundingGoal,
            p.amountRaised,
            p.deadline,
            p.donorCount,
            uint8(p.status),
            p.allowAnonymous
        );
    }
    //get donations in a range for a specific project
    function getDonations(uint256 projectId, uint256 start, uint256 limit) 
        external view returns (Donation[] memory donations) 
    {
        uint256 total = projectDonations[projectId].length;
        if (start >= total) return new Donation[](0);
        
        uint256 end = start + limit;
        if (end > total) end = total;
        
        donations = new Donation[](end - start);
        for (uint256 i = start; i < end; i++) {
            donations[i - start] = projectDonations[projectId][i];
        }
    }
    //get the donation amount for a donor
    function getDonorTotal(uint256 projectId, address donor) external view returns (uint256) {
        return donorTotalByProject[projectId][donor];
    }
    //get all expenses for a project, enable transparency
    function getProjectExpenses(uint256 projectId) external view returns (Expense[] memory) {
        return projectExpenses[projectId];
    }
    
    
    receive() external payable {}
}
