// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

// HYFT TOKEN
contract HUANGYifeiToken is ERC20, Ownable {
    constructor(address initialOwner)
        ERC20("HUANG Yifei Token", "HYFT")
        Ownable(initialOwner)
    {}
    function mint(address to, uint256 amount) external onlyOwner { _mint(to, amount); }
    function burn(address from, uint256 amount) external onlyOwner { _burn(from, amount); }
}

// RENTING CORE
contract DecentralizedRenting is Ownable {
    HUANGYifeiToken public paymentToken;

    enum LeaseStatus {Pending, Active, Terminated}

    struct Property {
        address owner;
        string description;
        uint96 rentPerMonth;
        uint96 deposit;
        bool isActive;
    }

    struct Lease {
        uint64 propertyId;
        address tenant;
        uint32 startDate;
        uint32 endDate;
        uint96 depositAmount;
        uint96 rentPerMonth;
        LeaseStatus status;
        uint96 paidRent;
        bool pendingTermination;
        bool landlordApproved;
    }

    mapping(uint64 => Property) public properties;
    mapping(uint64 => Lease) public leases;
    mapping(uint64 => bool) public leasedProperties;
    uint64 public propertyCount;
    uint64 public leaseCount;

    event PropertyListed(uint64 propertyId, address indexed owner);
    event LeaseRequested(uint64 leaseId, uint64 propertyId, address indexed tenant);
    event LeaseApproved(uint64 leaseId, address indexed landlord);
    event LeaseActivated(uint64 leaseId);
    event LeaseTerminationRequested(uint64 leaseId, address indexed tenant);
    event LeaseTerminationApproved(uint64 leaseId, address indexed landlord);
    event LeaseTerminated(uint64 leaseId, address indexed tenant);
    event DepositWithdrawn(uint64 leaseId, address indexed tenant, uint96 amount);

    constructor(address initialOwner) Ownable(initialOwner) {}

    function setPaymentToken(address hyftToken) external onlyOwner {
        require(hyftToken != address(0), "HYFT address required");
        paymentToken = HUANGYifeiToken(hyftToken);
    }

    function listProperty(
        string memory description,
        uint96 rentPerMonth,
        uint96 deposit
    ) external returns (uint64 propertyId) {
        propertyId = ++propertyCount;
        properties[propertyId] = Property({
            owner: msg.sender,
            description: description,
            rentPerMonth: rentPerMonth,
            deposit: deposit,
            isActive: true
        });
        emit PropertyListed(propertyId, msg.sender);
    }

    function updateProperty(
        uint64 propertyId,
        string memory description,
        uint96 rentPerMonth,
        uint96 deposit
    ) external {
        Property storage prop = properties[propertyId];
        require(msg.sender == prop.owner && prop.isActive, "Not allowed");
        prop.description = description;
        prop.rentPerMonth = rentPerMonth;
        prop.deposit = deposit;
    }

    function delistProperty(uint64 propertyId) external {
        Property storage prop = properties[propertyId];
        require(msg.sender == prop.owner && prop.isActive, "Not allowed/inactive");
        prop.isActive = false;
    }

    function getProperty(uint64 propertyId) external view returns (Property memory) {
        return properties[propertyId];
    }

    // The tenant initiates the lease, the status is Pending, the landlord approves and activates the lease, and the deposit is paid to the contract address.
    function requestLease(uint64 propertyId, uint32 months) external {
        Property storage prop = properties[propertyId];
        require(prop.isActive, "Inactive property");
        // check active lease for property
        require(!leasedProperties[propertyId], "Already leased");
        require(paymentToken.balanceOf(msg.sender) >= prop.deposit, "Insufficient HYFT");
        paymentToken.transferFrom(msg.sender, address(this), prop.deposit);

        leaseCount += 1;
        uint64 leaseId = leaseCount;

        Lease storage lease = leases[leaseId];
        lease.propertyId = propertyId;
        lease.tenant = msg.sender;
        lease.startDate = uint32(block.timestamp);
        lease.endDate = lease.startDate + months * 30 days;
        lease.depositAmount = prop.deposit;
        lease.rentPerMonth = prop.rentPerMonth;
        lease.status = LeaseStatus.Pending;
        lease.paidRent = 0;
        lease.pendingTermination = false;
        lease.landlordApproved = false;

        emit LeaseRequested(leaseId, propertyId, msg.sender);
    }

    // Landlord approves lease, lease activated
    function approveLease(uint64 leaseId) external {
        Lease storage lease = leases[leaseId];
        Property storage prop = properties[lease.propertyId];
        require(msg.sender == prop.owner, "Only landlord");
        require(lease.status == LeaseStatus.Pending, "Lease not pending");
        lease.landlordApproved = true;
        lease.status = LeaseStatus.Active;
        leasedProperties[lease.propertyId] = true;
        emit LeaseApproved(leaseId, msg.sender);
        emit LeaseActivated(leaseId);
    }

    // Pay rent to the landlord
    function payRent(uint64 leaseId) external {
        Lease storage lease = leases[leaseId];
        require(lease.status == LeaseStatus.Active, "Lease not active");
        require(msg.sender == lease.tenant, "Not tenant");
        uint96 due = lease.rentPerMonth;
        require(paymentToken.balanceOf(msg.sender) >= due, "Insufficient HYFT");
        Property storage prop = properties[lease.propertyId];
        paymentToken.transferFrom(msg.sender, prop.owner, due);
        lease.paidRent += due;
    }

    // Tenant initiates termination of lease
    function requestTermination(uint64 leaseId) external {
        Lease storage lease = leases[leaseId];
        require(lease.status == LeaseStatus.Active, "Lease not active");
        require(msg.sender == lease.tenant, "Not tenant");
        lease.pendingTermination = true;
        emit LeaseTerminationRequested(leaseId, msg.sender);
    }

    // Landlord approves termination of lease
    function approveTermination(uint64 leaseId) external {
        Lease storage lease = leases[leaseId];
        Property storage prop = properties[lease.propertyId];
        require(lease.pendingTermination, "Termination not requested");
        require(msg.sender == prop.owner, "Only landlord");
        lease.status = LeaseStatus.Terminated;
        leasedProperties[lease.propertyId] = false;
        emit LeaseTerminationApproved(leaseId, msg.sender);
        emit LeaseTerminated(leaseId, lease.tenant);
    }

    // Termination of lease upon expiration (no manual approval required from landlord)
    function finishLease(uint64 leaseId) external {
        Lease storage lease = leases[leaseId];
        require(block.timestamp >= lease.endDate && lease.status == LeaseStatus.Active, "Not expired/active");
        lease.status = LeaseStatus.Terminated;
        leasedProperties[lease.propertyId] = false;
        emit LeaseTerminated(leaseId, lease.tenant);
    }

    // Tenant withdraws deposit
    function withdrawDeposit(uint64 leaseId) external {
        Lease storage lease = leases[leaseId];
        require(lease.status == LeaseStatus.Terminated && leasedProperties[lease.propertyId] == false, "Lease not terminated");
        require(msg.sender == lease.tenant, "Not tenant");
        uint96 refund = lease.depositAmount;
        require(refund > 0, "No refund");
        lease.depositAmount = 0;
        paymentToken.transfer(msg.sender, refund);
        emit DepositWithdrawn(leaseId, msg.sender, refund);
    }
}