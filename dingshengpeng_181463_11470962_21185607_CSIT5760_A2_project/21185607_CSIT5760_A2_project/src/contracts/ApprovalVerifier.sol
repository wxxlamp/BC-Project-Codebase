// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

library ApprovalVerifier {
    using ECDSA for bytes32;
    
    
    function verifySignatures(
        bytes32 messageHash,
        bytes[] calldata signatures,
        address[] storage approvers,
        uint256 requiredApprovals
    ) internal view {
        require(signatures.length >= requiredApprovals, "Insufficient signatures");
        
        bytes32 ethSignedMessageHash = MessageHashUtils.toEthSignedMessageHash(messageHash);
        address[] memory recovered = new address[](signatures.length);
        
        for (uint256 i = 0; i < signatures.length; i++) {
            // ECDSA.recover recover address from signature
            address signer = ethSignedMessageHash.recover(signatures[i]);
            
            // check if the recovered address is legal approver
            bool isApprover = false;
            for (uint256 j = 0; j < approvers.length; j++) {
                if (approvers[j] == signer) {
                    isApprover = true;
                    break;
                }
            }
            require(isApprover,"invalid signer");
            
            // check if duplicated approver
            for (uint256 j = 0; j < i; j++) {
                require(recovered[j] != signer,"duplicate signer");
            }
            
            recovered[i] = signer;
        }
    }
}
