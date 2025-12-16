// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title RoyaltyDistribution
 * @author Du Jun Rong
 * @notice Decentralized Print-on-Demand Royalty Distribution System
 * @dev Manages book licensing, print recording, and automated royalty payments
 */
contract RoyaltyDistribution is Ownable, ReentrancyGuard {
    
    // ============ State Variables ============
    
    uint256 private nextBookId = 1;
    uint256 private nextPrintId = 1;
    
    // ============ Structs ============
    
    struct Book {
        uint256 bookId;
        address publisher;
        address printingHouse;
        string title;
        uint256 pricePerCopy;      // Price in wei
        uint256 royaltyPercentage; // Royalty percentage (0-100)
        uint256 totalPrints;
        uint256 totalRoyalties;
        bool isActive;
        uint256 licensedAt;
    }
    
    struct PrintRecord {
        uint256 printId;
        uint256 bookId;
        address printingHouse;
        uint256 timestamp;
        uint256 royaltyPaid;
    }
    
    // ============ Mappings ============
    
    mapping(address => bool) public registeredPublishers;
    mapping(address => bool) public registeredPrintingHouses;
    mapping(uint256 => Book) public books;
    mapping(uint256 => PrintRecord) public printRecords;
    mapping(address => uint256) public publisherRoyalties;
    mapping(address => uint256[]) private publisherBooks;
    mapping(address => uint256[]) private printingHouseBooks;
    
    // ============ Events ============
    
    event PublisherRegistered(address indexed publisher, uint256 timestamp);
    event PrintingHouseRegistered(address indexed printingHouse, uint256 timestamp);
    event BookLicensed(
        uint256 indexed bookId,
        address indexed publisher,
        address indexed printingHouse,
        string title,
        uint256 pricePerCopy,
        uint256 royaltyPercentage
    );
    event LicenseRevoked(uint256 indexed bookId, address indexed publisher);
    event PrintRecorded(
        uint256 indexed printId,
        uint256 indexed bookId,
        address indexed printingHouse,
        uint256 royaltyPaid
    );
    event RoyaltyWithdrawn(address indexed publisher, uint256 amount);
    
    // ============ Modifiers ============
    
    modifier onlyRegisteredPublisher() {
        require(registeredPublishers[msg.sender], "Not a registered publisher");
        _;
    }
    
    modifier onlyRegisteredPrintingHouse() {
        require(registeredPrintingHouses[msg.sender], "Not a registered printing house");
        _;
    }
    
    modifier bookExists(uint256 _bookId) {
        require(_bookId > 0 && _bookId < nextBookId, "Book does not exist");
        _;
    }
    
    modifier bookActive(uint256 _bookId) {
        require(books[_bookId].isActive, "Book license is not active");
        _;
    }
    
    // ============ Constructor ============
    
    constructor() Ownable(msg.sender) {
        // Contract deployer becomes admin
    }
    
    // ============ Admin Functions ============
    
    /**
     * @notice Register a new publisher (admin only)
     * @param _publisher Address of the publisher to register
     */
    function registerPublisher(address _publisher) external onlyOwner {
        require(_publisher != address(0), "Invalid publisher address");
        require(!registeredPublishers[_publisher], "Publisher already registered");
        
        registeredPublishers[_publisher] = true;
        emit PublisherRegistered(_publisher, block.timestamp);
    }
    
    /**
     * @notice Register a new printing house (admin only)
     * @param _printingHouse Address of the printing house to register
     */
    function registerPrintingHouse(address _printingHouse) external onlyOwner {
        require(_printingHouse != address(0), "Invalid printing house address");
        require(!registeredPrintingHouses[_printingHouse], "Printing house already registered");
        
        registeredPrintingHouses[_printingHouse] = true;
        emit PrintingHouseRegistered(_printingHouse, block.timestamp);
    }
    
    // ============ Publisher Functions ============
    
    /**
     * @notice License a book to a printing house
     * @param _printingHouse Address of the authorized printing house
     * @param _title Title of the book
     * @param _pricePerCopy Price per copy in wei
     * @param _royaltyPercentage Royalty percentage (0-100)
     * @return bookId The ID of the newly licensed book
     */
    function licenseBook(
        address _printingHouse,
        string memory _title,
        uint256 _pricePerCopy,
        uint256 _royaltyPercentage
    ) external onlyRegisteredPublisher returns (uint256) {
        require(registeredPrintingHouses[_printingHouse], "Printing house not registered");
        require(bytes(_title).length > 0, "Title cannot be empty");
        require(_pricePerCopy > 0, "Price must be greater than zero");
        require(_royaltyPercentage > 0 && _royaltyPercentage <= 100, "Invalid royalty percentage");
        
        uint256 bookId = nextBookId++;
        
        books[bookId] = Book({
            bookId: bookId,
            publisher: msg.sender,
            printingHouse: _printingHouse,
            title: _title,
            pricePerCopy: _pricePerCopy,
            royaltyPercentage: _royaltyPercentage,
            totalPrints: 0,
            totalRoyalties: 0,
            isActive: true,
            licensedAt: block.timestamp
        });
        
        publisherBooks[msg.sender].push(bookId);
        printingHouseBooks[_printingHouse].push(bookId);
        
        emit BookLicensed(bookId, msg.sender, _printingHouse, _title, _pricePerCopy, _royaltyPercentage);
        
        return bookId;
    }
    
    /**
     * @notice Revoke a book license
     * @param _bookId ID of the book to revoke
     */
    function revokeLicense(uint256 _bookId) external onlyRegisteredPublisher bookExists(_bookId) {
        require(books[_bookId].publisher == msg.sender, "Not the book publisher");
        require(books[_bookId].isActive, "License already revoked");
        
        books[_bookId].isActive = false;
        emit LicenseRevoked(_bookId, msg.sender);
    }
    
    /**
     * @notice Withdraw accumulated royalties
     */
    function withdrawRoyalties() external onlyRegisteredPublisher nonReentrant {
        uint256 amount = publisherRoyalties[msg.sender];
        require(amount > 0, "No royalties to withdraw");
        
        publisherRoyalties[msg.sender] = 0;
        
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Withdrawal failed");
        
        emit RoyaltyWithdrawn(msg.sender, amount);
    }
    
    // ============ Printing House Functions ============
    
    /**
     * @notice Record a print and trigger royalty payment
     * @param _bookId ID of the book being printed
     */
    function recordPrint(uint256 _bookId) 
        external 
        payable 
        onlyRegisteredPrintingHouse 
        bookExists(_bookId) 
        bookActive(_bookId) 
        nonReentrant 
    {
        Book storage book = books[_bookId];
        require(book.printingHouse == msg.sender, "Not authorized for this book");
        require(msg.value == book.pricePerCopy, "Incorrect payment amount");
        
        // Calculate royalty
        uint256 royalty = (book.pricePerCopy * book.royaltyPercentage) / 100;
        
        // Update book statistics
        book.totalPrints++;
        book.totalRoyalties += royalty;
        
        // Update publisher royalties
        publisherRoyalties[book.publisher] += royalty;
        
        // Create print record
        uint256 printId = nextPrintId++;
        printRecords[printId] = PrintRecord({
            printId: printId,
            bookId: _bookId,
            printingHouse: msg.sender,
            timestamp: block.timestamp,
            royaltyPaid: royalty
        });
        
        emit PrintRecorded(printId, _bookId, msg.sender, royalty);
    }
    
    // ============ View Functions ============
    
    /**
     * @notice Get detailed information about a book
     * @param _bookId ID of the book
     * @return Book struct containing all book details
     */
    function getBookDetails(uint256 _bookId) 
        external 
        view 
        bookExists(_bookId) 
        returns (Book memory) 
    {
        return books[_bookId];
    }
    
    /**
     * @notice Get royalty information for a publisher
     * @param _publisher Address of the publisher
     * @return availableRoyalties Amount available for withdrawal
     * @return totalBooks Number of books licensed by the publisher
     */
    function getPublisherRoyalties(address _publisher) 
        external 
        view 
        returns (uint256 availableRoyalties, uint256 totalBooks) 
    {
        return (publisherRoyalties[_publisher], publisherBooks[_publisher].length);
    }
    
    /**
     * @notice Get a specific print record
     * @param _printId ID of the print record
     * @param _bookId ID of the book (for verification)
     * @return PrintRecord struct containing print details
     */
    function getPrintHistory(uint256 _printId, uint256 _bookId) 
        external 
        view 
        returns (PrintRecord memory) 
    {
        require(_printId > 0 && _printId < nextPrintId, "Print record does not exist");
        PrintRecord memory record = printRecords[_printId];
        require(record.bookId == _bookId, "Print record does not match book ID");
        return record;
    }
    
    /**
     * @notice Get all book IDs for a publisher
     * @param _publisher Address of the publisher
     * @return Array of book IDs
     */
    function getPublisherBooks(address _publisher) external view returns (uint256[] memory) {
        return publisherBooks[_publisher];
    }
    
    /**
     * @notice Get all book IDs for a printing house
     * @param _printingHouse Address of the printing house
     * @return Array of book IDs
     */
    function getPrintingHouseBooks(address _printingHouse) external view returns (uint256[] memory) {
        return printingHouseBooks[_printingHouse];
    }
    
    /**
     * @notice Get total number of books licensed
     * @return Total number of books
     */
    function getTotalBooks() external view returns (uint256) {
        return nextBookId - 1;
    }
    
    /**
     * @notice Get total number of print records
     * @return Total number of prints
     */
    function getTotalPrints() external view returns (uint256) {
        return nextPrintId - 1;
    }
    
    /**
     * @notice Check if an address is a registered publisher
     * @param _address Address to check
     * @return bool True if registered
     */
    function isPublisher(address _address) external view returns (bool) {
        return registeredPublishers[_address];
    }
    
    /**
     * @notice Check if an address is a registered printing house
     * @param _address Address to check
     * @return bool True if registered
     */
    function isPrintingHouse(address _address) external view returns (bool) {
        return registeredPrintingHouses[_address];
    }
}
