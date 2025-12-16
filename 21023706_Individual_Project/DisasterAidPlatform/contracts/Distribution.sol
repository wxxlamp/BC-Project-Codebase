// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./Donation.sol";

contract DisasterAidPlatform is Donation {
    
    // ========== Core Fund Distribution Functions ==========
    
    function _distributeFunds(string memory _eventName) internal {
        EventData storage evt = eventDataMap[_eventName];
        require(!evt.isFinalized, "Already distributed");
        
        uint256 totalFunds = evt.totalFunds;
        
        // Set finalized status BEFORE external calls (Checks-Effects-Interactions)
        evt.isFinalized = true;
        
        if (evt.recipientCount == 0) {
            _refundAllDonors(_eventName);
        } else {
            _distributeToRecipients(_eventName, totalFunds);
        }
        
        emit FundsDistributed(_eventName, totalFunds);
        _cleanupEvent(_eventName);
    }
    
    function _distributeToRecipients(string memory _eventName, uint256 totalFunds) internal {
        EventData storage evt = eventDataMap[_eventName];
        address[] memory recipients = eventRecipientAddresses[_eventName];
        
        uint256 severeTotal = (totalFunds * 60) / 100;
        uint256 emergencyTotal = (totalFunds * 30) / 100;
        uint256 fairTotal = (totalFunds * 10) / 100;
        
        uint256 distributed = 0;
        uint256 len = recipients.length; // Cache array length for gas optimization
        
        for (uint256 i = 0; i < len; i++) {
            address recipientAddr = recipients[i];
            PersonalRecipient storage recipient = eventRecipients[_eventName][recipientAddr];
            
            if (!recipient.hasClaimed) {
                uint256 payout = 0;
                
                if (recipient.severity == Severity.Severe && evt.severeCount > 0) {
                    payout = severeTotal / evt.severeCount;
                } else if (recipient.severity == Severity.Emergency && evt.emergencyCount > 0) {
                    payout = emergencyTotal / evt.emergencyCount;
                } else if (recipient.severity == Severity.Fair && evt.fairCount > 0) {
                    payout = fairTotal / evt.fairCount;
                }
                
                if (payout > 0) {
                    // Effects: Update state variables first
                    recipient.hasClaimed = true;
                    distributed += payout;
                    
                    // Interactions: External call last
                    (bool success, ) = payable(recipientAddr).call{value: payout}("");
                    require(success, "Transfer to recipient failed");
                }
            }
        }
        
        uint256 surplus = totalFunds - distributed;
        if (surplus > 0) {
            _refundSurplus(_eventName, surplus, totalFunds);
        }
    }
    
    function _refundAllDonors(string memory _eventName) internal {
        address[] memory donors = eventDonors[_eventName];
        uint256 len = donors.length;
        
        for (uint256 i = 0; i < len; i++) {
            address donor = donors[i];
            uint256 refund = eventDonorContributions[_eventName][donor];
            if (refund > 0) {
                // Effects: Update state first
                eventDonorContributions[_eventName][donor] = 0;
                
                // Interactions: External call last
                (bool success, ) = payable(donor).call{value: refund}("");
                require(success, "Refund to donor failed");
                
                emit SurplusReturned(donor, refund);
            }
        }
    }
    
    function _refundSurplus(string memory _eventName, uint256 surplus, uint256 totalFunds) internal {
        address[] memory donors = eventDonors[_eventName];
        uint256 len = donors.length;
        
        for (uint256 i = 0; i < len; i++) {
            address donor = donors[i];
            uint256 contribution = eventDonorContributions[_eventName][donor];
            if (contribution > 0) {
                uint256 refund = (surplus * contribution) / totalFunds;
                if (refund > 0) {
                    // Effects: Update state first
                    eventDonorContributions[_eventName][donor] = 0;
                    
                    // Interactions: External call last
                    (bool success, ) = payable(donor).call{value: refund}("");
                    require(success, "Surplus refund failed");
                    
                    emit SurplusReturned(donor, refund);
                }
            }
        }
    }
    
    function _cleanupEvent(string memory _eventName) internal {
        address[] memory recipients = eventRecipientAddresses[_eventName];
        uint256 len = recipients.length;
        
        for (uint256 i = 0; i < len; i++) {
            address recipientAddr = recipients[i];
            delete eventRecipients[_eventName][recipientAddr];
            personalWhitelist[recipientAddr] = false;
            
            uint256 regIndex = addressToRegisterIndex[recipientAddr];
            if (regIndex < registerArray.length) {
                registerArray[regIndex].status = RegisterStatus.NoLongerRecipient;
            }
        }
        
        delete eventRecipientAddresses[_eventName];
    }
    
    // ========== Admin Manual Distribution ==========
    
    function forceDistribute(string memory _eventName)
        public
        onlyAdmin
        eventMustExist(_eventName)
        notFinalized(_eventName)
    {
        _distributeFunds(_eventName);
    }
    
    function manualDistribute(string memory _eventName) 
        public 
        onlyAdmin 
        eventMustExist(_eventName) 
        notFinalized(_eventName)
    {
        // SC-3: block.timestamp is used for coarse-grained deadline check
        require(
            block.timestamp >= eventDataMap[_eventName].deadline || 
            eventDataMap[_eventName].recipientCount >= MAX_RECIPIENTS, 
            "Cannot distribute yet"
        );
        _distributeFunds(_eventName);
    }
}
