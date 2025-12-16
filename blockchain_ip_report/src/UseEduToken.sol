// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./EduToken.sol";

/**
 * @title TokenUsageDemo
 * @dev Demonstrates EduToken usage scenarios: scholarships and online courses
 */
contract TokenUsageDemo {
    EduToken public eduToken;
    
    // Scholarship settings
    uint256 public constant SCHOLARSHIP_FEE = 50 * 10**18; // 50 tokens to apply
    
    // Online course settings
    uint256 public constant COURSE_PRICE = 30 * 10**18; // 30 tokens per course
    
    // Storage
    mapping(address => bool) public scholarshipApplications;
    mapping(address => string[]) public purchasedCourses;
    
    // Events
    event ScholarshipApplied(address indexed student, uint256 tokensPaid);
    event CoursePurchased(address indexed student, string courseName, uint256 tokensPaid);
    
    constructor(address _eduToken) {
        require(_eduToken != address(0), "Invalid token address");
        eduToken = EduToken(_eduToken);
    }
    
    /**
     * @dev Apply for scholarship by spending tokens
     * @notice Students pay 50 EduTokens to apply for scholarship
     */
    function applyScholarship() external {
        require(!scholarshipApplications[msg.sender], "Already applied");
        require(
            eduToken.balanceOf(msg.sender) >= SCHOLARSHIP_FEE,
            "Insufficient tokens"
        );
        
        // Transfer tokens from student to this contract
        require(
            eduToken.transferFrom(msg.sender, address(this), SCHOLARSHIP_FEE),
            "Token transfer failed"
        );
        
        scholarshipApplications[msg.sender] = true;
        
        // Burn the tokens (representing usage)
        eduToken.burn(SCHOLARSHIP_FEE, "Scholarship application fee");
        
        emit ScholarshipApplied(msg.sender, SCHOLARSHIP_FEE);
    }
    
    /**
     * @dev Purchase online course by spending tokens
     * @param courseName Name of the course to purchase
     * @notice Students pay 30 EduTokens to purchase a course
     */
    function purchaseCourse(string memory courseName) external {
        require(bytes(courseName).length > 0, "Course name cannot be empty");
        require(
            eduToken.balanceOf(msg.sender) >= COURSE_PRICE,
            "Insufficient tokens"
        );
        
        // Transfer tokens from student to this contract
        require(
            eduToken.transferFrom(msg.sender, address(this), COURSE_PRICE),
            "Token transfer failed"
        );
        
        purchasedCourses[msg.sender].push(courseName);
        
        // Burn the tokens (representing usage)
        eduToken.burn(COURSE_PRICE, "Course purchase");
        
        emit CoursePurchased(msg.sender, courseName, COURSE_PRICE);
    }
    
    /**
     * @dev Get all courses purchased by a student
     */
    function getStudentCourses(address student) 
        external 
        view 
        returns (string[] memory) 
    {
        return purchasedCourses[student];
    }
    
    /**
     * @dev Check if student has applied for scholarship
     */
    function hasAppliedScholarship(address student) 
        external 
        view 
        returns (bool) 
    {
        return scholarshipApplications[student];
    }
}