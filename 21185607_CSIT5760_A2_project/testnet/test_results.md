The contracts were deployed at address：***0xd22AF3Bc5062d43623c969Dc07EAAd22F0cFFE8c*** and successfully verified.



The test covers most of the operations except for some functions with time and signature restriction, e.g. finalizeProject or markProjectFailed which require deadline is past and withdraw requires private signatures. Except these 3, all other functions are tested by interacting on Etherscan with MetaMask.



**Test Deployment**

1\. the contract crowdFundingMain was deployed with the initial treasury and feeManager 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955 which is my MetaMask wallet address. Also, the approver list has only my address and the requried approvals is one.



**Test Read**

1\. platformFee is 50 which means 0.5% of the total transaction amount.

2\. requiredApprovals is 1.

3\. treasury is my wallet address 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

4\. feeManager is my wallet address 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

4\. approvers has only one address which is my address 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

5\. after createProject<test write1>, projects\[0] is 

&nbsp;	creator address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

&nbsp; 	fundingGoal   uint96 :  10

&nbsp;	amountRaised   uint96 :  0

&nbsp; 	deadline   uint40 :  1765539790

&nbsp; 	createdAt   uint40 :  1764934980

&nbsp; 	donorCount   uint16 :  0

&nbsp; 	status   uint8 :  0

&nbsp; 	allowAnonymous   bool :  true

6\. after createProject<test write1>, projectCount is

&nbsp;	1 uint256

7\. after donate<test write2> 0.0000000000000001 ether (100 wei), projectDonations\[0]\[0] is

&nbsp;	amount   uint96 :  100

&nbsp; 	timestamp   uint32 :  1764936288

&nbsp; 	donor   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

8\. after donate<test write2> 0.0000000000000001 ether (100 wei), getDonations(0,0,1) returns

&nbsp;	\[\[100,1764936288,0xFfE0C006C1A33ae23d64a527dDCe94497c23D955]]

9\. after donate 0.0000000000000001 ether (100 wei), donorTotalByProject\[0]\[my address] is

&nbsp;	uint256 :  100

10\. after createProject<test write1>, projectDocuments\[0]\[0] =  projectDocuments\[0]\[1] is 

&nbsp;	bytes32 :  0xe879844f658f4bb75f6108cf323385abaf4f16e162e276c811875fd9753969d4

11\. after recordExpense<test write3>, projectExpenses\[0]\[0] is

&nbsp;		receiptHash   bytes32 :  0xb1b95679cc791c392ecb672526c49550987d065ae0d8e75f1469c02fe1889aa1

&nbsp; 	amount   uint96 :  10

&nbsp; 	timestamp   uint32 :  1764936624

&nbsp; 	recipient   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

12\. after recordExpense<test write1>, usedHashes\[recorded hash] is

&nbsp;	bool: true

13\. after updateProjectInfo<test write5>, projectDocuments\[0]\[3] is 

&nbsp;	bytes32 :  0x03456f40e8144625def633cff33a29600e01322d6aac1d2700efbda3d71a8af6

14, after setVerifiedInstitution<test write6>, verifiedInstritutions\[my address] is 

&nbsp;	bool: true

15\. after donate<test write2> 0.0000000000000001 ether (100 wei), projects\[0] is

&nbsp; 	creator   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

&nbsp; 	fundingGoal   uint96 :  10

&nbsp; 	amountRaised   uint96 :  100

&nbsp; 	deadline   uint40 :  1765541038

&nbsp; 	createdAt   uint40 :  1764936228

&nbsp; 	donorCount   uint16 :  1

&nbsp; 	status   uint8 :  0

&nbsp; 	allowAnonymous   bool :  true

16\. after directPayment<test write7> 10 wei, projects\[0] is

&nbsp; 	creator   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

&nbsp; 	fundingGoal   uint96 :  10

&nbsp; 	amountRaised   uint96 :  90

&nbsp; 	deadline   uint40 :  1765541038

&nbsp; 	createdAt   uint40 :  1764936228

&nbsp; 	donorCount   uint16 :  1

&nbsp; 	status   uint8 :  0

&nbsp; 	allowAnonymous   bool :  true

17\. after emergencyFreeze<test write8>, projects\[0] is

&nbsp; 	creator   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

&nbsp; 	fundingGoal   uint96 :  10

&nbsp; 	amountRaised   uint96 :  90

&nbsp; 	deadline   uint40 :  1765541038

&nbsp; 	createdAt   uint40 :  1764936228

&nbsp; 	donorCount   uint16 :  1

&nbsp; 	status   uint8 :  3

&nbsp; 	allowAnonymous   bool :  true

18\. after donate<test write11>, projects\[0] is

&nbsp;	 creator   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

