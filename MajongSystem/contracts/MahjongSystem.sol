// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import "./MahjongToken.sol";

contract MahjongSystem {
    // session status
    enum status {
        open, 
        locked,
        close
    }

    event sessionCreated(
        uint256 sessionID,
        address user1, 
        address user2, 
        address user3, 
        address user4, 
        uint256 base
    );

    event sessionClosed(
        uint256 sessionID,
        address sender
    );

    event recordSelfDrawnEvent(
        uint256 sessionID,
        address winner,
        uint256 times
    );

    event recordChiHuEvent(
        uint256 sessionID,
        address winner,
        address loser,
        uint256 times
    );

    event withdrawEvent(
        uint256 sessionID,
        address sender
    );

    event voteEvent(
        uint256 sessionID,
        address sender
    );

    event finishRoundEvent(
        uint256 sessionId
    );

    receive() external payable {
        token.addTokens(msg.sender, msg.value);
    }

    fallback() external payable {
        token.addTokens(msg.sender, msg.value);
    }

    /// @dev withdraw token and give back ETH
    function withdraw(uint256 amount) external {
        uint256 balance = address(msg.sender).balance;
        require(balance >= amount, "No ETH to withdraw");
        (bool success, ) = msg.sender.call{value: balance}("");
        token.burnTokens(msg.sender, amount);
        require(success, "Transfer failed");
    }

    // self-increased session id
    uint256 private totalSession;

    // session history
    mapping(uint256 => string[]) private sessionHistory;

    // session user
    mapping(uint256 => address[]) private sessionUsers;

    // session status
    mapping(uint256 => status) private sessionStatus;

    // session base
    mapping(uint256 => uint256) private sessionBase;

    // session voted
    mapping(uint256 => mapping(address => bool)) private sessionVoted;

    // session token locked
    mapping(uint256 => mapping(address => int256)) private sessionTokenLocked;

    // token contract
    MahjongToken private token;

    constructor() {}

    function setTokenContract(address payable tokenContract) external {
        token = MahjongToken(tokenContract);
    }

    /// @dev create a mahjong game session
    function createSession(address user1, address user2, address user3, address user4, uint256 base) external returns (uint256) {
        require(base > 0, "base must larger than 0");
        require(user1 != address(0) && token.balanceOf(user1) >= base, "user1 is zero address or donot have enough balance");
        require(user2 != address(0) && token.balanceOf(user2) >= base, "user2 is zero address or donot have enough balance");
        require(user3 != address(0) && token.balanceOf(user3) >= base, "user3 is zero address or donot have enough balance");
        require(user4 != address(0) && token.balanceOf(user4) >= base, "user4 is zero address or donot have enough balance");
        totalSession += 1;
        uint256 sessionID = totalSession;
        sessionBase[sessionID] = base;
        sessionStatus[sessionID] = status.open;
        sessionUsers[sessionID].push(user1);
        sessionUsers[sessionID].push(user2);
        sessionUsers[sessionID].push(user3);
        sessionUsers[sessionID].push(user4);
        sessionHistory[sessionID].push("session created");
        emit sessionCreated(sessionID, user1, user2, user3, user4, base);
        return sessionID;
    }

    // @dev check if the user in session
    function _isInUsers(uint256 session, address user) private view returns(bool) {
        require(sessionBase[session] != 0, "session not exist");
        return sessionUsers[session][0] == user || sessionUsers[session][1] == user || sessionUsers[session][2] == user || sessionUsers[session][3] == user; 
    }

    // @dev return session base, status and history
    function sessionInfo(uint256 session) public view returns(uint256, string memory, string[] memory) {
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        string memory _status;
        if (sessionStatus[session] == status.close) {
            _status = "close";
        } else if (sessionStatus[session] == status.open) {
            _status = "open";
        } else {
            _status = "locked";
        }
        return (sessionBase[session], _status, sessionHistory[session]);
    }

    // @dev return last history
    function getLastHistory(uint256 session) public view returns(string memory) {
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        return sessionHistory[session][sessionHistory[session].length - 1];
    }

    function _checkBalance(address winner, address user, uint256 amount) private view returns(bool) {
        return (winner == user || token.balanceOf(user) >= amount);
    }

    function _checkBalanceSelfDrawn(uint256 session, address winner, uint256 amount) private view returns(bool) {
        for (uint256 i = 0; i < 4; i++) {
            if (!_checkBalance(winner, sessionUsers[session][i], amount)) {
                return false;
            }
        }
        return true;
    }

    // @dev record round-----end with chi hu
    function recordChiHu(uint256 session, address winner, address loser, uint256 times) public {
        uint256 amount = times * sessionBase[session];
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        require(sessionStatus[session] != status.locked, "session is locked");
        require(sessionStatus[session] != status.close, "session is close");
        require(_checkBalance(winner, loser, amount), "loser does not have enough balance");
        sessionVoted[session][msg.sender] = true;
        sessionStatus[session] = status.locked;
        string memory record = string.concat(
                    addressToString(loser), 
                    " => ", 
                    addressToString(winner),
                    " value: ",
                    uintToString(amount),
                    "; ");
        sessionTokenLocked[session][winner] = int256(amount);
        sessionTokenLocked[session][loser] = -int256(amount);
        token.burnTokens(loser, amount);
        sessionHistory[session].push(record);
    }

    // @dev record round-----end with self drawn
    function recordSelfDrawn(uint256 session, address winner, uint256 times) public {
        uint256 amount = times * sessionBase[session];
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        require(sessionStatus[session] != status.locked, "session is locked");
        require(sessionStatus[session] != status.close, "session is close");
        require(_checkBalanceSelfDrawn(session, winner, amount), "someone does not have enough balance");
        sessionVoted[session][msg.sender] = true;
        sessionStatus[session] = status.locked;
        string memory record = "";
        for (uint256 i = 0; i < 4; i++) {
            if (winner == sessionUsers[session][i]) {
                sessionTokenLocked[session][winner] = int256(amount * 3);
            } else {
                sessionTokenLocked[session][sessionUsers[session][i]] = -int256(amount);
                token.burnTokens(sessionUsers[session][i], amount);
                record = string.concat(
                    record, 
                    addressToString(sessionUsers[session][i]), 
                    " => ", 
                    addressToString(winner),
                    " value: ",
                    uintToString(amount),
                    "; ");
            }
        }
        sessionHistory[session].push(record);
        emit recordSelfDrawnEvent(session, winner, times);
    }
    
    // @dev withdraw last history
    function withdrawLastHistory(uint256 session) external {
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        require(sessionStatus[session] != status.open, "session is open");
        require(sessionStatus[session] != status.close, "session is close");
        for (uint256 i = 0; i < 4; i++) {
            address user = sessionUsers[session][i];
            sessionVoted[session][user] = false;
            if (sessionTokenLocked[session][user] < 0) {
                token.addTokens(user, uint256(-sessionTokenLocked[session][user]));
            }
            sessionTokenLocked[session][user] = 0;
        }
        sessionStatus[session] = status.open;
        sessionHistory[session].pop();
        emit withdrawEvent(session, msg.sender);
    }

    function _checkAllVoted(uint256 session) private view returns(bool) {
        for (uint256 i = 0; i < 4; i++) {
            address user = sessionUsers[session][i];
            if (!sessionVoted[session][user]) {
                return false;
            } 
        }
        return true;
    }

    // @dev close session
    function closeSession(uint256 session) external {
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        require(sessionStatus[session] != status.close, "session is close");
        require(sessionStatus[session] != status.locked, "session is locked");
        sessionStatus[session] = status.close;
        emit sessionClosed(session, msg.sender);
        sessionHistory[session].push("close");
    }

    // @dev vote for last history, if all user voted, then finish the round
    function vote(uint256 session) external {
        require(sessionBase[session] != 0, "session not exist");
        require(_isInUsers(session, msg.sender), "you are not in this session");
        require(sessionStatus[session] != status.open, "session is open");
        require(sessionStatus[session] != status.close, "session is close");
        require(!sessionVoted[session][msg.sender], "you have voted");
        sessionVoted[session][msg.sender] = true;
        emit voteEvent(session, msg.sender);
        if (!_checkAllVoted(session)) {
            return;
        }
        for (uint256 i = 0; i < 4; i++) {
            address user = sessionUsers[session][i];
            sessionVoted[session][user] = false;
            if (sessionTokenLocked[session][user] > 0) {
                token.addTokens(user, uint256(sessionTokenLocked[session][user]));
            }
            sessionTokenLocked[session][user] = 0;
        }
        sessionStatus[session] = status.open;
        emit finishRoundEvent(session);
    }

    function uintToString(uint256 value) internal pure returns (string memory) {
        if (value == 0) return "0";
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits -= 1;
            buffer[digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }

    function addressToString(address _addr) internal pure returns (string memory) {
        bytes32 value = bytes32(uint256(uint160(_addr)));
        bytes memory alphabet = "0123456789abcdef";
        bytes memory chars = new bytes(42); // "0x" + 40 hex chars
        chars[0] = "0";
        chars[1] = "x";
        for (uint256 i = 0; i < 20; i++) {
            chars[2 + i * 2] = alphabet[uint8(value[i] >> 4)];
            chars[2 + i * 2 + 1] = alphabet[uint8(value[i] & 0x0f)];
        }
        return string(chars);
    }
}