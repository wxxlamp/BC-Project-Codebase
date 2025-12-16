# Cross-Border Logistics - Flow Documentation

## How to Reach Each Possible Flow Path

This document provides detailed instructions on how to reach each possible flow path in the contract.

---

## 1. Deployment Flow

### 1.1 Contract Deployment
**Path**: Constructor execution

**Steps**:
1. Deploy contract using Remix or Hardhat
2. Contract automatically executes constructor:
   - Sets contract name to "LogisticsToken", symbol to "LGT"
   - Grants deployer `DEFAULT_ADMIN_ROLE` and `ADMIN_ROLE`
   - Mints 10,000,000 LGT tokens to deployer

**Trigger Condition**: Automatically executed when contract is deployed

**Expected Results**: 
- Deployer has ADMIN_ROLE
- Total supply is 10,000,000 LGT

---

## 2. Provider Registration Flow

### 2.1 Forwarder Registration Flow

**Path**: `registerForwarder(address provider, uint256 depositAmount)`

**Prerequisites**:
- Caller must have `ADMIN_ROLE`
- Provider address cannot be zero address
- Provider account must have sufficient LGT token balance (at least equal to depositAmount)
- Provider is not yet registered as Forwarder
- depositAmount >= 1000 LGT (MIN_SECURITY_DEPOSIT)

**Steps**:
1. Admin calls `registerForwarder(forwarderAddress, 1000 * 10^18)`
2. Contract checks all prerequisites
3. Transfers deposit from provider account to contract
4. Creates Provider record
5. Grants provider `FORWARDER_ROLE`
6. Emits `ProviderRegistered` event

**Test Paths**:
```javascript
// Successful registration
await logistics.connect(admin).registerForwarder(forwarder.address, MIN_SECURITY_DEPOSIT);

// Failure path - Insufficient deposit
await logistics.connect(admin).registerForwarder(forwarder.address, 500 * 10^18);

// Failure path - Insufficient balance
// (provider account balance < depositAmount)

// Failure path - Duplicate registration
await logistics.connect(admin).registerForwarder(forwarder.address, MIN_SECURITY_DEPOSIT);
await logistics.connect(admin).registerForwarder(forwarder.address, MIN_SECURITY_DEPOSIT); // Fails

// Failure path - Zero address
await logistics.connect(admin).registerForwarder(ethers.ZeroAddress, MIN_SECURITY_DEPOSIT);
```

### 2.2 Courier Registration Flow

**Path**: `registerCourier(address provider, uint256 depositAmount)`

**Prerequisites**: Same as Forwarder registration

**Steps**: Same as Forwarder registration, but grants `COURIER_ROLE`

**Test Paths**: Same as Forwarder registration

---

## 3. Shipment Creation Flow

**Path**: `createShipment(address forwarder, address courier, uint256 deliveryFee)`

**Prerequisites**:
- Forwarder must be registered and active
- Courier must be registered and active
- deliveryFee > 0
- Caller (customer) must have sufficient LGT token balance (at least equal to deliveryFee)

**Steps**:
1. Customer calls `createShipment(forwarderAddress, courierAddress, 100 * 10^18)`
2. Contract checks all prerequisites
3. Transfers deliveryFee from customer account to contract (escrow)
4. Creates Shipment record with status `Created`
5. Increments forwarder and courier `totalShipments` counters
6. Emits `ShipmentCreated` event
7. Returns shipmentId

**Test Paths**:
```javascript
// Successful creation
await logistics.connect(customer).createShipment(forwarder.address, courier.address, DELIVERY_FEE);

// Failure path - Forwarder not registered
await logistics.connect(customer).createShipment(unregisteredAddress, courier.address, DELIVERY_FEE);

// Failure path - Courier not registered
await logistics.connect(customer).createShipment(forwarder.address, unregisteredAddress, DELIVERY_FEE);

// Failure path - Zero fee
await logistics.connect(customer).createShipment(forwarder.address, courier.address, 0);

// Failure path - Insufficient balance
// (customer account balance < deliveryFee)
```

---

## 4. Status Update Flow

**Path**: `updateStatus(uint256 shipmentId, ShipmentStatus newStatus)`

