// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;


import {ERC20} from"@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {EnumerableSet} from "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {console2} from "forge-std/console2.sol";
/**
 * @title MinimalTorrentManagementSystem
 * @dev Implements ONLY the core requirements:
 *      - Torrent registry
 *      - Leeching / seeding lifecycle
 *      - Reward distribution in ERC20
 *      - Simple reputation
 */
contract TorrentManagementSystem is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;
    using EnumerableSet for EnumerableSet.AddressSet;

    IERC20 public immutable rewardToken;
    uint256 public rewardRatePerSecond;
    uint256 private constant REWARD_UNIT = 1 days;
    uint256 private constant ERROR_WINDOW = 15;

    address public oracle;
    mapping(address => uint256) private _lastSettledNonce;

    struct Torrent {
        string magnetHash;   // Magnet URI pointing to the torrent data
        string title;        // torrent title
        uint256 fileSize;    // Torrent file size for metadata verification
        address publisher;    // Who uploaded / registered this torrent
        bool exists;
    }

    struct SeedingSession {
        uint256 startTime;
        bool active;
    }

    Torrent[] public torrents;

    mapping(uint256 => EnumerableSet.AddressSet) private _seeders;
    mapping(uint256 => EnumerableSet.AddressSet) private _leechers;
    mapping(uint256 => mapping(address => SeedingSession)) private _sessions;
    mapping(uint256 => mapping(address => uint256)) private _joinTimestamps;

    mapping(address => uint256) private _reputation;

    event TorrentPublished(uint256 indexed torrentId, address indexed publisher);
    event JoinedAsLeecher(uint256 indexed torrentId, address indexed user);
    event BecameSeeder(uint256 indexed torrentId, address indexed user);
    event StoppedSeeding(
        uint256 indexed torrentId,
        address indexed user,
        uint256 start,
        uint256 end,
        uint256 reward
    );
    event RewardFunded(address indexed from, uint256 amount);
    event OracleUpdated(address indexed newOracle);
    event SeederProofSettled(uint256 indexed torrentId, address indexed seeder, uint256 nonce, uint256 reward);

    modifier onlyOracle() {
        require(msg.sender == oracle, "Not authorized oracle");
        _;
    }

    constructor(IERC20 _rewardToken, uint256 _rewardRate)Ownable(msg.sender) {
        rewardToken = _rewardToken;
        rewardRatePerSecond = _rewardRate;
    }

    /**
     * @notice Register a torrent on chain.
     */
    function publishTorrent(
        string calldata magnetHash,
        string calldata title,
        uint256 fileSize
    ) external returns (uint256 torrentId) {
        torrents.push(Torrent({
            magnetHash: magnetHash,
            title: title,
            fileSize: fileSize,
            publisher: msg.sender,
            exists: true
        }));

        torrentId = torrents.length - 1;
        _addReputation(msg.sender, 5);
        emit TorrentPublished(torrentId, msg.sender);
    }

    /**
     * @notice Join torrent as leecher.
     */
    function joinAsLeecher(uint256 torrentId) external {
        _requireExists(torrentId);
        require(!_leechers[torrentId].contains(msg.sender), "Already joined as leecher");
        require(!_seeders[torrentId].contains(msg.sender), "Already seeder");
        require(_leechers[torrentId].add(msg.sender), "Leecher add failed");
        _joinTimestamps[torrentId][msg.sender] = block.timestamp;
        emit JoinedAsLeecher(torrentId, msg.sender);
    }

    /**
     * @notice Become seeder (leecher → seeder)
     */
    function becomeSeeder(uint256 torrentId) external {
        _requireExists(torrentId);
        require(_leechers[torrentId].contains(msg.sender), "Must join as leecher first");

        SeedingSession storage s = _sessions[torrentId][msg.sender];
        require(!s.active, "Already seeding");

        s.active = true;
        s.startTime = block.timestamp;

        require(_leechers[torrentId].remove(msg.sender), "Leecher remove failed");
        require(_seeders[torrentId].add(msg.sender), "Seeder add failed");

        _addReputation(msg.sender, 2);

        emit BecameSeeder(torrentId, msg.sender);
    }

    /**
     * @notice Stop seeding & receive reward.
     */
    function stopSeeding(uint256 torrentId) external nonReentrant returns (uint256 reward) {
        _requireExists(torrentId);

        SeedingSession storage s = _sessions[torrentId][msg.sender];
        require(s.active, "Not seeding");

        uint256 start = s.startTime;
        uint256 end = block.timestamp;
        uint256 elapsed = end > start ? end - start : 0;

        // 以1天为单位结算奖励，防止时间戳操控
        uint256 effectiveElapsed = elapsed + ERROR_WINDOW;
        uint256 unitsElapsed = effectiveElapsed / REWARD_UNIT;
        uint256 rewardPerUnit = rewardRatePerSecond * REWARD_UNIT;
        reward = unitsElapsed * rewardPerUnit;
        s.active = false;
        require(_seeders[torrentId].remove(msg.sender), "Seeder remove failed");

        if (reward > 0) {
            rewardToken.safeTransfer(msg.sender, reward);
        }

        _addReputation(msg.sender, unitsElapsed); // 按单位增加声望
        delete _sessions[torrentId][msg.sender];

        emit StoppedSeeding(torrentId, msg.sender, start, end, reward);
    }

    function setOracle(address newOracle) external onlyOwner {
        oracle = newOracle;
        emit OracleUpdated(newOracle);
    }

    function settleSeedingWithProof(
        uint256 torrentId,
        address seeder,
        uint256 startTime,
        uint256 endTime,
        uint256 nonce
    ) external onlyOracle returns (uint256 reward) {
        _requireExists(torrentId);
        
        require(seeder != address(0), "Invalid seeder");
        require(endTime > startTime, "Invalid proof window");
        
        SeedingSession storage s = _sessions[torrentId][seeder];
        require(s.active, "Not seeding");


        require(startTime + ERROR_WINDOW >= s.startTime, "Proof predates session");
        require(endTime <= block.timestamp + ERROR_WINDOW, "Proof from future");
        uint256 lastNonce = _lastSettledNonce[seeder];
        if (!(lastNonce == 0 && nonce == 0)) {
            require(nonce > lastNonce, "Nonce not increasing");
        }
        _lastSettledNonce[seeder] = nonce;

        uint256 elapsed = endTime - startTime;
        uint256 effectiveElapsed = elapsed + ERROR_WINDOW;
        uint256 unitsElapsed = effectiveElapsed / REWARD_UNIT;
        uint256 rewardPerUnit = rewardRatePerSecond * REWARD_UNIT;
        reward = unitsElapsed * rewardPerUnit;

        s.active = false;
        delete _sessions[torrentId][seeder];
        require(_seeders[torrentId].remove(seeder), "Seeder remove failed");

        if (reward > 0) {
            rewardToken.safeTransfer(seeder, reward);
        }

        _addReputation(seeder, unitsElapsed);

        emit StoppedSeeding(torrentId, seeder, startTime, endTime, reward);
        emit SeederProofSettled(torrentId, seeder, nonce, reward);
    }

    /**
     * @notice Admin deposits reward tokens.
     */
    function fundRewards(uint256 amount) external {
        rewardToken.safeTransferFrom(msg.sender, address(this), amount);
        emit RewardFunded(msg.sender, amount);
    }

    /**
     * @notice Admin adjusts the reward rate.
     */
    function setRewardRate(uint256 newRate) external onlyOwner {
        rewardRatePerSecond = newRate;
    }

    /**
     * @notice Read user reputation.
     */
    function getUserReputation(address user) external view returns (uint256) {
        return _reputation[user];
    }

    function getTorrentInfo(uint256 torrentId)
        external
        view
        returns (
            string memory magnetHash,
            string memory title,
            uint256 fileSize,
            address publisher,
            uint256 seeders,
            uint256 leechers
        )
    {
        _requireExists(torrentId);
        Torrent storage t = torrents[torrentId];
        magnetHash = t.magnetHash;
        title = t.title;
        fileSize = t.fileSize;
        publisher = t.publisher;
        seeders = _seeders[torrentId].length();
        leechers = _leechers[torrentId].length();
    }

    function getSeeders(uint256 torrentId) external view returns (address[] memory) {
        _requireExists(torrentId);
        return _seeders[torrentId].values();
    }

    function getLeechers(uint256 torrentId) external view returns (address[] memory) {
        _requireExists(torrentId);
        return _leechers[torrentId].values();
    }

    function isSeeder(uint256 torrentId, address account) external view returns (bool) {
        _requireExists(torrentId);
        return _seeders[torrentId].contains(account);
    }

    function lastSettledNonce(address seeder) external view returns (uint256) {
        return _lastSettledNonce[seeder];
    }

    function getCurrentSeedingSession(address user, uint256 torrentId)
        external
        view
        returns (uint256 startTime, bool active)
    {
        _requireExists(torrentId);
        SeedingSession storage s = _sessions[torrentId][user];
        startTime = s.startTime;
        active = s.active;
    }

    // ----------------------------
    // Internal helpers
    // ----------------------------
    function _addReputation(address u, uint256 amount) internal {
        _reputation[u] += amount;
    }


    function _deductReputation(address u, uint256 amount) internal {
        uint256 current = _reputation[u];
        if (amount >= current) {
            _reputation[u] = 0;
        } else {
            _reputation[u] = current - amount;
        }
    }

    function _requireExists(uint256 torrentId) internal view {
        require(torrentId < torrents.length && torrents[torrentId].exists, "Invalid torrent");
    }
}
