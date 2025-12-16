// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title HealthRewardToken
 * @dev Implementation of the HealthReward Token (HRT).
 * This ERC20 token includes access control mechanisms to allow only authorized entities (e.g., hospitals)
 * to mint tokens as rewards for patients.
 */
contract HealthRewardToken is ERC20, AccessControl {
    // Create a new role identifier for the minter role
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /**
     * @dev Emitted when a reward is minted to a patient.
     * @param to The address of the patient receiving the reward.
     * @param amount The amount of tokens minted.
     * @param reason The reason for the reward (e.g., "Vaccination", "Checkup").
     */
    event RewardMinted(address indexed to, uint256 amount, string reason);

    /**
     * @dev Constructor that initializes the token and sets up roles.
     * Grants `DEFAULT_ADMIN_ROLE` and `MINTER_ROLE` to the account that deploys the contract.
     */
    constructor() ERC20("HealthReward", "HRT") {
        // Grant the contract deployer the default admin role
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        // Grant the contract deployer the minter role
        _grantRole(MINTER_ROLE, msg.sender);
    }

    /**
     * @dev Mints new tokens to a specific address.
     * Can only be called by an account with the `MINTER_ROLE`.
     *
     * @param to The address that will receive the minted tokens.
     * @param amount The amount of tokens to mint.
     * @param reason A description string explaining why the reward is given.
     */
    function mintReward(address to, uint256 amount, string memory reason) external onlyRole(MINTER_ROLE) {
        _mint(to, amount);
        emit RewardMinted(to, amount, reason);
    }

    /**
     * @dev Burns a specific amount of tokens from the caller's account.
     * This can be used when a patient redeems their tokens for services.
     *
     * @param amount The amount of tokens to burn.
     */
    function redeem(uint256 amount) external {
        _burn(msg.sender, amount);
    }
}