**Prerequisites**:
- Shipment must exist (customer != address(0))
- Shipment cannot be in dispute status (!isDisputed)
- Shipment cannot be settled (!isSettled)
- Caller must be the forwarder or courier of this shipment

**Status Enum Values**:
- 0: Created
- 1: PickedUp
- 2: InTransit
- 3: Delivered
- 4: Disputed

**Steps**:
1. Forwarder or Courier calls `updateStatus(shipmentId, newStatus)`
2. Contract checks all prerequisites
3. Updates shipment status
4. Emits `StatusUpdated` event

**Typical Flow**:
```
Created (0) 
  → PickedUp (1) [Forwarder updates]
    → InTransit (2) [Forwarder updates]
      → Delivered (3) [Courier updates]
```

**Test Paths**:
```javascript
// Successful update - Forwarder updates status
await logistics.connect(forwarder).updateStatus(0, 1); // Created → PickedUp

// Successful update - Courier updates status
await logistics.connect(courier).updateStatus(0, 2); // PickedUp → InTransit

// Failure path - Unauthorized user
await logistics.connect(customer).updateStatus(0, 1);

// Failure path - Non-existent shipment
await logistics.connect(forwarder).updateStatus(999, 1);

// Failure path - Disputed status
await logistics.connect(customer).raiseDispute(0);
await logistics.connect(forwarder).updateStatus(0, 1); // Fails

// Failure path - Settled status
// (After delivery confirmation)
await logistics.connect(forwarder).updateStatus(0, 1); // Fails
```

---

## 5. Delivery Confirmation Flow

**Path**: `confirmReceipt(uint256 shipmentId)`

**Prerequisites**:
- Shipment must exist
- Caller must be the customer of this shipment
- Shipment status must be `Delivered` (3)
- Shipment cannot be in dispute status (!isDisputed)
- Shipment cannot be settled (!isSettled)

**Steps**:
1. Customer calls `confirmReceipt(shipmentId)`
2. Contract checks all prerequisites
3. Sets `isSettled = true`
4. Calculates payment distribution (50:50)
5. Transfers funds from contract to forwarder and courier
6. Increments forwarder and courier `successfulDeliveries` counters
7. Emits `DeliveryConfirmed` event

**Complete Flow Example**:
```javascript
// 1. Create shipment
const shipmentId = await logistics.connect(customer).createShipment(
  forwarder.address, 
  courier.address, 
  DELIVERY_FEE
);

// 2. Update status
await logistics.connect(forwarder).updateStatus(shipmentId, 1); // PickedUp
await logistics.connect(forwarder).updateStatus(shipmentId, 2); // InTransit
await logistics.connect(courier).updateStatus(shipmentId, 3); // Delivered

// 3. Confirm receipt
await logistics.connect(customer).confirmReceipt(shipmentId);
```

**Test Paths**:
```javascript
// Successful confirmation
await logistics.connect(customer).confirmReceipt(0);

// Failure path - Non-customer
await logistics.connect(forwarder).confirmReceipt(0);

// Failure path - Non-delivered status
// (Status is not Delivered)

// Failure path - Disputed status
await logistics.connect(customer).raiseDispute(0);
await logistics.connect(customer).confirmReceipt(0); // Fails

// Failure path - Duplicate confirmation
await logistics.connect(customer).confirmReceipt(0);
await logistics.connect(customer).confirmReceipt(0); // Fails
```

---

## 6. Dispute Flow

**Path**: `raiseDispute(uint256 shipmentId)`

**Prerequisites**:
- Shipment must exist
- Caller must be the customer of this shipment
- Shipment cannot be settled (!isSettled)
- Shipment cannot already be disputed (!isDisputed)

**Steps**:
1. Customer calls `raiseDispute(shipmentId)`
2. Contract checks all prerequisites
3. Sets `isDisputed = true`
4. Sets status to `Disputed` (4)
5. Emits `DisputeRaised` event

**Note**: Current version can only mark disputes, cannot resolve disputes. Funds will be locked in the contract.

