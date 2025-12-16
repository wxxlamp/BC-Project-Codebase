// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/**
 * @title CrossBorderLogistics
 * @dev Escrow and settlement system for cross-border logistics
 */
contract CrossBorderLogistics is ERC20, AccessControl, ReentrancyGuard {
    
    // Role definitions
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant FORWARDER_ROLE = keccak256("FORWARDER_ROLE");
    bytes32 public constant COURIER_ROLE = keccak256("COURIER_ROLE");
    
    // Shipment status
    enum ShipmentStatus { Created, PickedUp, InTransit, Delivered, Disputed }
    
    // Provider information
    struct Provider {
        uint256 securityDeposit;
        uint32 totalShipments;
        uint32 successfulDeliveries;
        bool isActive;
    }
    
    // Shipment information
    struct Shipment {
        address customer;
        address forwarder;
        address courier;
        uint256 deliveryFee;
        ShipmentStatus status;
        bool isDisputed;
        bool isSettled;
    }
    
    // State variables
    uint256 private _shipmentCounter;
    uint256 public constant MIN_SECURITY_DEPOSIT = 1000 * 10**18;
    
    // Mappings
    mapping(address => Provider) public forwarders;
    mapping(address => Provider) public couriers;
    mapping(uint256 => Shipment) public shipments;
    
    // Events
    event ProviderRegistered(address indexed provider, bool isForwarder, uint256 deposit);
    event ShipmentCreated(uint256 indexed shipmentId, address customer, address forwarder, address courier);
    event StatusUpdated(uint256 indexed shipmentId, ShipmentStatus newStatus);
    event DeliveryConfirmed(uint256 indexed shipmentId);
    event DisputeRaised(uint256 indexed shipmentId);
    
    constructor() ERC20("LogisticsToken", "LGT") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _mint(msg.sender, 10_000_000 * 10**18);
    }
    
    /**
     * @dev Register a forwarder
     */
    function registerForwarder(address provider, uint256 depositAmount) external onlyRole(ADMIN_ROLE) {
        require(provider != address(0), "Invalid address");
        require(depositAmount >= MIN_SECURITY_DEPOSIT, "Insufficient deposit");
        require(!forwarders[provider].isActive, "Already registered");
        
        // Transfer logic
        require(balanceOf(provider) >= depositAmount, "Insufficient balance");
        _transfer(provider, address(this), depositAmount);
        
        forwarders[provider] = Provider({
            securityDeposit: depositAmount,
            totalShipments: 0,
            successfulDeliveries: 0,
            isActive: true
        });
        
        _grantRole(FORWARDER_ROLE, provider);
        emit ProviderRegistered(provider, true, depositAmount);
    }
    
    /**
     * @dev Register a courier
     */
    function registerCourier(address provider, uint256 depositAmount) external onlyRole(ADMIN_ROLE) {
        require(provider != address(0), "Invalid address");
        require(depositAmount >= MIN_SECURITY_DEPOSIT, "Insufficient deposit");
        require(!couriers[provider].isActive, "Already registered");
        
        require(balanceOf(provider) >= depositAmount, "Insufficient balance");
        _transfer(provider, address(this), depositAmount);
        
        couriers[provider] = Provider({
            securityDeposit: depositAmount,
            totalShipments: 0,
            successfulDeliveries: 0,
            isActive: true
        });
        
        _grantRole(COURIER_ROLE, provider);
        emit ProviderRegistered(provider, false, depositAmount);
    }
    
    /**
     * @dev Create a shipment
     */
    function createShipment(
        address forwarder,
        address courier,
        uint256 deliveryFee
    ) external returns (uint256) {
        require(forwarders[forwarder].isActive, "Forwarder not active");
        require(couriers[courier].isActive, "Courier not active");
        require(deliveryFee > 0, "Invalid fee");
        
        require(balanceOf(msg.sender) >= deliveryFee, "Insufficient balance");
        _transfer(msg.sender, address(this), deliveryFee);
        
        uint256 shipmentId = _shipmentCounter++;
        
        shipments[shipmentId] = Shipment({
            customer: msg.sender,
            forwarder: forwarder,
            courier: courier,
            deliveryFee: deliveryFee,
            status: ShipmentStatus.Created,
            isDisputed: false,
            isSettled: false
        });
        
        forwarders[forwarder].totalShipments++;
        couriers[courier].totalShipments++;
        
        emit ShipmentCreated(shipmentId, msg.sender, forwarder, courier);
        return shipmentId;
    }
    
    /**
     * @dev Update shipment status
     */
    function updateStatus(uint256 shipmentId, ShipmentStatus newStatus) external {
        Shipment storage shipment = shipments[shipmentId];
        require(shipment.customer != address(0), "Shipment not found");
        require(!shipment.isDisputed && !shipment.isSettled, "Cannot update");
        require(
            msg.sender == shipment.forwarder || msg.sender == shipment.courier,
            "Unauthorized"
        );
        
        shipment.status = newStatus;
        emit StatusUpdated(shipmentId, newStatus);
    }
    
    /**
     * @dev Confirm receipt of delivery
     */
    function confirmReceipt(uint256 shipmentId) external nonReentrant {
        Shipment storage shipment = shipments[shipmentId];
        require(shipment.customer == msg.sender, "Only customer");
        require(shipment.status == ShipmentStatus.Delivered, "Not delivered");
        require(!shipment.isDisputed && !shipment.isSettled, "Cannot confirm");
        
        shipment.isSettled = true;
        
        // 50:50 split
        uint256 forwarderAmount = shipment.deliveryFee / 2;
        uint256 courierAmount = shipment.deliveryFee - forwarderAmount;
        
        _transfer(address(this), shipment.forwarder, forwarderAmount);
        _transfer(address(this), shipment.courier, courierAmount);
        
        forwarders[shipment.forwarder].successfulDeliveries++;
        couriers[shipment.courier].successfulDeliveries++;
        
        emit DeliveryConfirmed(shipmentId);
    }
    
    /**
     * @dev Raise a dispute
     */
    function raiseDispute(uint256 shipmentId) external {
        Shipment storage shipment = shipments[shipmentId];
        require(shipment.customer == msg.sender, "Only customer");
        require(!shipment.isSettled && !shipment.isDisputed, "Cannot dispute");
        
        shipment.isDisputed = true;
        shipment.status = ShipmentStatus.Disputed;
        
        emit DisputeRaised(shipmentId);
    }
    
    /**
     * @dev Mint tokens
     */
    function mint(address to, uint256 amount) external onlyRole(ADMIN_ROLE) {
        _mint(to, amount);
    }
    
    /**
     * @dev Get total number of shipments
     */
    function getTotalShipments() external view returns (uint256) {
        return _shipmentCounter;
    }
    
    /**
     * @dev Get provider information
     */
    function getProviderInfo(address provider) external view returns (Provider memory) {
        if (forwarders[provider].isActive) {
            return forwarders[provider];
        } else if (couriers[provider].isActive) {
            return couriers[provider];
        }
        revert("Provider not found");
    }
}
