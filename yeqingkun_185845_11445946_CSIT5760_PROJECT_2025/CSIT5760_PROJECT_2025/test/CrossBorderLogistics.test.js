const { expect } = require("chai");
const { ethers } = require("hardhat");
const { loadFixture } = require("@nomicfoundation/hardhat-network-helpers");

describe("CrossBorderLogistics (Remix Version)", function () {
  const INITIAL_SUPPLY = ethers.parseEther("10000000"); // 10 million tokens
  const MIN_SECURITY_DEPOSIT = ethers.parseEther("1000"); // 1000 tokens
  const DELIVERY_FEE = ethers.parseEther("100"); // 100 tokens

  async function deployLogisticsFixture() {
    const [admin, forwarder, courier, customer, customer2] = await ethers.getSigners();

    // 使用 Remix 版本的合约
    const CrossBorderLogistics = await ethers.getContractFactory("CrossBorderLogistics");
    const logistics = await CrossBorderLogistics.deploy();

    // 分发代币用于测试
    await logistics.transfer(forwarder.address, ethers.parseEther("5000"));
    await logistics.transfer(courier.address, ethers.parseEther("5000"));
    await logistics.transfer(customer.address, ethers.parseEther("2000"));
    await logistics.transfer(customer2.address, ethers.parseEther("2000"));

    return { logistics, admin, forwarder, courier, customer, customer2 };
  }

  describe("Deployment", function () {
    it("Should set the correct admin role", async function () {
      const { logistics, admin } = await loadFixture(deployLogisticsFixture);

      const ADMIN_ROLE = await logistics.ADMIN_ROLE();
      expect(await logistics.hasRole(ADMIN_ROLE, admin.address)).to.be.true;
    });

    it("Should mint initial supply to deployer", async function () {
      const { logistics, admin } = await loadFixture(deployLogisticsFixture);

      // 初始供应量应该大于0（因为我们在 fixture 中转移了一些代币，所以余额会小于初始供应量）
      expect(await logistics.balanceOf(admin.address)).to.be.greaterThan(0);
      // 检查总供应量
      const totalSupply = await logistics.totalSupply();
      expect(totalSupply).to.equal(INITIAL_SUPPLY);
    });
  });

  describe("Provider Registration", function () {
    describe("Forwarder Registration", function () {
      it("Should register a forwarder successfully", async function () {
        const { logistics, admin, forwarder } = await loadFixture(deployLogisticsFixture);

        // Remix 版本直接使用 _transfer，需要确保余额足够
        await expect(
          logistics.connect(admin).registerForwarder(
            forwarder.address,
            MIN_SECURITY_DEPOSIT
          )
        ).to.emit(logistics, "ProviderRegistered")
          .withArgs(
            forwarder.address,
            true, // isForwarder
            MIN_SECURITY_DEPOSIT
          );

        const forwarderData = await logistics.forwarders(forwarder.address);
        expect(forwarderData.isActive).to.be.true;
        expect(forwarderData.securityDeposit).to.equal(MIN_SECURITY_DEPOSIT);
        expect(forwarderData.totalShipments).to.equal(0);
        expect(forwarderData.successfulDeliveries).to.equal(0);
      });

      it("Should reject registration with insufficient deposit", async function () {
        const { logistics, admin, forwarder } = await loadFixture(deployLogisticsFixture);

        const insufficientDeposit = ethers.parseEther("500");

        await expect(
          logistics.connect(admin).registerForwarder(
            forwarder.address,
            insufficientDeposit
          )
        ).to.be.revertedWith("Insufficient deposit");
      });

      it("Should reject duplicate forwarder registration", async function () {
        const { logistics, admin, forwarder } = await loadFixture(deployLogisticsFixture);

        await logistics.connect(admin).registerForwarder(
          forwarder.address,
          MIN_SECURITY_DEPOSIT
        );

        await expect(
          logistics.connect(admin).registerForwarder(
            forwarder.address,
            MIN_SECURITY_DEPOSIT
          )
        ).to.be.revertedWith("Already registered");
      });

      it("Should reject registration with insufficient balance", async function () {
        const { logistics, admin } = await loadFixture(deployLogisticsFixture);
        const [, , , , , poorForwarder] = await ethers.getSigners();

        // 给 poorForwarder 少量代币，但不足以支付保证金
        await logistics.transfer(poorForwarder.address, ethers.parseEther("500"));

        await expect(
          logistics.connect(admin).registerForwarder(
            poorForwarder.address,
            MIN_SECURITY_DEPOSIT
          )
        ).to.be.revertedWith("Insufficient balance");
      });
    });

    describe("Courier Registration", function () {
      it("Should register a courier successfully", async function () {
        const { logistics, admin, courier } = await loadFixture(deployLogisticsFixture);

        await expect(
          logistics.connect(admin).registerCourier(
            courier.address,
            MIN_SECURITY_DEPOSIT
          )
        ).to.emit(logistics, "ProviderRegistered")
          .withArgs(
            courier.address,
            false, // isForwarder
            MIN_SECURITY_DEPOSIT
          );

        const courierData = await logistics.couriers(courier.address);
        expect(courierData.isActive).to.be.true;
        expect(courierData.securityDeposit).to.equal(MIN_SECURITY_DEPOSIT);
        expect(courierData.totalShipments).to.equal(0);
        expect(courierData.successfulDeliveries).to.equal(0);
      });

      it("Should reject registration with invalid address", async function () {
        const { logistics, admin } = await loadFixture(deployLogisticsFixture);

        await expect(
          logistics.connect(admin).registerCourier(
            ethers.ZeroAddress,
            MIN_SECURITY_DEPOSIT
          )
        ).to.be.revertedWith("Invalid address");
      });
    });
  });

  describe("Shipment Management", function () {
    async function setupProvidersFixture() {
      const fixture = await loadFixture(deployLogisticsFixture);
      const { logistics, admin, forwarder, courier } = fixture;

      // 注册服务商
      await logistics.connect(admin).registerForwarder(
        forwarder.address,
        MIN_SECURITY_DEPOSIT
      );

      await logistics.connect(admin).registerCourier(
        courier.address,
        MIN_SECURITY_DEPOSIT
      );

      return fixture;
    }

    describe("Shipment Creation", function () {
      it("Should create a shipment successfully", async function () {
        const { logistics, forwarder, courier, customer } = await loadFixture(setupProvidersFixture);

        await expect(
          logistics.connect(customer).createShipment(
            forwarder.address,
            courier.address,
            DELIVERY_FEE
          )
        ).to.emit(logistics, "ShipmentCreated")
          .withArgs(
            0, // shipmentId
            customer.address,
            forwarder.address,
            courier.address
          );

        const shipment = await logistics.shipments(0);
        expect(shipment.customer).to.equal(customer.address);
        expect(shipment.forwarder).to.equal(forwarder.address);
        expect(shipment.courier).to.equal(courier.address);
        expect(shipment.deliveryFee).to.equal(DELIVERY_FEE);
        expect(shipment.status).to.equal(0); // Created status
        expect(shipment.isDisputed).to.be.false;
        expect(shipment.isSettled).to.be.false;
      });

      it("Should reject shipment with unregistered forwarder", async function () {
        const { logistics, courier, customer } = await loadFixture(setupProvidersFixture);
        const [, , , , , unregistered] = await ethers.getSigners();

        await expect(
          logistics.connect(customer).createShipment(
            unregistered.address,
            courier.address,
            DELIVERY_FEE
          )
        ).to.be.revertedWith("Forwarder not active");
      });

      it("Should reject shipment with unregistered courier", async function () {
        const { logistics, forwarder, customer } = await loadFixture(setupProvidersFixture);
        const [, , , , , unregistered] = await ethers.getSigners();

        await expect(
          logistics.connect(customer).createShipment(
            forwarder.address,
            unregistered.address,
            DELIVERY_FEE
          )
        ).to.be.revertedWith("Courier not active");
      });

      it("Should reject shipment with zero delivery fee", async function () {
        const { logistics, forwarder, courier, customer } = await loadFixture(setupProvidersFixture);

        await expect(
          logistics.connect(customer).createShipment(
            forwarder.address,
            courier.address,
            0
          )
        ).to.be.revertedWith("Invalid fee");
      });

      it("Should reject shipment with insufficient balance", async function () {
        const { logistics, forwarder, courier } = await loadFixture(setupProvidersFixture);
        const [, , , , , poorCustomer] = await ethers.getSigners();

        // 给 poorCustomer 少量代币，但不足以支付运费
        await logistics.transfer(poorCustomer.address, ethers.parseEther("50"));

        await expect(
          logistics.connect(poorCustomer).createShipment(
            forwarder.address,
            courier.address,
            DELIVERY_FEE
          )
        ).to.be.revertedWith("Insufficient balance");
      });

      it("Should increment provider shipment counters", async function () {
        const { logistics, forwarder, courier, customer } = await loadFixture(setupProvidersFixture);

        const forwarderBefore = await logistics.forwarders(forwarder.address);
        const courierBefore = await logistics.couriers(courier.address);

        await logistics.connect(customer).createShipment(
          forwarder.address,
          courier.address,
          DELIVERY_FEE
        );

        const forwarderAfter = await logistics.forwarders(forwarder.address);
        const courierAfter = await logistics.couriers(courier.address);

        expect(forwarderAfter.totalShipments).to.equal(forwarderBefore.totalShipments + 1n);
        expect(courierAfter.totalShipments).to.equal(courierBefore.totalShipments + 1n);
      });
    });

    describe("Status Updates", function () {
      async function createShipmentFixture() {
        const fixture = await loadFixture(setupProvidersFixture);
        const { logistics, customer } = fixture;

        await logistics.connect(customer).createShipment(
          fixture.forwarder.address,
          fixture.courier.address,
          DELIVERY_FEE
        );

        return fixture;
      }

      it("Should allow forwarder to update status", async function () {
        const { logistics, forwarder } = await loadFixture(createShipmentFixture);

        await expect(
          logistics.connect(forwarder).updateStatus(0, 1) // PickedUp
        ).to.emit(logistics, "StatusUpdated")
          .withArgs(0, 1); // shipmentId, newStatus

        const shipment = await logistics.shipments(0);
        expect(shipment.status).to.equal(1); // PickedUp
      });

      it("Should allow courier to update status", async function () {
        const { logistics, courier } = await loadFixture(createShipmentFixture);

        await logistics.connect(courier).updateStatus(0, 1); // PickedUp

        await expect(
          logistics.connect(courier).updateStatus(0, 2) // InTransit
        ).to.emit(logistics, "StatusUpdated")
          .withArgs(0, 2);

        const shipment = await logistics.shipments(0);
        expect(shipment.status).to.equal(2); // InTransit
      });

      it("Should reject status update from unauthorized user", async function () {
        const { logistics, customer } = await loadFixture(createShipmentFixture);

        await expect(
          logistics.connect(customer).updateStatus(0, 1)
        ).to.be.revertedWith("Unauthorized");
      });

      it("Should reject status update for non-existent shipment", async function () {
        const { logistics, forwarder } = await loadFixture(createShipmentFixture);

        await expect(
          logistics.connect(forwarder).updateStatus(999, 1)
        ).to.be.revertedWith("Shipment not found");
      });

      it("Should reject status update for disputed shipment", async function () {
        const { logistics, customer, forwarder } = await loadFixture(createShipmentFixture);

        // 提起争议
        await logistics.connect(customer).raiseDispute(0);

        await expect(
          logistics.connect(forwarder).updateStatus(0, 1)
        ).to.be.revertedWith("Cannot update");
      });

      it("Should reject status update for settled shipment", async function () {
        const { logistics, customer, forwarder, courier } = await loadFixture(createShipmentFixture);

        // 完成交付流程
        await logistics.connect(forwarder).updateStatus(0, 1); // PickedUp
        await logistics.connect(forwarder).updateStatus(0, 2); // InTransit
        await logistics.connect(courier).updateStatus(0, 3); // Delivered
        await logistics.connect(customer).confirmReceipt(0); // 确认收货并结算

        await expect(
          logistics.connect(forwarder).updateStatus(0, 1)
        ).to.be.revertedWith("Cannot update");
      });
    });

    describe("Delivery Confirmation", function () {
      async function deliveredShipmentFixture() {
        const fixture = await loadFixture(createShipmentFixture);
        const { logistics, forwarder, courier } = fixture;

        // 完成所有状态更新
        await logistics.connect(forwarder).updateStatus(0, 1); // PickedUp
        await logistics.connect(forwarder).updateStatus(0, 2); // InTransit
        await logistics.connect(courier).updateStatus(0, 3); // Delivered

        return fixture;
      }

      async function createShipmentFixture() {
        const fixture = await loadFixture(setupProvidersFixture);
        const { logistics, customer } = fixture;

        await logistics.connect(customer).createShipment(
          fixture.forwarder.address,
          fixture.courier.address,
          DELIVERY_FEE
        );

        return fixture;
      }

      it("Should confirm delivery and settle payment", async function () {
        const { logistics, customer, forwarder, courier } = await loadFixture(deliveredShipmentFixture);

        const forwarderBalanceBefore = await logistics.balanceOf(forwarder.address);
        const courierBalanceBefore = await logistics.balanceOf(courier.address);
        const contractBalanceBefore = await logistics.balanceOf(logistics.target);

        await expect(
          logistics.connect(customer).confirmReceipt(0)
        ).to.emit(logistics, "DeliveryConfirmed")
          .withArgs(0);

        const shipment = await logistics.shipments(0);
        expect(shipment.isSettled).to.be.true;

        // 检查付款分配 (50:50 分配)
        const expectedAmount = DELIVERY_FEE / 2n;
        expect(await logistics.balanceOf(forwarder.address)).to.equal(
          forwarderBalanceBefore + expectedAmount
        );
        expect(await logistics.balanceOf(courier.address)).to.equal(
          courierBalanceBefore + expectedAmount
        );

        // 检查合约余额减少
        const contractBalanceAfter = await logistics.balanceOf(logistics.target);
        expect(contractBalanceAfter).to.equal(contractBalanceBefore - DELIVERY_FEE);
      });

      it("Should increment successful delivery counters", async function () {
        const { logistics, forwarder, courier, customer } = await loadFixture(deliveredShipmentFixture);

        const forwarderBefore = await logistics.forwarders(forwarder.address);
        const courierBefore = await logistics.couriers(courier.address);

        await logistics.connect(customer).confirmReceipt(0);

        const forwarderAfter = await logistics.forwarders(forwarder.address);
        const courierAfter = await logistics.couriers(courier.address);

        expect(forwarderAfter.successfulDeliveries).to.equal(forwarderBefore.successfulDeliveries + 1n);
        expect(courierAfter.successfulDeliveries).to.equal(courierBefore.successfulDeliveries + 1n);
      });

      it("Should reject confirmation from non-customer", async function () {
        const { logistics, forwarder } = await loadFixture(deliveredShipmentFixture);

        await expect(
          logistics.connect(forwarder).confirmReceipt(0)
        ).to.be.revertedWith("Only customer");
      });

      it("Should reject confirmation for non-delivered shipment", async function () {
        const { logistics, customer } = await loadFixture(createShipmentFixture);

        await expect(
          logistics.connect(customer).confirmReceipt(0)
        ).to.be.revertedWith("Not delivered");
      });

      it("Should reject confirmation for disputed shipment", async function () {
        const { logistics, customer, forwarder, courier } = await loadFixture(createShipmentFixture);

        // 完成交付流程
        await logistics.connect(forwarder).updateStatus(0, 1);
        await logistics.connect(forwarder).updateStatus(0, 2);
        await logistics.connect(courier).updateStatus(0, 3);
        
        // 在交付后提起争议（虽然状态会变成 Disputed，但确认收货会先检查状态是否为 Delivered）
        // 由于争议后状态变为 Disputed (4)，而不是 Delivered (3)，所以会先检查 "Not delivered"
        await logistics.connect(customer).raiseDispute(0);

        // 争议后状态变为 Disputed，不再是 Delivered，所以会先检查 "Not delivered"
        await expect(
          logistics.connect(customer).confirmReceipt(0)
        ).to.be.revertedWith("Not delivered");
      });

      it("Should reject duplicate confirmation", async function () {
        const { logistics, customer } = await loadFixture(deliveredShipmentFixture);

        await logistics.connect(customer).confirmReceipt(0);

        await expect(
          logistics.connect(customer).confirmReceipt(0)
        ).to.be.revertedWith("Cannot confirm");
      });
    });

    describe("Dispute Management", function () {
      async function createShipmentFixture() {
        const fixture = await loadFixture(setupProvidersFixture);
        const { logistics, customer } = fixture;

        await logistics.connect(customer).createShipment(
          fixture.forwarder.address,
          fixture.courier.address,
          DELIVERY_FEE
        );

        return fixture;
      }

      it("Should allow customer to raise dispute", async function () {
        const { logistics, customer } = await loadFixture(createShipmentFixture);

        await expect(
          logistics.connect(customer).raiseDispute(0)
        ).to.emit(logistics, "DisputeRaised")
          .withArgs(0);

        const shipment = await logistics.shipments(0);
        expect(shipment.isDisputed).to.be.true;
        expect(shipment.status).to.equal(4); // Disputed
      });

      it("Should reject dispute from non-customer", async function () {
        const { logistics, forwarder } = await loadFixture(createShipmentFixture);

        await expect(
          logistics.connect(forwarder).raiseDispute(0)
        ).to.be.revertedWith("Only customer");
      });

      it("Should reject dispute for settled shipment", async function () {
        const { logistics, customer, forwarder, courier } = await loadFixture(createShipmentFixture);

        // 完成交付并结算
        await logistics.connect(forwarder).updateStatus(0, 1);
        await logistics.connect(forwarder).updateStatus(0, 2);
        await logistics.connect(courier).updateStatus(0, 3);
        await logistics.connect(customer).confirmReceipt(0);

        await expect(
          logistics.connect(customer).raiseDispute(0)
        ).to.be.revertedWith("Cannot dispute");
      });

      it("Should reject duplicate dispute", async function () {
        const { logistics, customer } = await loadFixture(createShipmentFixture);

        await logistics.connect(customer).raiseDispute(0);

        await expect(
          logistics.connect(customer).raiseDispute(0)
        ).to.be.revertedWith("Cannot dispute");
      });
    });
  });

  describe("Query Functions", function () {
    async function setupCompleteFixture() {
      const fixture = await loadFixture(setupProvidersFixture);
      const { logistics, customer } = fixture;

      await logistics.connect(customer).createShipment(
        fixture.forwarder.address,
        fixture.courier.address,
        DELIVERY_FEE
      );

      return fixture;
    }

    async function setupProvidersFixture() {
      const fixture = await loadFixture(deployLogisticsFixture);
      const { logistics, admin, forwarder, courier } = fixture;

      await logistics.connect(admin).registerForwarder(
        forwarder.address,
        MIN_SECURITY_DEPOSIT
      );

      await logistics.connect(admin).registerCourier(
        courier.address,
        MIN_SECURITY_DEPOSIT
      );

      return fixture;
    }

    it("Should return provider info for forwarder", async function () {
      const { logistics, forwarder } = await loadFixture(setupProvidersFixture);

      const providerInfo = await logistics.getProviderInfo(forwarder.address);
      expect(providerInfo.isActive).to.be.true;
      expect(providerInfo.securityDeposit).to.equal(MIN_SECURITY_DEPOSIT);
      expect(providerInfo.totalShipments).to.equal(0);
      expect(providerInfo.successfulDeliveries).to.equal(0);
    });

    it("Should return provider info for courier", async function () {
      const { logistics, courier } = await loadFixture(setupProvidersFixture);

      const providerInfo = await logistics.getProviderInfo(courier.address);
      expect(providerInfo.isActive).to.be.true;
      expect(providerInfo.securityDeposit).to.equal(MIN_SECURITY_DEPOSIT);
      expect(providerInfo.totalShipments).to.equal(0);
      expect(providerInfo.successfulDeliveries).to.equal(0);
    });

    it("Should revert for non-existent provider", async function () {
      const { logistics } = await loadFixture(setupProvidersFixture);
      const [, , , , , unknown] = await ethers.getSigners();

      await expect(
        logistics.getProviderInfo(unknown.address)
      ).to.be.revertedWith("Provider not found");
    });

    it("Should return total shipments count", async function () {
      const { logistics } = await loadFixture(setupCompleteFixture);

      expect(await logistics.getTotalShipments()).to.equal(1);
    });

    it("Should increment total shipments count", async function () {
      const { logistics, forwarder, courier, customer, customer2 } = await loadFixture(setupCompleteFixture);

      expect(await logistics.getTotalShipments()).to.equal(1);

      await logistics.connect(customer2).createShipment(
        forwarder.address,
        courier.address,
        DELIVERY_FEE
      );

      expect(await logistics.getTotalShipments()).to.equal(2);
    });
  });

  describe("Admin Functions", function () {
    async function setupProvidersFixture() {
      const fixture = await loadFixture(deployLogisticsFixture);
      const { logistics, admin, forwarder, courier } = fixture;

      await logistics.connect(admin).registerForwarder(
        forwarder.address,
        MIN_SECURITY_DEPOSIT
      );

      await logistics.connect(admin).registerCourier(
        courier.address,
        MIN_SECURITY_DEPOSIT
      );

      return fixture;
    }

    it("Should allow admin to mint tokens", async function () {
      const { logistics, admin, customer } = await loadFixture(deployLogisticsFixture);

      const mintAmount = ethers.parseEther("1000");
      const balanceBefore = await logistics.balanceOf(customer.address);

      await logistics.connect(admin).mint(customer.address, mintAmount);

      expect(await logistics.balanceOf(customer.address)).to.equal(
        balanceBefore + mintAmount
      );
    });

    it("Should reject mint from non-admin", async function () {
      const { logistics, customer } = await loadFixture(deployLogisticsFixture);
      const [, , , , , recipient] = await ethers.getSigners();

      await expect(
        logistics.connect(customer).mint(recipient.address, ethers.parseEther("1000"))
      ).to.be.reverted;
    });
  });

  describe("Edge Cases", function () {
    async function setupProvidersFixture() {
      const fixture = await loadFixture(deployLogisticsFixture);
      const { logistics, admin, forwarder, courier } = fixture;

      await logistics.connect(admin).registerForwarder(
        forwarder.address,
        MIN_SECURITY_DEPOSIT
      );

      await logistics.connect(admin).registerCourier(
        courier.address,
        MIN_SECURITY_DEPOSIT
      );

      return fixture;
    }

    it("Should handle multiple shipments correctly", async function () {
      const { logistics, forwarder, courier, customer, customer2 } = await loadFixture(setupProvidersFixture);

      // 创建多个货运
      await logistics.connect(customer).createShipment(
        forwarder.address,
        courier.address,
        DELIVERY_FEE
      );

      await logistics.connect(customer2).createShipment(
        forwarder.address,
        courier.address,
        DELIVERY_FEE
      );

      expect(await logistics.getTotalShipments()).to.equal(2);

      const shipment0 = await logistics.shipments(0);
      const shipment1 = await logistics.shipments(1);

      expect(shipment0.customer).to.equal(customer.address);
      expect(shipment1.customer).to.equal(customer2.address);
    });

    it("Should handle status enum values correctly", async function () {
      const { logistics, forwarder, courier, customer } = await loadFixture(setupProvidersFixture);

      await logistics.connect(customer).createShipment(
        forwarder.address,
        courier.address,
        DELIVERY_FEE
      );

      // 测试所有状态
      let shipment = await logistics.shipments(0);
      expect(shipment.status).to.equal(0); // Created

      await logistics.connect(forwarder).updateStatus(0, 1);
      shipment = await logistics.shipments(0);
      expect(shipment.status).to.equal(1); // PickedUp

      await logistics.connect(forwarder).updateStatus(0, 2);
      shipment = await logistics.shipments(0);
      expect(shipment.status).to.equal(2); // InTransit

      await logistics.connect(courier).updateStatus(0, 3);
      shipment = await logistics.shipments(0);
      expect(shipment.status).to.equal(3); // Delivered
    });
  });
});
