// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

contract TennisTournament {
    // Contract state variables
    address public admin;
    uint256 public entryFee;
    uint256 public totalPrizePool;
    bool public registrationOpen;
    bool public tournamentStarted;
    bool public prizesDistributed;
    
    // Player related
    address[] public players;
    mapping(address => bool) public isRegistered;
    
    // Tournament related
    uint256 public currentRound;
    address public champion;
    
    // Match bracket structure: round => matchID => match info
    struct Match {
        address player1;
        address player2;
        address reportedWinner;     // Winner according to the reporter
        uint256 winnerScore;        // Winner's score
        uint256 loserScore;         // Loser's score
        address reporter;           // Who reported the score
        bool bothReported;          // Whether both players have reported
        address winner;             // Actual winner (determined by contract)
        bool disputed;              // Whether the match is in dispute
    }
    
    mapping(uint256 => mapping(uint256 => Match)) public matches;
    mapping(uint256 => uint256) public matchesPerRound;
    
    // Prize distribution
    uint256[] public prizeDistribution;
    
    // Events
    event PlayerRegistered(address player);
    event TournamentStarted(uint256 playerCount);
    event ResultSubmitted(uint256 round, uint256 matchId, address player, address reportedWinner, uint256 winnerScore, uint256 loserScore);
    event MatchDecided(uint256 round, uint256 matchId, address winner);
    event ChampionshipDecided(address champion);
    event PrizesDistributed();
    event MatchDisputed(uint256 round, uint256 matchId);
    
    // Modifiers
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can call this");
        _;
    }
    
    modifier duringRegistration() {
        require(registrationOpen, "Registration is closed");
        _;
    }
    
    modifier afterRegistration() {
        require(!registrationOpen && tournamentStarted, "Tournament not started");
        _;
    }
    
    // Constructor
    constructor(uint256 _entryFee) {
        admin = msg.sender;
        entryFee = _entryFee;
        registrationOpen = true;
        tournamentStarted = false;
        prizesDistributed = false;
        currentRound = 0;
        
        // Set prize distribution: Champion 50%, Runner-up 30%, Two semi-finalists 10% each
        prizeDistribution = [50, 30, 10, 10];
    }
    
    // Player registration function
    function register() external payable duringRegistration {
        require(msg.value == entryFee, "Incorrect entry fee");
        require(!isRegistered[msg.sender], "Already registered");
        
        players.push(msg.sender);
        isRegistered[msg.sender] = true;
        totalPrizePool += msg.value;
        
        emit PlayerRegistered(msg.sender);
    }
    
    // Finalize the matchup table
    function finalizeMatchupTable(address[] memory _players) external onlyAdmin {
        require(registrationOpen, "Registration already closed");
        require(_players.length >= 2, "Need at least 2 players");
        
        // Check if player count is power of 2
        uint256 n = _players.length;
        require(n & (n - 1) == 0, "Player count must be power of 2");
        
        // Close registration and start tournament
        registrationOpen = false;
        tournamentStarted = true;
        
        // Verify all players are registered
        for (uint i = 0; i < _players.length; i++) {
            require(isRegistered[_players[i]], "Player not registered");
        }
        
        players = _players;
        currentRound = 1;
        
        // Initialize first round matches
        initializeFirstRound();
        
        emit TournamentStarted(players.length);
    }
    
    // Initialize first round matches
    function initializeFirstRound() private {
        uint256 matchCount = players.length / 2;
        matchesPerRound[1] = matchCount;
        
        for (uint256 i = 0; i < matchCount; i++) {
            matches[1][i] = Match({
                player1: players[i * 2],
                player2: players[i * 2 + 1],
                reportedWinner: address(0),
                winnerScore: 0,
                loserScore: 0,
                reporter: address(0),
                bothReported: false,
                winner: address(0),
                disputed: false
            });
        }
    }
    
    // Submit match result - with explicit winner specification
    function submitResult(
        uint256 _round,
        uint256 _matchId,
        address _reportedWinner,    // Who the reporter thinks won
        uint256 _winnerScore,
        uint256 _loserScore
    ) external afterRegistration {
        Match storage match_ = matches[_round][_matchId];
        require(_round == currentRound, "Can only submit for current round");
        require(
            msg.sender == match_.player1 || msg.sender == match_.player2,
            "Not a player in this match"
        );
        require(match_.winner == address(0), "Match already decided");
        require(!match_.disputed, "Match is in dispute, need arbitration");
        require(
            _reportedWinner == match_.player1 || _reportedWinner == match_.player2,
            "Reported winner must be a player in this match"
        );
        require(_winnerScore > _loserScore, "Winner score must be greater than loser score");
        require(_reportedWinner != msg.sender || _winnerScore > _loserScore, "If reporting yourself as winner, your score must be higher");
        
        if (match_.reporter == address(0)) {
            // First reporter
            match_.reportedWinner = _reportedWinner;
            match_.winnerScore = _winnerScore;
            match_.loserScore = _loserScore;
            match_.reporter = msg.sender;
        } else {
            // Second reporter - check if reports match completely
            if (match_.reportedWinner == _reportedWinner && 
                match_.winnerScore == _winnerScore && 
                match_.loserScore == _loserScore) {
                // Reports match exactly, automatically decide winner
                match_.bothReported = true;
                match_.winner = _reportedWinner;
                
                emit MatchDecided(_round, _matchId, _reportedWinner);
                advanceTournament(_round, _matchId, _reportedWinner);
            } else {
                // Reports don't match, enter dispute state
                match_.disputed = true;
                emit MatchDisputed(_round, _matchId);
            }
        }
        
        emit ResultSubmitted(_round, _matchId, msg.sender, _reportedWinner, _winnerScore, _loserScore);
    }
    
    // Advance tournament progress
    function advanceTournament(uint256 _round, uint256 _matchId, address winner) private {
        // If this is the final match
        if (matchesPerRound[_round] == 1) {
            champion = winner;
            emit ChampionshipDecided(champion);
        } else {
            // Advance to next round
            advanceToNextRound(_round, _matchId, winner);
            checkRoundCompletion(_round);
        }
    }
    
    // Advance winner to next round
    function advanceToNextRound(uint256 _round, uint256 _matchId, address winner) private {
        uint256 nextRound = _round + 1;
        uint256 nextMatchId = _matchId / 2;
        
        // Initialize next round if it doesn't exist
        if (matchesPerRound[nextRound] == 0) {
            matchesPerRound[nextRound] = matchesPerRound[_round] / 2;
            
            // Initialize all matches for next round
            for (uint256 i = 0; i < matchesPerRound[nextRound]; i++) {
                matches[nextRound][i] = Match({
                    player1: address(0),
                    player2: address(0),
                    reportedWinner: address(0),
                    winnerScore: 0,
                    loserScore: 0,
                    reporter: address(0),
                    bothReported: false,
                    winner: address(0),
                    disputed: false
                });
            }
        }
        
        Match storage nextMatch = matches[nextRound][nextMatchId];
        
        if (_matchId % 2 == 0) {
            nextMatch.player1 = winner;
        } else {
            nextMatch.player2 = winner;
        }
    }
    
    // Check if a round is completed
    function checkRoundCompletion(uint256 _round) private {
        uint256 decidedMatches = 0;
        
        for (uint256 i = 0; i < matchesPerRound[_round]; i++) {
            if (matches[_round][i].winner != address(0)) {
                decidedMatches++;
            }
        }
        
        // If all matches in the round are decided, advance to next round
        if (decidedMatches == matchesPerRound[_round]) {
            currentRound = _round + 1;
        }
    }
    
    // Arbitrate a disputed match
    function arbitrateMatch(
        uint256 _round,
        uint256 _matchId,
        address _winner
    ) external onlyAdmin afterRegistration {
        Match storage match_ = matches[_round][_matchId];
        require(match_.disputed, "Match not in dispute");
        require(
            _winner == match_.player1 || _winner == match_.player2,
            "Winner must be a player in this match"
        );
        
        match_.winner = _winner;
        match_.disputed = false;
        
        emit MatchDecided(_round, _matchId, _winner);
        
        // Advance the winner
        advanceTournament(_round, _matchId, _winner);
    }
    
    // Distribute prizes to winners
    function distributePrizes() external {
        require(champion != address(0), "Tournament not finished");
        require(!prizesDistributed, "Prizes already distributed");
        
        prizesDistributed = true;
        
        // Distribute champion prize (50%)
        uint256 championPrize = totalPrizePool * prizeDistribution[0] / 100;
        payable(champion).transfer(championPrize);
        
        emit PrizesDistributed();
    }
    
    // View tournament information
    function getTournamentInfo() external view returns (
        uint256 prizePool,
        uint256 _currentRound,
        uint256 playerCount,
        address _champion
    ) {
        return (
            totalPrizePool,
            currentRound,
            players.length,
            champion
        );
    }
    
    // Get detailed match information
    function getMatchInfo(uint256 _round, uint256 _matchId) external view returns (
        address player1,
        address player2,
        address reportedWinner,
        uint256 winnerScore,
        uint256 loserScore,
        address reporter,
        bool bothReported,
        address winner,
        bool disputed
    ) {
        Match storage match_ = matches[_round][_matchId];
        return (
            match_.player1,
            match_.player2,
            match_.reportedWinner,
            match_.winnerScore,
            match_.loserScore,
            match_.reporter,
            match_.bothReported,
            match_.winner,
            match_.disputed
        );
    }
    
    // Get all registered players
    function getAllPlayers() external view returns (address[] memory) {
        return players;
    }
    
    // Get number of matches in current round
    function getCurrentRoundMatchCount() external view returns (uint256) {
        return matchesPerRound[currentRound];
    }
    
    // Get contract balance (for testing)
    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }
    
    // Emergency refund function (admin only)
    function emergencyRefund() external onlyAdmin {
        require(!tournamentStarted, "Tournament already started");
        require(address(this).balance > 0, "No funds to refund");
        
        uint256 refundAmount = address(this).balance;
        payable(admin).transfer(refundAmount);
    }
}