// SPDX-License-Identifier: MIT
pragma solidity >=0.7.0 <0.9.0;

import "remix_tests.sol"; // automatically injected by Remix
import "../contracts/HealthRecordToken.sol";
import "../contracts/MedicalRecordRegistry.sol";

// Test file name MUST end with `_test.sol`
// This contract will be detected automatically by Remix unit testing plugin
contract MedicalRecordRegistryTest {

    HealthRecordToken token;
    MedicalRecordRegistry registry;

    uint256 constant INITIAL_SUPPLY    = 1000 ether;
    uint256 constant REWARD_PER_RECORD = 10 ether;

    address constant VIEWER = address(0x1234);

    bytes32 public recordId1;

    /// runs once before all tests
    function beforeAll() public {
        // This test contract is the msg.sender and becomes admin for both contracts
        token = new HealthRecordToken("Health Record Token", "HRT", INITIAL_SUPPLY);
        registry = new MedicalRecordRegistry(address(token), REWARD_PER_RECORD);

        // Grant MINTER_ROLE to the registry so it can mint reward tokens
        bytes32 minterRole = token.MINTER_ROLE();
        token.grantRole(minterRole, address(registry));

        // Register this test contract as a provider
        registry.registerProvider(address(this));
    }

    /// Validate admin roles and provider roles
    function testAdminAndProviderRoles() public {
        bytes32 DEFAULT_ADMIN_TOKEN = token.DEFAULT_ADMIN_ROLE();
        Assert.ok(
            token.hasRole(DEFAULT_ADMIN_TOKEN, address(this)),
            "This test contract should be the token admin"
        );

        bytes32 DEFAULT_ADMIN_REGISTRY = registry.DEFAULT_ADMIN_ROLE();
        Assert.ok(
            registry.hasRole(DEFAULT_ADMIN_REGISTRY, address(this)),
            "This test contract should be the registry admin"
        );

        bytes32 PROVIDER_ROLE = registry.PROVIDER_ROLE();
        Assert.ok(
            registry.hasRole(PROVIDER_ROLE, address(this)),
            "This test contract should be registered as provider"
        );
    }

    /// Test record creation and reward minting
    function testCreateRecordAndReward() public {
        uint256 ts  = block.timestamp;
        string memory uri  = "ipfs://record1";
        bytes32 hash = keccak256(abi.encodePacked("record-1"));

        uint256 balanceBefore = token.balanceOf(address(this));

        // msg.sender = this contract, acting as provider AND patient
        recordId1 = registry.createRecord(
            address(this), // patient
            "lab",
            ts,
            uri,
            hash
        );

        (
            address recPatient,
            address recProvider,
            string memory recType,
            uint256 recTs,
            string memory recUri,
            bytes32 recHash
        ) = registry.getRecordMetadata(recordId1);

        Assert.equal(recPatient,  address(this), "Patient mismatch");
        Assert.equal(recProvider, address(this), "Provider mismatch");
        Assert.equal(recType,     "lab",         "Record type mismatch");
        Assert.equal(recTs,       ts,            "Timestamp mismatch");
        Assert.equal(recUri,      uri,           "URI mismatch");
        Assert.equal(recHash,     hash,          "Record hash mismatch");

        // Patient's record list should contain this record
        bytes32[] memory recs = registry.getRecordsByPatient(address(this));
        Assert.equal(recs.length, uint256(1), "Patient should have 1 record");
        Assert.equal(recs[0],     recordId1,  "RecordId mismatch");

        // Provider (this contract) should receive reward tokens
        uint256 balanceAfter = token.balanceOf(address(this));
        Assert.equal(
            balanceAfter - balanceBefore,
            REWARD_PER_RECORD,
            "Provider did not receive reward tokens"
        );

        // Check updated statistics
        (
            uint256 providerCount,
            uint256 recordCount,
            uint256 grantCount,
            uint256 totalSupply
        ) = registry.getStatistics();

        Assert.equal(providerCount, uint256(1), "providerCount should be 1");
        Assert.equal(recordCount,  uint256(1), "recordCount should be 1");
        Assert.equal(grantCount,   uint256(0), "grantCount should be 0");
        Assert.equal(
            totalSupply,
            INITIAL_SUPPLY + REWARD_PER_RECORD,
            "Total supply should include reward tokens"
        );
    }

    /// Test granting and revoking access permissions
    function testGrantAndRevokeAccess() public {
        uint256 ts  = block.timestamp;
        string memory uri  = "ipfs://record2";
        bytes32 hash = keccak256(abi.encodePacked("record-2"));

        // Create another record
        bytes32 rid = registry.createRecord(
            address(this),
            "imaging",
            ts,
            uri,
            hash
        );

        // Initially the viewer should NOT have access
        bool canViewBefore = registry.canViewRecord(rid, VIEWER);
        Assert.ok(!canViewBefore, "Viewer should NOT have access initially");

        // Grant access to viewer
        registry.grantAccess(rid, VIEWER);

        bool canViewAfter = registry.canViewRecord(rid, VIEWER);
        Assert.ok(canViewAfter, "Viewer should have access after grant");

        // Check statistics after granting
        (
            ,
            uint256 recordCount,
            uint256 totalGrants,
            /* totalSupply */
        ) = registry.getStatistics();

        Assert.ok(recordCount >= 1, "recordCount should be >= 1");
        Assert.equal(totalGrants, uint256(1), "totalGrants should be 1");

        // Revoke access
        registry.revokeAccess(rid, VIEWER);

        bool canViewRevoked = registry.canViewRecord(rid, VIEWER);
        Assert.ok(!canViewRevoked, "Viewer should not have access after revoke");
    }

    /// Simple example test, following the Ballot example's style
    function testSimpleReturn() public pure returns (bool) {
        return true;
    }
}
