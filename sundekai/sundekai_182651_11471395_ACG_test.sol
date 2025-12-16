// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol"; // 导入 Remix 测试框架
import "remix_accounts.sol";
import "../contracts/ACG.sol";

contract ACGNFTPlatformTest {
    ACGNFTPlatform platform;
    
    // 定义测试地址
    address owner;
    address creator;
    address buyer;
    address buyer2;
    
    // 初始化设置
    function beforeAll() public {
        owner = address(this);
        creator = address(0x123);
        buyer = address(0x456);
        buyer2 = address(0x789);
        
        // 部署合约
        platform = new ACGNFTPlatform(0.01 ether, 5);
    }
    
    // 测试 1: 合约部署和初始化
    function testContractDeployment() public {
        // 验证基础租金
        uint256 baseRent = platform.baseRentPrice();
        Assert.equal(baseRent, 0.01 ether, "Base rent price should be 0.01 ether");
        
        // 验证平台费用百分比
        uint256 feePercent = platform.platformFeePercent();
        Assert.equal(feePercent, 5, "Platform fee percent should be 5%");
        
        // 验证合约所有者
        address contractOwner = platform.owner();
        Assert.equal(contractOwner, owner, "Contract owner should be deployer");
    }
    
    // 测试 2: 创建 NFT 集合
    function testCreateCollection() public {
        // 准备测试数据
        string memory collectionName = "Test Collection";
        string memory ipfsMetadata = "ipfs://test123";
        
        uint256[] memory rarityDistribution = new uint256[](3);
        rarityDistribution[0] = 70; // 70%
        rarityDistribution[1] = 25; // 25%
        rarityDistribution[2] = 5;  // 5%
        
        uint256 totalSupply = 100;
        uint256 mintPrice = 0.1 ether;
        
        // 模拟不同地址调用 - 使用 tx.origin 和 msg.sender
        // 注意：在 Remix 测试中，我们可以直接调用合约函数，msg.sender 就是测试合约地址
        
        // 为了模拟不同用户，我们可以将合约作为代理，但这在 Remix 测试中比较复杂
        // 这里我们主要测试功能逻辑，权限测试在单独的函数中进行
        uint256 collectionId = platform.createNFTCollection(
            collectionName,
            ipfsMetadata,
            rarityDistribution,
            totalSupply,
            mintPrice
        );
        
        Assert.equal(collectionId, 1, "First collection ID should be 1");
        
        // 通过 getCollection 获取集合信息
        ACGNFTPlatform.NFTCollection memory collection = platform.getCollection(collectionId);
        
        Assert.equal(collection.name, collectionName, "Collection name should match");
        Assert.equal(collection.totalSupply, totalSupply, "Total supply should match");
        Assert.equal(collection.mintPrice, mintPrice, "Mint price should match");
        Assert.equal(collection.creator, address(this), "Creator should be test contract");
        Assert.equal(collection.active, false, "Collection should be inactive initially");
    }
    
    // 测试 3: 支付集合租金
    /// #value: 1 ether
    function testPayCollectionRent() public payable {
        // 首先创建集合
        uint256[] memory rarityDistribution = new uint256[](2);
        rarityDistribution[0] = 80;
        rarityDistribution[1] = 20;
        
        uint256 collectionId = platform.createNFTCollection(
            "Rent Test Collection",
            "ipfs://renttest",
            rarityDistribution,
            50,
            0.05 ether
        );
        
        // 支付租金 - 1个月
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        
        ACGNFTPlatform.NFTCollection memory collection = platform.getCollection(collectionId);
        
        Assert.equal(collection.active, true, "Collection should be active after paying rent");
        Assert.greaterThan(collection.validUntil, block.timestamp, "Valid until should be in the future");
    }
    
    // 测试 4: 铸造 NFT
    function testMintNFT() public payable {
        // 创建集合并支付租金
        uint256[] memory rarityDistribution = new uint256[](2);
        rarityDistribution[0] = 80;
        rarityDistribution[1] = 20;
        
        uint256 collectionId = platform.createNFTCollection(
            "Mint Test Collection",
            "ipfs://minttest",
            rarityDistribution,
            10,
            0.05 ether
        );
        
        // 支付租金
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        
        // 铸造 NFT
        uint256 tokenId = platform.mintNFT{value: 0.05 ether}(collectionId);
        
        Assert.equal(tokenId, 1, "First token ID should be 1");
        
        // 验证 NFT 所有权
        address nftOwner = platform.ownerOf(tokenId);
        Assert.equal(nftOwner, address(this), "NFT should be owned by test contract");
        
        // 验证 NFT 信息
        ACGNFTPlatform.NFTToken memory token = platform.getToken(tokenId);
        Assert.equal(token.collectionId, collectionId, "Token should belong to correct collection");
        Assert.ok(token.rarity < 2, "Rarity should be 0 or 1 based on distribution");
    }
    
    // 测试 5: 上架 NFT 出售
    function testListNFTForSale() public payable {
        // 创建集合并铸造 NFT
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Sale Test Collection",
            "ipfs://saletest",
            rarityDistribution,
            5,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        uint256 tokenId = platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 上架 NFT
        uint256 salePrice = 0.2 ether;
        platform.listNFTForSale(tokenId, salePrice);
        
        // 验证上架状态
        bool isListed = platform.listedForSale(tokenId);
        uint256 price = platform.tokenPrices(tokenId);
        
        Assert.equal(isListed, true, "NFT should be listed for sale");
        Assert.equal(price, salePrice, "NFT price should be set correctly");
    }
    
    // 测试 6: 转移 NFT
    function testTransferNFT() public payable {
        // 创建集合并铸造 NFT
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Transfer Test Collection",
            "ipfs://transfertest",
            rarityDistribution,
            5,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        uint256 tokenId = platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 上架 NFT（测试转移时自动取消上架）
        platform.listNFTForSale(tokenId, 0.2 ether);
        
        // 创建一个接收地址
        address receiver = address(0x999);
        
        // 转移 NFT
        platform.transferNFT(receiver, tokenId);
        
        // 验证所有权转移
        address newOwner = platform.ownerOf(tokenId);
        Assert.equal(newOwner, receiver, "NFT should be transferred to receiver");
        
        // 验证上架状态已清除
        bool isListed = platform.listedForSale(tokenId);
        Assert.equal(isListed, false, "NFT should be delisted after transfer");
    }
    
    // 测试 7: 获取 NFT 元数据
    function testGetNFTMetadata() public payable {
        // 创建集合并铸造 NFT
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        string memory ipfsMetadata = "ipfs://metadatatest";
        uint256 collectionId = platform.createNFTCollection(
            "Metadata Test Collection",
            ipfsMetadata,
            rarityDistribution,
            5,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        uint256 tokenId = platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 获取元数据
        string memory metadata = platform.getNFTMetadata(tokenId);
        
        // 验证元数据格式
        string memory expectedPrefix = string(abi.encodePacked(ipfsMetadata, "/"));
        bytes memory metadataBytes = bytes(metadata);
        bytes memory prefixBytes = bytes(expectedPrefix);
        
        bool hasPrefix = true;
        for (uint i = 0; i < prefixBytes.length; i++) {
            if (i >= metadataBytes.length || metadataBytes[i] != prefixBytes[i]) {
                hasPrefix = false;
                break;
            }
        }
        
        Assert.equal(hasPrefix, true, "Metadata should start with IPFS URI");
    }
    
    // 测试 8: 销毁 NFT
    function testBurnNFT() public payable {
        // 创建集合并铸造 NFT
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Burn Test Collection",
            "ipfs://burntest",
            rarityDistribution,
            5,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        uint256 tokenId = platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 上架 NFT（测试销毁时自动取消上架）
        platform.listNFTForSale(tokenId, 0.2 ether);
        
        // 销毁 NFT
        platform.burnNFT(tokenId);
        
        // 验证 NFT 已销毁（尝试获取所有者会失败）
        bool success;
        bytes memory result;
        
        (success, result) = address(platform).call(
            abi.encodeWithSignature("ownerOf(uint256)", tokenId)
        );
        
        // ownerOf 函数在 token 不存在时会 revert，所以 success 为 false
        Assert.equal(success, false, "Should revert when querying burned token");
    }
    
    // 测试 9: 提取平台费用
    function testWithdrawPlatformFees() public payable {
        // 创建集合并铸造 NFT 来产生平台费用
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Fee Test Collection",
            "ipfs://feetest",
            rarityDistribution,
            5,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        
        // 铸造 NFT，产生平台费用
        platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 获取合约当前余额
        uint256 contractBalanceBefore = address(platform).balance;
        Assert.ok(contractBalanceBefore > 0, "Contract should have some balance");
        
        // 提取平台费用
        platform.withdrawPlatformFees();
        
        // 验证合约余额
        uint256 contractBalanceAfter = address(platform).balance;
        Assert.equal(contractBalanceAfter, 0, "Contract balance should be 0 after withdrawal");
    }
    
    // 测试 10: 错误情况 - 创建集合时稀有度分布总和不为100
    function testInvalidRarityDistribution() public {
        uint256[] memory invalidRarity = new uint256[](3);
        invalidRarity[0] = 50;
        invalidRarity[1] = 30;
        invalidRarity[2] = 10; // 总和 90，应该失败
        
        bool success;
        bytes memory result;
        
        (success, result) = address(platform).call(
            abi.encodeWithSignature(
                "createNFTCollection(string,string,uint256[],uint256,uint256)",
                "Invalid Collection",
                "ipfs://invalid",
                invalidRarity,
                100,
                0.1 ether
            )
        );
        
        // 应该失败
        Assert.equal(success, false, "Should revert when rarity distribution doesn't sum to 100");
    }
    
    // 测试 11: 错误情况 - 铸造时集合未激活
    function testMintFromInactiveCollection() public payable {
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Inactive Test Collection",
            "ipfs://inactive",
            rarityDistribution,
            10,
            0.05 ether
        );
        
        // 不支付租金，直接尝试铸造（应该失败）
        bool success;
        bytes memory result;
        
        (success, result) = address(platform).call{value: 0.05 ether}(
            abi.encodeWithSignature("mintNFT(uint256)", collectionId)
        );
        
        Assert.equal(success, false, "Should revert when minting from inactive collection");
    }
    
    // 测试 12: 错误情况 - 铸造时支付金额不足
    function testMintWithInsufficientPayment() public payable {
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Payment Test Collection",
            "ipfs://paymenttest",
            rarityDistribution,
            10,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        
        // 尝试用不足的金额铸造（应该失败）
        bool success;
        bytes memory result;
        
        (success, result) = address(platform).call{value: 0.01 ether}(
            abi.encodeWithSignature("mintNFT(uint256)", collectionId)
        );
        
        Assert.equal(success, false, "Should revert when payment is insufficient");
    }
    
    // 测试 13: 下架 NFT
    function testUnlistNFT() public payable {
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        uint256 collectionId = platform.createNFTCollection(
            "Unlist Test Collection",
            "ipfs://unlisttest",
            rarityDistribution,
            5,
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        uint256 tokenId = platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 上架 NFT
        platform.listNFTForSale(tokenId, 0.2 ether);
        
        // 验证上架状态
        bool isListedBefore = platform.listedForSale(tokenId);
        Assert.equal(isListedBefore, true, "NFT should be listed before unlisting");
        
        // 下架 NFT
        platform.unlistNFT(tokenId);
        
        // 验证下架状态
        bool isListedAfter = platform.listedForSale(tokenId);
        uint256 priceAfter = platform.tokenPrices(tokenId);
        
        Assert.equal(isListedAfter, false, "NFT should not be listed after unlisting");
        Assert.equal(priceAfter, 0, "NFT price should be 0 after unlisting");
    }
    
    // 测试 14: 集合供应量耗尽
    function testCollectionSupplyExhausted() public payable {
        uint256[] memory rarityDistribution = new uint256[](1);
        rarityDistribution[0] = 100;
        
        // 创建只有 1 个供应的集合
        uint256 collectionId = platform.createNFTCollection(
            "Limited Collection",
            "ipfs://limited",
            rarityDistribution,
            1, // 只有 1 个供应
            0.05 ether
        );
        
        platform.payCollectionRent{value: 0.01 ether}(collectionId, 1);
        
        // 铸造第一个 NFT（应该成功）
        platform.mintNFT{value: 0.05 ether}(collectionId);
        
        // 尝试铸造第二个 NFT（应该失败）
        bool success;
        bytes memory result;
        
        (success, result) = address(platform).call{value: 0.05 ether}(
            abi.encodeWithSignature("mintNFT(uint256)", collectionId)
        );
        
        Assert.equal(success, false, "Should revert when collection supply is exhausted");
    }
    
    // 辅助函数：接收以太币（用于测试）
    receive() external payable {}
}