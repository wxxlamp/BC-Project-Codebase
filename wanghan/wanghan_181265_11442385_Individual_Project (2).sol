// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 
 */
contract LuckyRedPacketToken is ERC20, ERC20Burnable, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    constructor() ERC20("LuckyRedPacket Token", "LRP") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        
     
        _mint(msg.sender, 10000 * 10**decimals());
    }

    function mint(address to, uint256 amount) public onlyRole(MINTER_ROLE) {
        _mint(to, amount);
    }
}


contract LuckyRedPacket is AccessControl {
    bytes32 public constant WITHDRAWER_ROLE = keccak256("WITHDRAWER_ROLE");

    LuckyRedPacketToken public immutable token;

    address public owner;
    uint256 public totalAmount;       
    uint256 public totalCount;        // 
    uint256 public luckyAmount;       // 
    uint256 public smallAmount;       // 
    uint256 public remaining;         // 
    bool public ended = false;

    mapping(address => uint256) public claimed;  // 
    address[] public players;

    event RedPacketCreated(address indexed owner, uint256 totalAmount, uint256 count);
    event Grabbed(address indexed player, uint256 amount, bool isLucky);
    event RedPacketEnded(address indexed closer, uint256 remainingTokens);

       constructor(
        address _token,
        uint256 _count,
        uint256 _luckyAmount
      
    ) {
        require(_count > 1, "At least 2 packets");
        require(_luckyAmount > 0, "Lucky amount > 0");
        require(_token != address(0), "Invalid token");

        token = LuckyRedPacketToken(_token);
        owner = msg.sender;
        totalCount = _count;
        remaining = _count;
        luckyAmount = _luckyAmount;


        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(WITHDRAWER_ROLE, msg.sender);

        emit RedPacketCreated(msg.sender, 0, _count); // 

    }



    function activateRedPacket() external onlyRole(DEFAULT_ADMIN_ROLE) {
      //  require(smallAmount == 0, "Already activated"); // 
        
        uint256 balance = token.balanceOf(address(this));
       // require(balance >= luckyAmount + (_count - 1), "Not enough tokens");

        totalAmount = balance;
        smallAmount = (balance - luckyAmount) / (totalCount - 1);

        emit RedPacketCreated(msg.sender, totalAmount, totalCount);
    }
    //
    function grab() external {
        require(!ended, "Red packet ended");
        require(claimed[msg.sender] == 0, "Already grabbed");
        require(remaining > 0, "No packets left");

        uint256 amount;
        bool isLucky = false;

        if (remaining == 1) {
            
            amount = luckyAmount;
            isLucky = true;
        } else {
            
            uint256 random = uint256(
                keccak256(abi.encodePacked(block.timestamp, block.prevrandao, msg.sender, remaining))
            );
            if (random % remaining == 0) {
                amount = luckyAmount;
                isLucky = true;
            } else {
                amount = smallAmount;
            }
        }

        remaining--;
        claimed[msg.sender] = amount;
        players.push(msg.sender);

        if (remaining == 0) {
            ended = true;
            emit RedPacketEnded(msg.sender, token.balanceOf(address(this)));
        }

        token.transfer(msg.sender, amount);
        emit Grabbed(msg.sender, amount, isLucky);
    }


    function emergencyWithdraw() external onlyRole(WITHDRAWER_ROLE) {
        require(!ended, "Already ended");
        ended = true;
        uint256 left = token.balanceOf(address(this));
        token.transfer(owner, left);
        emit RedPacketEnded(msg.sender, left);
    }

    // ）
    function getInfo() external view returns (
        uint256 totalAmountDeposited,   //
        uint256 totalPackets,           // 
        uint256 packetsLeft,            // 
        uint256 luckyPrize,             // 
        uint256 smallPrize,             // 
        uint256 claimedCount,           // 
        bool    isEnded,                // 
        address tokenAddress            // 
    ) {
        uint256 deposited = totalAmount > 0 
            ? totalAmount 
            : luckyAmount + smallAmount * (totalCount - 1); // 

        return (
            deposited,
            totalCount,
            remaining,
            luckyAmount,
            smallAmount,
            players.length,
            ended,
            address(token)
        );
    }
    function getMyPrize(address user) external view returns (uint256) {
        return claimed[user];
    }
}