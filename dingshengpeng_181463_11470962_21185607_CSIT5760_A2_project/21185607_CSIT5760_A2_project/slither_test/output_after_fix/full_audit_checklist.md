**THIS CHECKLIST IS NOT COMPLETE**. Use `--show-ignored-findings` to show all the results.
Summary
 - [incorrect-exp](#incorrect-exp) (1 results) (High)
 - [divide-before-multiply](#divide-before-multiply) (9 results) (Medium)
 - [incorrect-equality](#incorrect-equality) (1 results) (Medium)
 - [timestamp](#timestamp) (6 results) (Low)
 - [assembly](#assembly) (19 results) (Informational)
 - [costly-loop](#costly-loop) (1 results) (Informational)
 - [dead-code](#dead-code) (1 results) (Informational)
 - [solc-version](#solc-version) (1 results) (Informational)
 - [low-level-calls](#low-level-calls) (4 results) (Informational)
 - [too-many-digits](#too-many-digits) (1 results) (Informational)
## incorrect-exp
Impact: High
Confidence: Medium
 - [ ] ID-0
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) has bitwise-xor operator ^ instead of the exponentiation operator **: 
	 - [inverse = (3 * denominator) ^ 2](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L257)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


## divide-before-multiply
Impact: Medium
Confidence: Medium
 - [ ] ID-1
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L265)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-2
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L261)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-3
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L264)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-4
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L266)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-5
[Math.invMod(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L315-L361) performs a multiplication on the result of a division:
	- [quotient = gcd / remainder](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L337)
	- [(gcd,remainder) = (remainder,gcd - remainder * quotient)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L339-L346)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L315-L361


 - [ ] ID-6
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L262)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-7
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse = (3 * denominator) ^ 2](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L257)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-8
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [denominator = denominator / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L242)
	- [inverse *= 2 - denominator * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L263)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-9
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) performs a multiplication on the result of a division:
	- [low = low / twos](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L245)
	- [result = low * inverse](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L272)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


## incorrect-equality
Impact: Medium
Confidence: High
 - [ ] ID-10
[CrowdfundingCore.projectActive(uint256)](contracts/crowdFundingCore.sol#L33-L37) uses a dangerous strict equality:
	- [require(bool,string)(projects[projectId].status == ProjectStatus.Active,project not active)](contracts/crowdFundingCore.sol#L34)

contracts/crowdFundingCore.sol#L33-L37


## timestamp
Impact: Low
Confidence: Medium
 - [ ] ID-11
[CrowdfundingCore.withdrawWithApproval(uint256,uint96,bytes32,bytes[])](contracts/crowdFundingCore.sol#L205-L260) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.amountRaised >= amount,Insufficient funds)](contracts/crowdFundingCore.sol#L209)

contracts/crowdFundingCore.sol#L205-L260


 - [ ] ID-12
[CrowdfundingGovernance.markProjectFailed(uint256)](contracts/crowdFundingGovernance.sol#L38-L64) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.status == ProjectStatus.Active,project not active)](contracts/crowdFundingGovernance.sol#L40)
	- [require(bool,string)(block.timestamp > project.deadline,deadline not passed)](contracts/crowdFundingGovernance.sol#L41)
	- [require(bool,string)(project.amountRaised < project.fundingGoal,funding goal reached)](contracts/crowdFundingGovernance.sol#L43)

contracts/crowdFundingGovernance.sol#L38-L64


 - [ ] ID-13
[CrowdfundingCore.donate(uint256)](contracts/crowdFundingCore.sol#L142-L166) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp <= projects[projectId].deadline,deadline passed)](contracts/crowdFundingCore.sol#L146)

contracts/crowdFundingCore.sol#L142-L166


 - [ ] ID-14
[CrowdfundingCore.directPayment(uint256,address,uint96)](contracts/crowdFundingCore.sol#L262-L293) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.amountRaised >= amount,insufficient funds)](contracts/crowdFundingCore.sol#L270)

contracts/crowdFundingCore.sol#L262-L293


 - [ ] ID-15
[CrowdfundingCore.anonymousDonate(uint256)](contracts/crowdFundingCore.sol#L174-L195) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(projects[projectId].allowAnonymous,anonymous donation not allowed)](contracts/crowdFundingCore.sol#L178)
	- [require(bool,string)(block.timestamp <= projects[projectId].deadline,deadline passed)](contracts/crowdFundingCore.sol#L180)

contracts/crowdFundingCore.sol#L174-L195


 - [ ] ID-16
[CrowdfundingCore.finalizeProject(uint256)](contracts/crowdFundingCore.sol#L107-L133) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(project.status == ProjectStatus.Active,project not active)](contracts/crowdFundingCore.sol#L110)
	- [require(bool,string)(project.amountRaised >= project.fundingGoal,goal not met)](contracts/crowdFundingCore.sol#L112)
	- [require(bool,string)(block.timestamp >= project.deadline,deadline not passed)](contracts/crowdFundingCore.sol#L113)

contracts/crowdFundingCore.sol#L107-L133


## assembly
Impact: Informational
Confidence: High
 - [ ] ID-17
[SafeCast.toUint(bool)](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L1157-L1161) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L1158-L1160)

node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L1157-L1161


 - [ ] ID-18
[Strings.escapeJSON(string)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L446-L476) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L470-L473)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L446-L476


 - [ ] ID-19
[Math.tryModExp(bytes,bytes,bytes)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L449-L471) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L461-L470)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L449-L471


 - [ ] ID-20
[Math.mulDiv(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L227-L234)
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L240-L249)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L204-L275


 - [ ] ID-21
[Panic.panic(uint256)](node_modules/@openzeppelin/contracts/utils/Panic.sol#L50-L56) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Panic.sol#L51-L55)

node_modules/@openzeppelin/contracts/utils/Panic.sol#L50-L56


 - [ ] ID-22
[Strings.toChecksumHexString(address)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L111-L129) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L116-L118)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L111-L129


 - [ ] ID-23
[Strings.toString(uint256)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L45-L63) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L50-L52)
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L55-L57)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L45-L63


 - [ ] ID-24
[Math.mul512(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L37-L46) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L41-L45)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L37-L46


 - [ ] ID-25
[MessageHashUtils.toEthSignedMessageHash(bytes32)](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L30-L36) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L31-L35)

node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L30-L36


 - [ ] ID-26
[Strings._unsafeReadBytesOffset(bytes,uint256)](node_modules/@openzeppelin/contracts/utils/Strings.sol#L484-L489) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/Strings.sol#L486-L488)

node_modules/@openzeppelin/contracts/utils/Strings.sol#L484-L489


 - [ ] ID-27
[ECDSA.tryRecover(bytes32,bytes)](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L56-L75) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L66-L70)

node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L56-L75


 - [ ] ID-28
[Math.log2(uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L648-L650)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651


 - [ ] ID-29
[Math.tryMul(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L73-L84) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L76-L80)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L73-L84


 - [ ] ID-30
[Math.tryMod(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L102-L110) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L105-L108)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L102-L110


 - [ ] ID-31
[Math.tryModExp(uint256,uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L409-L433) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L411-L432)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L409-L433


 - [ ] ID-32
[Math.tryDiv(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L89-L97) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L92-L95)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L89-L97


 - [ ] ID-33
[MessageHashUtils.toTypedDataHash(bytes32,bytes32)](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L90-L98) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L91-L97)

node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L90-L98


 - [ ] ID-34
[MessageHashUtils.toDataWithIntendedValidatorHash(address,bytes32)](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L69-L79) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L73-L78)

node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L69-L79


 - [ ] ID-35
[Math.add512(uint256,uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L25-L30) uses assembly
	- [INLINE ASM](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L26-L29)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L25-L30


## costly-loop
Impact: Informational
Confidence: Medium
 - [ ] ID-36
[CrowdfundingGovernance.removeApprover(address)](contracts/crowdFundingGovernance.sol#L96-L105) has costly operations inside a loop:
	- [approvers.pop()](contracts/crowdFundingGovernance.sol#L100)

contracts/crowdFundingGovernance.sol#L96-L105


## dead-code
Impact: Informational
Confidence: Medium
 - [ ] ID-37
[ReentrancyGuard._reentrancyGuardEntered()](node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L84-L86) is never used and should be removed

node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L84-L86


## solc-version
Impact: Informational
Confidence: High
 - [ ] ID-38
Version constraint ^0.8.20 contains known severe issues (https://solidity.readthedocs.io/en/latest/bugs.html)
	- VerbatimInvalidDeduplication
	- FullInlinerNonExpressionSplitArgumentEvaluationOrder
	- MissingSideEffectsOnSelectorAccess.
It is used by:
	- [^0.8.20](contracts/crowdFundingCore.sol#L2)
	- [^0.8.20](contracts/crowdFundingGovernance.sol#L2)
	- [^0.8.20](contracts/crowdFundingMain.sol#L2)
	- [^0.8.20](contracts/crowdFundingStorage.sol#L2)
	- [^0.8.20](contracts/libraries/ApprovalVerifier.sol#L2)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/Panic.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/ReentrancyGuard.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/Strings.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/cryptography/ECDSA.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L4)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/math/SafeCast.sol#L5)
	- [^0.8.20](node_modules/@openzeppelin/contracts/utils/math/SignedMath.sol#L4)

contracts/crowdFundingCore.sol#L2


## low-level-calls
Impact: Informational
Confidence: High
 - [ ] ID-39
Low level call in [CrowdfundingCore.finalizeProject(uint256)](contracts/crowdFundingCore.sol#L107-L133):
	- [(success,None) = address(project.creator).call{value: netAmount}()](contracts/crowdFundingCore.sol#L124)
	- [(success,None) = address(treasury).call{value: fee}()](contracts/crowdFundingCore.sol#L127)

contracts/crowdFundingCore.sol#L107-L133


 - [ ] ID-40
Low level call in [CrowdfundingGovernance.markProjectFailed(uint256)](contracts/crowdFundingGovernance.sol#L38-L64):
	- [(success,None) = address(project.creator).call{value: netAmount}()](contracts/crowdFundingGovernance.sol#L56)
	- [(success,None) = address(treasury).call{value: fee}()](contracts/crowdFundingGovernance.sol#L60)

contracts/crowdFundingGovernance.sol#L38-L64


 - [ ] ID-41
Low level call in [CrowdfundingCore.withdrawWithApproval(uint256,uint96,bytes32,bytes[])](contracts/crowdFundingCore.sol#L205-L260):
	- [(success,None) = address(project.creator).call{value: netAmount}()](contracts/crowdFundingCore.sol#L252)
	- [(success,None) = address(treasury).call{value: fee}()](contracts/crowdFundingCore.sol#L255)

contracts/crowdFundingCore.sol#L205-L260


 - [ ] ID-42
Low level call in [CrowdfundingCore.directPayment(uint256,address,uint96)](contracts/crowdFundingCore.sol#L262-L293):
	- [(success,None) = institution.call{value: netAmount}()](contracts/crowdFundingCore.sol#L285)
	- [(success,None) = address(treasury).call{value: fee}()](contracts/crowdFundingCore.sol#L288)

contracts/crowdFundingCore.sol#L262-L293


## too-many-digits
Impact: Informational
Confidence: Medium
 - [ ] ID-43
[Math.log2(uint256)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651) uses literals with too many digits:
	- [r = r | byte(uint256,uint256)(x >> r,0x0000010102020202030303030303030300000000000000000000000000000000)](node_modules/@openzeppelin/contracts/utils/math/Math.sol#L649)

node_modules/@openzeppelin/contracts/utils/math/Math.sol#L612-L651