&nbsp; 	fundingGoal   uint96 :  10

&nbsp; 	amountRaised   uint96 :  190

&nbsp; 	deadline   uint40 :  1765541038

&nbsp; 	createdAt   uint40 :  1764936228

&nbsp; 	donorCount   uint16 :  1

&nbsp; 	status   uint8 :  0

&nbsp; 	allowAnonymous   bool :  true

19\. after setRequiredApprovals<test write12>, requriedApprovals is

&nbsp;	2 uint256

20\. after updatePlatformFee<test write13>, platformFee is

&nbsp;	10 uint256

21\. after extendFundingPeriod<test write14>, projects\[0] is

&nbsp; 	creator   address :  0xFfE0C006C1A33ae23d64a527dDCe94497c23D955

&nbsp; 	fundingGoal   uint96 :  10

&nbsp; 	amountRaised   uint96 :  190

&nbsp; 	deadline   uint40 :  1765561038

&nbsp; 	createdAt   uint40 :  1764936228

&nbsp; 	donorCount   uint16 :  1

&nbsp; 	status   uint8 :  0

&nbsp; 	allowAnonymous   bool :  true



**Test Write**

1\. createProject: txhash:0x73995fddebcdccac8270fe569f8ef1cc867e713001330ad7e78714d9967e1d0d

&nbsp;	fundingoal: 10

&nbsp;	duration: 604810

&nbsp;	titleHash: 0xe879844f658f4bb75f6108cf323385abaf4f16e162e276c811875fd9753969d4

&nbsp;	descriptionHash: 0xe879844f658f4bb75f6108cf323385abaf4f16e162e276c811875fd9753969d4

&nbsp;	allowAnonymous: true

2\. donate: txhash: 0x089f4f40e8144625def633cff23a29600e0132ad6aac1d2700efbda9d71a8ad1

&nbsp;	donate: 0.0000000000000001 ether

&nbsp;	projectId: 0

3\. recordExpense: txhash: 0xe012a2e69aa74794a813eb4e03354eff1cbac1c4d35868786edba6ec73d6cc37

4\. recordExpense uses the same receiptHash as <test write3>: 0x089f4f40e8144625def633cff23a29600e0132ad6aac1d2700efbda9d71a8ad1

&nbsp;	failed with "transaction gas limit too high (cap: 16777216, tx: 21000000)"

5\. updateProjectInfo: txhash: 0x4900d25fd289f883e6888c5bd4b2675f4701c9722fdb54d5521d3f44b30ae9b1

&nbsp;	projectId: 0

&nbsp;	updateHash: 0x03456f40e8144625def633cff33a29600e01322d6aac1d2700efbda3d71a8af6

6\. setVerifiedInstitution: txhash: 0x3ca1db1c84d6e9c52fe5deeeae8e9a8a603b941696d011595dec89143615b258

&nbsp;	institution: 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955 (my address)

&nbsp;	verified: true

7\. directPayment: txhash: 0xe57fb84ce140feee6cbe57c288f6a7c040534782dfd32d5a28b1244cb2bc6270

&nbsp;	projectId: 0

&nbsp;	institution: 0xFfE0C006C1A33ae23d64a527dDCe94497c23D955(my address)

&nbsp;	amount: 10 wei

8\. emergencyFreeze: txhash: 0xb72291dfa9ee4c3ae984cffbc5dfeaa7fc89e38940dd1987eeebe3f8966d4cfa

&nbsp;	projectId: 0

9\. after emergencyFreeze<test write8>, donate 0.0000000000000001 ether (100 wei) to project 0

&nbsp;	failed with " transaction gas limit too high (cap: 16777216, tx: 21000000)"

10\. unfreezeProject: txhash: 0xba9dd56376fec2772c9666a3623724b4353d997995d4160770f227a4c6f735cf

&nbsp;	projectId: 0

11.after unfreezeProject<test write10>, donate 0.0000000000000001 ether (100 wei), txhash: 0x1c4dd7a2b7c226efc2edd2406cda1e01f7452593bd75149819fa8d4ead3c82d6

&nbsp;	projectId: 0

12\. setRequiredApprovals: txhash: 0x3ff300ecc59f12dd4885c3678910267a182939987634b5a0830156e6cadcd493

&nbsp;	count: 2

13\. updatePlatfromFee: txhash: 0x5925b72dcc8380e1de9a2446fccdd42ea4e3400cb2acfab4458f35cb374506ea

&nbsp;	newFee: 10

14\. extendFundingPeriod: txhash: 0xfcc60c05b82fa3e7c90b5ebc62aa77391f9b68820a507d5bfecc7d80bdb30477

&nbsp;	projectId:0

&nbsp;	additionalTime: 20000

&nbsp;	





