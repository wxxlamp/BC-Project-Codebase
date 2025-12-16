// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";

/// @title AccessManaged
/// @notice Provides admin-owned control over which addresses are authorized creators.
abstract contract AccessManaged is Ownable {
    /// @notice Mapping that tracks creator permissions
    mapping(address => bool) private _creators;

    event CreatorGranted(address indexed creator);
    event CreatorRevoked(address indexed creator);

    /// @notice Passes the initialOwner to Ownable (required in OZ v5.x)
    constructor(address initialOwner) Ownable(initialOwner) {}

    /// @notice Restricts function access to authorized creators
    modifier onlyCreator() {
        require(_creators[msg.sender], "AccessManaged: caller is not a creator");
        _;
    }

    /// @notice Admin grants creator permission to an address
    function grantCreator(address creator) public onlyOwner {
        require(creator != address(0), "AccessManaged: invalid creator");
        require(!_creators[creator], "AccessManaged: already a creator");
        _creators[creator] = true;
        emit CreatorGranted(creator);
    }

    /// @notice Admin revokes creator permission
    function revokeCreator(address creator) public onlyOwner {
        require(_creators[creator], "AccessManaged: not a creator");
        _creators[creator] = false;
        emit CreatorRevoked(creator);
    }

    /// @notice Check if an address is a creator
    function isCreator(address account) public view returns (bool) {
        return _creators[account];
    }
}
