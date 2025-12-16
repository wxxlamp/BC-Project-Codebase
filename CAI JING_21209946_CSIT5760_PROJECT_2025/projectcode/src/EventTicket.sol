// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Address.sol";

/**
 * @title EventTicket
 * @notice Decentralized Event Ticketing System (ERC20 + Seat Tracking + Resale)
 */
contract EventTicket is ERC20, AccessControl, ReentrancyGuard {
    using Address for address payable;

    // ========================= ROLES =========================

    bytes32 public constant ORGANIZER_ROLE = keccak256("ORGANIZER_ROLE");

    // ======================== STRUCTS ========================

    struct SeatInfo {
        string section;
        uint256 row;
        uint256 seatNumber;
        uint256 price;
        uint256 purchaseTime;
        bool exists;
    }

    // ==================== IMMUTABLE PARAMS ===================

    uint256 public immutable maxTickets;
    uint256 public immutable ticketPrice;
    uint256 public immutable eventStartTime;
    uint256 public immutable eventEndTime;
    uint256 public immutable refundDeadline;

    // ===================== EVENT METADATA ====================

    string public eventName;
    string public eventVenue;

    bool public isEventCancelled;
    bool public refundEnabled;
    uint256 public refundFeePercent;

    uint256 public totalMinted;
    uint256 public totalUsed;
    uint256 public totalRefunded;

    // ======================== STORAGE ========================

    mapping(address => SeatInfo) public addressToSeat;
    mapping(bytes32 => bool) public seatAllocated;
    mapping(address => bool) public hasCheckedIn;

    // =============== SECONDARY MARKET STORAGE ================

    mapping(address => uint256) public resalePrice;
    mapping(address => bool) public isListedForResale;

    uint256 public constant RESALE_FEE_PERCENT = 5;

    address public immutable feeRecipient;

    // ========================= EVENTS ========================

    event TicketPurchased(
        address indexed buyer,
        string section,
        uint256 row,
        uint256 seatNumber,
        uint256 price,
        uint256 timestamp
    );

    event TicketTransferred(
        address indexed from,
        address indexed to,
        string section,
        uint256 row,
        uint256 seatNumber
    );

    event TicketRefunded(address indexed holder, uint256 refundAmount, uint256 fee);

    event TicketCheckedIn(
        address indexed holder,
        string section,
        uint256 row,
        uint256 seatNumber,
        uint256 timestamp
    );

    event EventCancelled(uint256 timestamp);
    event OrganizerAdded(address indexed organizer);
    event OrganizerRemoved(address indexed organizer);

    event TicketListedForResale(address indexed seller, uint256 price);
    event TicketDelisted(address indexed seller);
    event TicketPurchasedFromResale(
        address indexed buyer,
        address indexed seller,
        uint256 price,
        uint256 fee
    );

    event FundsWithdrawn(address indexed recipient, uint256 amount);

    // ======================== ERRORS =========================

    error AlreadyOwnsTicket();
    error NoTicketOwned();
    error RecipientAlreadyOwnsTicket();
    error MaxTicketsReached();
    error InsufficientPayment();
    error SeatAlreadyAllocated();
    error AlreadyCheckedIn();
    error EventEnded();
    error EventCancelled_();
    error InvalidSeatInfo();
    error TransferFailed();
    error RefundNotEnabled();
    error RefundDeadlinePassed();
    error NotEventTime();
    error InvalidAmount();
    error InvalidAddress();
    error AlreadyCancelled();
    error InvalidFeePercent();
    error NoFundsToWithdraw();
    error TransfersNotAllowedAtThisTime();
    error AddressHasNoTicket();

    // ======================= MODIFIERS =======================

    modifier onlyTicketHolder() {
        if (balanceOf(msg.sender) == 0) revert NoTicketOwned();
        _;
    }

    modifier onlyNonTicketHolder() {
        if (balanceOf(msg.sender) > 0) revert AlreadyOwnsTicket();
        _;
    }

    modifier onlyAddressWithTicket(address holder) {
        if (balanceOf(holder) == 0) revert NoTicketOwned();
        _;
    }

    modifier whenEventNotCancelled() {
        if (isEventCancelled) revert EventCancelled_();
        _;
    }

    modifier beforeEventEnd() {
        // slither-disable-next-line timestamp
        if (block.timestamp >= eventEndTime) revert EventEnded();
        _;
    }

    modifier duringEventTime() {
        // slither-disable-next-line timestamp
        if (block.timestamp < eventStartTime || block.timestamp > eventEndTime) {
            revert NotEventTime();
        }
        _;
    }

    modifier whenNotSoldOut() {
        if (totalSupply() >= maxTickets) revert MaxTicketsReached();
        _;
    }

    modifier whenRefundEnabled() {
        if (!refundEnabled) revert RefundNotEnabled();
        _;
    }

    modifier beforeRefundDeadline() {
        // slither-disable-next-line timestamp
        if (block.timestamp >= refundDeadline) revert RefundDeadlinePassed();
        _;
    }

    modifier whenNotCheckedIn() {
        if (hasCheckedIn[msg.sender]) revert AlreadyCheckedIn();
        _;
    }

    modifier whenAddressNotCheckedIn(address holder) {
        if (hasCheckedIn[holder]) revert AlreadyCheckedIn();
        _;
    }

    modifier withValidPayment() {
        if (msg.value < ticketPrice) revert InsufficientPayment();
        _;
    }

    modifier withValidSeatInfo(string memory section, uint256 row, uint256 seatNumber) {
        if (bytes(section).length == 0 || row == 0 || seatNumber == 0) {
            revert InvalidSeatInfo();
        }
        _;
    }

    modifier whenSeatAvailable(string memory section, uint256 row, uint256 seatNumber) {
        bytes32 seatHash = _getSeatHash(section, row, seatNumber);
        if (seatAllocated[seatHash]) revert SeatAlreadyAllocated();
        _;
    }

    modifier onlyOneTicket(uint256 amount) {
        if (amount != 1) revert InvalidAmount();
        _;
    }

    modifier recipientDoesNotOwnTicket(address to) {
        if (balanceOf(to) > 0) revert RecipientAlreadyOwnsTicket();
        _;
    }

    modifier validAddress(address addr) {
        if (addr == address(0)) revert InvalidAddress();
        _;
    }

    modifier whenNotAlreadyCancelled() {
        if (isEventCancelled) revert AlreadyCancelled();
        _;
    }

    modifier validFeePercent(uint256 feePercent) {
        if (feePercent > 100) revert InvalidFeePercent();
        _;
    }

    modifier hasFunds() {
        if (address(this).balance < 1) revert NoFundsToWithdraw();
        _;
    }

    modifier onlyBeforeEventStartForTransfer() {
        // slither-disable-next-line timestamp
        if (block.timestamp >= eventStartTime) revert TransfersNotAllowedAtThisTime();
        _;
    }

    // ====================== CONSTRUCTOR ======================

    constructor(
        string memory name_,
        string memory venue_,
        string memory symbol_,
        uint256 maxTickets_,
        uint256 ticketPrice_,
        uint256 eventStartTime_,
        uint256 eventEndTime_
    ) ERC20(string(abi.encodePacked(name_, " Ticket")), symbol_) {
        require(maxTickets_ > 0, "Invalid max tickets");
        require(ticketPrice_ > 0, "Invalid ticket price");
        
        // slither-disable-next-line timestamp
        require(eventStartTime_ > block.timestamp, "Event must start in future");
        require(eventEndTime_ > eventStartTime_, "Invalid event duration");

        eventName = name_;
        eventVenue = venue_;

        maxTickets = maxTickets_;
        ticketPrice = ticketPrice_;
        eventStartTime = eventStartTime_;
        eventEndTime = eventEndTime_;

        uint256 tentativeRefundDeadline = eventStartTime_ - 7 days;
        // slither-disable-next-line timestamp
        if (tentativeRefundDeadline < block.timestamp) {
            tentativeRefundDeadline = block.timestamp;
        }
        refundDeadline = tentativeRefundDeadline;

        refundEnabled = true;
        refundFeePercent = 10;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ORGANIZER_ROLE, msg.sender);

        feeRecipient = msg.sender;
    }

    // ===================== ERC20 OVERRIDES ===================

    function decimals() public pure override returns (uint8) {
        return 0;
    }

    function _update(address from, address to, uint256 amount) internal override {
        if (from != address(0) && to != address(0)) {
            if (amount != 1) revert InvalidAmount();
            if (balanceOf(to) > 0) revert RecipientAlreadyOwnsTicket();
            if (balanceOf(from) == 0) revert NoTicketOwned();
            if (hasCheckedIn[from]) revert AlreadyCheckedIn();
        }

        super._update(from, to, amount);

        if (from == address(0)) return;

        if (isListedForResale[from]) {
            isListedForResale[from] = false;
            resalePrice[from] = 0;
            emit TicketDelisted(from);
        }

        SeatInfo memory seat = addressToSeat[from];

        if (to == address(0)) {
            if (seat.exists) {
                bytes32 seatHash = _getSeatHash(seat.section, seat.row, seat.seatNumber);
                delete seatAllocated[seatHash];
                delete addressToSeat[from];
            }
            return;
        }

        addressToSeat[to] = seat;
        delete addressToSeat[from];

        emit TicketTransferred(from, to, seat.section, seat.row, seat.seatNumber);
    }

    function transfer(address to, uint256 amount)
        public
        override
        onlyOneTicket(amount)
        recipientDoesNotOwnTicket(to)
        whenNotCheckedIn
        whenEventNotCancelled
        beforeEventEnd
        onlyBeforeEventStartForTransfer
        returns (bool)
    {
        return super.transfer(to, amount);
    }

    function transferFrom(address from, address to, uint256 amount)
        public
        override
        onlyOneTicket(amount)
        recipientDoesNotOwnTicket(to)
        whenAddressNotCheckedIn(from)
        whenEventNotCancelled
        beforeEventEnd
        onlyBeforeEventStartForTransfer
        returns (bool)
    {
        return super.transferFrom(from, to, amount);
    }

    // =================== PRIMARY MARKET ======================

    function buyTicket(string memory section, uint256 row, uint256 seatNumber)
        external
        payable
        nonReentrant
        onlyNonTicketHolder
        whenNotSoldOut
        withValidPayment
        beforeEventEnd
        whenEventNotCancelled
        withValidSeatInfo(section, row, seatNumber)
        whenSeatAvailable(section, row, seatNumber)
    {
        addressToSeat[msg.sender] = SeatInfo({
            section: section,
            row: row,
            seatNumber: seatNumber,
            price: ticketPrice,
            purchaseTime: block.timestamp,
            exists: true
        });

        bytes32 seatHash = _getSeatHash(section, row, seatNumber);
        seatAllocated[seatHash] = true;

        _mint(msg.sender, 1);
        totalMinted++;

        if (msg.value > ticketPrice) {
            payable(msg.sender).sendValue(msg.value - ticketPrice);
        }

        emit TicketPurchased(msg.sender, section, row, seatNumber, ticketPrice, block.timestamp);
    }

    // =================== SECONDARY MARKET ====================

    function listTicketForResale(uint256 price)
        external
        onlyTicketHolder
        whenNotCheckedIn
        whenEventNotCancelled
        beforeEventEnd
        onlyBeforeEventStartForTransfer
    {
        require(price > 0, "Price must be greater than 0");
        require(!isListedForResale[msg.sender], "Already listed for resale");
        require(allowance(msg.sender, address(this)) >= 1, "Approve 1 ticket to contract first");

        resalePrice[msg.sender] = price;
        isListedForResale[msg.sender] = true;

        emit TicketListedForResale(msg.sender, price);
    }

    function cancelResaleListing() external {
        require(isListedForResale[msg.sender], "Not listed");
        isListedForResale[msg.sender] = false;
        resalePrice[msg.sender] = 0;

        emit TicketDelisted(msg.sender);
    }

    function buyResaleTicket(address seller)
        external
        payable
        nonReentrant
        whenEventNotCancelled
        beforeEventEnd
        onlyBeforeEventStartForTransfer
        recipientDoesNotOwnTicket(msg.sender)
        onlyAddressWithTicket(seller)
        whenAddressNotCheckedIn(seller)
    {
        require(seller != address(0), "Invalid seller");
        require(isListedForResale[seller], "Ticket not for resale");
        require(allowance(seller, address(this)) >= 1, "Seller has revoked approval");

        uint256 price = resalePrice[seller];
        require(price > 0, "Invalid price");
        require(msg.value == price, "Incorrect ETH value sent");

        isListedForResale[seller] = false;
        resalePrice[seller] = 0;

        uint256 fee = (price * RESALE_FEE_PERCENT) / 100;
        uint256 sellerAmount = price - fee;

        _spendAllowance(seller, address(this), 1);
        _transfer(seller, msg.sender, 1);

        if (fee > 0) {
            payable(feeRecipient).sendValue(fee);
        }

        payable(seller).sendValue(sellerAmount);

        emit TicketPurchasedFromResale(msg.sender, seller, price, fee);
    }

    // ====================== REFUND / CHECKIN =================

    function refundTicket()
        external
        nonReentrant
        onlyTicketHolder
        whenRefundEnabled
        beforeRefundDeadline
        whenNotCheckedIn
    {
        SeatInfo memory seat = addressToSeat[msg.sender];
        uint256 fee = (seat.price * refundFeePercent) / 100;
        uint256 refundAmount = seat.price - fee;

        _burn(msg.sender, 1);
        totalRefunded++;

        payable(msg.sender).sendValue(refundAmount);

        emit TicketRefunded(msg.sender, refundAmount, fee);
    }

    function checkIn(address holder)
        external
        onlyRole(ORGANIZER_ROLE)
        nonReentrant
        duringEventTime
        onlyAddressWithTicket(holder)
        whenAddressNotCheckedIn(holder)
    {
        SeatInfo memory seat = addressToSeat[holder];

        hasCheckedIn[holder] = true;
        totalUsed++;

        _burn(holder, 1);

        emit TicketCheckedIn(holder, seat.section, seat.row, seat.seatNumber, block.timestamp);
    }

    // ==================== VIEW / QUERY =======================

    function getMySeat()
        external
        view
        onlyTicketHolder
        returns (
            string memory section,
            uint256 row,
            uint256 seatNumber,
            uint256 price,
            uint256 purchaseTime,
            bool checkedIn
        )
    {
        SeatInfo memory seat = addressToSeat[msg.sender];
        return (
            seat.section,
            seat.row,
            seat.seatNumber,
            seat.price,
            seat.purchaseTime,
            hasCheckedIn[msg.sender]
        );
    }

    // slither-disable-next-line timestamp
    function getSeatOf(address holder)
        external
        view
        returns (string memory section, uint256 row, uint256 seatNumber)
    {
        SeatInfo memory seat = addressToSeat[holder];
        if (!seat.exists) revert AddressHasNoTicket();
        return (seat.section, seat.row, seat.seatNumber);
    }

    function isSeatAvailable(string memory section, uint256 row, uint256 seatNumber)
        external
        view
        returns (bool)
    {
        bytes32 seatHash = _getSeatHash(section, row, seatNumber);
        return !seatAllocated[seatHash];
    }

    function getEventSummary()
        external
        view
        returns (
            uint256 soldTickets,
            uint256 remainingTickets,
            uint256 usedTickets,
            uint256 refundedTickets,
            uint256 price,
            bool cancelled
        )
    {
        return (
            totalMinted,
            maxTickets - totalSupply(),
            totalUsed,
            totalRefunded,
            ticketPrice,
            isEventCancelled
        );
    }

    function verifyTicket(address holder) external view returns (bool isValid, string memory message) {
        if (balanceOf(holder) == 0) return (false, "No ticket owned");
        if (hasCheckedIn[holder]) return (false, "Already checked in");
        if (isEventCancelled) return (false, "Event cancelled");
        return (true, "Valid ticket");
    }

    // ======================= ADMIN ===========================

    function addOrganizer(address organizer)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
        validAddress(organizer)
    {
        _grantRole(ORGANIZER_ROLE, organizer);
        emit OrganizerAdded(organizer);
    }

    function removeOrganizer(address organizer) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _revokeRole(ORGANIZER_ROLE, organizer);
        emit OrganizerRemoved(organizer);
    }

    function cancelEvent() external onlyRole(DEFAULT_ADMIN_ROLE) whenNotAlreadyCancelled {
        isEventCancelled = true;
        emit EventCancelled(block.timestamp);
    }

    function setRefundFee(uint256 feePercent)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
        validFeePercent(feePercent)
    {
        refundFeePercent = feePercent;
    }

    function setRefundEnabled(bool enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        refundEnabled = enabled;
    }

    function withdrawFunds()
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
        nonReentrant
        hasFunds
    {
        uint256 balance = address(this).balance;
        
        payable(feeRecipient).sendValue(balance);
        
        emit FundsWithdrawn(feeRecipient, balance);
    }

    // ===================== INTERNAL HELPERS ==================

    function _getSeatHash(string memory section, uint256 row, uint256 seatNumber)
        private
        pure
        returns (bytes32)
    {
        return keccak256(abi.encodePacked(section, row, seatNumber));
    }
}
