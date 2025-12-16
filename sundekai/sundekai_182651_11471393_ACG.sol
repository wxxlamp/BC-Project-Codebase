// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts@4.9.3/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts@4.9.3/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts@4.9.3/access/Ownable.sol";
import "@openzeppelin/contracts@4.9.3/utils/Counters.sol";
import "@openzeppelin/contracts@4.9.3/utils/Strings.sol";

contract ACGNFTPlatform is ERC721, ERC721URIStorage, Ownable {
    using Counters for Counters.Counter;
    using Strings for uint256;
    
    // 计数器
    Counters.Counter private _collectionIds;
    Counters.Counter private _tokenIds;
    
    // 平台参数
    uint256 public baseRentPrice;
    uint256 public platformFeePercent; // 以百分比表示，例如 5 表示 5%
    
    // NFT集合结构
    struct NFTCollection {
        uint256 id;
        string name;
        string ipfsMetadata;
        uint256[] rarityDistribution;
        uint256 totalSupply;
        uint256 mintedCount;
        uint256 mintPrice;
        address creator;
        uint256 validUntil; // 有效期截止时间戳
        bool active;
        uint256 createdAt;
    }
    
    // NFT结构
    struct NFTToken {
        uint256 tokenId;
        uint256 collectionId;
        uint256 rarity;
        uint256 createdAt;
    }
    
    // 映射
    mapping(uint256 => NFTCollection) public collections;
    mapping(uint256 => NFTToken) public tokens;
    mapping(uint256 => uint256) public tokenPrices; // tokenId => 价格
    mapping(uint256 => bool) public listedForSale; // tokenId => 是否上架
    
    // 事件
    event CollectionCreated(uint256 indexed collectionId, string name, address creator);
    event CollectionRentPaid(uint256 indexed collectionId, uint256 months, uint256 validUntil);
    event NFTMinted(uint256 indexed tokenId, uint256 indexed collectionId, address owner, uint256 rarity);
    event NFTListed(uint256 indexed tokenId, uint256 price);
    event NFTUnlisted(uint256 indexed tokenId);
    event NFTPurchased(uint256 indexed tokenId, address buyer, uint256 price);
    event NFTTransferred(uint256 indexed tokenId, address from, address to);
    event NFTBurned(uint256 indexed tokenId);
    
    // 构造函数
    constructor(uint256 _baseRentPrice, uint256 _platformFeePercent) ERC721("ACG NFT", "ACGNFT") {
        require(_platformFeePercent <= 100, "Platform fee cannot exceed 100%");
        baseRentPrice = _baseRentPrice;
        platformFeePercent = _platformFeePercent;
    }
    
    // 创建NFT集合
    function createNFTCollection(
        string memory collectionName,
        string memory ipfsMetadata,
        uint256[] memory rarityDistribution,
        uint256 totalSupply,
        uint256 mintPrice
    ) public returns (uint256) {
        
        require(rarityDistribution.length <= 5, "Number of rarity must be no more than 5");
        uint256 sum;
        for (uint256 i = 0; i < rarityDistribution.length; i++) {
            sum += rarityDistribution[i];
        }
        require(sum == 100, "Rarity distribution must sum to 100");
        
        _collectionIds.increment();
        uint256 collectionId = _collectionIds.current();
        
        collections[collectionId] = NFTCollection({
            id: collectionId,
            name: collectionName,
            ipfsMetadata: ipfsMetadata,
            rarityDistribution: rarityDistribution,
            totalSupply: totalSupply,
            mintedCount: 0,
            mintPrice: mintPrice,
            creator: msg.sender,
            validUntil: 0, // 未支付租金时为0
            active: false, // 需要支付租金后才激活
            createdAt: block.timestamp
        });
        
        emit CollectionCreated(collectionId, collectionName, msg.sender);
        return collectionId;
    }
    
    // 支付集合租金
    function payCollectionRent(uint256 collectionId, uint256 months) public payable {
        require(collections[collectionId].creator == msg.sender, "Only creator can pay rent");
        require(months > 0, "Months must be greater than 0");
        require(months <= 24, "Months must be no greater than 24");
        
        uint256 rentAmount = baseRentPrice * months;
        require(msg.value >= rentAmount, "Insufficient rent payment");
        
        // 延长有效期
        uint256 currentTime = block.timestamp;
        uint256 newValidUntil = collections[collectionId].validUntil > currentTime 
            ? collections[collectionId].validUntil + (months * 30 days)
            : currentTime + (months * 30 days);
        
        collections[collectionId].validUntil = newValidUntil;
        collections[collectionId].active = true;
        
        // 退还多余金额
        if (msg.value > rentAmount) {
            Address.sendValue(payable(msg.sender), msg.value - rentAmount);
        }
        
        emit CollectionRentPaid(collectionId, months, newValidUntil);
    }
    
    // 铸造NFT
    function mintNFT(uint256 collectionId) public payable returns (uint256) {
        NFTCollection storage collection = collections[collectionId];
        
        require(collection.active, "Collection is not active");
        require(collection.validUntil > block.timestamp, "Collection rent expired");
        require(collection.mintedCount < collection.totalSupply, "Collection supply exhausted");
        require(msg.value >= collection.mintPrice, "Insufficient minting fee");
        
        // 检查稀有度分布
        require(collection.rarityDistribution.length > 0, "Invalid rarity distribution");
        
        // 生成随机稀有度
        uint256 random = uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender, collection.mintedCount))) % 100;
        uint256 rarity = 0;
        uint256 cumulative = 0;
        
        for (uint256 i = 0; i < collection.rarityDistribution.length; i++) {
            cumulative += collection.rarityDistribution[i];
            if (random < cumulative) {
                rarity = i;
                break;
            }
        }
        
        // 创建NFT
        _tokenIds.increment();
        uint256 tokenId = _tokenIds.current();
        
        _mint(msg.sender, tokenId);
        
        // 设置Token URI
        string memory tokenURIString = string(abi.encodePacked(collection.ipfsMetadata, "/", tokenId.toString()));
        _setTokenURI(tokenId, tokenURIString);
        
        // 存储NFT信息
        tokens[tokenId] = NFTToken({
            tokenId: tokenId,
            collectionId: collectionId,
            rarity: rarity,
            createdAt: block.timestamp
        });
        
        collection.mintedCount++;
        
        // 检查集合是否过期
        if (collection.validUntil <= block.timestamp) {
            collection.active = false;
        }

        // 分配收益（这里简化为直接转给创建者）
        uint256 platformFee = (collection.mintPrice * platformFeePercent) / 100;
        uint256 creatorEarnings = collection.mintPrice - platformFee;
        
        payable(collection.creator).transfer(creatorEarnings);
        // 平台费用留在合约中，可由owner提取
        
        // 退还多余金额
        if (msg.value > collection.mintPrice) {
            Address.sendValue(payable(msg.sender), msg.value - collection.mintPrice);
        }
        
        emit NFTMinted(tokenId, collectionId, msg.sender, rarity);

        return tokenId;
    }
    
    // 购买NFT（从市场）
    function purchaseNFT(uint256 tokenId, uint256 expectedPrice) public payable {
        require(listedForSale[tokenId], "NFT is not listed for sale");
        require(ownerOf(tokenId) != msg.sender, "You already own this NFT");
        
        uint256 price = tokenPrices[tokenId];
        require(msg.value >= price, "Insufficient payment");
        
        address seller = ownerOf(tokenId);
        
        // 支付给卖家（扣除平台费用）
        uint256 platformFee = (price * platformFeePercent) / 100;
        uint256 sellerEarnings = price - platformFee;
        
        require(price == expectedPrice, "Price changed");

        // 转移NFT所有权
        _transfer(seller, msg.sender, tokenId);
        
        payable(seller).transfer(sellerEarnings);
        // 平台费用留在合约中
        
        // 清除上架信息
        listedForSale[tokenId] = false;
        tokenPrices[tokenId] = 0;
        
        // 退还多余金额
        if (msg.value > price) {
            Address.sendValue(payable(msg.sender), msg.value - price);
        }
        
        emit NFTPurchased(tokenId, msg.sender, price);
    }
    
    // 上架NFT出售
    function listNFTForSale(uint256 tokenId, uint256 price) public {
        require(ownerOf(tokenId) == msg.sender, "You don't own this NFT");
        require(price > 0, "Price must be greater than 0");
        
        listedForSale[tokenId] = true;
        tokenPrices[tokenId] = price;
        
        emit NFTListed(tokenId, price);
    }
    
    // 下架NFT
    function unlistNFT(uint256 tokenId) public {
        require(ownerOf(tokenId) == msg.sender, "You don't own this NFT");

        require(listedForSale[tokenId], "Token is not on sale");
        listedForSale[tokenId] = false;
        tokenPrices[tokenId] = 0;

        emit NFTUnlisted(tokenId);
    }

    // 转移NFT
    function transferNFT(address to, uint256 tokenId) public {
        require(to != address(0), "Cannot transfer to zero address");
        require(ownerOf(tokenId) == msg.sender, "You don't own this NFT");
        
        // 如果NFT已上架，取消上架
        if (listedForSale[tokenId]) {
            listedForSale[tokenId] = false;
            tokenPrices[tokenId] = 0;

            emit NFTUnlisted(tokenId);
        }
        
        _transfer(msg.sender, to, tokenId);
        
        emit NFTTransferred(tokenId, msg.sender, to);
    }
    
    // 获取NFT所有者
    function getNFTOwner(uint256 tokenId) public view returns (address) {
        return ownerOf(tokenId);
    }
    
    // 获取NFT元数据
    function getNFTMetadata(uint256 tokenId) public view returns (string memory) {
        return tokenURI(tokenId);
    }
    
    // 销毁NFT
    function burnNFT(uint256 tokenId) public {
        require(ownerOf(tokenId) == msg.sender, "You don't own this NFT");
        
        // 如果NFT已上架，取消上架
        if (listedForSale[tokenId]) {
            listedForSale[tokenId] = false;
            tokenPrices[tokenId] = 0;

            emit NFTUnlisted(tokenId);
        }
        
        _burn(tokenId);
        
        // 清理数据
        delete tokens[tokenId];
        
        emit NFTBurned(tokenId);
    }
    
    // 提取平台费用
    function withdrawPlatformFees() public onlyOwner {
        Address.sendValue(payable(owner()), address(this).balance);
    }
    
    // 获取collection
    function getCollection(uint256 collectionId) public view returns (NFTCollection memory) {
        NFTCollection storage storageCollection = collections[collectionId];
        return NFTCollection({
            id: storageCollection.id,
            name: storageCollection.name,
            ipfsMetadata: storageCollection.ipfsMetadata,
            rarityDistribution: storageCollection.rarityDistribution,
            totalSupply: storageCollection.totalSupply,
            mintedCount: storageCollection.mintedCount,
            mintPrice: storageCollection.mintPrice,
            creator: storageCollection.creator,
            validUntil: storageCollection.validUntil,
            active: storageCollection.active,
            createdAt: storageCollection.createdAt
        });
    }

    // 获取token
    function getToken(uint256 tokenId) public view returns (NFTToken memory) {
        NFTToken storage storageToken = tokens[tokenId];
        return NFTToken({
            tokenId: storageToken.tokenId,
            collectionId: storageToken.collectionId,
            rarity: storageToken.rarity,
            createdAt: storageToken.createdAt
        });
    }

    // 重写父类函数
    function _burn(uint256 tokenId) internal override(ERC721, ERC721URIStorage) {
        super._burn(tokenId);
    }
    
    function tokenURI(uint256 tokenId) public view override(ERC721, ERC721URIStorage) returns (string memory) {
        return super.tokenURI(tokenId);
    }
    
    function supportsInterface(bytes4 interfaceId) public view override(ERC721, ERC721URIStorage) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
}