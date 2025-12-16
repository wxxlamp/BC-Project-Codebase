// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract FeeManager is Ownable, ReentrancyGuard {
    IERC20 public immutable governanceToken;
    uint256 public feeAmount = 10 * 10 ** 18; // 10 tokens
    uint256 public totalFeesCollected = 0;

    mapping(address => uint256) public rewards;

    event FeePaid(address indexed payer, uint256 amount);
    event RewardDistributed(address indexed recipient, uint256 amount);
    event FeeUpdated(uint256 newFeeAmount);

    constructor(address _governanceToken) Ownable(msg.sender) {
        require(_governanceToken != address(0), "Zero governance token");
        governanceToken = IERC20(_governanceToken);
    }

    // Caller pays the configured fee (caller must approve FeeManager)
    function payFee(uint256 /*certificateId*/) external nonReentrant {
        require(feeAmount > 0, "Fee not set");
        require(
            governanceToken.transferFrom(msg.sender, address(this), feeAmount),
            "TransferFrom failed"
        );
        totalFeesCollected += feeAmount;
        emit FeePaid(msg.sender, feeAmount);
    }

    // Other contracts can ask FeeManager to pull fee from a payer.
    // The payer must have set an allowance for FeeManager to pull tokens.
    // No on-contract authorization is enforced here because ERC20 approval is required by the token.
    function collectFeeFrom(address payer, uint256 /*certificateId*/) external nonReentrant {
        require(feeAmount > 0, "Fee not set");
        require(
            governanceToken.transferFrom(payer, address(this), feeAmount),
            "TransferFrom failed"
        );
        totalFeesCollected += feeAmount;
        emit FeePaid(payer, feeAmount);
    }

    // Distribute rewards in a safe order (Checks-Effects-Interactions)
    function distributeRewards(
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external onlyOwner nonReentrant {
        require(recipients.length == amounts.length, "Mismatched lengths");

        uint256 totalAmount = 0;
        for (uint256 i = 0; i < amounts.length; i++) {
            totalAmount += amounts[i];
        }

        require(totalAmount <= totalFeesCollected, "Insufficient fees");

        // Effects: deduct total before making external transfers
        totalFeesCollected -= totalAmount;

        // Interactions: transfer and record rewards
        for (uint256 i = 0; i < recipients.length; i++) {
            rewards[recipients[i]] += amounts[i];
            require(
                governanceToken.transfer(recipients[i], amounts[i]),
                "Transfer failed"
            );
            emit RewardDistributed(recipients[i], amounts[i]);
        }
    }

    function getFeeAmount() external view returns (uint256) {
        return feeAmount;
    }

    function setFeeAmount(uint256 newFeeAmount) external onlyOwner {
        feeAmount = newFeeAmount;
        emit FeeUpdated(newFeeAmount);
    }

    function withdrawFees() external onlyOwner nonReentrant {
        uint256 amount = totalFeesCollected;
        require(amount > 0, "No fees");

        // Effects: reset before external transfer
        totalFeesCollected = 0;

        require(
            governanceToken.transfer(msg.sender, amount),
            "Withdraw transfer failed"
        );
    }
}