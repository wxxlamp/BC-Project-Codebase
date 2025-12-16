// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import "remix_tests.sol";     // Remix built-in testing library
import "remix_accounts.sol";  // Provides test accounts
import "../contracts/MahjongToken.sol";
import "../contracts/MahjongSystem.sol";

contract MahjongSystemTest {
    MahjongToken token;
    MahjongSystem system;
    address acc0;
    address acc1;
    address acc2;
    address acc3;

    function beforeAll() public {
        acc0 = address(this);
        acc1 = TestsAccounts.getAccount(0);
        acc2 = TestsAccounts.getAccount(1);
        acc3 = TestsAccounts.getAccount(2);

        // Deploy contract — constructor sets owner as admin
        token = new MahjongToken();
        system = new MahjongSystem();

        system.setTokenContract(payable(token));
        token.addAdmin(address(system));
        token.changeBalance(acc0, 100);
        token.changeBalance(acc1, 100);
        token.changeBalance(acc2, 100);
        token.changeBalance(acc3, 100);
    }

    function testCreateSession() public {
        uint256 session = system.createSession(acc0, acc1, acc2, acc3, 10);
        uint256 sessionBase;
        (sessionBase, , ) = system.sessionInfo(session);
        Assert.equal(sessionBase, 10, "wrong value in session base");
    }

    function testRecordChiHu() public {
        uint256 session = system.createSession(acc0, acc1, acc2, acc3, 5);
        system.recordChiHu(session, acc0, acc1, 1);
        system.sessionInfo(session);
        string memory _status;
        (, _status, ) = system.sessionInfo(session);
        Assert.equal(_status, "locked", "wrong value in status after testRecordChihu");
    }

    function testRecordSelfDrawn() public {
        uint256 session = system.createSession(acc0, acc1, acc2, acc3, 5);
        system.recordSelfDrawn(session, acc0, 1);
        system.sessionInfo(session);
        string memory _status;
        (, _status, ) = system.sessionInfo(session);
        Assert.equal(_status, "locked", "wrong value in status after testRecordChihu");
    }

    function testWithdraw() public {
        uint256 session = system.createSession(acc0, acc1, acc2, acc3, 5);
        system.recordSelfDrawn(session, acc0, 1);
        system.sessionInfo(session);
        system.withdrawLastHistory(session);
        string memory _status;
        (, _status, ) = system.sessionInfo(session);
        Assert.equal(_status, "open", "wrong value in status after withdrawLastHistory");
    }
}