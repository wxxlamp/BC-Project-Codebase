// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.26;

// This import is automatically injected by Remix
import "remix_tests.sol";
import "remix_accounts.sol";

import "../wallet.sol";

// File name has to end with '_test.sol', this file can contain more than one testSuite contracts
contract HealthWallet_test is HealthWallet {
    address acc0; // default owner (account-0)
    address acc1; // patient
    address acc2; // provider
    address acc3; // extra account for failure tests

    /// Runs once before all tests
    function beforeAll() public {
        acc0 = TestsAccounts.getAccount(0);
        acc1 = TestsAccounts.getAccount(1);
        acc2 = TestsAccounts.getAccount(2);
        acc3 = TestsAccounts.getAccount(3);
    }

    // --- Basic initial state ---

    function checkInitialOwnerAndState() public {
        Assert.equal(owner(), acc0, "Owner should be account-0 (acc0)");
        Assert.equal(getProviderCount(), uint256(0), "No providers registered initially");
        Assert.equal(tokenCounter, uint256(0), "Token counter should be 0");
    }

    // --- Setup an extra 'patient' profile for this contract itself (used for failure tests) ---

    function setupContractAsPatient() public {
        // external call via `this` so that inside registerPatient msg.sender == address(this)
        // this creates a patient profile for the test contract address
        registerPatient("ipfs://contract-patient-record");
        Assert.ok(hasProfile[address(msg.sender)], "Test contract should have a patient profile");
    }

    // --- Provider registration (owner = acc0 / account-0) ---

    function checkRegisterProvider() public {
        // acc0 is default sender for this test, so onlyOwner passes
        registerProvider(acc2, "HK Hospital");

        (string memory name, bool isReg, uint256 regDate) = getProviderInfo(acc2);

        Assert.equal(name, "HK Hospital", "Provider name should match");
        Assert.ok(isReg, "Provider should be marked registered");
        Assert.greaterThan(regDate, uint256(0), "Registration date should be set");
        Assert.equal(getProviderCount(), uint256(1), "Provider count should be 1");
    }

    // --- Patient registration (patient = account-1) ---

    /// #sender: account-1
    function checkRegisterPatient() public {
        string memory url = "ipfs://patient1-record";
        registerPatient(url);

        Assert.ok(hasProfile[msg.sender], "Patient profile should exist");
        Assert.equal(tokenCounter, uint256(2), "Two patients: contract + acc1, so latest tokenId should be 2");

        uint256 tokenId = tokenCounter;
        Assert.equal(ownerOf(tokenId), msg.sender, "Patient should own the NFT");

        (string memory savedUrl, uint256 lastUpdated) = getRecordDetail(msg.sender);
        Assert.equal(savedUrl, url, "Stored tokenURI should match input URL");
        Assert.greaterThan(lastUpdated, uint256(0), "lastUpdated should be set");
    }

    // --- Grant access from patient to provider ---

    /// #sender: account-1
    function checkGrantAccessToProvider() public {
        // acc2 was registered as provider by acc0
        // durationSeconds = 0 -> no expiry for this provider
        grantAccess(acc2, 0);

        bool hasAccess = checkAccess(msg.sender, acc2);
        Assert.ok(hasAccess, "Provider should have access after grant");
    }

    // --- Provider reads patient record ---

    /// #sender: account-2
    function checkProviderCanReadRecord() public {
        address patient = TestsAccounts.getAccount(1);

        (string memory url, uint256 lastUpdated) = getRecordDetail(patient);
        Assert.notEqual(bytes(url).length, uint256(0), "URL should not be empty");
        Assert.greaterThan(lastUpdated, uint256(0), "lastUpdated should be > 0");
    }

    // --- Patient updates own record ---

    /// #sender: account-1
    function checkPatientUpdateRecord() public {
        address patient = msg.sender;
        string memory newUrl = "ipfs://patient1-updated-by-self";

        updateRecord(patient, newUrl);

        (string memory savedUrl, ) = getRecordDetail(patient);
        Assert.equal(savedUrl, newUrl, "Record URL should be updated by patient");
    }

    // --- Provider updates patient record ---

    /// #sender: account-2
    function checkProviderUpdateRecord() public {
        address patient = TestsAccounts.getAccount(1);
        string memory newUrl = "ipfs://patient1-updated-by-provider";

        updateRecord(patient, newUrl);

        (string memory savedUrl, ) = getRecordDetail(patient);
        Assert.equal(savedUrl, newUrl, "Record URL should be updated by provider");
    }

    // --- Emergency access (success paths) ---

    /// #sender: account-1
    function checkEnableEmergencyAccess() public {
        // acc2 is already a registered provider
        enableEmergencyAccess(acc2);

        bool isER = isEmergencyResponder(acc1, acc2);
        Assert.ok(isER, "acc2 should be an emergency responder for acc1");
    }

    /// #sender: account-2
    function checkEmergencyGetRecordDetail() public {
        address patient = TestsAccounts.getAccount(1);

        (string memory url, uint256 lastUpdated) =
            emergencyGetRecordDetail(patient, "Emergency room access for testing");

        Assert.notEqual(bytes(url).length, uint256(0), "Emergency URL should not be empty");
        Assert.greaterThan(lastUpdated, uint256(0), "Emergency lastUpdated should be > 0");
    }

    /// #sender: account-1
    function checkDisableEmergencyAccess() public {
        disableEmergencyAccess(acc2);

        bool isER = isEmergencyResponder(acc1, acc2);
        Assert.ok(!isER, "acc2 should not be an emergency responder after disable");
    }

    // --- Revoke normal access from provider ---

    /// #sender: account-1
    function checkRevokeAccess() public {
        // revoke provider acc2
        revokeAccess(TestsAccounts.getAccount(2));

        bool hasAccess = checkAccess(msg.sender, TestsAccounts.getAccount(2));
        Assert.ok(!hasAccess, "Provider should not have access after revoke");
    }

    // --- Access logs (owner can always see) ---

    function checkOwnerCanSeeLogs() public {
        // owner is acc0 (account-0)
        uint256 tokenId = tokenCounter;

        uint256 count = getAccessLogCount(tokenId);
        Assert.greaterThan(count, uint256(0), "There should be at least one access log entry");
    }

    // -------------------------------------------------------------------------
    // Failure tests: exercise key require() branches using external calls + try/catch
    // -------------------------------------------------------------------------

    // 1. emergencyGetRecordDetail should revert if patient profile does not exist

    function checkFailEmergencyAccess_NoPatientProfile() public {
        address nonexistentPatient = TestsAccounts.getAccount(9); // no profile created for this account

        try this.emergencyGetRecordDetail(nonexistentPatient, "should fail") {
            Assert.ok(false, "Expected emergencyGetRecordDetail to revert for non-existent patient");
        } catch Error(string memory reason) {
            Assert.equal(
                reason,
                "Patient profile does not exist",
                "Unexpected revert reason for emergencyGetRecordDetail with no profile"
            );
        } catch {
            Assert.ok(false, "Unexpected low-level failure in checkFailEmergencyAccess_NoPatientProfile");
        }
    }

    // 2. enableEmergencyAccess should revert when responder is not a registered provider.
    //    This uses the test contract itself as a 'patient' (created in setupContractAsPatient).

    function checkFailEnableEmergencyAccess_UnregisteredResponder() public {
        // ensure the test contract has a patient profile (created earlier)
        Assert.ok(hasProfile[address(this)], "Test contract should have a patient profile for this test");

        // call via `this` so that inside enableEmergencyAccess, msg.sender == address(this)
        try this.enableEmergencyAccess(acc3) {
            Assert.ok(false, "Expected enableEmergencyAccess to revert for unregistered responder");
        } catch Error(string memory reason) {
            Assert.equal(
                reason,
                "Responder not registered",
                "Unexpected revert reason for enableEmergencyAccess with unregistered responder"
            );
        } catch {
            Assert.ok(false, "Unexpected low-level failure in checkFailEnableEmergencyAccess_UnregisteredResponder");
        }
    }

    // 3. emergencyGetRecordDetail should revert when caller is not a designated emergency responder.
    //    We deliberately do NOT designate address(this) as an emergency responder.

    function checkFailEmergencyAccess_NotResponder() public {
        address patient = TestsAccounts.getAccount(1);

        // external call via `this` so msg.sender inside the function == address(this),
        // which is not in emergencyResponders[patient], so the require should fail.
        try this.emergencyGetRecordDetail(patient, "should fail - not responder") {
            Assert.ok(false, "Expected emergencyGetRecordDetail to revert when caller is not responder");
        } catch Error(string memory reason) {
            Assert.equal(
                reason,
                "Caller not designated as emergency responder",
                "Unexpected revert reason for non-responder emergency access"
            );
        } catch {
            Assert.ok(false, "Unexpected low-level failure in checkFailEmergencyAccess_NotResponder");
        }
    }
    // --- registerProvider failure paths ---

/// #sender: account-1
function checkFailRegisterProvider_NotOwner() public {
    // external call so onlyOwner triggers on msg.sender == address(this)
    try this.registerProvider(acc3, "Some Provider") {
        Assert.ok(false, "Expected registerProvider to revert for non-owner");
    } catch Error(string memory reason) {
        Assert.equal(
            reason,
            "Ownable: caller is not the owner",
            "Unexpected revert reason for non-owner registerProvider"
        );
    } catch {
        Assert.ok(false, "Unexpected low-level failure in checkFailRegisterProvider_NotOwner");
    }
}

function checkFailRegisterProvider_ZeroAddress() public {
    try this.registerProvider(address(0), "Zero") {
        Assert.ok(false, "Expected registerProvider to revert for zero address");
    } catch Error(string memory reason) {
        Assert.equal(
            reason,
            "Invalid provider address",
            "Unexpected revert reason for zero provider address"
        );
    } catch {
        Assert.ok(false, "Unexpected low-level failure in checkFailRegisterProvider_ZeroAddress");
    }
}

function checkFailRegisterProvider_EmptyName() public {
    try this.registerProvider(acc3, "") {
        Assert.ok(false, "Expected registerProvider to revert for empty name");
    } catch Error(string memory reason) {
        Assert.equal(
            reason,
            "Provider name cannot be empty",
            "Unexpected revert reason for empty provider name"
        );
    } catch {
        Assert.ok(false, "Unexpected low-level failure in checkFailRegisterProvider_EmptyName");
    }
}

// --- registerPatient & record access failures ---

/// #sender: account-1
function checkFailRegisterPatient_Twice() public {
    // First register should already have happened in checkRegisterPatient
    // This second direct call should revert due to hasProfile[msg.sender] == true
    try this.registerPatient("ipfs://second-record") {
        Assert.ok(false, "Expected second registerPatient to revert");
    } catch Error(string memory reason) {
        Assert.equal(
            reason,
            "Patient already has a health record",
            "Unexpected revert reason for duplicate patient registration"
        );
    } catch {
        Assert.ok(false, "Unexpected low-level failure in checkFailRegisterPatient_Twice");
    }
}

/// #sender: account-3
function checkFailGetRecordDetail_NoAccess() public {
    address patient = TestsAccounts.getAccount(1);
    try this.getRecordDetail(patient) {
        Assert.ok(false, "Expected getRecordDetail to revert for unauthorized accessor");
    } catch Error(string memory reason) {
        Assert.equal(
            reason,
            "Not authorized to access this patient record",
            "Unexpected revert reason for unauthorized record access"
        );
    } catch {
        Assert.ok(false, "Unexpected low-level failure in checkFailGetRecordDetail_NoAccess");
    }
}
// --- Additional happy-path tests ---

/// Place after `checkRevokeAccess`
/// Owner deregisters provider; providerCount should not shrink, but isRegistered flips to false.
function checkDeregisterProvider() public {
    // owner (acc0) is default msg.sender in this test suite
    deregisterProvider(acc2);

    (string memory name, bool isReg, uint256 regDate) = getProviderInfo(acc2);
    Assert.equal(name, "HK Hospital", "Name should be unchanged after deregistration");
    Assert.ok(!isReg, "Provider should be marked unregistered");
    Assert.greaterThan(regDate, uint256(0), "Registration date should remain set");
    Assert.equal(getProviderCount(), uint256(1), "registeredProviders length should stay 1");
}

/// #sender: account-1
/// Patient should always be able to checkAccess on themself (internal _hasValidAccess branch).
function checkPatientAlwaysHasAccess() public {
    bool selfAccess = checkAccess(msg.sender, msg.sender);
    Assert.ok(selfAccess, "Patient should always have access to own record");
}

/// #sender: account-1
/// After initial registerPatient, calling getRecordDetail with msg.sender = patient hits the
/// `_hasValidAccess` path where accessor == patientAddress.
function checkPatientCanReadOwnRecord() public {
    (string memory url, uint256 lastUpdated) = getRecordDetail(msg.sender);
    Assert.notEqual(bytes(url).length, uint256(0), "Patient record URL should not be empty");
    Assert.greaterThan(lastUpdated, uint256(0), "lastUpdated should be > 0");
}

/// #sender: account-1
/// After all operations, patient should be able to see their own access logs.
function checkPatientCanSeeOwnLogs() public {
    uint256 tokenId = records[msg.sender].tokenId;
    uint256 count = getAccessLogCount(tokenId);
    Assert.greaterThan(count, uint256(0), "Patient should see at least one access log entry");
}


}
