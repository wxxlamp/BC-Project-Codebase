// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// ============ Interface IVotingSystem ============
interface IVotingSystem {
    event PollCreated(uint256 pollId, string title);
    event VoterRegistered(address voter);
    event Voted(address voter, uint256 pollId, uint256 optionIndex);
    event PollOpened(uint256 pollId);
    event PollClosed(uint256 pollId);
    
    error OnlyAdmin();
    error OnlyRegisteredVoter();
    error PollNotOpen();
    error AlreadyVoted();
    error InvalidPollId();
    error InvalidOptionIndex();
    error PollAlreadyOpen();
    error PollAlreadyClosed();
    
    function createPoll(string memory title, string[] memory options) external;
    function registerVoter(address voter) external;
    function openPoll(uint256 pollId) external;
    function closePoll(uint256 pollId) external;
    function vote(uint256 pollId, uint256 optionIndex) external;
    
    function getPoll(uint256 pollId) external view returns (
        string memory title,
        string[] memory options,
        uint256[] memory voteCounts,
        bool isOpen,
        uint256 totalVotes
    );
    function hasVoted(address voter, uint256 pollId) external view returns (bool);
    function getTotalPolls() external view returns (uint256);
    function isRegisteredVoter(address voter) external view returns (bool);
}

// ============ Main Contract VotingSystem ============
contract VotingSystem is IVotingSystem {
    address public admin;
    uint256 private _pollCount;
    
    struct Poll {
        string title;
        string[] options;
        uint256[] voteCounts;
        bool isOpen;
        mapping(address => bool) hasVoted;
        uint256 totalVotes;
    }
    
    mapping(uint256 => Poll) private _polls;
    mapping(address => bool) private _registeredVoters;
    
    modifier onlyAdmin() {
        if (msg.sender != admin) revert OnlyAdmin();
        _;
    }
    
    modifier onlyRegisteredVoter() {
        if (!_registeredVoters[msg.sender]) revert OnlyRegisteredVoter();
        _;
    }
    
    modifier pollExists(uint256 pollId) {
        if (pollId >= _pollCount) revert InvalidPollId();
        _;
    }
    
    modifier pollIsOpen(uint256 pollId) {
        if (!_polls[pollId].isOpen) revert PollNotOpen();
        _;
    }
    
    modifier hasNotVoted(uint256 pollId) {
        if (_polls[pollId].hasVoted[msg.sender]) revert AlreadyVoted();
        _;
    }
    
    constructor() {
        admin = msg.sender;
    }
    
    function createPoll(string memory title, string[] memory options) 
        external 
        onlyAdmin 
    {
        require(options.length >= 2, "At least 2 options required");
        
        uint256 pollId = _pollCount;
        Poll storage newPoll = _polls[pollId];
        
        newPoll.title = title;
        newPoll.options = options;
        newPoll.voteCounts = new uint256[](options.length);
        newPoll.isOpen = false;
        newPoll.totalVotes = 0;
        
        _pollCount++;
        emit PollCreated(pollId, title);
    }
    
    function registerVoter(address voter) external onlyAdmin {
        require(!_registeredVoters[voter], "Already registered");
        _registeredVoters[voter] = true;
        emit VoterRegistered(voter);
    }
    
    function openPoll(uint256 pollId) 
        external 
        onlyAdmin 
        pollExists(pollId) 
    {
        Poll storage poll = _polls[pollId];
        require(!poll.isOpen, "Poll already open");
        poll.isOpen = true;
        emit PollOpened(pollId);
    }
    
    function closePoll(uint256 pollId) 
        external 
        onlyAdmin 
        pollExists(pollId) 
    {
        Poll storage poll = _polls[pollId];
        require(poll.isOpen, "Poll already closed");
        poll.isOpen = false;
        emit PollClosed(pollId);
    }
    
    function vote(uint256 pollId, uint256 optionIndex) 
        external 
        onlyRegisteredVoter
        pollExists(pollId)
        pollIsOpen(pollId)
        hasNotVoted(pollId)
    {
        Poll storage poll = _polls[pollId];
        
        if (optionIndex >= poll.options.length) {
            revert InvalidOptionIndex();
        }
        
        poll.hasVoted[msg.sender] = true;
        poll.voteCounts[optionIndex]++;
        poll.totalVotes++;
        
        emit Voted(msg.sender, pollId, optionIndex);
    }
    
    function getPoll(uint256 pollId) 
        external 
        view 
        pollExists(pollId)
        returns (
            string memory title,
            string[] memory options,
            uint256[] memory voteCounts,
            bool isOpen,
            uint256 totalVotes
        )
    {
        Poll storage poll = _polls[pollId];
        return (
            poll.title,
            poll.options,
            poll.voteCounts,
            poll.isOpen,
            poll.totalVotes
        );
    }
    
    function hasVoted(address voter, uint256 pollId) 
        external 
        view 
        pollExists(pollId)
        returns (bool) 
    {
        return _polls[pollId].hasVoted[voter];
    }
    
    function getTotalPolls() external view returns (uint256) {
        return _pollCount;
    }
    
    function isRegisteredVoter(address voter) external view returns (bool) {
        return _registeredVoters[voter];
    }
    
    function getPollTitle(uint256 pollId) 
        external 
        view 
        pollExists(pollId)
        returns (string memory) 
    {
        return _polls[pollId].title;
    }
    
    function getPollOptions(uint256 pollId) 
        external 
        view 
        pollExists(pollId)
        returns (string[] memory) 
    {
        return _polls[pollId].options;
    }
    
    function getVoteCounts(uint256 pollId) 
        external 
        view 
        pollExists(pollId)
        returns (uint256[] memory) 
    {
        return _polls[pollId].voteCounts;
    }
    
    function isPollOpen(uint256 pollId) 
        external 
        view 
        pollExists(pollId)
        returns (bool) 
    {
        return _polls[pollId].isOpen;
    }
}