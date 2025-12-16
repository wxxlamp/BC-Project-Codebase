// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract CAS is ERC20 {
    constructor(uint256 initialSupply) ERC20("Casino Token", "CAS") {
        _mint(msg.sender, initialSupply);
    }
}

contract DecentralizedCasino is ReentrancyGuard, Pausable, Ownable(msg.sender) {
    CAS public immutable casToken;

    uint256 public constant JACKPOT_FEE = 100;   // 1.00% of income goes to the jackpot
    uint256 public constant HOUSE_EDGE  = 100;   // 1.00% of incone goes to the LP rewards
    uint256 public constant DENOMINATOR = 10000;

    uint256 public jackpot;
    uint256 public totalVolume;
    uint256 public nextBetId;
    uint256 public accumulatedHouseEdge;

    struct PlayerStats {
        uint256 casBalance;
        uint256 totalWagered;
        uint256 totalWon;
        uint256 claimedRewards;
        uint256 lastSnapshotEdge;
    }

    struct BetDetails {
        address player;
        string  game;
        uint256 wager;
        uint256 payout;
        bytes32 randomSeed;
        bool    jackpotWon;
        uint256 betId;
        uint256 timestamp;
    }

    mapping(address => PlayerStats) public playerStats;
    mapping(uint256 => BetDetails) public betHistory;

    event JackpotWon(address indexed winner, uint256 amount);
    event BankrollDeposited(address indexed provider, uint256 amount);
    event BankrollWithdrawn(address indexed provider, uint256 amount);
    event RewardsClaimed(address indexed provider, uint256 amount);

    constructor(address _casToken) payable {
        casToken = CAS(_casToken);
    }

    // deposit CAS tokens
    function depositBankroll(uint256 amount) external whenNotPaused nonReentrant {
        require(amount > 0, "Amount > 0");
        require(casToken.transferFrom(msg.sender, address(this), amount), "Transfer failed");

        PlayerStats storage ps = playerStats[msg.sender];
        if (ps.casBalance == 0) {
            ps.lastSnapshotEdge = accumulatedHouseEdge;
        }
        ps.casBalance += amount;

        emit BankrollDeposited(msg.sender, amount);
    }

    function withdrawBankroll(uint256 amount) external nonReentrant {
        PlayerStats storage ps = playerStats[msg.sender];
        require(ps.casBalance >= amount, "Insufficient");
        // settle unclaimed rewards
        _updateRewards(msg.sender);
        ps.casBalance -= amount;
        require(casToken.transfer(msg.sender, amount), "Transfer failed");
        emit BankrollWithdrawn(msg.sender, amount);
    }

    // claim LP rewards
    function claimRewards() external nonReentrant {
        _updateRewards(msg.sender);
        uint256 reward = playerStats[msg.sender].claimedRewards;
        require(reward > 0, "No rewards");
        playerStats[msg.sender].claimedRewards = 0;
        require(casToken.transfer(msg.sender, reward), "Transfer failed");
        emit RewardsClaimed(msg.sender, reward);
    }

    // calculate LP rewards for internal usage
    function _updateRewards(address account) internal {
        PlayerStats storage ps = playerStats[account];
        if (ps.casBalance == 0) return;

        uint256 totalBankroll = casToken.balanceOf(address(this)) - jackpot;
        if (totalBankroll == 0) return;

        uint256 newEdge = accumulatedHouseEdge;
        uint256 edgeDelta = newEdge - ps.lastSnapshotEdge;

        if (edgeDelta > 0) {
            uint256 reward = (ps.casBalance * edgeDelta) / totalBankroll;
            ps.claimedRewards += reward;
            ps.lastSnapshotEdge = newEdge;
        }
    }

    // query for pending rewards
    function pendingRewards(address account) external view returns (uint256) {
        PlayerStats memory ps = playerStats[account];
        if (ps.casBalance == 0) return 0;

        uint256 totalBankroll = casToken.balanceOf(address(this)) - jackpot;
        if (totalBankroll == 0) return ps.claimedRewards;

        uint256 edgeDelta = accumulatedHouseEdge - ps.lastSnapshotEdge;
        uint256 additional = (ps.casBalance * edgeDelta) / totalBankroll;
        return ps.claimedRewards + additional;
    }

    // game settlement logic
    function _settleBet(uint256 wager, uint256 payout) internal {
        totalVolume += wager;
        // 1% Jackpot
        uint256 jackpotFee = wager * JACKPOT_FEE / DENOMINATOR;
        jackpot += jackpotFee;
        if (payout > wager) {
            // win: 1% profit goes to houseedge
            uint256 profit = payout - wager;
            uint256 houseEdgeFee = profit * HOUSE_EDGE / DENOMINATOR;
            accumulatedHouseEdge += houseEdgeFee;
            uint256 finalPayout = payout - houseEdgeFee;
            require(casToken.transfer(msg.sender, finalPayout), "Payout failed");
            playerStats[msg.sender].totalWon += finalPayout;
        } else {
            // lose
            accumulatedHouseEdge += wager;
        }

        playerStats[msg.sender].totalWagered += wager;
    }

    // play slot machine
    function spinSlotMachine(uint256 wager) external whenNotPaused nonReentrant {
        require(casToken.transferFrom(msg.sender, address(this), wager), "Transfer failed");
        bytes32 seed = keccak256(abi.encodePacked(blockhash(block.number - 1), msg.sender, block.timestamp));
        uint8[3] memory symbols = [
            uint8(uint256(seed) % 6),
            uint8(uint256(seed >> 8) % 6),
            uint8(uint256(seed >> 16) % 6)
        ];
        bool jackpotWon = (symbols[0] == 5 && symbols[1] == 5 && symbols[2] == 5);
        uint256 payout = 0;
        if (jackpotWon && jackpot > 0) {
            payout = wager + jackpot;
            jackpot = 0;
        } else if (symbols[0] == symbols[1] && symbols[1] == symbols[2]) {
            payout = wager * 10;
        }
        _settleBet(wager, payout);
        if (jackpotWon) emit JackpotWon(msg.sender, payout - wager);
    }

    function pause() external onlyOwner { _pause(); }

    function unpause() external onlyOwner { _unpause(); }

    function emergencyWithdrawCAS(uint256 amount) external onlyOwner {
        casToken.transfer(owner(), amount);
    }
}