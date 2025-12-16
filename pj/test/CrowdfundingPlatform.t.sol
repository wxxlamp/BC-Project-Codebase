// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/CrowdfundingPlatform.sol";
import "../src/CRPToken.sol";

contract FailingCRPToken is CRPToken {
    bool public failTransferFrom;
    bool public failTransfer;

    constructor(address initialOwner) CRPToken(initialOwner) {}

    function setFailTransferFrom(bool v) external {
        failTransferFrom = v;
    }

    function setFailTransfer(bool v) external {
        failTransfer = v;
    }

    function transferFrom(
        address from,
        address to,
        uint256 amount
    ) public override returns (bool) {
        if (failTransferFrom) {
            return false;
        }
        return super.transferFrom(from, to, amount);
    }

    function transfer(address to, uint256 amount) public override returns (bool) {
        if (failTransfer) {
            return false;
        }
        return super.transfer(to, amount);
    }
}


contract CrowdfundingPlatformTest is Test {
    // 合约实例
    CrowdfundingPlatform public platform;
    CRPToken public token;

    // 参与者地址
    address owner    = address(this);        // CrowdfundingPlatform 的 owner = 部署者（本测试合约）
    address creator  = address(0x111);
    address backer1  = address(0x222);
    address backer2  = address(0x333);
    address attacker = address(0x999);

    uint256 constant PRICE = 1e15; // 只是随便选个价格：0.001 ETH / CRP

    // 重新声明事件用于 expectEmit
    event CRPBought(address indexed buyer, uint256 amountCRP, uint256 pricePerCRP);
    event CampaignCreated(
        uint256 indexed campaignId,
        address indexed owner,
        uint256 goalAmount,
        uint256 deadline,
        string description
    );
    event Contributed(uint256 indexed campaignId, address indexed backer, uint256 amountCRP);
    event FundsWithdrawn(uint256 indexed campaignId, address indexed owner, uint256 amountCRP);
    event RefundClaimed(uint256 indexed campaignId, address indexed backer, uint256 amountCRP);

    // ============================================================
    //                         SETUP
    // ============================================================

    function setUp() public {
        // 部署 Token 和 平台
        token = new CRPToken(owner);
        platform = new CrowdfundingPlatform(PRICE, address(token));

        // 设置平台为唯一 minter
        token.setMinter(address(platform));

        // owner 授权 creator 为 campaign creator
        platform.grantCreator(creator);

        // 给几个地址充点 ETH
        vm.deal(creator, 100 ether);
        vm.deal(backer1, 100 ether);
        vm.deal(backer2, 100 ether);

        // 让时间从一个非 0 的时间开始（方便看）
        vm.warp(1000);
    }

    // 小工具：创建一个默认众筹项目
    function _createDefaultCampaign(uint256 goal, uint256 duration) internal returns (uint256) {
        uint256 deadline = block.timestamp + duration;
        vm.prank(creator);
        uint256 id = platform.createCampaign(goal, deadline, "Test campaign");
        return id;
    }

    // 小工具：给某个地址直接铸造 CRP（通过平台这个 minter）
    function _mintCrpTo(address to, uint256 amount) internal {
        vm.prank(address(platform));
        token.mint(to, amount);
    }

    // ============================================================
    //                ✅ CONSTRUCTOR TESTS
    // ============================================================

    function testConstructorStoresParams() public view {
        assertEq(address(platform.crpToken()), address(token));
        assertEq(platform.pricePerCRP(), PRICE);
    }

    function testConstructorRevertsOnInvalidPrice() public {
        vm.expectRevert("Crowdfunding: invalid price");
        new CrowdfundingPlatform(0, address(token));
    }

    function testConstructorRevertsOnInvalidTokenAddress() public {
        vm.expectRevert("Crowdfunding: invalid token");
        new CrowdfundingPlatform(PRICE, address(0));
    }

    // ============================================================
    //                ✅ buyCRP TESTS
    // ============================================================

    function testBuyCRPSuccess() public {
        uint256 amount = 10;
        uint256 cost = amount * PRICE;

        vm.prank(backer1);
        vm.expectEmit(true, false, false, false, address(platform));
        emit CRPBought(backer1, amount, PRICE);

        platform.buyCRP{value: cost}(amount);

        assertEq(token.balanceOf(backer1), amount);
        assertEq(token.totalSupply(), amount);
    }

    function testBuyCRPRevertInvalidAmount() public {
        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: invalid amount");
        platform.buyCRP{value: 0}(0);
    }

    function testBuyCRPRevertIncorrectEth() public {
        uint256 amount = 5;
        uint256 cost = amount * PRICE;

        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: incorrect ETH sent");
        platform.buyCRP{value: cost - 1}(amount);
    }

    // ============================================================
    //                ✅ createCampaign TESTS
    // ============================================================

    function testCreateCampaignSuccess() public {
        uint256 goal = 1000;
        uint256 deadline = block.timestamp + 7 days;

        vm.prank(creator);
        vm.expectEmit(true, true, false, true, address(platform));
        emit CampaignCreated(0, creator, goal, deadline, "My campaign");

        uint256 id = platform.createCampaign(goal, deadline, "My campaign");
        assertEq(id, 0);

        (address owner_, uint256 goal_, uint256 totalRaised_, uint256 deadline_, bool withdrawn_) =
            platform.getCampaign(id);

        assertEq(owner_, creator);
        assertEq(goal_, goal);
        assertEq(totalRaised_, 0);
        assertEq(deadline_, deadline);
        assertFalse(withdrawn_);
    }

    function testCreateCampaignRevertNonCreator() public {
        uint256 goal = 1000;
        uint256 deadline = block.timestamp + 1 days;

        vm.prank(attacker);
        vm.expectRevert("AccessManaged: caller is not a creator");
        platform.createCampaign(goal, deadline, "Hack");
    }

    function testCreateCampaignRevertInvalidGoal() public {
        uint256 deadline = block.timestamp + 1 days;

        vm.prank(creator);
        vm.expectRevert("Crowdfunding: invalid goal");
        platform.createCampaign(0, deadline, "No goal");
    }

    function testCreateCampaignRevertInvalidDeadline() public {
        uint256 goal = 1000;

        vm.prank(creator);
        vm.expectRevert("Crowdfunding: invalid deadline");
        platform.createCampaign(goal, block.timestamp, "Past / now");
    }

    // ============================================================
    //                ✅ contribute TESTS
    // ============================================================

    function testContributeSuccess() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        // 给 backer1 铸造 CRP 并授权
        _mintCrpTo(backer1, 500);
        vm.prank(backer1);
        token.approve(address(platform), 500);

        vm.prank(backer1);
        vm.expectEmit(true, true, false, false, address(platform));
        emit Contributed(campaignId, backer1, 500);

        platform.contribute(campaignId, 500);

        // totalRaised & contributions
        (, , uint256 totalRaised, , ) = platform.getCampaign(campaignId);
        assertEq(totalRaised, 500);
        assertEq(platform.getContribution(campaignId, backer1), 500);
    }

    function testContributeRevertInvalidId() public {
        // 没有任何 campaign，id 0 即无效
        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: invalid ID");
        platform.contribute(0, 100);
    }

    function testContributeRevertInvalidAmount() public {
        uint256 campaignId = _createDefaultCampaign(1000, 7 days);

        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: invalid amount");
        platform.contribute(campaignId, 0);
    }

    function testContributeRevertAfterDeadline() public {
        uint256 campaignId = _createDefaultCampaign(1000, 1 days);

        // 超过 deadline
        vm.warp(block.timestamp + 2 days);

        _mintCrpTo(backer1, 100);
        vm.prank(backer1);
        token.approve(address(platform), 100);

        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: ended");
        platform.contribute(campaignId, 100);
    }

    // ============================================================
    //                ✅ withdrawFunds TESTS
    // ============================================================

    function testWithdrawFundsSuccess() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        // backer1 贡献 >= goal
        _mintCrpTo(backer1, goal);
        vm.prank(backer1);
        token.approve(address(platform), goal);

        vm.prank(backer1);
        platform.contribute(campaignId, goal);

        // 到期
        vm.warp(block.timestamp + 8 days);

        vm.prank(creator);
        vm.expectEmit(true, true, false, false, address(platform));
        emit FundsWithdrawn(campaignId, creator, goal);

        platform.withdrawFunds(campaignId);

        // 创作者拿到 CRP，标志位更新
        assertEq(token.balanceOf(creator), goal);
        (, , , , bool withdrawn) = platform.getCampaign(campaignId);
        assertTrue(withdrawn);
    }

    function testWithdrawFundsRevertInvalidId() public {
        vm.prank(creator);
        vm.expectRevert("Crowdfunding: invalid ID");
        platform.withdrawFunds(0);
    }

    function testWithdrawFundsRevertNotOwner() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 1 days);

        // 在截止时间前完成筹款
        _mintCrpTo(backer1, goal);
        vm.prank(backer1);
        token.approve(address(platform), goal);
        vm.prank(backer1);
        platform.contribute(campaignId, goal);

        // 再把时间推进到截止时间之后
        vm.warp(block.timestamp + 2 days);

        // 使用非 owner（backer1）去提现
        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: not owner");
        platform.withdrawFunds(campaignId);
    }


    function testWithdrawFundsRevertNotEnded() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        _mintCrpTo(backer1, goal);
        vm.prank(backer1);
        token.approve(address(platform), goal);
        vm.prank(backer1);
        platform.contribute(campaignId, goal);

        // 仍未到 deadline
        vm.prank(creator);
        vm.expectRevert("Crowdfunding: not ended");
        platform.withdrawFunds(campaignId);
    }

    function testWithdrawFundsRevertGoalNotMet() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        // 只筹到一部分
        _mintCrpTo(backer1, 500);
        vm.prank(backer1);
        token.approve(address(platform), 500);
        vm.prank(backer1);
        platform.contribute(campaignId, 500);

        // 到期
        vm.warp(block.timestamp + 8 days);

        vm.prank(creator);
        vm.expectRevert("Crowdfunding: goal not met");
        platform.withdrawFunds(campaignId);
    }

    function testWithdrawFundsRevertAlreadyWithdrawn() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        _mintCrpTo(backer1, goal);
        vm.prank(backer1);
        token.approve(address(platform), goal);
        vm.prank(backer1);
        platform.contribute(campaignId, goal);

        vm.warp(block.timestamp + 8 days);

        vm.prank(creator);
        platform.withdrawFunds(campaignId);

        // 再次提取
        vm.prank(creator);
        vm.expectRevert("Crowdfunding: already withdrawn");
        platform.withdrawFunds(campaignId);
    }

    // ============================================================
    //                ✅ claimRefund TESTS
    // ============================================================

    function testClaimRefundSuccess() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        _mintCrpTo(backer1, 500);
        vm.prank(backer1);
        token.approve(address(platform), 500);
        vm.prank(backer1);
        platform.contribute(campaignId, 500);

        // 到期但筹款失败
        vm.warp(block.timestamp + 8 days);

        vm.prank(backer1);
        vm.expectEmit(true, true, false, false, address(platform));
        emit RefundClaimed(campaignId, backer1, 500);

        platform.claimRefund(campaignId);

        assertEq(token.balanceOf(backer1), 500);
        assertEq(platform.getContribution(campaignId, backer1), 0);
    }

    function testClaimRefundRevertInvalidId() public {
        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: invalid ID");
        platform.claimRefund(0);
    }

    function testClaimRefundRevertNotEnded() public {
        uint256 campaignId = _createDefaultCampaign(1000, 7 days);

        _mintCrpTo(backer1, 100);
        vm.prank(backer1);
        token.approve(address(platform), 100);
        vm.prank(backer1);
        platform.contribute(campaignId, 100);

        // 还没到 deadline
        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: not ended");
        platform.claimRefund(campaignId);
    }

    function testClaimRefundRevertCampaignSucceeded() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        _mintCrpTo(backer1, goal);
        vm.prank(backer1);
        token.approve(address(platform), goal);
        vm.prank(backer1);
        platform.contribute(campaignId, goal);

        vm.warp(block.timestamp + 8 days);

        vm.prank(backer1);
        vm.expectRevert("Crowdfunding: succeeded");
        platform.claimRefund(campaignId);
    }

    function testClaimRefundRevertNoContribution() public {
        uint256 goal = 1000;
        uint256 campaignId = _createDefaultCampaign(goal, 7 days);

        _mintCrpTo(backer1, 500);
        vm.prank(backer1);
        token.approve(address(platform), 500);
        vm.prank(backer1);
        platform.contribute(campaignId, 500);

        vm.warp(block.timestamp + 8 days);

        // backer2 从未出资
        vm.prank(backer2);
        vm.expectRevert("Crowdfunding: no contribution");
        platform.claimRefund(campaignId);
    }

    // ============================================================
    //                ✅ VIEW FUNCTIONS TESTS
    // ============================================================

    function testGetCampaignAndCount() public {
        assertEq(platform.getCampaignCount(), 0);

        uint256 id1 = _createDefaultCampaign(1000, 5 days);
        uint256 id2 = _createDefaultCampaign(2000, 10 days);

        assertEq(id1, 0);
        assertEq(id2, 1);
        assertEq(platform.getCampaignCount(), 2);

        (address owner1, uint256 goal1, , , ) = platform.getCampaign(id1);
        assertEq(owner1, creator);
        assertEq(goal1, 1000);
    }

    function testGetContributionView() public {
        uint256 campaignId = _createDefaultCampaign(1000, 5 days);

        _mintCrpTo(backer1, 300);
        vm.prank(backer1);
        token.approve(address(platform), 300);
        vm.prank(backer1);
        platform.contribute(campaignId, 300);

        assertEq(platform.getContribution(campaignId, backer1), 300);
        assertEq(platform.getContribution(campaignId, backer2), 0);
    }

    function testGetCampaignStatusOngoing() public {
        uint256 id = _createDefaultCampaign(1000, 5 days);
        string memory status = platform.getCampaignStatus(id);
        assertEq(status, "Ongoing");
    }

    function testGetCampaignStatusSuccessful() public {
        uint256 goal = 1000;
        uint256 id = _createDefaultCampaign(goal, 5 days);

        _mintCrpTo(backer1, goal);
        vm.prank(backer1);
        token.approve(address(platform), goal);
        vm.prank(backer1);
        platform.contribute(id, goal);

        vm.warp(block.timestamp + 6 days);

        string memory status = platform.getCampaignStatus(id);
        assertEq(status, "Successful");
    }

    function testGetCampaignStatusFailed() public {
        uint256 goal = 1000;
        uint256 id = _createDefaultCampaign(goal, 5 days);

        // 只筹到一部分
        _mintCrpTo(backer1, 400);
        vm.prank(backer1);
        token.approve(address(platform), 400);
        vm.prank(backer1);
        platform.contribute(id, 400);

        vm.warp(block.timestamp + 6 days);

        string memory status = platform.getCampaignStatus(id);
        assertEq(status, "Failed");
    }

    function testContributeRevertOnTransferFail() public {
    // 部署失败版 token 和平台
    FailingCRPToken badToken = new FailingCRPToken(address(this));
    CrowdfundingPlatform badPlatform = new CrowdfundingPlatform(PRICE, address(badToken));

    // 设置 minter & creator
    badToken.setMinter(address(badPlatform));
    badPlatform.grantCreator(creator);

    // 创建一个 campaign
    vm.warp(1000);
    uint256 campaignId;
    {
        uint256 goal = 1000;
        uint256 deadline = block.timestamp + 7 days;
        vm.prank(creator);
        campaignId = badPlatform.createCampaign(goal, deadline, "Fail transferFrom campaign");
    }

    // 给 backer1 铸造 CRP 并 approve
    vm.prank(address(badPlatform));
    badToken.mint(backer1, 100);
    vm.prank(backer1);
    badToken.approve(address(badPlatform), 100);

    // 开启失败开关
    badToken.setFailTransferFrom(true);

    // 调用 contribute，应该触发 "Crowdfunding: transfer failed"
    vm.prank(backer1);
    vm.expectRevert("Crowdfunding: transfer failed");
    badPlatform.contribute(campaignId, 100);
    }
    function testWithdrawFundsRevertOnTransferFail() public {
    FailingCRPToken badToken = new FailingCRPToken(address(this));
    CrowdfundingPlatform badPlatform = new CrowdfundingPlatform(PRICE, address(badToken));

    badToken.setMinter(address(badPlatform));
    badPlatform.grantCreator(creator);

    vm.warp(2000);
    uint256 goal = 100;
    uint256 campaignId;
    {
        uint256 deadline = block.timestamp + 1 days;
        vm.prank(creator);
        campaignId = badPlatform.createCampaign(goal, deadline, "Fail transfer campaign");
    }

    // 正常筹满（transferFrom 成功）
    vm.prank(address(badPlatform));
    badToken.mint(backer1, goal);
    vm.prank(backer1);
    badToken.approve(address(badPlatform), goal);
    vm.prank(backer1);
    badPlatform.contribute(campaignId, goal);

    // 到期
    vm.warp(block.timestamp + 2 days);

    // 开启 transfer 失败
    badToken.setFailTransfer(true);

    vm.prank(creator);
    vm.expectRevert("Crowdfunding: transfer failed");
    badPlatform.withdrawFunds(campaignId);
    }
    function testClaimRefundRevertOnTransferFail() public {
    FailingCRPToken badToken = new FailingCRPToken(address(this));
    CrowdfundingPlatform badPlatform = new CrowdfundingPlatform(PRICE, address(badToken));

    badToken.setMinter(address(badPlatform));
    badPlatform.grantCreator(creator);

    vm.warp(3000);
    uint256 goal = 100;
    uint256 campaignId;
    {
        uint256 deadline = block.timestamp + 1 days;
        vm.prank(creator);
        campaignId = badPlatform.createCampaign(goal, deadline, "Fail refund campaign");
    }

    // 只筹一半，让项目失败
    vm.prank(address(badPlatform));
    badToken.mint(backer1, 50);
    vm.prank(backer1);
    badToken.approve(address(badPlatform), 50);
    vm.prank(backer1);
    badPlatform.contribute(campaignId, 50);

    // 到期，项目失败
    vm.warp(block.timestamp + 2 days);

    // 开启 transfer 失败（退款时用的 transfer）
    badToken.setFailTransfer(true);

    vm.prank(backer1);
    vm.expectRevert("Crowdfunding: refund failed");
    badPlatform.claimRefund(campaignId);
    }




}
