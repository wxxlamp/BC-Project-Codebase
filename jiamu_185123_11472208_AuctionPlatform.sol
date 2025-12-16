// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract AuctionPlatform is ReentrancyGuard {
    struct Auction {
        address seller;
        address nftAddress;
        uint256 tokenId;

        // time window
        uint256 startTime;
        uint256 endTime;

        // english auction
        uint256 minBid;
        uint256 highestBid;
        address highestBidder;

        // dutch auction
        uint256 initialPrice;
        uint256 finalPrice;
        address dutchBuyer;

        bool isDutch;
        bool isActive;
    }

    uint256 public auctionCount;
    mapping(uint256 => Auction) public auctions;

    // refundable amounts for non-winning bidders in English auctions
    mapping(uint256 => mapping(address => uint256)) public pendingReturns;

    event EnglishAuctionCreated(
        uint256 indexed auctionId,
        address indexed seller,
        address indexed nftAddress,
        uint256 tokenId,
        uint256 startingBid,
        uint256 startTime,
        uint256 endTime
    );

    event DutchAuctionCreated(
        uint256 indexed auctionId,
        address indexed seller,
        address indexed nftAddress,
        uint256 tokenId,
        uint256 initialPrice,
        uint256 finalPrice,
        uint256 startTime,
        uint256 endTime
    );

    event BidPlaced(uint256 indexed auctionId, address indexed bidder, uint256 amount);
    event BidWithdrawn(uint256 indexed auctionId, address indexed bidder, uint256 amount);
    event DutchAccepted(uint256 indexed auctionId, address indexed buyer, uint256 pricePaid);
    event AuctionFinalized(uint256 indexed auctionId, address winner, uint256 amountPaid);

    constructor() {
        // no special logic for now
    }

    // ------------------------------------------------------------------------
    // Create English auction
    // ------------------------------------------------------------------------
    function createEnglishAuction(
        address nftAddress,
        uint256 tokenId,
        uint256 startingBid,
        uint256 duration
    ) external {
        require(duration > 0, "Invalid duration");

        IERC721 nft = IERC721(nftAddress);
        require(nft.ownerOf(tokenId) == msg.sender, "Not owner");
        require(
            nft.getApproved(tokenId) == address(this) ||
                nft.isApprovedForAll(msg.sender, address(this)),
            "Not approved"
        );

        auctionCount += 1;
        uint256 auctionId = auctionCount;

        Auction storage a = auctions[auctionId];
        a.seller = msg.sender;
        a.nftAddress = nftAddress;
        a.tokenId = tokenId;
        a.startTime = block.timestamp;
        a.endTime = block.timestamp + duration;
        a.minBid = startingBid;
        a.highestBid = 0;
        a.highestBidder = address(0);
        a.initialPrice = 0;
        a.finalPrice = 0;
        a.dutchBuyer = address(0);
        a.isDutch = false;
        a.isActive = true;

        nft.transferFrom(msg.sender, address(this), tokenId);

        emit EnglishAuctionCreated(
            auctionId,
            msg.sender,
            nftAddress,
            tokenId,
            startingBid,
            a.startTime,
            a.endTime
        );
    }

    // ------------------------------------------------------------------------
    // Create Dutch auction
    // ------------------------------------------------------------------------
    function createDutchAuction(
        address nftAddress,
        uint256 tokenId,
        uint256 initialPrice,
        uint256 finalPrice,
        uint256 duration
    ) external {
        require(duration > 0, "Invalid duration");
        require(initialPrice > finalPrice, "Initial <= final");

        IERC721 nft = IERC721(nftAddress);
        require(nft.ownerOf(tokenId) == msg.sender, "Not owner");
        require(
            nft.getApproved(tokenId) == address(this) ||
                nft.isApprovedForAll(msg.sender, address(this)),
            "Not approved"
        );

        auctionCount += 1;
        uint256 auctionId = auctionCount;

        Auction storage a = auctions[auctionId];
        a.seller = msg.sender;
        a.nftAddress = nftAddress;
        a.tokenId = tokenId;
        a.startTime = block.timestamp;
        a.endTime = block.timestamp + duration;
        a.minBid = 0;
        a.highestBid = 0;
        a.highestBidder = address(0);
        a.initialPrice = initialPrice;
        a.finalPrice = finalPrice;
        a.dutchBuyer = address(0);
        a.isDutch = true;
        a.isActive = true;

        nft.transferFrom(msg.sender, address(this), tokenId);

        emit DutchAuctionCreated(
            auctionId,
            msg.sender,
            nftAddress,
            tokenId,
            initialPrice,
            finalPrice,
            a.startTime,
            a.endTime
        );
    }

    // ------------------------------------------------------------------------
    // Helper: current Dutch price
    // ------------------------------------------------------------------------
    function getCurrentDutchPrice(uint256 auctionId) public view returns (uint256) {
        Auction storage a = auctions[auctionId];
        require(a.isDutch, "Not Dutch");

        if (!a.isActive) {
            if (a.dutchBuyer != address(0)) {
                // already sold, return paid price approximation
                return a.finalPrice;
            } else {
                return a.finalPrice;
            }
        }

        if (block.timestamp >= a.endTime) {
            return a.finalPrice;
        }

        uint256 elapsed = block.timestamp - a.startTime;
        uint256 duration = a.endTime - a.startTime;
        uint256 priceDiff = a.initialPrice - a.finalPrice;
        uint256 drop = (priceDiff * elapsed) / duration;

        uint256 price = a.initialPrice - drop;
        if (price < a.finalPrice) {
            price = a.finalPrice;
        }
        return price;
    }

    // ------------------------------------------------------------------------
    // Bid entry point
    // ------------------------------------------------------------------------
    function bid(uint256 auctionId) external payable nonReentrant {
        Auction storage a = auctions[auctionId];
        require(a.isActive, "Not active");

        if (a.isDutch) {
            _bidDutch(auctionId);
        } else {
            _bidEnglish(auctionId);
        }
    }

    // ------------------------------------------------------------------------
    // English bidding logic
    // ------------------------------------------------------------------------
    function _bidEnglish(uint256 auctionId) internal {
        Auction storage a = auctions[auctionId];

        require(block.timestamp < a.endTime, "Ended");
        require(msg.value >= a.minBid, "Below min");
        require(msg.value > a.highestBid, "Not higher");

        address prevBidder = a.highestBidder;
        uint256 prevBid = a.highestBid;

        if (prevBidder != address(0)) {
            pendingReturns[auctionId][prevBidder] += prevBid;
        }

        a.highestBid = msg.value;
        a.highestBidder = msg.sender;

        emit BidPlaced(auctionId, msg.sender, msg.value);
    }

    // ------------------------------------------------------------------------
    // Dutch bidding logic (accept current price)
    // ------------------------------------------------------------------------
    function _bidDutch(uint256 auctionId) internal {
        Auction storage a = auctions[auctionId];

        require(a.dutchBuyer == address(0), "Sold");

        uint256 price = getCurrentDutchPrice(auctionId);
        require(msg.value >= price, "Insufficient");

        a.isActive = false;
        a.dutchBuyer = msg.sender;

        // transfer NFT to buyer
        IERC721(a.nftAddress).transferFrom(address(this), msg.sender, a.tokenId);

        // pay seller
        (bool ok1, ) = payable(a.seller).call{value: price}("");
        require(ok1, "Payout failed");

        // refund extra
        uint256 refund = msg.value - price;
        if (refund > 0) {
            (bool ok2, ) = payable(msg.sender).call{value: refund}("");
            require(ok2, "Refund failed");
        }

        emit DutchAccepted(auctionId, msg.sender, price);
        emit AuctionFinalized(auctionId, msg.sender, price);
    }

    // ------------------------------------------------------------------------
    // Withdraw refundable bids (English)
    // ------------------------------------------------------------------------
    function withdrawBid(uint256 auctionId) external nonReentrant {
        uint256 amount = pendingReturns[auctionId][msg.sender];
        require(amount > 0, "Nothing to withdraw");

        pendingReturns[auctionId][msg.sender] = 0;

        (bool ok, ) = payable(msg.sender).call{value: amount}("");
        require(ok, "Withdraw failed");

        emit BidWithdrawn(auctionId, msg.sender, amount);
    }

    // ------------------------------------------------------------------------
    // Finalize auction
    // ------------------------------------------------------------------------
    function finalizeAuction(uint256 auctionId) external nonReentrant {
        Auction storage a = auctions[auctionId];
        require(a.isActive, "Already finalized");

        if (a.isDutch) {
            _finalizeDutch(auctionId);
        } else {
            _finalizeEnglish(auctionId);
        }
    }

    function _finalizeEnglish(uint256 auctionId) internal {
        Auction storage a = auctions[auctionId];
        require(block.timestamp >= a.endTime, "Not ended");

        a.isActive = false;

        if (a.highestBidder == address(0)) {
            // no bids: return NFT to seller
            IERC721(a.nftAddress).transferFrom(address(this), a.seller, a.tokenId);
            emit AuctionFinalized(auctionId, address(0), 0);
            return;
        }

        // transfer NFT to winner
        IERC721(a.nftAddress).transferFrom(
            address(this),
            a.highestBidder,
            a.tokenId
        );

        // pay seller
        (bool ok, ) = payable(a.seller).call{value: a.highestBid}("");
        require(ok, "Payout failed");

        emit AuctionFinalized(auctionId, a.highestBidder, a.highestBid);
    }

    function _finalizeDutch(uint256 auctionId) internal {
        Auction storage a = auctions[auctionId];

        require(block.timestamp >= a.endTime, "Not ended");
        require(a.dutchBuyer == address(0), "Already sold");

        a.isActive = false;

        IERC721(a.nftAddress).transferFrom(address(this), a.seller, a.tokenId);

        emit AuctionFinalized(auctionId, address(0), 0);
    }

    // ------------------------------------------------------------------------
    // View helper to match your proposal
    // ------------------------------------------------------------------------
    function getAuctionInfo(uint256 auctionId)
        external
        view
        returns (
            address seller,
            address nftAddress,
            uint256 tokenId,
            uint256 highestBid,
            address highestBidder,
            uint256 endTime,
            bool isDutch,
            bool isActive
        )
    {
        Auction storage a = auctions[auctionId];
        return (
            a.seller,
            a.nftAddress,
            a.tokenId,
            a.highestBid,
            a.highestBidder,
            a.endTime,
            a.isDutch,
            a.isActive
        );
    }
}
