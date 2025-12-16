**THIS CHECKLIST IS NOT COMPLETE**. Use `--show-ignored-findings` to show all the results.
Summary
 - [arbitrary-send-eth](#arbitrary-send-eth) (1 results) (High)
 - [incorrect-exp](#incorrect-exp) (1 results) (High)
 - [divide-before-multiply](#divide-before-multiply) (9 results) (Medium)
 - [incorrect-equality](#incorrect-equality) (1 results) (Medium)
 - [return-bomb](#return-bomb) (1 results) (Low)
 - [timestamp](#timestamp) (6 results) (Low)
 - [assembly](#assembly) (19 results) (Informational)
 - [pragma](#pragma) (1 results) (Informational)
 - [costly-loop](#costly-loop) (1 results) (Informational)
 - [dead-code](#dead-code) (1 results) (Informational)
 - [solc-version](#solc-version) (1 results) (Informational)
 - [low-level-calls](#low-level-calls) (1 results) (Informational)
 - [too-many-digits](#too-many-digits) (1 results) (Informational)
## arbitrary-send-eth
Impact: High
Confidence: Medium
 - [ ] ID-0
[CrowdfundingCore._safeTransferETH(address,uint256)](project/crowdFundingCore.sol#L351-L354) sends eth to arbitrary user
	Dangerous calls:
	- [(success,None) = to.call{gas: 30000,value: amount}()](project/crowdFundingCore.sol#L352)

project/crowdFundingCore.sol#L351-L354


## incorrect-exp
Impact: High
Confidence: Medium
 - [ ] ID-1
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) has bitwise-xor operator ^ instead of the exponentiation operator **: 
	 - [inverse = (3 * denominator) ^ 2](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L257)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


## divide-before-multiply
Impact: Medium
Confidence: Medium
 - [ ] ID-2
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L265)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-3
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L261)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-4
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L264)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-5
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L266)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-6
[Math.invMod(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L315-L361) performs a multiplication on the result of a division:
	- [quotient = gcd / remainder](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L337)
	- [(gcd,remainder) = (remainder,gcd - remainder * quotient)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L339-L346)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L315-L361


 - [ ] ID-7
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L262)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-8
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse = (3 * denominator) ^ 2](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L257)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-9
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L263)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-10
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [low = low / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L245)
	- [result = low * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L272)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


## incorrect-equality
Impact: Medium
Confidence: High
 - [ ] ID-11
[CrowdfundingCore.projectActive(uint256)](project/crowdFundingCore.sol#L33-L37) uses a dangerous strict equality:
	- [require(bool,string)(projects[projectId].status == ProjectStatus.Active,project not active)](project/crowdFundingCore.sol#L34)

project/crowdFundingCore.sol#L33-L37


## return-bomb
Impact: Low
Confidence: Medium
 - [ ] ID-12
[CrowdfundingCore._safeTransferETH(address,uint256)](project/crowdFundingCore.sol#L351-L354) tries to limit the gas of an external call that controls implicit decoding
	[(success,None) = to.call{gas: 30000,value: amount}()](project/crowdFundingCore.sol#L352)

project/crowdFundingCore.sol#L351-L354


## timestamp
Impact: Low
Confidence: Medium
 - [ ] ID-13
[CrowdfundingCore.directPayment(uint256,address,uint96)](project/crowdFundingCore.sol#L257-L285) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.amountRaised >= amount,insufficient funds)](project/crowdFundingCore.sol#L265)

project/crowdFundingCore.sol#L257-L285


 - [ ] ID-14
[CrowdfundingCore.finalizeProject(uint256)](project/crowdFundingCore.sol#L107-L130) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.status == ProjectStatus.Active,project not active)](project/crowdFundingCore.sol#L110)
	- [require(bool,string)(project.amountRaised >= project.fundingGoal,goal not met)](project/crowdFundingCore.sol#L112)
	- [require(bool,string)(block.timestamp >= project.deadline,deadline not passed)](project/crowdFundingCore.sol#L113)

project/crowdFundingCore.sol#L107-L130


 - [ ] ID-15
[CrowdfundingCore.anonymousDonate(uint256)](project/crowdFundingCore.sol#L171-L192) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(projects[projectId].allowAnonymous,anonymous donation not allowed)](project/crowdFundingCore.sol#L175)
	- [require(bool,string)(block.timestamp <= projects[projectId].deadline,deadline passed)](project/crowdFundingCore.sol#L177)

project/crowdFundingCore.sol#L171-L192


 - [ ] ID-16
[CrowdfundingGovernance.markProjectFailed(uint256)](project/crowdFundingGovernance.sol#L38-L61) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.status == ProjectStatus.Active,project not active)](project/crowdFundingGovernance.sol#L40)
	- [require(bool,string)(block.timestamp > project.deadline,deadline not passed)](project/crowdFundingGovernance.sol#L41)
	- [require(bool,string)(project.amountRaised < project.fundingGoal,funding goal reached)](project/crowdFundingGovernance.sol#L43)

project/crowdFundingGovernance.sol#L38-L61


 - [ ] ID-17
[CrowdfundingCore.withdrawWithApproval(uint256,uint96,bytes32,bytes[])](project/crowdFundingCore.sol#L202-L255) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.amountRaised >= amount,Insufficient funds)](project/crowdFundingCore.sol#L206)

project/crowdFundingCore.sol#L202-L255


 - [ ] ID-18
[CrowdfundingCore.donate(uint256)](project/crowdFundingCore.sol#L139-L163) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp <= projects[projectId].deadline,deadline passed)](project/crowdFundingCore.sol#L143)

project/crowdFundingCore.sol#L139-L163


## assembly
Impact: Informational
Confidence: High
 - [ ] ID-19
[SafeCast.toUint(bool)](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L1157-L1161) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L1158-L1160)

node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L1157-L1161


 - [ ] ID-20
[Strings.escapeJSON(string)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L446-L476) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L470-L473)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L446-L476


 - [ ] ID-21
[Math.tryModExp(bytes,bytes,bytes)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L449-L471) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L461-L470)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L449-L471


 - [ ] ID-22
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L227-L234)
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L240-L249)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-23
[Panic.panic(uint256)](node_modules/@openzeppelin/contracts/utils/Panic.sol#L50-L56) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Panic.sol#L51-L55)

node_modules/@openzeppelin/contracts/utils/Panic.sol#L50-L56


 - [ ] ID-24
[Strings.toChecksumHexString(address)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L111-L129) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L116-L118)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L111-L129


 - [ ] ID-25
[Strings.toString(uint256)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L45-L63) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L50-L52)
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L55-L57)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L45-L63


 - [ ] ID-26
[Math.mul512(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L37-L46) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L41-L45)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L37-L46


 - [ ] ID-27
[MessageHashUtils.toEthSignedMessageHash(bytes32)](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L30-L36) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L31-L35)

node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L30-L36


 - [ ] ID-28
[Strings._unsafeReadBytesOffset(bytes,uint256)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L484-L489) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L486-L488)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L484-L489


 - [ ] ID-29
[ECDSA.tryRecover(bytes32,bytes)](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L56-L75) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L66-L70)

node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L56-L75


 - [ ] ID-30
[Math.log2(uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L648-L650)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651


 - [ ] ID-31
[Math.tryMul(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L73-L84) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L76-L80)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L73-L84


 - [ ] ID-32
[Math.tryMod(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L102-L110) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L105-L108)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L102-L110


 - [ ] ID-33
[Math.tryModExp(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L409-L433) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L411-L432)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L409-L433


 - [ ] ID-34
[Math.tryDiv(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L89-L97) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L92-L95)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L89-L97


 - [ ] ID-35
[MessageHashUtils.toTypedDataHash(bytes32,bytes32)](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L90-L98) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L91-L97)

node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L90-L98


 - [ ] ID-36
[MessageHashUtils.toDataWithIntendedValidatorHash(address,bytes32)](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L69-L79) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L73-L78)

node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L69-L79


 - [ ] ID-37
[Math.add512(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L25-L30) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L26-L29)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L25-L30


## pragma
Impact: Informational
Confidence: High
 - [ ] ID-38
2 different versions of Solidity are used:
	- Version constraint ^0.8.20 is used by:
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/Panic.sol#L4)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L4)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/Strings.sol#L4)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L4)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L4)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L4)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L5)
		-[^0.8.20](node_modules/@openzeppelin/contracts/utils/math/SignedMath.sol#L4)
	- Version constraint ^0.8.26 is used by:
		-[^0.8.26](project/crowdFundingCore.sol#L2)
		-[^0.8.26](project/crowdFundingGovernance.sol#L2)
		-[^0.8.26](project/crowdFundingMain.sol#L2)
		-[^0.8.26](project/crowdFundingStorage.sol#L2)
		-[^0.8.26](project/libraries/ApprovalVerifier.sol#L2)

node_modules/@openzeppelin/contracts/utils/Panic.sol#L4


## costly-loop
Impact: Informational
Confidence: Medium
 - [ ] ID-39
[CrowdfundingGovernance.removeApprover(address)](project/crowdFundingGovernance.sol#L93-L102) has costly operations inside a loop:
	- [approvers.pop()](project/crowdFundingGovernance.sol#L97)

project/crowdFundingGovernance.sol#L93-L102


## dead-code
Impact: Informational
Confidence: Medium
 - [ ] ID-40
[ReentrancyGuard._reentrancyGuardEntered()](node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L84-L86) is never used and should be removed

node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L84-L86


## solc-version
Impact: Informational
Confidence: High
 - [ ] ID-41
Version constraint ^0.8.20 contains known severe issues (https://solidity.readthedocs.io/en/latest/bugs.html)
	- VerbatimInvalidDeduplication
	- FullInlinerNonExpressionSplitArgumentEvaluationOrder
	- MissingSideEffectsOnSelectorAccess.
It is used by:
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/Panic.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/Strings.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L5)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/math/SignedMath.sol#L4)

node_modules/@openzeppelin/contracts/utils/Panic.sol#L4


## low-level-calls
Impact: Informational
Confidence: High
 - [ ] ID-42
Low level call in [CrowdfundingCore._safeTransferETH(address,uint256)](project/crowdFundingCore.sol#L351-L354):
	- [(success,None) = to.call{gas: 30000,value: amount}()](project/crowdFundingCore.sol#L352)

project/crowdFundingCore.sol#L351-L354


## too-many-digits
Impact: Informational
Confidence: Medium
 - [ ] ID-43
[Math.log2(uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651) uses literals with too many digits:
	- [r = r | byte(uint256,uint256)(x >> r,0x0000010102020202030303030303030300000000000000000000000000000000)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L649)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651


