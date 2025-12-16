// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// OpenZeppelin
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title ScholarshipToken - Decentralized Scholarship Fund (ERC20)
/// @notice ERC20 + AccessControl + Ownable; supports mint, transfer, redeem(burn)
contract ScholarshipToken is ERC20, AccessControl, Ownable, ReentrancyGuard {
    // ===== Roles =====
    bytes32 public constant SCHOLARSHIP_OFFICER_ROLE = keccak256("SCHOLARSHIP_OFFICER_ROLE");
    bytes32 public constant PARTNER_ROLE = keccak256("PARTNER_ROLE");

    // ===== Config =====
    uint256 public immutable maxSupply; // optional cap for monetary prudence

    // ===== Events =====
    event ScholarshipMinted(address indexed officer, address indexed student, uint256 amount, string memo);
    event ScholarshipBatchMinted(address indexed officer, uint256 count, uint256 totalAmount, string memo);
    event Redeemed(address indexed student, address indexed partner, uint256 amount, string reason);
    event PartnerUpdated(address indexed partner, bool granted);
    event OfficerUpdated(address indexed officer, bool granted);

    constructor(
        string memory name_,
        string memory symbol_,
        uint256 maxSupply_
    ) ERC20(name_, symbol_) Ownable(msg.sender) {
        maxSupply = maxSupply_;
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender); // AccessControl admin
    }

    // ===== Role Admin (Owner only) =====
    function grantOfficer(address officer) external onlyOwner {
        _grantRole(SCHOLARSHIP_OFFICER_ROLE, officer);
        emit OfficerUpdated(officer, true);
    }

    function revokeOfficer(address officer) external onlyOwner {
        _revokeRole(SCHOLARSHIP_OFFICER_ROLE, officer);
        emit OfficerUpdated(officer, false);
    }

    function grantPartner(address partner) external onlyOwner {
        _grantRole(PARTNER_ROLE, partner);
        emit PartnerUpdated(partner, true);
    }

    function revokePartner(address partner) external onlyOwner {
        _revokeRole(PARTNER_ROLE, partner);
        emit PartnerUpdated(partner, false);
    }

    // ===== Minting (Officer only) =====
    function mintScholarship(address to, uint256 amount, string calldata memo)
        external
        onlyRole(SCHOLARSHIP_OFFICER_ROLE)
    {
        _safeMint(to, amount);
        emit ScholarshipMinted(msg.sender, to, amount, memo);
    }

    function batchMint(address[] calldata recipients, uint256[] calldata amounts, string calldata memo)
        external
        onlyRole(SCHOLARSHIP_OFFICER_ROLE)
    {
        require(recipients.length == amounts.length, "Length mismatch");
        uint256 total;
        for (uint256 i = 0; i < recipients.length; i++) {
            _safeMint(recipients[i], amounts[i]);
            total += amounts[i];
            emit ScholarshipMinted(msg.sender, recipients[i], amounts[i], memo);
        }
        emit ScholarshipBatchMinted(msg.sender, recipients.length, total, memo);
    }

    function _safeMint(address to, uint256 amount) internal {
        require(totalSupply() + amount <= maxSupply, "Cap exceeded");
        _mint(to, amount);
    }

    // ===== Redeem (Burn) =====
    /// @notice Student burns tokens to redeem benefits with a registered partner (off-chain settlement)
    function redeem(uint256 amount, address partner, string calldata reason) external nonReentrant {
        require(hasRole(PARTNER_ROLE, partner), "Partner not approved");
        _burn(msg.sender, amount);
        emit Redeemed(msg.sender, partner, amount, reason);
        // NOTE: off-chain settlement with 'partner' (e.g. cash/aid/meal passes) is recorded via event
    }

    // ===== View helpers =====
    function hasOfficer(address a) external view returns (bool) {
        return hasRole(SCHOLARSHIP_OFFICER_ROLE, a);
    }

    function hasPartner(address a) external view returns (bool) {
        return hasRole(PARTNER_ROLE, a);
    }
}
