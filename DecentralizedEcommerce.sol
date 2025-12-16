// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

// Import IERC20 interface for token support
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

// Decentralized E-Commerce Marketplace
// Fully on-chain peer-to-peer trading platform
contract DecentralizedEcommerce {
    address public owner;
    uint256 public productCount = 0;
    uint256 public orderCount = 0;
    
    // Auto-confirmation period (30 days in seconds)
    uint256 public constant AUTO_CONFIRM_DELAY = 30 days;
    bool public contractStopped = false;

    enum ProductStatus { Available, Sold, Disputed, Refunded }
    enum OrderStatus { Pending, Confirmed, Shipped, Delivered, Disputed, Refunded, AutoConfirmed }

    struct Product {
        uint256 id;
        address payable seller;
        string name;
        string description;
        uint256 price;
        ProductStatus status;
        uint256 createdAt;
        uint256 category; // 0 = uncategorized, 1-10 = different categories
    }

    struct Order {
        uint256 id;
        uint256 productId;
        address buyer;
        address seller;
        uint256 amount;
        OrderStatus status;
        uint256 createdAt;
        uint256 shippedAt; // Timestamp when order was shipped
        bool buyerConfirmed;
        bool sellerConfirmed;
        string trackingInfo; // Optional tracking information
    }

    struct SellerStats {
        uint256 totalRating;
        uint256 ratingCount;
        uint256 totalSales;
        uint256 totalRevenue;
    }

    struct DisputeInfo {
        bool active;
        address raisedBy;
        uint256 raisedAt;
        string reason;
    }

    mapping(uint256 => Product) public products;
    mapping(uint256 => Order) public orders;
    mapping(uint256 => DisputeInfo) public productDisputes; // productId -> DisputeInfo
    mapping(address => SellerStats) public sellerStats;
    mapping(address => uint256) public userTransactionCount;
    mapping(uint256 => uint256) public productToLatestOrder; // productId -> latest orderId
    mapping(address => uint256) public sellerEscrow; // Funds held for each seller
    mapping(address => mapping(address => bool)) public hasRated; // buyer -> seller -> has rated

    // Events
    event ProductListed(uint256 indexed id, string name, uint256 price, address indexed seller);
    event ProductPurchased(uint256 indexed productId, uint256 indexed orderId, address indexed buyer);
    event OrderStatusChanged(uint256 indexed orderId, OrderStatus status);
    event DisputeRaised(uint256 indexed productId, address indexed raisedBy, string reason);
    event DisputeResolved(uint256 indexed productId, bool refundApproved, address indexed resolver);
    event ProductRefunded(uint256 indexed productId, address indexed buyer, uint256 amount);
    event SellerRated(address indexed seller, address indexed rater, uint256 rating);
    event OrderAutoConfirmed(uint256 indexed orderId);
    event FundsReleased(uint256 indexed orderId, address indexed recipient, uint256 amount);
    event ContractStopped(bool stopped);
    event FundsWithdrawn(address indexed token, address indexed to, uint256 amount);

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }

    modifier notStopped() {
        require(!contractStopped, "Contract is stopped");
        _;
    }

    modifier productExists(uint256 _productId) {
        require(_productId > 0 && _productId <= productCount, "Product does not exist");
        _;
    }

    modifier orderExists(uint256 _orderId) {
        require(_orderId > 0 && _orderId <= orderCount, "Order does not exist");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    // Seller lists a product for sale
    function listProduct(
        string memory _name,
        string memory _description,
        uint256 _price,
        uint256 _category
    ) public notStopped {
        require(_price > 0, "Price must be greater than zero");
        require(bytes(_name).length > 0, "Product name cannot be empty");
        
        productCount++;
        products[productCount] = Product({
            id: productCount,
            seller: payable(msg.sender),
            name: _name,
            description: _description,
            price: _price,
            status: ProductStatus.Available,
            createdAt: block.timestamp,
            category: _category
        });

        emit ProductListed(productCount, _name, _price, msg.sender);
    }

    // Buyer purchases a product
    function purchaseProduct(uint256 _productId) 
        public 
        payable 
        notStopped
        productExists(_productId) 
    {
        Product storage product = products[_productId];
        
        require(product.status == ProductStatus.Available, "Product is not available");
        require(msg.value == product.price, "Incorrect payment amount");
        require(msg.sender != product.seller, "Seller cannot buy own product");

        orderCount++;
        orders[orderCount] = Order({
            id: orderCount,
            productId: _productId,
            buyer: msg.sender,
            seller: product.seller,
            amount: msg.value,
            status: OrderStatus.Pending,
            createdAt: block.timestamp,
            shippedAt: 0,
            buyerConfirmed: false,
            sellerConfirmed: false,
            trackingInfo: ""
        });

        product.status = ProductStatus.Sold;
        productToLatestOrder[_productId] = orderCount;

        userTransactionCount[msg.sender]++;
        sellerStats[product.seller].totalSales++;

        emit ProductPurchased(_productId, orderCount, msg.sender);
        emit OrderStatusChanged(orderCount, OrderStatus.Pending);
    }

    // Seller confirms shipment
    function confirmShipment(uint256 _orderId, string memory _trackingInfo) 
        public 
        notStopped
        orderExists(_orderId) 
    {
        Order storage order = orders[_orderId];
        
        require(msg.sender == order.seller, "Only seller can confirm shipment");
        require(order.status == OrderStatus.Pending, "Invalid order status");

        order.sellerConfirmed = true;
        order.status = OrderStatus.Shipped;
        order.shippedAt = block.timestamp;
        order.trackingInfo = _trackingInfo;

        emit OrderStatusChanged(_orderId, OrderStatus.Shipped);
    }

    // Buyer confirms delivery
    function confirmDelivery(uint256 _orderId) 
        public 
        notStopped
        orderExists(_orderId) 
    {
        Order storage order = orders[_orderId];
        
        require(msg.sender == order.buyer, "Only buyer can confirm delivery");
        require(order.status == OrderStatus.Shipped, "Order not shipped yet");

        order.buyerConfirmed = true;
        order.status = OrderStatus.Delivered;

        // Release funds to seller
        _releaseFunds(_orderId, payable(order.seller));

        emit OrderStatusChanged(_orderId, OrderStatus.Delivered);
    }

    // Auto-confirm delivery after 30 days
    function autoConfirmDelivery(uint256 _orderId) 
        public 
        notStopped
        orderExists(_orderId) 
    {
        Order storage order = orders[_orderId];
        
        require(order.status == OrderStatus.Shipped, "Order must be shipped");
        require(order.shippedAt > 0, "Shipment time not recorded");
        require(block.timestamp >= order.shippedAt + AUTO_CONFIRM_DELAY, "Auto-confirm period not reached");

        order.status = OrderStatus.AutoConfirmed;
        
        // Release funds to seller
        _releaseFunds(_orderId, payable(order.seller));

        emit OrderAutoConfirmed(_orderId);
        emit OrderStatusChanged(_orderId, OrderStatus.AutoConfirmed);
    }

    // Internal function to release funds
    function _releaseFunds(uint256 _orderId, address payable _recipient) internal {
        Order storage order = orders[_orderId];
        
        require(address(this).balance >= order.amount, "Insufficient contract balance");
        
        (bool success, ) = _recipient.call{value: order.amount}("");
        require(success, "Fund transfer failed");
        
        sellerStats[_recipient].totalRevenue += order.amount;
        
        emit FundsReleased(_orderId, _recipient, order.amount);
    }

    // Raise a dispute for a product
    function raiseDispute(uint256 _productId, string memory _reason) 
        public 
        notStopped
        productExists(_productId) 
    {
        uint256 orderId = productToLatestOrder[_productId];
        require(orderId > 0, "No order found for this product");
        
        Order storage order = orders[orderId];
        require(order.productId == _productId, "Order-product mismatch");
        
        require(
            msg.sender == order.buyer || msg.sender == order.seller,
            "Only buyer or seller can raise dispute"
        );
        
        require(!productDisputes[_productId].active, "Dispute already active for this product");

        productDisputes[_productId] = DisputeInfo({
            active: true,
            raisedBy: msg.sender,
            raisedAt: block.timestamp,
            reason: _reason
        });

        Product storage product = products[_productId];
        product.status = ProductStatus.Disputed;
        order.status = OrderStatus.Disputed;

        emit DisputeRaised(_productId, msg.sender, _reason);
    }

    // Resolve dispute (owner only, could be extended to DAO)
    function resolveDispute(
        uint256 _productId, 
        bool _refundApproved
    ) 
        public 
        onlyOwner 
        productExists(_productId) 
    {
        require(productDisputes[_productId].active, "No active dispute for this product");
        
        uint256 orderId = productToLatestOrder[_productId];
        require(orderId > 0, "No order found for this product");
        
        Order storage order = orders[orderId];
        Product storage product = products[_productId];
        
        productDisputes[_productId].active = false;

        if (_refundApproved) {
            product.status = ProductStatus.Refunded;
            order.status = OrderStatus.Refunded;
            
            // Refund buyer
            (bool success, ) = order.buyer.call{value: order.amount}("");
            require(success, "Refund failed");
            
            emit ProductRefunded(_productId, order.buyer, order.amount);
        } else {
            product.status = ProductStatus.Sold;
            order.status = OrderStatus.Delivered;
            
            // Release funds to seller
            _releaseFunds(orderId, payable(order.seller));
        }

        emit DisputeResolved(_productId, _refundApproved, msg.sender);
    }

    // Rate a seller (1-5 stars)
    function rateSeller(address _seller, uint256 _rating) public notStopped {
        require(_rating >= 1 && _rating <= 5, "Rating must be between 1 and 5");
        require(_seller != address(0), "Invalid seller address");
        require(_seller != msg.sender, "Cannot rate yourself");
        require(!hasRated[msg.sender][_seller], "Already rated this seller");
        
        // Check if user has purchased from this seller
        bool hasPurchased = false;
        for (uint256 i = 1; i <= orderCount; i++) {
            if (orders[i].seller == _seller && orders[i].buyer == msg.sender && 
                (orders[i].status == OrderStatus.Delivered || orders[i].status == OrderStatus.AutoConfirmed)) {
                hasPurchased = true;
                break;
            }
        }
        
        require(hasPurchased, "Can only rate sellers you've purchased from");

        SellerStats storage stats = sellerStats[_seller];
        stats.totalRating += _rating;
        stats.ratingCount++;
        hasRated[msg.sender][_seller] = true;

        emit SellerRated(_seller, msg.sender, _rating);
    }

    // Update product information (seller only)
    function updateProduct(uint256 _productId, uint256 _price, string memory _description) 
        public 
        notStopped
        productExists(_productId) 
    {
        Product storage product = products[_productId];
        
        require(msg.sender == product.seller, "Only seller can update product");
        require(product.status == ProductStatus.Available, "Product not available for update");
        require(_price > 0, "Price must be greater than zero");
        
        product.price = _price;
        product.description = _description;
    }

    // Get product details
    function getProduct(uint256 _productId) 
        public 
        view 
        productExists(_productId) 
        returns (
            uint256 id,
            address seller,
            string memory name,
            string memory description,
            uint256 price,
            ProductStatus status,
            uint256 createdAt,
            uint256 category
        ) 
    {
        Product memory product = products[_productId];
        return (
            product.id,
            product.seller,
            product.name,
            product.description,
            product.price,
            product.status,
            product.createdAt,
            product.category
        );
    }

    // Get order details
    function getOrder(uint256 _orderId) 
        public 
        view 
        orderExists(_orderId) 
        returns (
            uint256 id,
            uint256 productId,
            address buyer,
            address seller,
            uint256 amount,
            OrderStatus status,
            uint256 createdAt,
            uint256 shippedAt,
            bool buyerConfirmed,
            bool sellerConfirmed,
            string memory trackingInfo
        ) 
    {
        Order memory order = orders[_orderId];
        return (
            order.id,
            order.productId,
            order.buyer,
            order.seller,
            order.amount,
            order.status,
            order.createdAt,
            order.shippedAt,
            order.buyerConfirmed,
            order.sellerConfirmed,
            order.trackingInfo
        );
    }

    // Get seller rating (average)
    function getSellerRating(address _seller) public view returns (uint256 averageRating, uint256 ratingCount) {
        SellerStats memory stats = sellerStats[_seller];
        if (stats.ratingCount == 0) {
            return (0, 0);
        }
        return (stats.totalRating / stats.ratingCount, stats.ratingCount);
    }

    // Get number of available products
    function getAvailableProductsCount() public view returns (uint256) {
        uint256 count = 0;
        for (uint256 i = 1; i <= productCount; i++) {
            if (products[i].status == ProductStatus.Available) {
                count++;
            }
        }
        return count;
    }

    // Get user's purchase history
    function getUserPurchaseHistory(address _user) public view returns (uint256[] memory) {
        uint256 purchaseCount = 0;
        
        // First pass: count purchases
        for (uint256 i = 1; i <= orderCount; i++) {
            if (orders[i].buyer == _user) {
                purchaseCount++;
            }
        }
        
        // Second pass: populate array
        uint256[] memory result = new uint256[](purchaseCount);
        uint256 index = 0;
        
        for (uint256 i = 1; i <= orderCount; i++) {
            if (orders[i].buyer == _user) {
                result[index] = orders[i].id;
                index++;
            }
        }
        
        return result;
    }

    // Get seller's sales history
    function getSellerSalesHistory(address _seller) public view returns (uint256[] memory) {
        uint256 salesCount = 0;
        
        // First pass: count sales
        for (uint256 i = 1; i <= orderCount; i++) {
            if (orders[i].seller == _seller) {
                salesCount++;
            }
        }
        
        // Second pass: populate array
        uint256[] memory result = new uint256[](salesCount);
        uint256 index = 0;
        
        for (uint256 i = 1; i <= orderCount; i++) {
            if (orders[i].seller == _seller) {
                result[index] = orders[i].id;
                index++;
            }
        }
        
        return result;
    }

    // Get seller statistics
    function getSellerStats(address _seller) public view returns (
        uint256 totalSales,
        uint256 averageRating,
        uint256 ratingCount,
        uint256 totalRevenue
    ) {
        SellerStats memory stats = sellerStats[_seller];
        
        averageRating = stats.ratingCount > 0 ? stats.totalRating / stats.ratingCount : 0;
        
        return (stats.totalSales, averageRating, stats.ratingCount, stats.totalRevenue);
    }

    // Check if auto-confirm is available for an order
    function canAutoConfirm(uint256 _orderId) public view returns (bool) {
        if (_orderId == 0 || _orderId > orderCount) return false;
        
        Order memory order = orders[_orderId];
        if (order.status != OrderStatus.Shipped) return false;
        if (order.shippedAt == 0) return false;
        
        return block.timestamp >= order.shippedAt + AUTO_CONFIRM_DELAY;
    }

    // Get contract balance (for transparency)
    function getContractBalance() public view returns (uint256) {
        return address(this).balance;
    }

    // Get dispute information for a product
    function getDisputeInfo(uint256 _productId) public view returns (
        bool active,
        address raisedBy,
        uint256 raisedAt,
        string memory reason
    ) {
        DisputeInfo memory dispute = productDisputes[_productId];
        return (
            dispute.active,
            dispute.raisedBy,
            dispute.raisedAt,
            dispute.reason
        );
    }

    // Emergency stop function (owner only)
    function emergencyStop(bool _stop) public onlyOwner {
        contractStopped = _stop;
        emit ContractStopped(_stop);
    }

    // Withdraw accidentally sent ERC20 tokens (owner only)
    function withdrawToken(address _tokenAddress, uint256 _amount) public onlyOwner {
        IERC20 token = IERC20(_tokenAddress);
        uint256 balance = token.balanceOf(address(this));
        require(balance >= _amount, "Insufficient token balance");
        
        bool success = token.transfer(owner, _amount);
        require(success, "Token transfer failed");
        
        emit FundsWithdrawn(_tokenAddress, owner, _amount);
    }

    // Withdraw excess Ether from contract (owner only)
    function withdrawExcessEther(uint256 _amount) public onlyOwner {
        uint256 contractBalance = address(this).balance;
        uint256 lockedFunds = 0;
        
        // Calculate locked funds in pending orders
        for (uint256 i = 1; i <= orderCount; i++) {
            if (orders[i].status == OrderStatus.Pending || 
                orders[i].status == OrderStatus.Shipped || 
                orders[i].status == OrderStatus.Disputed) {
                lockedFunds += orders[i].amount;
            }
        }
        
        uint256 availableBalance = contractBalance - lockedFunds;
        require(availableBalance >= _amount, "Insufficient available balance");
        
        (bool success, ) = owner.call{value: _amount}("");
        require(success, "Ether transfer failed");
        
        emit FundsWithdrawn(address(0), owner, _amount);
    }

    // Transfer ownership to new address (owner only)
    function transferOwnership(address _newOwner) public onlyOwner {
        require(_newOwner != address(0), "Invalid new owner address");
        owner = _newOwner;
    }

    // Get products by category
    function getProductsByCategory(uint256 _category, uint256 _limit) public view returns (uint256[] memory) {
        uint256 count = 0;
        
        // First pass: count products in category
        for (uint256 i = 1; i <= productCount; i++) {
            if (products[i].category == _category && products[i].status == ProductStatus.Available) {
                count++;
                if (_limit > 0 && count >= _limit) break;
            }
        }
        
        // Second pass: populate array
        uint256[] memory result = new uint256[](count);
        uint256 index = 0;
        
        for (uint256 i = 1; i <= productCount && index < count; i++) {
            if (products[i].category == _category && products[i].status == ProductStatus.Available) {
                result[index] = i;
                index++;
            }
        }
        
        return result;
    }

    // Receive Ether fallback
    receive() external payable {
        // Contract can receive Ether
    }

    // Fallback function for unrecognized calls
    fallback() external payable {
        revert("Invalid function call");
    }
}