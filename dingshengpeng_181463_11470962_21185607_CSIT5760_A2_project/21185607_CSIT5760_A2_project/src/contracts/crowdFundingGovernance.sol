// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./crowdFundingCore.sol";
/*
this contract is used for managers/approvers in commitee role 
to manage funds (manager) or approve large withdrawal(approver)
*/
abstract contract CrowdfundingGovernance is CrowdfundingCore {
    // events
    event ProjectFrozen(uint256 indexed projectId, address indexed freezer);
    event InstitutionVerified(address indexed institution, bool verified);
    event PlatformFeeUpdated(uint256 newFee);
    event ApproverAdded(address indexed approver);
    event ApproverRemoved(address indexed approver);
    
    
    //modifier
    //only approver in committee
    modifier onlyApprover() {
        bool isApprover = false;
        for (uint256 i = 0; i < approvers.length; i++) {
            if (approvers[i] == msg.sender) {
                isApprover = true;
                break;
            }
        }
        require(isApprover,"not approver");
        _;
    }
    //only fee manager
    modifier onlyFeeManager() {
        require(msg.sender == feeManager,"not fee manager");
        _;
    }
    
    //appover mark ths project failed
    function markProjectFailed(uint256 projectId) external onlyApprover {
        Project storage project = projects[projectId];
        require(project.status == ProjectStatus.Active,"project not active");
        require(block.timestamp > project.deadline,"deadline not passed");
        //goal is met, cannot be seen as fail
        require(project.amountRaised < project.fundingGoal,"funding goal reached");
        
        project.status = ProjectStatus.Failed;
        //remaining amount
        uint96 remainingBalance = project.amountRaised;
        if (remainingBalance > 0) {
            //platform fee
            uint96 fee = uint96((remainingBalance * platformFee) / BASIS_POINTS);
            uint96 netAmount = remainingBalance - fee;
            
            project.amountRaised = 0; 
            //transfer remaining to creator
            bool success;
            (success, ) = payable(project.creator).call{value: netAmount}("");
	    require(success,"unsuccessful transfer");
            //transfer fee to treasury address
            if (fee > 0) {
                 (success, ) = payable(treasury).call{value: fee}("");
	        require(success,"unsuccessful transfer");
            }
        }
    }
    
    
    //emergency freeze project if emergency happens, e.g., fake proofs
    function emergencyFreeze(uint256 projectId) external onlyApprover {
        frozenProjects[projectId] = true;
        projects[projectId].status = ProjectStatus.Frozen;
        emit ProjectFrozen(projectId, msg.sender);
    }
    //unfreeze project when emergency is gone, e.g., misunderstood
    function unfreezeProject(uint256 projectId) external onlyApprover {
        frozenProjects[projectId] = false;
        projects[projectId].status = ProjectStatus.Active;
    }
    
    //set verified institution
    function setVerifiedInstitution(address institution, bool verified) external onlyFeeManager {
        verifiedInstitutions[institution] = verified;
        emit InstitutionVerified(institution, verified);
    }
    //set platform fee max is 1%
    function updatePlatformFee(uint256 newFee) external onlyFeeManager {
        require(newFee <= 100, "Max 1%");
        platformFee = newFee;
        emit PlatformFeeUpdated(newFee);
    }
    //add approver in committee
    function addApprover(address newApprover) external onlyFeeManager {
        approvers.push(newApprover);
        emit ApproverAdded(newApprover);
    }
    //remove approver
    function removeApprover(address approverToRemove) external onlyFeeManager {
        for (uint256 i = 0; i < approvers.length; i++) {
            if (approvers[i] == approverToRemove) {
                approvers[i] = approvers[approvers.length - 1];
                approvers.pop();
                emit ApproverRemoved(approverToRemove);
                break;
            }
        }
    }
    //set required approvals for creator withdraw
    function setRequiredApprovals(uint256 count) external onlyFeeManager {
        requiredApprovals = count;
    }
}