**Test Paths**:
```javascript
// Successful dispute raise
await logistics.connect(customer).raiseDispute(0);

// Failure path - Non-customer
await logistics.connect(forwarder).raiseDispute(0);

// Failure path - Already settled
// (After delivery confirmation)
await logistics.connect(customer).raiseDispute(0); // Fails

// Failure path - Duplicate dispute
await logistics.connect(customer).raiseDispute(0);
await logistics.connect(customer).raiseDispute(0); // Fails
```

---

## 7. Query Flow

### 7.1 Get Provider Information

**Path**: `getProviderInfo(address provider)`

**Steps**:
1. Call `getProviderInfo(providerAddress)`
2. Contract checks if provider is forwarder or courier
3. Returns Provider struct information

**Test Paths**:
```javascript
// Successful query - Forwarder
const info = await logistics.getProviderInfo(forwarder.address);

// Successful query - Courier
const info = await logistics.getProviderInfo(courier.address);

// Failure path - Non-existent provider
await logistics.getProviderInfo(unknownAddress); // revert
```

### 7.2 Get Total Shipments

**Path**: `getTotalShipments()`

**Steps**:
1. Call `getTotalShipments()`
2. Returns value of `_shipmentCounter`

---

## 8. Admin Functions Flow

### 8.1 Mint Tokens

**Path**: `mint(address to, uint256 amount)`

**Prerequisites**:
- Caller must have `ADMIN_ROLE`

**Steps**:
1. Admin calls `mint(recipientAddress, amount)`
2. Contract checks caller permissions
3. Mints tokens to specified address
4. Updates total supply

**Test Paths**:
```javascript
// Successful mint
await logistics.connect(admin).mint(customer.address, ethers.parseEther("1000"));

// Failure path - Non-admin
await logistics.connect(customer).mint(recipient.address, ethers.parseEther("1000"));
```

---

## 9. Complete Business Flow Examples

### 9.1 Successful Delivery Flow

```
1. Deploy contract
   ↓
2. Admin registers Forwarder
   - registerForwarder(forwarderAddress, 1000 LGT)
   ↓
3. Admin registers Courier
   - registerCourier(courierAddress, 1000 LGT)
   ↓
4. Customer creates shipment
   - createShipment(forwarderAddress, courierAddress, 100 LGT)
   - Status: Created (0)
   ↓
5. Forwarder updates status
   - updateStatus(shipmentId, 1) → PickedUp
   ↓
6. Forwarder updates status
   - updateStatus(shipmentId, 2) → InTransit
   ↓
7. Courier updates status
   - updateStatus(shipmentId, 3) → Delivered
   ↓
8. Customer confirms receipt
   - confirmReceipt(shipmentId)
   - Fund distribution: Forwarder 50 LGT, Courier 50 LGT
   - Status: Settled
```

### 9.2 Dispute Flow

```
1-4. Same as successful delivery flow
   ↓
5. Customer raises dispute
   - raiseDispute(shipmentId)
   - Status: Disputed (4)
   - Funds locked in contract
   ↓
Note: Current version cannot resolve disputes
```

---

## 10. Edge Case Flows

### 10.1 Multiple Shipments Handling

```javascript
// Create multiple shipments
await logistics.connect(customer).createShipment(...); // shipmentId = 0
await logistics.connect(customer2).createShipment(...); // shipmentId = 1
await logistics.connect(customer).createShipment(...); // shipmentId = 2
```

### 10.2 Status Enum Value Testing

```javascript
// Test all status values
shipment.status = 0; // Created
shipment.status = 1; // PickedUp
shipment.status = 2; // InTransit
shipment.status = 3; // Delivered
shipment.status = 4; // Disputed
```

---

## 11. Error Handling Flow

All functions include appropriate error handling:

- **require statements**: Check prerequisites, revert with error message on failure
- **Error messages**: Clearly describe failure reasons
- **State protection**: Prevent operations in incorrect states

**Common Error Messages**:
- "Invalid address"
- "Insufficient deposit"
- "Already registered"
- "Insufficient balance"
- "Forwarder not active"
- "Courier not active"
- "Invalid fee"
- "Shipment not found"
- "Cannot update"
- "Unauthorized"
- "Only customer"
- "Not delivered"
- "Cannot confirm"
- "Cannot dispute"
- "Provider not found"

---

**Document Version**: 1.0.0
**Last Updated**: 2025
