THIS FILE DESCRIBE THE FILE ORGANIZATION



1\. **assets:** diagrams illustrate the architecture of this project

&nbsp;	---3 diagrams which illustrate system architecture, creator operation sequence, donor business logic respectively.

2\. **slither\_test:** static analysis using Slither

&nbsp;	---**output\_after\_fix**

&nbsp;		-----fixed code outputs in md and json format from slither.

&nbsp;		-----slither json report summary parsed by python script

&nbsp;	---**output\_before\_fix**:

&nbsp;		-----original outputs in md and json format from slither

&nbsp;		-----slither json report summary parsed by python script

&nbsp;	---**detectors.txt**: detectors used by slither  --list-detectors

&nbsp;	---**parse\_report.py**: python script to parse the original output report from slither into summary.txt

3\. **src:** contract source code and openzeppelin library downloaded

&nbsp;	---**contracts**: project contract source code

&nbsp;	---**node\_modules**: openzeppelin libraries

4\. **testnet:** interactive tests contract on EtheScan, Sepolia testnet

&nbsp;	---**crowdfundingMain\_flatten.sol**: flattened deployed main contract. It is used for contract verification on EtherScan

&nbsp;	---**result\_summary.md**: generated test summary report

&nbsp;	---**test\_results.md**: raw results from user interaction with EtherScan

5\. **unit\_test:** unit test using js script on Remix

&nbsp;	---**crowdFundingMainUnitTest.js:** unit test script running on Remix

&nbsp;	---**test\_output.txt:** raw output from the terminal when running crowdFundingMainUnitTest.js

6\. **project\_report.pdf:** project report

