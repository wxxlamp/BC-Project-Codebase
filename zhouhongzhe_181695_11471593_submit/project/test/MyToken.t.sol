// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/MyToken.sol";
import "../src/TorrentRewardToken.sol";
import "../src/SeederOracle.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "forge-std/console.sol";
contract TMSTest is Test {
    TorrentManagementSystem tms;
    TorrentRewardToken rewardToken;
    SeederOracle oracle;

    address owner = address(0xA1);
    address user1 = address(0xB1);
    address user2 = address(0xB2);
    address user3 = address(0xB3);
    uint256 private trackerPk;
    address private tracker;

    uint256 constant rewardRate = 10; // 10 tokens per second

    function setUp() public {
        trackerPk = 0xBEEF;
        tracker = vm.addr(trackerPk);

        vm.startPrank(owner);
        rewardToken = new TorrentRewardToken(1_000_000 ether);
        tms = new TorrentManagementSystem(IERC20(address(rewardToken)), rewardRate);

        oracle = new SeederOracle(owner, address(tms), new address[](0));
        tms.setOracle(address(oracle));
        oracle.setAuthorizedSigner(tracker, true);

        rewardToken.approve(address(tms), 100_000 ether);
        tms.fundRewards(100_000 ether);
        vm.stopPrank();
    }

    function _publishTorrent(
        address publisher,
        string memory magnet,
        string memory title,
        uint256 size
    ) internal returns (uint256 torrentId) {
        vm.prank(publisher);
        torrentId = tms.publishTorrent(magnet, title, size);
    }

    function _joinAsLeecher(address leecher, uint256 torrentId) internal {
        vm.prank(leecher);
        tms.joinAsLeecher(torrentId);
    }

    function _becomeSeeder(address seeder, uint256 torrentId) internal {
        vm.prank(seeder);
        tms.becomeSeeder(torrentId);
    }

    function _activeSession(address seeder, uint256 torrentId) internal returns (uint256 start) {
        _joinAsLeecher(seeder, torrentId);
        start = block.timestamp;
        _becomeSeeder(seeder, torrentId);
    }

    function testPublishTorrentStoresMetadata() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?xt=123", "My Movie", 12345);

        (
            string memory hash,
            string memory title,
            uint256 fileSize,
            address publisher,
            uint256 seeders,
            uint256 leechers
        ) = tms.getTorrentInfo(torrentId);

        assertEq(hash, "magnet:?xt=123");
        assertEq(title, "My Movie");
        assertEq(fileSize, 12345);
        assertEq(publisher, user1);
        assertEq(seeders, 0);
        assertEq(leechers, 0);

        uint256 rep = tms.getUserReputation(user1);
        assertEq(rep, 5);
    }

    function testGetTorrentInfoInvalidIdReverts() public {
        vm.expectRevert("Invalid torrent");
        tms.getTorrentInfo(999);
    }

    function testJoinAsLeecherAddsUser() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _joinAsLeecher(user2, torrentId);

        address[] memory leechers = tms.getLeechers(torrentId);
        assertEq(leechers.length, 1);
        assertEq(leechers[0], user2);
    }

    function testJoinAsLeecherInvalidTorrentReverts() public {
        vm.expectRevert("Invalid torrent");
        vm.prank(user1);
        tms.joinAsLeecher(0);
    }

    function testJoinAsLeecherRevertsWhenAlreadyJoined() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _joinAsLeecher(user2, torrentId);

        vm.expectRevert("Already joined as leecher");
        _joinAsLeecher(user2, torrentId);
    }

    function testJoinAsLeecherRevertsWhenAlreadySeeder() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _activeSession(user2, torrentId);

        vm.expectRevert("Already seeder");
        _joinAsLeecher(user2, torrentId);
    }

    function testBecomeSeederPromotesUserAndGivesReputation() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _joinAsLeecher(user2, torrentId);
        _becomeSeeder(user2, torrentId);

        address[] memory seeders = tms.getSeeders(torrentId);
        assertEq(seeders.length, 1);
        assertEq(seeders[0], user2);
        assertEq(tms.getUserReputation(user2), 2);
    }

    function testBecomeSeederRequiresLeecher() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        vm.expectRevert("Must join as leecher first");
        _becomeSeeder(user2, torrentId);
    }

    function testBecomeSeederRevertsWhenAlreadySeeding() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _activeSession(user2, torrentId);

        vm.prank(user2);
        vm.expectRevert("Must join as leecher first");
        tms.becomeSeeder(torrentId);
    }

    function testGetCurrentSeedingSessionLifecycle() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        uint256 start = _activeSession(user2, torrentId);

        (uint256 recordedStart, bool active) = tms.getCurrentSeedingSession(user2, torrentId);
        assertEq(recordedStart, start);
        assertTrue(active);

        vm.warp(block.timestamp + 2 days);
        vm.prank(user2);
        tms.stopSeeding(torrentId);

        (recordedStart, active) = tms.getCurrentSeedingSession(user2, torrentId);
        assertEq(recordedStart, 0);
        assertFalse(active);
    }

    function testStopSeedingPaysFullUnit() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _activeSession(user2, torrentId);

        vm.warp(block.timestamp + 1 days);

        uint256 balanceBefore = rewardToken.balanceOf(user2);
        vm.prank(user2);
        uint256 reward = tms.stopSeeding(torrentId);
        uint256 balanceAfter = rewardToken.balanceOf(user2);

        uint256 expected = rewardRate * 1 days;
        assertEq(reward, expected);
        assertEq(balanceAfter - balanceBefore, expected);
        assertEq(tms.getUserReputation(user2), 2 + 1);
    }

    function testStopSeedingRewardsZeroWhenBelowUnit() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _activeSession(user2, torrentId);

        vm.warp(block.timestamp + 1 hours);

        uint256 balanceBefore = rewardToken.balanceOf(user2);
        vm.prank(user2);
        uint256 reward = tms.stopSeeding(torrentId);
        assertEq(reward, 0);
        assertEq(rewardToken.balanceOf(user2), balanceBefore);
    }

    function testStopSeedingRevertsIfNotActive() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        vm.prank(user2);
        vm.expectRevert("Not seeding");
        tms.stopSeeding(torrentId);
    }

    function testFundRewardsTransfersTokens() public {
        vm.startPrank(owner);
        rewardToken.approve(address(tms), 500 ether);
        uint256 balanceBefore = rewardToken.balanceOf(address(tms));
        tms.fundRewards(500 ether);
        vm.stopPrank();

        assertEq(rewardToken.balanceOf(address(tms)) - balanceBefore, 500 ether);
    }

    function testSetRewardRateUpdatesValue() public {
        vm.prank(owner);
        tms.setRewardRate(25);
        assertEq(tms.rewardRatePerSecond(), 25);
    }

    function testSetRewardRateOnlyOwner() public {
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user1));
        tms.setRewardRate(30);
    }

    function testSetOracleOnlyOwner() public {
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user1));
        tms.setOracle(address(0xBEEF));

        vm.prank(owner);
        vm.expectEmit(true, false, false, true);
        emit TorrentManagementSystem.OracleUpdated(address(0xBEEF));
        tms.setOracle(address(0xBEEF));
        assertEq(tms.oracle(), address(0xBEEF));

        vm.prank(owner);
        tms.setOracle(address(oracle));
    }

    function testSettleSeedingWithProofRequiresOracleCaller() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        uint256 start = _activeSession(user2, torrentId);
        vm.warp(block.timestamp + 1 days);

        vm.prank(user2);
        vm.expectRevert("Not authorized oracle");
        tms.settleSeedingWithProof(torrentId, user2, start, block.timestamp, 0);
    }

    function _prepareOracleSettlement()
        internal
        returns (uint256 torrentId, uint256 startTime, uint256 endTime)
    {
        torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        startTime = _activeSession(user2, torrentId);
        vm.warp(block.timestamp + 2 days);
        endTime = block.timestamp;
    }

    function testSettleSeedingWithProofRevertsInvalidSeeder() public {
        (uint256 torrentId,, uint256 endTime) = _prepareOracleSettlement();
        vm.prank(address(oracle));
        vm.expectRevert("Invalid seeder");
        tms.settleSeedingWithProof(torrentId, address(0), endTime - 1 days, endTime, 0);
    }

    function testSettleSeedingWithProofRevertsInvalidWindow() public {
        (uint256 torrentId, uint256 startTime,) = _prepareOracleSettlement();
        vm.prank(address(oracle));
        vm.expectRevert("Invalid proof window");
        tms.settleSeedingWithProof(torrentId, user2, startTime, startTime, 0);
    }

    function testSettleSeedingWithProofRevertsNotSeeding() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        vm.prank(address(oracle));
        vm.expectRevert("Not seeding");
        tms.settleSeedingWithProof(torrentId, user2, block.timestamp, block.timestamp + 1 days, 0);
    }

    function testSettleSeedingWithProofRevertsPredatesSession() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        vm.warp(block.timestamp + 2 days);//prevent underflow

       uint256 start = _activeSession(user2, torrentId);
        vm.prank(address(oracle));
        
        vm.expectRevert("Proof predates session");
        tms.settleSeedingWithProof(torrentId, user2, start - 1 days, start, 0);
    }

    function testSettleSeedingWithProofRevertsFutureWindow() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _activeSession(user2, torrentId);
        uint256 start = block.timestamp;
        uint256 end = block.timestamp + 1 days + 16;

        vm.prank(address(oracle));
        vm.expectRevert("Proof from future");
        tms.settleSeedingWithProof(torrentId, user2, start, end, 0);
    }

    function testSettleSeedingWithProofRevertsNonceNotIncreasing() public {
        (uint256 torrentId, uint256 startTime, uint256 endTime) = _prepareOracleSettlement();

        vm.prank(address(oracle));
        tms.settleSeedingWithProof(torrentId, user2, startTime, endTime, 1);

        _joinAsLeecher(user2, torrentId);
        _becomeSeeder(user2, torrentId);
        vm.warp(block.timestamp + 1 days);

        vm.prank(address(oracle));
        vm.expectRevert("Nonce not increasing");
        tms.settleSeedingWithProof(torrentId, user2, block.timestamp - 1 days, block.timestamp, 1);
    }

    function testSettleSeedingWithProofUpdatesNonceAndReputation() public {
        (uint256 torrentId, uint256 startTime, uint256 endTime) = _prepareOracleSettlement();

        uint256 reputationBefore = tms.getUserReputation(user2);

        vm.prank(address(oracle));
        uint256 reward = tms.settleSeedingWithProof(torrentId, user2, startTime, endTime, 5);

        assertGt(reward, 0);
        assertEq(tms.lastSettledNonce(user2), 5);
        assertGt(tms.getUserReputation(user2), reputationBefore);
        assertFalse(tms.isSeeder(torrentId, user2));
    }

    function testLastSettledNonceView() public {
        (uint256 torrentId, uint256 startTime, uint256 endTime) = _prepareOracleSettlement();
        vm.prank(address(oracle));
        tms.settleSeedingWithProof(torrentId, user2, startTime, endTime, 7);
        assertEq(tms.lastSettledNonce(user2), 7);
    }

    function testGetSeedersLeechersAndIsSeeder() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?", "Video", 1000);
        _joinAsLeecher(user2, torrentId);
        _joinAsLeecher(user3, torrentId);
        _becomeSeeder(user2, torrentId);

        address[] memory seeders = tms.getSeeders(torrentId);
        address[] memory leechers = tms.getLeechers(torrentId);

        assertEq(seeders.length, 1);
        assertEq(seeders[0], user2);
        assertEq(leechers.length, 1);
        assertEq(leechers[0], user3);
        assertTrue(tms.isSeeder(torrentId, user2));
        assertFalse(tms.isSeeder(torrentId, user3));
    }

    function testSubmitSeedingProofRewardsFromOracle() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?xt=123", "Video", 1000);
        _joinAsLeecher(user2, torrentId);
        _becomeSeeder(user2, torrentId);

        uint256 startTime = block.timestamp;
        vm.warp(startTime + 1 days);
        uint256 endTime = block.timestamp;

        uint256 expectedReward = rewardRate * 1 days;

        uint256 nonce = oracle.nextNonce(user2);
        bytes32 digest = oracle.hashProof(torrentId, user2, startTime, endTime, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(trackerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        uint256 balanceBefore = rewardToken.balanceOf(user2);

        vm.prank(user2);
        uint256 reward = oracle.submitSeedingProof(torrentId, user2, startTime, endTime, nonce, signature);

        uint256 balanceAfter = rewardToken.balanceOf(user2);
        assertEq(reward, expectedReward);
        assertEq(balanceAfter - balanceBefore, expectedReward);
        assertEq(tms.getUserReputation(user2), 2 + 1);
        assertEq(oracle.nextNonce(user2), nonce + 1);

        SeederOracle.ProofRecord memory record = oracle.getProofRecord(digest);
        assertEq(record.reward, expectedReward);
        assertEq(record.seeder, user2);
        assertEq(record.signer, tracker);
    }

    function testSeederAndLeecherCountsView() public {
        uint256 torrentId = _publishTorrent(user1, "magnet:?xt=123", "Video", 1000);
        _joinAsLeecher(user2, torrentId);
        _joinAsLeecher(user3, torrentId);
        _becomeSeeder(user2, torrentId);

        (
            ,
            ,
            ,
            ,
            uint256 seedersCount,
            uint256 leechersCount
        ) = tms.getTorrentInfo(torrentId);

        assertEq(seedersCount, 1);
        assertEq(leechersCount, 1);
    }
}