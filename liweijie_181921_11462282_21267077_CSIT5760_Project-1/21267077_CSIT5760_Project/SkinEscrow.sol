// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

contract SkinEscrow {
    enum TradeStatus { Created, Funded, Delivered, Settled, Refunded }
    // fix：Introduced a target block time constant to approximate the conversion of seconds into block counts, 
    // reducing the need for direct comparisons using block.timestamp.
    uint256 public constant TARGET_BLOCK_TIME = 12; // Approximately 12 seconds per block (configured according to mainstream EVM chains); can be adjusted per chain during deployment.
    struct Trade {
        address seller;
        address buyer;
        uint256 price;
        uint256 itemHash; // Skin unique identifier
    
        TradeStatus status;
        uint256 deadline; // Timeout;fix： deadline(second) => deadline(Block height)
    }

    uint256 public  tradeCounter;
    mapping(uint256 => Trade) public trades;
    uint256 private constant DAY= 3600*24;
    address public oracle; // robot/oracle address
    address public immutable owner;// fix: immutable, cannot be changed after construction

    event TradeCreated(uint256 tradeId, address seller, address buyer, uint256 price, uint256 itemHash);
    event TradeFunded(uint256 tradeId, address buyer);
    event TradeDelivered(uint256 tradeId, uint256 itemHash);
    event TradeSettled(uint256 tradeId, address seller);
    event TradeRefunded(uint256 tradeId, address buyer);
    event OracleUpdated(address newOracle); // fix:add OracleUpdated event
    modifier onlyOracle() {
        require(msg.sender == oracle, "Only oracle can call");
        _;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call");
        _;
    }

    constructor(address initialOracle) {
        require(initialOracle != address(0), "Oracle cannot be zero"); // add zero address check
        oracle = initialOracle;
        owner = msg.sender;
    }
    function generateSkinKey(uint256 skinId, uint256 patternId, uint256 wear) private pure returns (uint256) {
    return uint256(keccak256(abi.encodePacked(skinId, patternId, wear)));
}

    // seller create a trade
    function createTrade(
        address buyer,
        uint256 price, 
        uint256 deadlineDAY,
        uint256 skinId,
        uint256 patternId,
        uint256 wear
    ) external returns(uint256){
        tradeCounter++;
        uint256 itemHash = generateSkinKey(skinId, patternId, wear) ;
        //Convert seconds to approximate block count to avoid directly comparing timestamps.
        uint256 deadlineBlocks = deadlineDAY*DAY / TARGET_BLOCK_TIME;
        require(deadlineBlocks > 0, "Invalid deadline"); // To prevent 0 from causing immediate expiration
        trades[tradeCounter] = Trade({
            seller: msg.sender,
            buyer: buyer,
            price: price,
            itemHash:itemHash,
            status: TradeStatus.Created,
            deadline: block.number + deadlineBlocks
        });
        
        emit TradeCreated(tradeCounter, msg.sender, buyer, price, itemHash);
        return tradeCounter;
    }

    // buyer desposit
    function fundTrade(uint256 tradeId) external payable {
        Trade storage trade = trades[tradeId];
        require(msg.sender == trade.buyer, "Only buyer can fund");
        require(trade.status == TradeStatus.Created, "Trade not in Created state");
        require(msg.value == trade.price, "Incorrect payment amount");

        trade.status = TradeStatus.Funded;
        emit TradeFunded(tradeId, msg.sender);
    }

    // Oracle confirms skin delivery
    function confirmDelivery(uint256 tradeId) external onlyOracle {
        Trade storage trade = trades[tradeId];
        require(trade.status == TradeStatus.Funded, "Trade not funded");
        require(block.number <= trade.deadline, "Trade expired");

        trade.status = TradeStatus.Delivered;
        emit TradeDelivered(tradeId, trade.itemHash);
    }

    // transfer funds to sller
    function settleTrade(uint256 tradeId) external onlyOracle {
        Trade storage trade = trades[tradeId];
        require(trade.status == TradeStatus.Delivered, "Trade not delivered");

        trade.status = TradeStatus.Settled;
        emit TradeSettled(tradeId, trade.seller);
        payable(trade.seller).transfer(trade.price);
        // (bool success, ) = payable(trade.seller).call{value: trade.price}("");
        // require(success, "Transfer failed");
    }
    
    // Refund to buyer after timeout
    function refundTrade(uint256 tradeId) external {
        Trade storage trade = trades[tradeId];
        require(trade.status == TradeStatus.Funded, "Trade not funded");
        require(block.number > trade.deadline, "Deadline not passed");

        trade.status = TradeStatus.Refunded;
        emit TradeRefunded(tradeId, trade.buyer);//fix:emit first and then transfer
        payable(trade.buyer).transfer(trade.price);
        
    }

    // owner update Oracle
    function updateOracle(address newOracle) external onlyOwner {
        require(newOracle != address(0), "Oracle cannot be zero"); // fix:check 0 address.
        oracle = newOracle;
        emit OracleUpdated(newOracle); 
    }
}
