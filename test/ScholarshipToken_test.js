const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("ScholarshipToken", function () {
    it("role gating + mint/transfer/redeem", async function () {
        const [owner, officer, student, partner, stranger] = await ethers.getSigners();
        const Token = await ethers.getContractFactory("ScholarshipToken");
        const cap = ethers.parseUnits("1000", 18);
        const token = await Token.deploy("Scholarship Token", "SCH", cap);

        // --- grant roles ---
        await token.connect(owner).grantOfficer(officer.address);
        await token.connect(owner).grantPartner(partner.address);

        // --- non-officer cannot mint ---
        // OpenZeppelin v5 uses custom errors instead of string reverts
        await expect(
            token.connect(stranger).mintScholarship(student.address, 1n, "x")
        )
            .to.be.revertedWithCustomError(token, "AccessControlUnauthorizedAccount")
            .withArgs(stranger.address, await token.SCHOLARSHIP_OFFICER_ROLE());

        // --- officer mints ---
        const amt = ethers.parseUnits("100", 18);
        await expect(token.connect(officer).mintScholarship(student.address, amt, "Semester A"))
            .to.emit(token, "ScholarshipMinted");

        expect(await token.balanceOf(student.address)).to.equal(amt);

        // --- transfer ---
        const give = ethers.parseUnits("10", 18);
        await token.connect(student).transfer(stranger.address, give);
        expect(await token.balanceOf(stranger.address)).to.equal(give);

        // --- redeem at partner ---
        const redeemAmt = ethers.parseUnits("5", 18);
        await expect(token.connect(student).redeem(redeemAmt, partner.address, "canteen"))
            .to.emit(token, "Redeemed")
            .withArgs(student.address, partner.address, redeemAmt, "canteen");

        // --- total supply decreased by redeemAmt ---
        const total = await token.totalSupply();
        expect(total).to.equal(amt - redeemAmt); // transfer doesn't change supply, burn does
    });

    it("cap enforced", async function () {
        const [owner, officer, student] = await ethers.getSigners();
        const Token = await ethers.getContractFactory("ScholarshipToken");
        const cap = ethers.parseUnits("10", 18);
        const token = await Token.deploy("Scholarship Token", "SCH", cap);
        await token.connect(owner).grantOfficer(officer.address);

        await token.connect(officer).mintScholarship(student.address, cap, "ok");

        await expect(
            token.connect(officer).mintScholarship(student.address, 1n, "overflow")
        ).to.be.revertedWith("Cap exceeded");
    });
});
