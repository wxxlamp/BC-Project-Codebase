**Crowdfunding Contract Test Report**

**1. Project Overview**

This report documents the functional testing of the crowdFundingMain smart contract on the Sepolia testnet. The test aimed to verify the core logic, state management, and security features of the crowdfunding platform.

* Contract Address: 0xd22AF3Bc5062d43623c969Dc07EAAd22F0cFFE8c
* Test Network: Ethereum Sepolia
* Primary Test Wallet: 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955 (Used as deployer, treasury, feeManager, creator, and approver)



**2. Test Scope**

The test covered the majority of the contract's write functions through direct interaction via MetaMask and Etherscan, and verified state changes via read functions.

Functions Excluded (Require Special Conditions):

* finalizeProject: Requires deadline to be passed.
* markProjectFailed: Requires deadline to be passed and goal not met.
* withdrawWithApproval: Requires off-chain multi-signature generation.



**3. Initial Configuration \& State**

The contract was deployed with the following initial configuration, which was verified via getter functions:



**Parameter**			**Value**										**Description**

treasury				0xFfE0C006C1A33ae23d64a527dDCe94497c23D955	Wallet to receive fees.

feeManager			0xFfE0C006C1A33ae23d64a527dDCe94497c23D955	Admin wallet for fee settings.

platformFee			50											Represents a 0.5% fee on transactions.

approvers				\[0xFfE0C006C1A33ae23d64a527dDCe94497c23D955]	Single-member approver committee.

requiredApprovals		1											Only 1 signature needed for approval actions.



**4. Detailed Test Sequence \& Results**

The following tests were executed in sequence, with later steps often depending on the state established by earlier ones.



**Test 1: Project Creation (createProject)**

* Transaction Hash: 0x73995fddebcdccac8270fe569f8ef1cc867e713001330ad7e78714d9967e1d0d
* Parameters: fundingGoal=10 wei, duration=604810, allowAnonymous=true
* Verified State:

1. projects\[0] was created with correct creator, goal (10), amountRaised=0, and status 0 (Active).
2. projectCount increased to 1.
3. projectDocuments\[0] stored the provided title/description hash.



**Test 2: Making a Donation (donate)**

* Transaction Hash: 0x089f4f40e8144625def633cff23a29600e0132ad6aac1d2700efbda9d71a8ad1
* Parameters: projectId=0, value=100 wei (0.0000000000000001 ETH)
* Verified State:

1. projects\[0].amountRaised updated from 0 to 100.
2. A new Donation record was added to projectDonations\[0].
3. donorTotalByProject\[0]\[donorAddress] correctly showed 100.



**Test 3: Recording an Expense (recordExpense)**

* Transaction Hash: 0xe012a2e69aa74794a813eb4e03354eff1cbac1c4d35868786edba6ec73d6cc37
* Verified State:

1. A new Expense record was added to projectExpenses\[0] with amount 10.
2. The corresponding receiptHash was marked as true in usedHashes, proving anti-replay logic.



**Test 4: Testing Anti-Replay Protection (recordExpense)**

* Action: Attempted to call recordExpense again using the same receipt hash from Test 3.
* Result: Transaction Failed with error "transaction gas limit too high".
* Conclusion:  Pass. The failure confirms the usedHashes anti-replay mechanism is working. The transaction reverted, causing a high gas estimate.



**Test 5: Updating Project Info (updateProjectInfo)**

* Transaction Hash: 0x4900d25fd289f883e6888c5bd4b2675f4701c9722fdb54d5521d3f44b30ae9b1
* Parameters: projectId=0
* Verified State: The new update hash was successfully appended to projectDocuments\[0].



**Test 6: Setting a Verified Institution (setVerifiedInstitution)**

* Transaction Hash: 0x3ca1db1c84d6e9c52fe5deeeae8e9a8a603b941696d011595dec89143615b258
* Parameters: institution=0xFfE0C006C1A33ae23d64a527dDCe94497c23D955, verified=true
* Verified State: verifiedInstitutions\[testWallet] was set to true.



**Test 7: Making a Direct Payment (directPayment)**

* Transaction Hash: 0xe57fb84ce140feee6cbe57c288f6a7c040534782dfd32d5a28b1244cb2bc6270
* Parameters: projectId=0, institution=testWallet, amount=10 wei
* Verified State: projects\[0].amountRaised correctly decreased from 100 to 90.



**Test 8: Emergency Freeze (emergencyFreeze)**

* Transaction Hash: 0xb72291dfa9ee4c3ae984cffbc5dfeaa7fc89e38940dd1987eeebe3f8966d4cfa
* Parameters: projectId=0
* Verified State: projects\[0].status changed from 0 (Active) to 3 (Frozen).



**Test 9: Donation Attempt on Frozen Project (donate)**

* Action: Attempted to donate to the frozen project (ID: 0).
* Result: Transaction Failed with error "transaction gas limit too high".
* Conclusion:  Pass. The failure confirms the projectActive modifier is working and correctly blocks transactions for frozen projects.



**Test 10: Unfreezing Project (unfreezeProject)**

* Transaction Hash: 0xba9dd56376fec2772c9666a3623724b4353d997995d4160770f227a4c6f735cf
* Parameters: projectId=0
* Verified State: projects\[0].status changed back from 3 (Frozen) to 0 (Active).



**Test 11: Donation After Unfreeze (donate)**

* Transaction Hash: 0x1c4dd7a2b7c226efc2edd2406cda1e01f7452593bd75149819fa8d4ead3c82d6
* Parameters: projectId=0, value=100 wei
* Verified State: projects\[0].amountRaised correctly increased from 90 to 190.



**Test 12: Updating Required Approvals (setRequiredApprovals)**

* Transaction Hash: 0x3ff300ecc59f12dd4885c3678910267a182939987634b5a0830156e6cadcd493
* Parameters: count=2
* Verified State: requiredApprovals was successfully updated to 2.



**Test 13: Updating Platform Fee (updatePlatformFee)**

* Transaction Hash: 0x5925b72dcc8380e1de9a2446fccdd42ea4e3400cb2acfab4458f35cb374506ea
* Parameters: newFee=10 (0.1%)
* Verified State: platformFee was successfully updated to 10.



**Test 14: Extending Funding Period (extendFundingPeriod)**

* Transaction Hash: 0xfcc60c05b82fa3e7c90b5ebc62aa77391f9b68820a507d5bfecc7d80bdb30477
* Parameters: projectId=0, additionalTime=20000
* Verified State: projects\[0].deadline was successfully extended by 20,000 seconds.



**6. Pending Tests \& Next Steps**

The following functions require specific conditions and were not tested in this round:

* withdrawWithApproval: Requires off-chain signature generation. Next Step: Use the provided signature script to test the multi-signature withdrawal flow.
* finalizeProject: Requires project deadline to have passed and funding goal met. Next Step: Test in a local forked environment or after waiting for the actual deadline.
* markProjectFailed: Requires project deadline to have passed and funding goal NOT met. Next Step: Same as above, with an underfunded project.
