// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./CRPToken.sol";
import "./AccessManaged.sol";

/// @title Decentralized Crowdfunding Platform Using CRP Token
/// @notice Supports buying CRP, creating campaigns, contributing, withdrawing, and refunds.
contract CrowdfundingPlatform is AccessManaged, ReentrancyGuard {
    /// @notice CRP ERC20 token contract
    CRPToken public immutable crpToken;

    /// @notice Fixed Wei-to-CRP exchange rate
    uint256 public immutable pricePerCRP;

    struct Campaign {
        address owner;
        uint256 goalAmount;
        uint256 totalRaised;
        uint256 deadline;
        bool fundsWithdrawn;
        string description;
    }

    Campaign[] private campaigns;

    /// @notice Tracks contribution amounts: campaignId => contributor => amount
    mapping(uint256 => mapping(address => uint256)) private contributions;

    event CRPBought(address indexed buyer, uint256 amountCRP, uint256 pricePerCRP);
    event CampaignCreated(uint256 indexed campaignId, address indexed owner, uint256 goalAmount, uint256 deadline, string description);
    event Contributed(uint256 indexed campaignId, address indexed backer, uint256 amountCRP);
    event FundsWithdrawn(uint256 indexed campaignId, address indexed owner, uint256 amountCRP);
    event RefundClaimed(uint256 indexed campaignId, address indexed backer, uint256 amountCRP);

    /// @param initialPrice Fixed price (Wei per CRP unit)
    /// @param crpTokenAddress Address of deployed CRPToken
    constructor(uint256 initialPrice, address crpTokenAddress)
        AccessManaged(msg.sender)
    {
        require(initialPrice > 0, "Crowdfunding: invalid price");
        require(crpTokenAddress != address(0), "Crowdfunding: invalid token");

        pricePerCRP = initialPrice;
        crpToken = CRPToken(crpTokenAddress);
    }

    /// @notice Users buy CRP by sending ETH at fixed rate
    function buyCRP(uint256 amountCRP) external payable nonReentrant {
        require(amountCRP > 0, "Crowdfunding: invalid amount");

        uint256 cost = amountCRP * pricePerCRP;
        require(msg.value == cost, "Crowdfunding: incorrect ETH sent");

        crpToken.mint(msg.sender, amountCRP);

        emit CRPBought(msg.sender, amountCRP, pricePerCRP);
    }

    /// @notice Authorized creators launch a new campaign
    function createCampaign(uint256 goalAmount, uint256 deadline, string calldata description)
        external
        onlyCreator
        returns (uint256 campaignId)
    {
        require(goalAmount > 0, "Crowdfunding: invalid goal");
        require(deadline > block.timestamp, "Crowdfunding: invalid deadline");

        campaignId = campaigns.length;

        campaigns.push(Campaign({
            owner: msg.sender,
            goalAmount: goalAmount,
            totalRaised: 0,
            deadline: deadline,
            fundsWithdrawn: false,
            description: description
        }));

        emit CampaignCreated(campaignId, msg.sender, goalAmount, deadline, description);
    }

    /// @notice Withdraw ETH accidentally left in the contract
    function withdrawETH(address payable to) external onlyOwner {
        require(to != address(0), "Invalid address");
        uint256 bal = address(this).balance;
        require(bal > 0, "No ETH");
        to.transfer(bal);
    }


    /// @notice Users contribute CRP (requires prior approval)
    function contribute(uint256 campaignId, uint256 amountCRP) external nonReentrant {
        require(campaignId < campaigns.length, "Crowdfunding: invalid ID");
        require(amountCRP > 0, "Crowdfunding: invalid amount");

        Campaign storage c = campaigns[campaignId];
        require(block.timestamp < c.deadline, "Crowdfunding: ended");

        bool ok = IERC20(address(crpToken)).transferFrom(msg.sender, address(this), amountCRP);
        require(ok, "Crowdfunding: transfer failed");

        c.totalRaised += amountCRP;
        contributions[campaignId][msg.sender] += amountCRP;

        emit Contributed(campaignId, msg.sender, amountCRP);
    }

    /// @notice Creator withdraws funds if campaign succeeded
    function withdrawFunds(uint256 campaignId) external nonReentrant {
        require(campaignId < campaigns.length, "Crowdfunding: invalid ID");

        Campaign storage c = campaigns[campaignId];

        require(msg.sender == c.owner, "Crowdfunding: not owner");
        require(block.timestamp >= c.deadline, "Crowdfunding: not ended");
        require(c.totalRaised >= c.goalAmount, "Crowdfunding: goal not met");
        require(!c.fundsWithdrawn, "Crowdfunding: already withdrawn");

        c.fundsWithdrawn = true;

        uint256 amount = c.totalRaised;
        bool ok = IERC20(address(crpToken)).transfer(c.owner, amount);
        require(ok, "Crowdfunding: transfer failed");

        emit FundsWithdrawn(campaignId, c.owner, amount);
    }

    /// @notice Contributors reclaim CRP after campaign failure
    function claimRefund(uint256 campaignId) external nonReentrant {
        require(campaignId < campaigns.length, "Crowdfunding: invalid ID");

        Campaign storage c = campaigns[campaignId];

        require(block.timestamp >= c.deadline, "Crowdfunding: not ended");
        require(c.totalRaised < c.goalAmount, "Crowdfunding: succeeded");

        uint256 contributed = contributions[campaignId][msg.sender];
        require(contributed > 0, "Crowdfunding: no contribution");

        contributions[campaignId][msg.sender] = 0;

        bool ok = IERC20(address(crpToken)).transfer(msg.sender, contributed);
        require(ok, "Crowdfunding: refund failed");

        emit RefundClaimed(campaignId, msg.sender, contributed);
    }

    function getCampaign(uint256 campaignId)
        external
        view
        returns (address, uint256, uint256, uint256, bool)
    {
        Campaign storage c = campaigns[campaignId];
        return (c.owner, c.goalAmount, c.totalRaised, c.deadline, c.fundsWithdrawn);
    }

    function getContribution(uint256 campaignId, address backer)
        external
        view
        returns (uint256)
    {
        return contributions[campaignId][backer];
    }

    function getCampaignStatus(uint256 campaignId)
        external
        view
        returns (string memory)
    {
        Campaign storage c = campaigns[campaignId];

        if (block.timestamp < c.deadline) return "Ongoing";
        if (c.totalRaised >= c.goalAmount) return "Successful";
        return "Failed";
    }

    function getCampaignCount() external view returns (uint256) {
        return campaigns.length;
    }
}
