// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./DataStructures.sol";

contract Registration is DataStructures {
    
    // ========== State Variables ==========
    
    address public immutable admin;
    
    // Registration related
    RegisterInfo[] public registerArray;
    mapping(address => uint256) public addressToRegisterIndex;
    mapping(address => bool) public hasRegistered;
    
    // Whitelist
    mapping(address => bool) public personalWhitelist;
    mapping(address => bool) public organizationWhitelist;
    mapping(address => string[]) public orgAuthorizedEvents;
    
    // Event management
    string[] public eventNames;
    mapping(string => bool) public eventExists;
    mapping(string => EventData) public eventDataMap;
    
    // Event detailed data
    mapping(string => mapping(address => PersonalRecipient)) public eventRecipients;
    mapping(string => address[]) public eventRecipientAddresses;
    mapping(string => mapping(address => uint256)) public eventDonorContributions;
    mapping(string => address[]) public eventDonors;
    
    uint256 public defaultDeadlineDays = 20;
    
    // ========== Modifiers ==========
    
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can perform this action");
        _;
    }
    
    modifier eventMustExist(string memory _eventName) {
        require(eventExists[_eventName], "Invalid event");
        _;
    }
    
    modifier notFinalized(string memory _eventName) {
        require(!eventDataMap[_eventName].isFinalized, "Event already finalized");
        _;
    }
    
    // ========== Constructor ==========
    
    constructor() {
        admin = msg.sender;
    }
    
    // ========== Registration Functions ==========
    
    function registerPersonal(
        string memory _name,
        string memory _eventName,
        Severity _severity
    ) public eventMustExist(_eventName) {
        // SC-3: Input validation
        require(bytes(_name).length > 0, "Name cannot be empty");
        require(!hasRegistered[msg.sender], "Address already registered");
        require(!personalWhitelist[msg.sender], "Already authorized recipient");
        
        RegisterInfo memory newRegister = RegisterInfo({
            name: _name,
            addr: msg.sender,
            identity: IdentityType.Personal,
            eventName: _eventName,
            severity: _severity,
            status: RegisterStatus.Pending,
            timestamp: block.timestamp
        });
        
        registerArray.push(newRegister);
        addressToRegisterIndex[msg.sender] = registerArray.length - 1;
        hasRegistered[msg.sender] = true;
        
        emit Registered(msg.sender, IdentityType.Personal, _eventName);
    }
    
    function registerOrganization(string memory _name) public {
        // SC-3: Input validation
        require(bytes(_name).length > 0, "Organization name cannot be empty");
        require(!hasRegistered[msg.sender], "Address already registered");
        require(!organizationWhitelist[msg.sender], "Already authorized organization");
        
        RegisterInfo memory newRegister = RegisterInfo({
            name: _name,
            addr: msg.sender,
            identity: IdentityType.Organization,
            eventName: "",
            severity: Severity.Fair,
            status: RegisterStatus.Pending,
            timestamp: block.timestamp
        });
        
        registerArray.push(newRegister);
        addressToRegisterIndex[msg.sender] = registerArray.length - 1;
        hasRegistered[msg.sender] = true;
        
        emit Registered(msg.sender, IdentityType.Organization, "");
    }
    
    // ========== Query Registration Status ==========
    
    function checkRegisterStatus(address _addr) public view returns (string memory) {
        require(hasRegistered[_addr], "No registration found");
        
        uint256 index = addressToRegisterIndex[_addr];
        RegisterInfo memory info = registerArray[index];
        
        // SC-2: Fix dangerous strict equality by using explicit checks
        if (info.status == RegisterStatus.Rejected) {
            return "Your request is rejected";
        } else if (info.status == RegisterStatus.Pending) {
            return "Your request is pending";
        } else if (info.status == RegisterStatus.Approved) {
            if (info.identity == IdentityType.Personal) {
                return string(abi.encodePacked("Your request is approved, you are now an authorized recipient of event: ", info.eventName));
            } else {
                return "You are an authorized organization";
            }
        } else {
            return "You are no longer a recipient";
        }
    }
    
    function getOrganizationEvents(address _org) public view returns (string[] memory) {
        require(organizationWhitelist[_org], "Not an authorized organization");
        return orgAuthorizedEvents[_org];
    }
    
    function getAllRegistrations() public view onlyAdmin returns (RegisterInfo[] memory) {
        return registerArray;
    }
    
    function getRegistrationByAddress(address _addr) public view returns (RegisterInfo memory) {
        require(hasRegistered[_addr], "No registration found");
        uint256 index = addressToRegisterIndex[_addr];
        return registerArray[index];
    }
    
    // ========== Basic Query Functions ==========
    
    function getEventInfo(string memory _eventName) 
        public 
        view 
        eventMustExist(_eventName) 
        returns (EventData memory) 
    {
        return eventDataMap[_eventName];
    }
    
    function getEventRecipients(string memory _eventName) 
        public 
        view 
        eventMustExist(_eventName) 
        returns (address[] memory) 
    {
        return eventRecipientAddresses[_eventName];
    }
    
    function getAllEvents() public view returns (string[] memory) {
        return eventNames;
    }
    
    function getRecipientInfo(string memory _eventName, address _recipient)
        public
        view
        eventMustExist(_eventName)
        returns (PersonalRecipient memory)
    {
        return eventRecipients[_eventName][_recipient];
    }
    
    function isPersonalWhitelisted(address _addr) public view returns (bool) {
        return personalWhitelist[_addr];
    }
    
    function isOrganizationWhitelisted(address _addr) public view returns (bool) {
        return organizationWhitelist[_addr];
    }
}
