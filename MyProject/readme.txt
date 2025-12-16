EduCred — Quick Run & Test (readme.txt)

1) Install Foundry
   curl -L https://foundry.paradigm.xyz | bash
   (restart terminal) then run: foundryup

2) Install dependencies (in project root)
   git init
   forge install foundry-rs/forge-std@v1
   forge install openzeppelin/openzeppelin-contracts@v5

3) Ensure remappings (foundry.toml)
   [profile.default]
   src  = "contracts"
   test = "test"
   libs = ["lib"]
   remappings = [
     "forge-std/=lib/forge-std/src/",
     "@openzeppelin/=lib/openzeppelin-contracts/"
   ]

4) Build
   forge build

5) Run tests
   forge test -vv

Optional:
- Single test: forge test --match-test testRedeem_revertsIfTooMuch -vv
- Single file: forge test --match-path test/EduCred.t.sol -vv
- Coverage:    forge coverage

Notes:
- Do NOT compile *.t.sol in Remix (tests use forge-std).


Deployment Page:
https://sepolia.etherscan.io/address/0xba8f45bf0563a69baab9865080e1a60bedf3c1ae#code
