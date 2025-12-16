const { expect } = require("chai");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { ethers } = require("hardhat");

describe("RoyaltyDistribution", function () {
  let royaltyDistribution;
  let owner;
  let publisher1;
  let publisher2;
  let printingHouse1;
  let printingHouse2;
  let unauthorized;

  const BOOK_TITLE = "Blockchain Fundamentals";
  const PRICE_PER_COPY = ethers.parseEther("0.01"); // 0.01 ETH
  const ROYALTY_PERCENTAGE = 10; // 10%

  beforeEach(async function () {
    [owner, publisher1, publisher2, printingHouse1, printingHouse2, unauthorized] = 
      await ethers.getSigners();

    const RoyaltyDistribution = await ethers.getContractFactory("RoyaltyDistribution");
    royaltyDistribution = await RoyaltyDistribution.deploy();
    await royaltyDistribution.waitForDeployment();
  });

  describe("Deployment", function () {
    it("Should set the correct owner", async function () {
      expect(await royaltyDistribution.owner()).to.equal(owner.address);
    });

    it("Should initialize with zero books and prints", async function () {
      expect(await royaltyDistribution.getTotalBooks()).to.equal(0);
      expect(await royaltyDistribution.getTotalPrints()).to.equal(0);
    });
  });

  describe("Publisher Registration", function () {
    it("Should allow owner to register a publisher", async function () {
      await expect(royaltyDistribution.registerPublisher(publisher1.address))
        .to.emit(royaltyDistribution, "PublisherRegistered")
        .withArgs(publisher1.address, anyValue);

      expect(await royaltyDistribution.isPublisher(publisher1.address)).to.be.true;
    });

    it("Should not allow non-owner to register a publisher", async function () {
      await expect(
        royaltyDistribution.connect(unauthorized).registerPublisher(publisher1.address)
      ).to.be.revertedWithCustomError(royaltyDistribution, "OwnableUnauthorizedAccount");
    });

    it("Should not allow registering zero address", async function () {
      await expect(
        royaltyDistribution.registerPublisher(ethers.ZeroAddress)
      ).to.be.revertedWith("Invalid publisher address");
    });

    it("Should not allow registering same publisher twice", async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await expect(
        royaltyDistribution.registerPublisher(publisher1.address)
      ).to.be.revertedWith("Publisher already registered");
    });
  });

  describe("Printing House Registration", function () {
    it("Should allow owner to register a printing house", async function () {
      await expect(royaltyDistribution.registerPrintingHouse(printingHouse1.address))
        .to.emit(royaltyDistribution, "PrintingHouseRegistered")
        .withArgs(printingHouse1.address, anyValue);

      expect(await royaltyDistribution.isPrintingHouse(printingHouse1.address)).to.be.true;
    });

    it("Should not allow non-owner to register a printing house", async function () {
      await expect(
        royaltyDistribution.connect(unauthorized).registerPrintingHouse(printingHouse1.address)
      ).to.be.revertedWithCustomError(royaltyDistribution, "OwnableUnauthorizedAccount");
    });

    it("Should not allow registering zero address", async function () {
      await expect(
        royaltyDistribution.registerPrintingHouse(ethers.ZeroAddress)
      ).to.be.revertedWith("Invalid printing house address");
    });

    it("Should not allow registering same printing house twice", async function () {
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
      await expect(
        royaltyDistribution.registerPrintingHouse(printingHouse1.address)
      ).to.be.revertedWith("Printing house already registered");
    });
  });

  describe("Book Licensing", function () {
    beforeEach(async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
    });

    it("Should allow registered publisher to license a book", async function () {
      await expect(
        royaltyDistribution.connect(publisher1).licenseBook(
          printingHouse1.address,
          BOOK_TITLE,
          PRICE_PER_COPY,
          ROYALTY_PERCENTAGE
        )
      ).to.emit(royaltyDistribution, "BookLicensed");

      const bookDetails = await royaltyDistribution.getBookDetails(1);
      expect(bookDetails.title).to.equal(BOOK_TITLE);
      expect(bookDetails.publisher).to.equal(publisher1.address);
      expect(bookDetails.printingHouse).to.equal(printingHouse1.address);
      expect(bookDetails.pricePerCopy).to.equal(PRICE_PER_COPY);
      expect(bookDetails.royaltyPercentage).to.equal(ROYALTY_PERCENTAGE);
      expect(bookDetails.isActive).to.be.true;
    });

    it("Should not allow unregistered publisher to license a book", async function () {
      await expect(
        royaltyDistribution.connect(unauthorized).licenseBook(
          printingHouse1.address,
          BOOK_TITLE,
          PRICE_PER_COPY,
          ROYALTY_PERCENTAGE
        )
      ).to.be.revertedWith("Not a registered publisher");
    });

    it("Should not allow licensing to unregistered printing house", async function () {
      await expect(
        royaltyDistribution.connect(publisher1).licenseBook(
          unauthorized.address,
          BOOK_TITLE,
          PRICE_PER_COPY,
          ROYALTY_PERCENTAGE
        )
      ).to.be.revertedWith("Printing house not registered");
    });

    it("Should not allow empty title", async function () {
      await expect(
        royaltyDistribution.connect(publisher1).licenseBook(
          printingHouse1.address,
          "",
          PRICE_PER_COPY,
          ROYALTY_PERCENTAGE
        )
      ).to.be.revertedWith("Title cannot be empty");
    });

    it("Should not allow zero price", async function () {
      await expect(
        royaltyDistribution.connect(publisher1).licenseBook(
          printingHouse1.address,
          BOOK_TITLE,
          0,
          ROYALTY_PERCENTAGE
        )
      ).to.be.revertedWith("Price must be greater than zero");
    });

    it("Should not allow invalid royalty percentage", async function () {
      await expect(
        royaltyDistribution.connect(publisher1).licenseBook(
          printingHouse1.address,
          BOOK_TITLE,
          PRICE_PER_COPY,
          0
        )
      ).to.be.revertedWith("Invalid royalty percentage");

      await expect(
        royaltyDistribution.connect(publisher1).licenseBook(
          printingHouse1.address,
          BOOK_TITLE,
          PRICE_PER_COPY,
          101
        )
      ).to.be.revertedWith("Invalid royalty percentage");
    });

    it("Should increment book ID correctly", async function () {
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        BOOK_TITLE,
        PRICE_PER_COPY,
        ROYALTY_PERCENTAGE
      );

      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        "Another Book",
        PRICE_PER_COPY,
        ROYALTY_PERCENTAGE
      );

      expect(await royaltyDistribution.getTotalBooks()).to.equal(2);
    });
  });

  describe("License Revocation", function () {
    beforeEach(async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        BOOK_TITLE,
        PRICE_PER_COPY,
        ROYALTY_PERCENTAGE
      );
    });

    it("Should allow publisher to revoke their own license", async function () {
      await expect(royaltyDistribution.connect(publisher1).revokeLicense(1))
        .to.emit(royaltyDistribution, "LicenseRevoked")
        .withArgs(1, publisher1.address);

      const bookDetails = await royaltyDistribution.getBookDetails(1);
      expect(bookDetails.isActive).to.be.false;
    });

    it("Should not allow non-publisher to revoke license", async function () {
      await royaltyDistribution.registerPublisher(publisher2.address);
      await expect(
        royaltyDistribution.connect(publisher2).revokeLicense(1)
      ).to.be.revertedWith("Not the book publisher");
    });

    it("Should not allow revoking already revoked license", async function () {
      await royaltyDistribution.connect(publisher1).revokeLicense(1);
      await expect(
        royaltyDistribution.connect(publisher1).revokeLicense(1)
      ).to.be.revertedWith("License already revoked");
    });
  });

  describe("Print Recording and Royalty Payment", function () {
    beforeEach(async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        BOOK_TITLE,
        PRICE_PER_COPY,
        ROYALTY_PERCENTAGE
      );
    });

    it("Should allow printing house to record a print with correct payment", async function () {
      const expectedRoyalty = (PRICE_PER_COPY * BigInt(ROYALTY_PERCENTAGE)) / 100n;

      await expect(
        royaltyDistribution.connect(printingHouse1).recordPrint(1, {
          value: PRICE_PER_COPY
        })
      ).to.emit(royaltyDistribution, "PrintRecorded");

      const bookDetails = await royaltyDistribution.getBookDetails(1);
      expect(bookDetails.totalPrints).to.equal(1);
      expect(bookDetails.totalRoyalties).to.equal(expectedRoyalty);

      const [availableRoyalties] = await royaltyDistribution.getPublisherRoyalties(
        publisher1.address
      );
      expect(availableRoyalties).to.equal(expectedRoyalty);
    });

    it("Should not allow recording print with incorrect payment", async function () {
      await expect(
        royaltyDistribution.connect(printingHouse1).recordPrint(1, {
          value: ethers.parseEther("0.005")
        })
      ).to.be.revertedWith("Incorrect payment amount");
    });

    it("Should not allow unauthorized printing house to record print", async function () {
      await royaltyDistribution.registerPrintingHouse(printingHouse2.address);
      await expect(
        royaltyDistribution.connect(printingHouse2).recordPrint(1, {
          value: PRICE_PER_COPY
        })
      ).to.be.revertedWith("Not authorized for this book");
    });

    it("Should not allow recording print for inactive license", async function () {
      await royaltyDistribution.connect(publisher1).revokeLicense(1);
      await expect(
        royaltyDistribution.connect(printingHouse1).recordPrint(1, {
          value: PRICE_PER_COPY
        })
      ).to.be.revertedWith("Book license is not active");
    });

    it("Should accumulate royalties correctly for multiple prints", async function () {
      const expectedRoyaltyPerPrint = (PRICE_PER_COPY * BigInt(ROYALTY_PERCENTAGE)) / 100n;
      const numberOfPrints = 5;

      for (let i = 0; i < numberOfPrints; i++) {
        await royaltyDistribution.connect(printingHouse1).recordPrint(1, {
          value: PRICE_PER_COPY
        });
      }

      const bookDetails = await royaltyDistribution.getBookDetails(1);
      expect(bookDetails.totalPrints).to.equal(numberOfPrints);
      expect(bookDetails.totalRoyalties).to.equal(expectedRoyaltyPerPrint * BigInt(numberOfPrints));

      const [availableRoyalties] = await royaltyDistribution.getPublisherRoyalties(
        publisher1.address
      );
      expect(availableRoyalties).to.equal(expectedRoyaltyPerPrint * BigInt(numberOfPrints));
    });
  });

  describe("Royalty Withdrawal", function () {
    beforeEach(async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        BOOK_TITLE,
        PRICE_PER_COPY,
        ROYALTY_PERCENTAGE
      );
      
      // Record some prints to accumulate royalties
      await royaltyDistribution.connect(printingHouse1).recordPrint(1, {
        value: PRICE_PER_COPY
      });
    });

    it("Should allow publisher to withdraw accumulated royalties", async function () {
      const expectedRoyalty = (PRICE_PER_COPY * BigInt(ROYALTY_PERCENTAGE)) / 100n;
      const initialBalance = await ethers.provider.getBalance(publisher1.address);

      const tx = await royaltyDistribution.connect(publisher1).withdrawRoyalties();
      const receipt = await tx.wait();
      const gasUsed = receipt.gasUsed * receipt.gasPrice;

      const finalBalance = await ethers.provider.getBalance(publisher1.address);
      expect(finalBalance).to.equal(initialBalance + expectedRoyalty - gasUsed);

      const [availableRoyalties] = await royaltyDistribution.getPublisherRoyalties(
        publisher1.address
      );
      expect(availableRoyalties).to.equal(0);
    });

    it("Should emit RoyaltyWithdrawn event", async function () {
      const expectedRoyalty = (PRICE_PER_COPY * BigInt(ROYALTY_PERCENTAGE)) / 100n;
      
      await expect(royaltyDistribution.connect(publisher1).withdrawRoyalties())
        .to.emit(royaltyDistribution, "RoyaltyWithdrawn")
        .withArgs(publisher1.address, expectedRoyalty);
    });

    it("Should not allow withdrawal with zero balance", async function () {
      await royaltyDistribution.connect(publisher1).withdrawRoyalties();
      await expect(
        royaltyDistribution.connect(publisher1).withdrawRoyalties()
      ).to.be.revertedWith("No royalties to withdraw");
    });

    it("Should not allow unregistered user to withdraw", async function () {
      await expect(
        royaltyDistribution.connect(unauthorized).withdrawRoyalties()
      ).to.be.revertedWith("Not a registered publisher");
    });
  });

  describe("View Functions", function () {
    beforeEach(async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        BOOK_TITLE,
        PRICE_PER_COPY,
        ROYALTY_PERCENTAGE
      );
      await royaltyDistribution.connect(printingHouse1).recordPrint(1, {
        value: PRICE_PER_COPY
      });
    });

    it("Should return correct book details", async function () {
      const bookDetails = await royaltyDistribution.getBookDetails(1);
      expect(bookDetails.bookId).to.equal(1);
      expect(bookDetails.title).to.equal(BOOK_TITLE);
      expect(bookDetails.publisher).to.equal(publisher1.address);
      expect(bookDetails.printingHouse).to.equal(printingHouse1.address);
      expect(bookDetails.pricePerCopy).to.equal(PRICE_PER_COPY);
      expect(bookDetails.royaltyPercentage).to.equal(ROYALTY_PERCENTAGE);
      expect(bookDetails.totalPrints).to.equal(1);
      expect(bookDetails.isActive).to.be.true;
    });

    it("Should return correct publisher royalties", async function () {
      const expectedRoyalty = (PRICE_PER_COPY * BigInt(ROYALTY_PERCENTAGE)) / 100n;
      const [availableRoyalties, totalBooks] = await royaltyDistribution.getPublisherRoyalties(
        publisher1.address
      );
      expect(availableRoyalties).to.equal(expectedRoyalty);
      expect(totalBooks).to.equal(1);
    });

    it("Should return correct print history", async function () {
      const expectedRoyalty = (PRICE_PER_COPY * BigInt(ROYALTY_PERCENTAGE)) / 100n;
      const printRecord = await royaltyDistribution.getPrintHistory(1, 1);
      expect(printRecord.printId).to.equal(1);
      expect(printRecord.bookId).to.equal(1);
      expect(printRecord.printingHouse).to.equal(printingHouse1.address);
      expect(printRecord.royaltyPaid).to.equal(expectedRoyalty);
    });

    it("Should return publisher books", async function () {
      const books = await royaltyDistribution.getPublisherBooks(publisher1.address);
      expect(books.length).to.equal(1);
      expect(books[0]).to.equal(1);
    });

    it("Should return printing house books", async function () {
      const books = await royaltyDistribution.getPrintingHouseBooks(printingHouse1.address);
      expect(books.length).to.equal(1);
      expect(books[0]).to.equal(1);
    });

    it("Should revert when querying non-existent book", async function () {
      await expect(
        royaltyDistribution.getBookDetails(999)
      ).to.be.revertedWith("Book does not exist");
    });

    it("Should revert when print record doesn't match book ID", async function () {
      await expect(
        royaltyDistribution.getPrintHistory(1, 999)
      ).to.be.revertedWith("Print record does not match book ID");
    });
  });

  describe("Complex Scenarios", function () {
    it("Should handle multiple publishers and printing houses", async function () {
      // Register entities
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPublisher(publisher2.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse2.address);

      // License books
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        "Book 1",
        PRICE_PER_COPY,
        10
      );

      await royaltyDistribution.connect(publisher2).licenseBook(
        printingHouse2.address,
        "Book 2",
        ethers.parseEther("0.02"),
        20
      );

      // Record prints
      await royaltyDistribution.connect(printingHouse1).recordPrint(1, {
        value: PRICE_PER_COPY
      });

      await royaltyDistribution.connect(printingHouse2).recordPrint(2, {
        value: ethers.parseEther("0.02")
      });

      // Verify royalties
      const [royalties1] = await royaltyDistribution.getPublisherRoyalties(publisher1.address);
      const [royalties2] = await royaltyDistribution.getPublisherRoyalties(publisher2.address);

      expect(royalties1).to.equal((PRICE_PER_COPY * 10n) / 100n);
      expect(royalties2).to.equal((ethers.parseEther("0.02") * 20n) / 100n);
    });

    it("Should handle different royalty percentages correctly", async function () {
      await royaltyDistribution.registerPublisher(publisher1.address);
      await royaltyDistribution.registerPrintingHouse(printingHouse1.address);

      // License books with different royalty percentages
      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        "Book with 5% royalty",
        PRICE_PER_COPY,
        5
      );

      await royaltyDistribution.connect(publisher1).licenseBook(
        printingHouse1.address,
        "Book with 50% royalty",
        PRICE_PER_COPY,
        50
      );

      // Record prints
      await royaltyDistribution.connect(printingHouse1).recordPrint(1, {
        value: PRICE_PER_COPY
      });

      await royaltyDistribution.connect(printingHouse1).recordPrint(2, {
        value: PRICE_PER_COPY
      });

      const [totalRoyalties] = await royaltyDistribution.getPublisherRoyalties(publisher1.address);
      const expectedTotal = (PRICE_PER_COPY * 5n) / 100n + (PRICE_PER_COPY * 50n) / 100n;
      expect(totalRoyalties).to.equal(expectedTotal);
    });
  });
});
