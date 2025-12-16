// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./Registration.sol";

contract AdminManagement is Registration {
    
    // ========== Whitelist Management ==========
    
    function approvePersonalRecipient(address _recipient, string memory _eventName) 
        public 
        onlyAdmin 
        eventMustExist(_eventName) 
        notFinalized(_eventName)
    {
        require(hasRegistered[_recipient], "No registration found");
        // SC-3: Check recipient count
        require(eventDataMap[_eventName].recipientCount < MAX_RECIPIENTS, "Event reached maximum recipients");
        
        uint256 index = addressToRegisterIndex[_recipient];
        RegisterInfo storage info = registerArray[index];
        
        require(info.identity == IdentityType.Personal, "Not a personal recipient");
        require(keccak256(bytes(info.eventName)) == keccak256(bytes(_eventName)), "Event mismatch");
        require(info.status != RegisterStatus.Approved, "Already approved");
        
        info.status = RegisterStatus.Approved;
        personalWhitelist[_recipient] = true;
        
        eventRecipients[_eventName][_recipient] = PersonalRecipient({
            name: info.name,
            addr: _recipient,
            severity: info.severity,
            hasClaimed: false
        });
        
        eventRecipientAddresses[_eventName].push(_recipient);
        
        EventData storage evt = eventDataMap[_eventName];
        evt.recipientCount++;
        
        if (info.severity == Severity.Severe) {
            evt.severeCount++;
        } else if (info.severity == Severity.Emergency) {
            evt.emergencyCount++;
        } else {
            evt.fairCount++;
        }
        
        emit StatusUpdated(_recipient, RegisterStatus.Approved);
    }
    
    function approveOrganization(address _org, string[] memory _eventNames) public onlyAdmin {
        require(hasRegistered[_org], "No registration found");
        
        uint256 index = addressToRegisterIndex[_org];
        RegisterInfo storage info = registerArray[index];
        
        require(info.identity == IdentityType.Organization, "Not an organization");
        require(info.status != RegisterStatus.Approved, "Already approved");
        
        info.status = RegisterStatus.Approved;
        organizationWhitelist[_org] = true;
        orgAuthorizedEvents[_org] = _eventNames;
        
        emit StatusUpdated(_org, RegisterStatus.Approved);
    }
    
    function rejectRecipient(address _recipient) public onlyAdmin {
        require(hasRegistered[_recipient], "No registration found");
        
        uint256 index = addressToRegisterIndex[_recipient];
        require(registerArray[index].status == RegisterStatus.Pending, "Not in pending status");
        
        registerArray[index].status = RegisterStatus.Rejected;
        
        emit StatusUpdated(_recipient, RegisterStatus.Rejected);
    }
    
    function removeFromWhitelist(address _recipient, string memory _eventName) 
        public 
        onlyAdmin 
        eventMustExist(_eventName)
    {
        if (personalWhitelist[_recipient]) {
            personalWhitelist[_recipient] = false;
            
            uint256 index = addressToRegisterIndex[_recipient];
            registerArray[index].status = RegisterStatus.NoLongerRecipient;
            
            delete eventRecipients[_eventName][_recipient];
            
            EventData storage evt = eventDataMap[_eventName];
            if (evt.recipientCount > 0) evt.recipientCount--;
            
            emit RecipientRemoved(_recipient, _eventName);
        }
    }
    
    // ========== Event Management ==========
    
    function addEvent(string memory _eventName) public onlyAdmin {
        require(bytes(_eventName).length > 0, "Event name cannot be empty");
        require(!eventExists[_eventName], "Event already exists");
        
        eventNames.push(_eventName);
        eventExists[_eventName] = true;
        
        // SC-3: block.timestamp used for deadline setting
        uint256 deadline = block.timestamp + (defaultDeadlineDays * 1 days);
        
        eventDataMap[_eventName] = EventData({
            name: _eventName,
            isActive: true,
            totalFunds: 0,
            deadline: deadline,
            recipientCount: 0,
            severeCount: 0,
            emergencyCount: 0,
            fairCount: 0,
            isFinalized: false
        });
        
        emit EventAdded(_eventName, deadline);
    }
    
    function removeEvent(string memory _eventName) public onlyAdmin eventMustExist(_eventName) {
        require(eventDataMap[_eventName].totalFunds == 0, "Cannot remove event with funds");
        require(eventDataMap[_eventName].recipientCount == 0, "Cannot remove event with recipients");
        
        eventExists[_eventName] = false;
        eventDataMap[_eventName].isActive = false;
        
        emit EventRemoved(_eventName);
    }
    
    function setEventDeadline(string memory _eventName, uint256 _newDeadline) 
        public 
        onlyAdmin 
        eventMustExist(_eventName) 
    {
        // SC-3: block.timestamp used for validation
        require(_newDeadline > block.timestamp, "Deadline must be in the future");
        eventDataMap[_eventName].deadline = _newDeadline;
        emit DeadlineUpdated(_eventName, _newDeadline);
    }
    
    function setDefaultDeadline(uint256 _days) public onlyAdmin {
        require(_days > 0, "Days must be greater than 0");
        defaultDeadlineDays = _days;
    }
    
    // ========== Batch Operations ==========
    
    function batchApprovePersonal(address[] memory _recipients, string memory _eventName) 
        public 
        onlyAdmin 
        eventMustExist(_eventName)
    {
        uint256 len = _recipients.length; // Cache length
        for (uint256 i = 0; i < len; i++) {
            if (hasRegistered[_recipients[i]] && 
                eventDataMap[_eventName].recipientCount < MAX_RECIPIENTS) 
            {
                approvePersonalRecipient(_recipients[i], _eventName);
            }
        }
    }
    
    function batchReject(address[] memory _recipients) public onlyAdmin {
        uint256 len = _recipients.length; // Cache length
        for (uint256 i = 0; i < len; i++) {
            if (hasRegistered[_recipients[i]]) {
                rejectRecipient(_recipients[i]);
            }
        }
    }
    
    // ========== Statistics ==========
    
    function getPendingRegistrations() public view onlyAdmin returns (RegisterInfo[] memory) {
        uint256 count = 0;
        uint256 len = registerArray.length;
        
        for (uint256 i = 0; i < len; i++) {
            if (registerArray[i].status == RegisterStatus.Pending) {
                count++;
            }
        }
        
        RegisterInfo[] memory pending = new RegisterInfo[](count);
        uint256 index = 0;
        for (uint256 i = 0; i < len; i++) {
            if (registerArray[i].status == RegisterStatus.Pending) {
                pending[index] = registerArray[i];
                index++;
            }
        }
        
        return pending;
    }
    
    struct EventStats {
        uint256 totalFunds;
        uint256 totalRecipients;
        uint256 severeCount;
        uint256 emergencyCount;
        uint256 fairCount;
        bool isFinalized;
        uint256 deadline;
    }
    
    function getEventStatistics(string memory _eventName) 
        public 
        view 
        eventMustExist(_eventName) 
        returns (EventStats memory) 
    {
        EventData memory evt = eventDataMap[_eventName];
        return EventStats({
            totalFunds: evt.totalFunds,
            totalRecipients: evt.recipientCount,
            severeCount: evt.severeCount,
            emergencyCount: evt.emergencyCount,
            fairCount: evt.fairCount,
            isFinalized: evt.isFinalized,
            deadline: evt.deadline
        });
    }
}
