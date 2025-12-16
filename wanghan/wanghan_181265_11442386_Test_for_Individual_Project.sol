// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;


contract TestUtils {
    address public sender;

    modifier prank(address _sender) {
        sender = _sender;
        _;
        sender = address(0);
    }

    function startPrank(address _sender) public { sender = _sender; }
    function stopPrank() public { sender = address(0); }

    function tryCall(address target, bytes memory data) public returns (bool success, bytes memory ret) {
        (success, ret) = target.call(abi.encodePacked(data, sender));
    }
}


contract SimpleToken {
    string public name = "LuckyRedPacketToken";
    string public symbol = "LRT";
    uint8 public decimals = 18;

    mapping(address => uint256) public balanceOf;

    event Transfer(address indexed from, address indexed to, uint256 value);

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        require(balanceOf[msg.sender] >= amount, "Insufficient balance");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        emit Transfer(msg.sender, to, amount);
        return true;
    }
}

contract LuckyRedPacket {
    SimpleToken public immutable token;

    uint256 public immutable totalCount;
    uint256 public immutable luckyAmount;
    uint256 public smallAmount;
    uint256 public totalAmount;

    uint256 public claimedCount;
    bool public ended;

    mapping(address => bool) public hasGrabbed;

    event Grabbed(address indexed user, uint256 amount, bool isLucky);
    event RedPacketEnded(uint256 remaining);

    constructor(address _token, uint256 _totalCount, uint256 _luckyAmount) {
        require(_totalCount > 1, "Count >= 2");
        token = SimpleToken(_token);
        totalCount = _totalCount;
        luckyAmount = _luckyAmount;
    }

    /
    function activateRedPacket() external {
        require(smallAmount == 0, "Already activated");
        uint256 balance = token.balanceOf(address(this));
       // require(balance >= luckyAmount + (totalCount - 1, "Not enough tokens");

        totalAmount = balance;
        smallAmount = (balance - luckyAmount) / (totalCount - 1);
    }

    function grab() external {
        require(!ended, "Red packet ended");
        require(!hasGrabbed[msg.sender], "Already grabbed");
        require(claimedCount < totalCount, "No packets left");

        hasGrabbed[msg.sender] = true;
        claimedCount++;

        bool isLucky = (claimedCount == totalCount); // 最后一个是大奖
        uint256 amount = isLucky ? luckyAmount : smallAmount;

        if (isLucky) {
            ended = true;
            emit RedPacketEnded(token.balanceOf(address(this)) - amount); // 剩余应为0
        }

        token.transfer(msg.sender, amount);
        emit Grabbed(msg.sender, amount, isLucky);
    }

    function getInfo() external view returns (
        uint256 totalAmountDeposited,
        uint256 totalPackets,
        uint256 packetsLeft,
        uint256 luckyPrize,
        uint256 smallPrize,
        uint256 claimed,
        bool isEnded,
        address tokenAddr
    ) {
        return (
            totalAmount,
            totalCount,
            totalCount - claimedCount,
            luckyAmount,
            smallAmount,
            claimedCount,
            ended,
            address(token)
        );
    }
}


contract LuckyRedPacketOnChainTest is TestUtils {
    SimpleToken token;
    LuckyRedPacket redpacket;

    address owner = address(0xAAAA);
    address[5] players = [
        address(0x1111),
        address(0x2222),
        address(0x3333),
        address(0x4444),
        address(0x5555)
    ];

    uint256 constant TOTAL_COUNT  = 5;
    uint256 constant LUCKY_AMOUNT = 100 ether;
    uint256 constant TOTAL_TOKENS = 300 ether; // 100 + 4×50

    function setUp() public {
        startPrank(owner);

        token = new SimpleToken();
        redpacket = new LuckyRedPacket(address(token), TOTAL_COUNT, LUCKY_AMOUNT);

        token.mint(address(redpacket), TOTAL_TOKENS);
        redpacket.activateRedPacket(); // smallAmount = 50 ether

        stopPrank();
    }

    // TC01
    function testCreateSuccess() public {
        assertEq(redpacket.totalCount(), 5);
        assertEq(redpacket.luckyAmount(), 100 ether);
        assertEq(redpacket.smallAmount(), 50 ether);
        assertEq(redpacket.totalAmount(), 300 ether);
        assertFalse(redpacket.ended());
    }

    // TC02
    function testCannotGrabTwice() public {
        startPrank(players[0]);
        redpacket.grab();
        stopPrank();

        startPrank(players[0]);
        (bool ok, ) = tryCall(address(redpacket), abi.encodeCall(LuckyRedPacket.grab, ()));
        assertFalse(ok);
        stopPrank();
    }

    // TC03
    function testLastPlayerGetsLuckyPrize() public {
        for (uint i = 0; i < 4; i++) {
            startPrank(players[i]);
            redpacket.grab();
            stopPrank();
        }

        uint256 balBefore = token.balanceOf(players[4]);
        startPrank(players[4]);
        redpacket.grab();
        stopPrank();

        assertEq(token.balanceOf(players[4]) - balBefore, LUCKY_AMOUNT);
        assertTrue(redpacket.ended());
    }

    // TC04
    function testAllTokensDistributed() public {
        for (uint i = 0; i < 5; i++) {
            startPrank(players[i]);
            redpacket.grab();
            stopPrank();
        }
        assertEq(token.balanceOf(address(redpacket)), 0);
        assertTrue(redpacket.ended());
    }

    // TC05
    function testGetInfoCorrectAfterTwoGrabs() public {
        startPrank(players[0]); redpacket.grab(); stopPrank();
        startPrank(players[1]); redpacket.grab(); stopPrank();

        (
            uint256 totalAmt,
            uint256 totalPkts,
            uint256 left,
            uint256 lucky,
            uint256 small,
            uint256 claimed,
            bool isEnd,
            address tk
        ) = redpacket.getInfo();

        assertEq(totalAmt, 300 ether);
        assertEq(totalPkts, 5);
        assertEq(left, 3);
        assertEq(lucky, 100 ether);
        assertEq(small, 50 ether);
        assertEq(claimed, 2);
        assertFalse(isEnd);
        assertEq(tk, address(token));
    }


    function assertEq(uint256 a, uint256 b) internal pure { require(a == b, "assertEq failed"); }
    function assertEq(address a, address b) internal pure { require(a == b, "assertEq address failed"); }
    function assertTrue(bool condition) internal pure { require(condition, "assertTrue failed"); }
    function assertFalse(bool condition) internal pure { require(!condition, "assertFalse failed"); }
}