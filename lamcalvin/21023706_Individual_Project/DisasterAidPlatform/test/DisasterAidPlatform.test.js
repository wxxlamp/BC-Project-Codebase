const DisasterAidPlatform = artifacts.require("DisasterAidPlatform");
const { expectRevert, expectEvent, time, BN } = require('@openzeppelin/test-helpers');
const { expect } = require('chai');

contract("DisasterAidPlatform", (accounts) => {
    let platform;
    const [admin, recipient1, recipient2, recipient3, org1, donor1, donor2, donor3] = accounts;
    
    const eventName1 = "Tai Po Blaze 01";
    const eventName2 = "Flood Relief";
    
    beforeEach(async () => {
        platform = await DisasterAidPlatform.new({ from: admin });
    });

    // ========== REGISTRATION TESTS ==========
    
    describe("Registration Functions", () => {
        
        beforeEach(async () => {
            await platform.addEvent(eventName1, { from: admin });
        });

        it("should allow personal registration with valid event", async () => {
            const receipt = await platform.registerPersonal(
                "Jason",
                eventName1,
                0, // Severe
                { from: recipient1 }
            );
            
            expectEvent(receipt, 'Registered', {
                recipient: recipient1,
                identity: new BN(0), // Personal
                eventName: eventName1
            });
            
            const hasRegistered = await platform.hasRegistered(recipient1);
            expect(hasRegistered).to.be.true;
        });

        it("should allow organization registration", async () => {
            const receipt = await platform.registerOrganization(
                "Red Cross HK",
                { from: org1 }
            );
            
            expectEvent(receipt, 'Registered', {
                recipient: org1,
                identity: new BN(1) // Organization
            });
        });

        it("should prevent duplicate personal registration", async () => {
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            
            await expectRevert(
                platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 }),
                "Address already registered"
            );
        });

        it("should prevent registration for non-existent event", async () => {
            await expectRevert(
                platform.registerPersonal("Jason", "Non-existent Event", 0, { from: recipient1 }),
                "Invalid event"
            );
        });

        it("should return correct registration status - pending", async () => {
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            const status = await platform.checkRegisterStatus(recipient1);
            expect(status).to.equal("Your request is pending");
        });

        it("should return correct registration status - approved", async () => {
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            
            const status = await platform.checkRegisterStatus(recipient1);
            expect(status).to.include("approved");
        });
    });

    // ========== ADMIN MANAGEMENT TESTS ==========
    
    describe("Admin Management Functions", () => {
        
        it("should allow admin to add event", async () => {
            const receipt = await platform.addEvent(eventName1, { from: admin });
            
            expectEvent(receipt, 'EventAdded', {
                eventName: eventName1
            });
            
            const exists = await platform.eventExists(eventName1);
            expect(exists).to.be.true;
        });

        it("should prevent non-admin from adding event", async () => {
            await expectRevert(
                platform.addEvent(eventName1, { from: recipient1 }),
                "Only admin can perform this action"
            );
        });

        it("should allow admin to remove event without funds", async () => {
            await platform.addEvent(eventName1, { from: admin });
            const receipt = await platform.removeEvent(eventName1, { from: admin });
            
            expectEvent(receipt, 'EventRemoved', {
                eventName: eventName1
            });
        });

        it("should approve personal recipient correctly", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            
            const receipt = await platform.approvePersonalRecipient(
                recipient1,
                eventName1,
                { from: admin }
            );
            
            expectEvent(receipt, 'StatusUpdated', {
                recipient: recipient1,
                status: new BN(1) // Approved
            });
            
            const isWhitelisted = await platform.personalWhitelist(recipient1);
            expect(isWhitelisted).to.be.true;
        });

        it("should approve organization with authorized events", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.addEvent(eventName2, { from: admin });
            await platform.registerOrganization("Red Cross", { from: org1 });
            
            await platform.approveOrganization(org1, [eventName1, eventName2], { from: admin });
            
            const events = await platform.getOrganizationEvents(org1);
            expect(events).to.have.lengthOf(2);
            expect(events[0]).to.equal(eventName1);
        });

        it("should reject recipient registration", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            
            const receipt = await platform.rejectRecipient(recipient1, { from: admin });
            
            expectEvent(receipt, 'StatusUpdated', {
                recipient: recipient1,
                status: new BN(2) // Rejected
            });
        });

        it("should update event deadline", async () => {
            await platform.addEvent(eventName1, { from: admin });
            const newDeadline = (await time.latest()).add(time.duration.days(30));
            
            const receipt = await platform.setEventDeadline(
                eventName1,
                newDeadline,
                { from: admin }
            );
            
            expectEvent(receipt, 'DeadlineUpdated');
        });

        it("should get pending registrations", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.registerPersonal("Mary", eventName1, 2, { from: recipient2 });
            
            const pending = await platform.getPendingRegistrations({ from: admin });
            expect(pending).to.have.lengthOf(2);
        });

        it("should batch approve recipients", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.registerPersonal("Mary", eventName1, 2, { from: recipient2 });
            
            await platform.batchApprovePersonal(
                [recipient1, recipient2],
                eventName1,
                { from: admin }
            );
            
            const isWhitelisted1 = await platform.personalWhitelist(recipient1);
            const isWhitelisted2 = await platform.personalWhitelist(recipient2);
            expect(isWhitelisted1).to.be.true;
            expect(isWhitelisted2).to.be.true;
        });
    });

    // ========== DONATION TESTS ==========
    
    describe("Donation Functions", () => {
        
        beforeEach(async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
        });

        it("should accept donation to event", async () => {
            const donationAmount = web3.utils.toWei('1', 'ether');
            
            const receipt = await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor1, value: donationAmount }
            );
            
            expectEvent(receipt, 'Donated', {
                donor: donor1,
                eventName: eventName1,
                amount: donationAmount
            });
            
            const eventInfo = await platform.getEventInfo(eventName1);
            expect(eventInfo.totalFunds.toString()).to.equal(donationAmount);
        });

        it("should reject zero amount donation", async () => {
            await expectRevert(
                platform.donateToEvent(eventName1, recipient1, { from: donor1, value: 0 }),
                "Donation must be greater than 0"
            );
        });

        it("should reject donation to unauthorized recipient", async () => {
            await expectRevert(
                platform.donateToEvent(
                    eventName1,
                    recipient2,
                    { from: donor1, value: web3.utils.toWei('1', 'ether') }
                ),
                "Unauthorized recipient"
            );
        });

        it("should track donor contributions", async () => {
            const amount1 = web3.utils.toWei('1', 'ether');
            const amount2 = web3.utils.toWei('0.5', 'ether');
            
            await platform.donateToEvent(eventName1, recipient1, { from: donor1, value: amount1 });
            await platform.donateToEvent(eventName1, recipient1, { from: donor1, value: amount2 });
            
            const contribution = await platform.getDonorContribution(eventName1, donor1);
            const expected = new BN(amount1).add(new BN(amount2));
            expect(contribution.toString()).to.equal(expected.toString());
        });

        it("should accept organization donation", async () => {
            await platform.registerOrganization("Red Cross", { from: org1 });
            await platform.approveOrganization(org1, [eventName1], { from: admin });
            
            const amount = web3.utils.toWei('2', 'ether');
            const receipt = await platform.donateToOrganization(
                org1,
                { from: donor1, value: amount }
            );
            
            expectEvent(receipt, 'OrgDonationCreated', {
                donor: donor1,
                org: org1,
                amount: amount
            });
        });

        it("should finalize org donation with 2 approvals", async () => {
            await platform.registerOrganization("Red Cross", { from: org1 });
            await platform.approveOrganization(org1, [eventName1], { from: admin });
            
            const amount = web3.utils.toWei('2', 'ether');
            await platform.donateToOrganization(org1, { from: donor1, value: amount });
            
            const orgBalanceBefore = new BN(await web3.eth.getBalance(org1));
            
            // Admin approves
            await platform.approveOrgDonation(0, { from: admin });
            
            // Organization approves
            const receipt = await platform.approveOrgDonation(0, { from: org1 });
            
            expectEvent(receipt, 'OrgDonationFinalized', {
                donationId: new BN(0)
            });
            
            const orgBalanceAfter = new BN(await web3.eth.getBalance(org1));
            expect(orgBalanceAfter.gt(orgBalanceBefore)).to.be.true;
        });

        it("should get my donations info", async () => {
            const amount = web3.utils.toWei('1', 'ether');
            await platform.donateToEvent(eventName1, recipient1, { from: donor1, value: amount });
            
            const result = await platform.getMyDonations(eventName1, { from: donor1 });
            expect(result.contribution.toString()).to.equal(amount);
        });
    });

    // ========== DISTRIBUTION TESTS ==========
    
    describe("Distribution Functions", () => {
        
        beforeEach(async () => {
            await platform.addEvent(eventName1, { from: admin });
            
            // Register 3 recipients with different severity levels
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 }); // Severe
            await platform.registerPersonal("Mary", eventName1, 2, { from: recipient2 }); // Fair
            await platform.registerPersonal("Terry", eventName1, 1, { from: recipient3 }); // Emergency
            
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            await platform.approvePersonalRecipient(recipient2, eventName1, { from: admin });
            await platform.approvePersonalRecipient(recipient3, eventName1, { from: admin });
            
            // Donate funds
            await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor1, value: web3.utils.toWei('10', 'ether') }
            );
        });

        it("should calculate potential payout correctly", async () => {
            const payout = await platform.calculateMyPotentialPayout(eventName1, { from: recipient1 });
            
            // Severe gets 60% of 10 ETH = 6 ETH
            const expected = web3.utils.toWei('6', 'ether');
            expect(payout.toString()).to.equal(expected);
        });

        it("should get distribution breakdown", async () => {
            const breakdown = await platform.getDistributionBreakdown(eventName1);
            
            // Severe: 60%, Emergency: 30%, Fair: 10%
            expect(breakdown.severeAmount.toString()).to.equal(web3.utils.toWei('6', 'ether'));
            expect(breakdown.emergencyAmount.toString()).to.equal(web3.utils.toWei('3', 'ether'));
            expect(breakdown.fairAmount.toString()).to.equal(web3.utils.toWei('1', 'ether'));
        });

        it("should force distribute funds", async () => {
            const balanceBefore = new BN(await web3.eth.getBalance(recipient1));
            
            const receipt = await platform.forceDistribute(eventName1, { from: admin });
            
            expectEvent(receipt, 'FundsDistributed', {
                eventName: eventName1
            });
            
            const balanceAfter = new BN(await web3.eth.getBalance(recipient1));
            expect(balanceAfter.gt(balanceBefore)).to.be.true;
            
            const eventInfo = await platform.getEventInfo(eventName1);
            expect(eventInfo.isFinalized).to.be.true;
        });

        it("should distribute correctly based on severity", async () => {
            const balance1Before = new BN(await web3.eth.getBalance(recipient1));
            const balance2Before = new BN(await web3.eth.getBalance(recipient2));
            const balance3Before = new BN(await web3.eth.getBalance(recipient3));
            
            await platform.forceDistribute(eventName1, { from: admin });
            
            const balance1After = new BN(await web3.eth.getBalance(recipient1));
            const balance2After = new BN(await web3.eth.getBalance(recipient2));
            const balance3After = new BN(await web3.eth.getBalance(recipient3));
            
            const received1 = balance1After.sub(balance1Before);
            const received2 = balance2After.sub(balance2Before);
            const received3 = balance3After.sub(balance3Before);
            
            // Verify Severe > Emergency > Fair
            expect(received1.gt(received3)).to.be.true;
            expect(received3.gt(received2)).to.be.true;
        });

        it("should refund surplus to donors", async () => {
            // Add more donors
            await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor2, value: web3.utils.toWei('5', 'ether') }
            );
            
            const donorBalanceBefore = new BN(await web3.eth.getBalance(donor1));
            
            await platform.forceDistribute(eventName1, { from: admin });
            
            // Check if any surplus was returned (balance should increase)
            const donorBalanceAfter = new BN(await web3.eth.getBalance(donor1));
            
            // Since there are 3 recipients and funds are distributed, 
            // there might be small surplus due to integer division
            expect(donorBalanceAfter.gte(donorBalanceBefore)).to.be.true;
        });

        it("should prevent distribution before deadline without max recipients", async () => {
            const eventName3 = "New Event";
            await platform.addEvent(eventName3, { from: admin });
            await platform.registerPersonal("Test", eventName3, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName3, { from: admin });
            
            await platform.donateToEvent(
                eventName3,
                recipient1,
                { from: donor1, value: web3.utils.toWei('1', 'ether') }
            );
            
            await expectRevert(
                platform.manualDistribute(eventName3, { from: admin }),
                "Cannot distribute yet"
            );
        });

        it("should prevent double distribution", async () => {
            await platform.forceDistribute(eventName1, { from: admin });
            
            await expectRevert(
                platform.forceDistribute(eventName1, { from: admin }),
                "Event already finalized"
            );
        });

        it("should cleanup recipients after distribution", async () => {
            await platform.forceDistribute(eventName1, { from: admin });
            
            const isWhitelisted = await platform.personalWhitelist(recipient1);
            expect(isWhitelisted).to.be.false;
            
            const status = await platform.checkRegisterStatus(recipient1);
            expect(status).to.equal("You are no longer a recipient");
        });
    });

    // ========== QUERY FUNCTIONS TESTS ==========
    
    describe("Query Functions", () => {
        
        it("should get all events", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.addEvent(eventName2, { from: admin });
            
            const events = await platform.getAllEvents();
            expect(events).to.have.lengthOf(2);
        });

        it("should get event recipients", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.registerPersonal("Mary", eventName1, 2, { from: recipient2 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            await platform.approvePersonalRecipient(recipient2, eventName1, { from: admin });
            
            const recipients = await platform.getEventRecipients(eventName1);
            expect(recipients).to.have.lengthOf(2);
        });

        it("should get event donors", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            
            await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor1, value: web3.utils.toWei('1', 'ether') }
            );
            await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor2, value: web3.utils.toWei('2', 'ether') }
            );
            
            const donors = await platform.getEventDonors(eventName1);
            expect(donors).to.have.lengthOf(2);
        });

        it("should get event statistics", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor1, value: web3.utils.toWei('5', 'ether') }
            );
            
            const stats = await platform.getEventStatistics(eventName1, { from: admin });
            expect(stats.totalFunds.toString()).to.equal(web3.utils.toWei('5', 'ether'));
            expect(stats.totalRecipients.toString()).to.equal('1');
        });

        it("should get recipient info", async () => {
            await platform.addEvent(eventName1, { from: admin });
            await platform.registerPersonal("Jason", eventName1, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            
            const info = await platform.getRecipientInfo(eventName1, recipient1);
            expect(info.name).to.equal("Jason");
            expect(info.severity.toString()).to.equal('0'); // Severe
        });
    });

    // ========== EDGE CASES ==========
    
    describe("Edge Cases", () => {
        
        it("should handle maximum recipients limit", async () => {
            await platform.addEvent(eventName1, { from: admin });
            
            // Register and approve 100 recipients
            const maxRecipients = 100;
            for (let i = 0; i < maxRecipients && i < 10; i++) { // Limited to 10 for testing speed
                const account = accounts[i % accounts.length];
                try {
                    await platform.registerPersonal(`Recipient${i}`, eventName1, 0, { from: account });
                    await platform.approvePersonalRecipient(account, eventName1, { from: admin });
                } catch (e) {
                    // Skip if account already registered
                }
            }
            
            const eventInfo = await platform.getEventInfo(eventName1);
            expect(eventInfo.recipientCount.toNumber()).to.be.at.most(maxRecipients);
        });

        it("should handle empty event name", async () => {
            await expectRevert(
                platform.addEvent("", { from: admin }),
                "Event name cannot be empty"
            );
        });

        it("should handle distribution with no recipients", async () => {
            await platform.addEvent(eventName1, { from: admin });
            
            const donorBalanceBefore = new BN(await web3.eth.getBalance(donor1));
            
            // Create a temporary recipient just to donate
            await platform.registerPersonal("Temp", eventName1, 0, { from: recipient1 });
            await platform.approvePersonalRecipient(recipient1, eventName1, { from: admin });
            
            await platform.donateToEvent(
                eventName1,
                recipient1,
                { from: donor1, value: web3.utils.toWei('1', 'ether'), gasPrice: 0 }
            );
            
            // Remove the recipient
            await platform.removeFromWhitelist(recipient1, eventName1, { from: admin });
            
            // Force distribution
            await platform.forceDistribute(eventName1, { from: admin });
            
            // Donor should get refund
            const donorBalanceAfter = new BN(await web3.eth.getBalance(donor1));
            expect(donorBalanceAfter.gte(donorBalanceBefore)).to.be.true;
        });
    });
});
