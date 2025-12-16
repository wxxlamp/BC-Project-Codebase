"""
Slither JSON Results Parser
Parses and summarizes Slither static analysis tool JSON output results
"""

import json
import sys
import os
from typing import Dict, List, Any, Optional

class SlitherResultParser:
    def __init__(self, json_file_path: str):
        self.json_file_path = json_file_path
        self.data = None
        self.summary = {
            "overview": {},
            "detectors": [],
            "contracts": [],
            "compiler_info": {},
            "issues_by_severity": {},
            "issues_by_contract": {}
        }
    
    def load_json_data(self) -> bool:
        """Load JSON file data"""
        try:
            with open(self.json_file_path, 'r', encoding='utf-8') as file:
                self.data = json.load(file)
            return True
        except FileNotFoundError:
            print(f"Error: File '{self.json_file_path}' not found")
            return False
        except json.JSONDecodeError as e:
            print(f"Error: JSON file parsing failed - {e}")
            return False
        except Exception as e:
            print(f"Error: Exception occurred while reading file - {e}")
            return False
    
    def parse_overview(self):
        """Parse overall information"""
        if not self.data:
            return
        
        # Success status
        self.summary["overview"]["success"] = self.data.get("success", False)
        
        # Error information
        if "error" in self.data and self.data["error"]:
            self.summary["overview"]["error"] = self.data["error"]
        
        # Results statistics
        results = self.data.get("results", {})
        detectors = results.get("detectors", [])
        
        self.summary["overview"]["total_detectors"] = len(detectors)
        self.summary["overview"]["total_contracts"] = len(results.get("contracts", []))
        
        # Count issues by severity
        severity_count = {}
        for detector in detectors:
            severity = detector.get("impact", "Unknown")
            severity_count[severity] = severity_count.get(severity, 0) + 1
        
        self.summary["overview"]["issues_by_severity"] = severity_count
        self.summary["overview"]["total_issues"] = len(detectors)
    
    def parse_detectors(self):
        """Parse detector results"""
        if not self.data:
            return
        
        detectors = self.data.get("results", {}).get("detectors", [])
        
        for detector in detectors:
            detector_info = {
                "check": detector.get("check", "Unknown"),
                "impact": detector.get("impact", "Unknown"),
                "confidence": detector.get("confidence", "Unknown"),
                "description": detector.get("description", ""),
                "markdown": detector.get("markdown", ""),
                "elements": detector.get("elements", []),
                "first_markdown_element": detector.get("first_markdown_element", "")
            }
            
            self.summary["detectors"].append(detector_info)
            
            # Categorize by severity
            impact = detector_info["impact"]
            if impact not in self.summary["issues_by_severity"]:
                self.summary["issues_by_severity"][impact] = []
            self.summary["issues_by_severity"][impact].append(detector_info)
    
    def parse_contracts(self):
        """Parse contract information"""
        if not self.data:
            return
        
        contracts = self.data.get("results", {}).get("contracts", [])
        
        for contract in contracts:
            contract_info = {
                "name": contract.get("name", "Unknown"),
                "file": contract.get("filename", "Unknown"),
                "inheritance": contract.get("inheritance", []),
                "functions": [],
                "variables": [],
                "structs": [],
                "enums": [],
                "events": []
            }
            
            # Parse functions
            for func in contract.get("functions", []):
                function_info = {
                    "name": func.get("name", "Unknown"),
                    "visibility": func.get("visibility", "Unknown"),
                    "state_mutability": func.get("state_mutability", "Unknown"),
                    "modifiers": func.get("modifiers", []),
                    "parameters": func.get("parameters", []),
                    "returns": func.get("returns", [])
                }
                contract_info["functions"].append(function_info)
            
            # Parse state variables
            for var in contract.get("state_variables", []):
                variable_info = {
                    "name": var.get("name", "Unknown"),
                    "type": var.get("type", "Unknown"),
                    "visibility": var.get("visibility", "Unknown")
                }
                contract_info["variables"].append(variable_info)
            
            # Parse structs
            for struct in contract.get("structures", []):
                struct_info = {
                    "name": struct.get("name", "Unknown"),
                    "elements": struct.get("elements", [])
                }
                contract_info["structs"].append(struct_info)
            
            # Parse enums
            for enum in contract.get("enums", []):
                enum_info = {
                    "name": enum.get("name", "Unknown"),
                    "values": enum.get("values", [])
                }
                contract_info["enums"].append(enum_info)
            
            # Parse events
            for event in contract.get("events", []):
                event_info = {
                    "name": event.get("name", "Unknown"),
                    "parameters": event.get("parameters", [])
                }
                contract_info["events"].append(event_info)
            
            self.summary["contracts"].append(contract_info)
    
    def parse_compiler_info(self):
        """Parse compiler information"""
        if not self.data:
            return
        
        compiler = self.data.get("results", {}).get("compiler", {})
        
        self.summary["compiler_info"] = {
            "version": compiler.get("version", "Unknown"),
            "optimized": compiler.get("optimized", False),
            "optimization_runs": compiler.get("optimization_runs", 0)
        }
    
    def group_issues_by_contract(self):
        """Group issues by contract"""
        for detector in self.summary["detectors"]:
            elements = detector.get("elements", [])
            for element in elements:
                if element.get("type") == "contract":
                    contract_name = element.get("name", "Unknown")
                    if contract_name not in self.summary["issues_by_contract"]:
                        self.summary["issues_by_contract"][contract_name] = []
                    
                    issue_copy = detector.copy()
                    issue_copy["element_type"] = element.get("type", "Unknown")
                    issue_copy["element_name"] = element.get("name", "Unknown")
                    self.summary["issues_by_contract"][contract_name].append(issue_copy)
                    break
    
    def generate_report(self) -> Dict[str, Any]:
        """Generate complete report"""
        if not self.load_json_data():
            return {}
        
        self.parse_overview()
        self.parse_detectors()
        self.parse_contracts()
        self.parse_compiler_info()
        self.group_issues_by_contract()
        
        return self.summary
    
    def print_summary(self):
        """Print summary report"""
        if not self.summary["overview"]:
            print("No summary information available")
            return
        
        print("=" * 80)
        print("SLITHER ANALYSIS RESULTS SUMMARY")
        print("=" * 80)
        
        # Overall information
        overview = self.summary["overview"]
        print(f"\nOVERVIEW:")
        print(f"  Analysis Status: {'SUCCESS' if overview.get('success') else 'FAILED'}")
        print(f"  Total Detectors: {overview.get('total_detectors', 0)}")
        print(f"  Total Contracts: {overview.get('total_contracts', 0)}")
        print(f"  Total Issues: {overview.get('total_issues', 0)}")
        
        # Error information (if any)
        if "error" in overview:
            print(f"  Error: {overview['error']}")
        
        # Issues by severity distribution
        issues_by_severity = overview.get("issues_by_severity", {})
        if issues_by_severity:
            print(f"\nISSUES BY SEVERITY:")
            for severity, count in issues_by_severity.items():
                print(f"  {severity}: {count}")
        
        # Compiler information
        compiler_info = self.summary["compiler_info"]
        print(f"\nCOMPILER INFORMATION:")
        print(f"  Version: {compiler_info.get('version', 'Unknown')}")
        print(f"  Optimized: {'Yes' if compiler_info.get('optimized') else 'No'}")
        if compiler_info.get("optimized"):
            print(f"  Optimization Runs: {compiler_info.get('optimization_runs', 0)}")
        
        # Detailed issues by severity
        for severity, issues in self.summary["issues_by_severity"].items():
            if issues:
                print(f"\n{severity.upper()} SEVERITY ISSUES ({len(issues)}):")
                for i, issue in enumerate(issues, 1):
                    print(f"  {i}. {issue.get('check', 'Unknown')}")
                    print(f"     Description: {issue.get('description', '')}")
                    print(f"     Confidence: {issue.get('confidence', 'Unknown')}")
        
        # Contract statistics
        print(f"\nCONTRACT STATISTICS:")
        for contract in self.summary["contracts"]:
            print(f"  {contract['name']}:")
            print(f"    File: {contract['file']}")
            print(f"    Functions: {len(contract['functions'])}")
            print(f"    State Variables: {len(contract['variables'])}")
            print(f"    Structs: {len(contract['structs'])}")
            print(f"    Enums: {len(contract['enums'])}")
            print(f"    Events: {len(contract['events'])}")
            if contract['inheritance']:
                print(f"    Inheritance: {', '.join(contract['inheritance'])}")
            
            # Show issues for this contract
            contract_issues = self.summary["issues_by_contract"].get(contract['name'], [])
            if contract_issues:
                print(f"    Issues Found: {len(contract_issues)}")
                for issue in contract_issues:
                    print(f"      - {issue['check']} ({issue['impact']})")
    
    def save_summary_to_file(self, output_file: str = None):
        """Save summary to file"""
        if not output_file:
            base_name = os.path.splitext(self.json_file_path)[0]
            output_file = f"{base_name}_summary.txt"
        
        try:
            with open(output_file, 'w', encoding='utf-8') as f:
                # Redirect stdout to file
                original_stdout = sys.stdout
                sys.stdout = f
                
                self.print_summary()
                
                # Restore stdout
                sys.stdout = original_stdout
            
            print(f"\nSummary saved to: {output_file}")
            return output_file
        except Exception as e:
            print(f"Error saving summary to file: {e}")
            return None
    
    def save_detailed_json(self, output_file: str = None):
        """Save detailed analysis as JSON"""
        if not output_file:
            base_name = os.path.splitext(self.json_file_path)[0]
            output_file = f"{base_name}_detailed_analysis.json"
        
        try:
            with open(output_file, 'w', encoding='utf-8') as f:
                json.dump(self.summary, f, indent=2, ensure_ascii=False)
            
            print(f"Detailed analysis JSON saved to: {output_file}")
            return output_file
        except Exception as e:
            print(f"Error saving detailed JSON: {e}")
            return None

def main():
    """Main function"""
    if len(sys.argv) != 2:
        print("Usage: python slither_parser.py <slither_json_file>")
        sys.exit(1)
    
    json_file = sys.argv[1]
    
    if not os.path.exists(json_file):
        print(f"Error: File '{json_file}' does not exist")
        sys.exit(1)
    
    # Parse the results
    parser = SlitherResultParser(json_file)
    report = parser.generate_report()
    
    if not report:
        print("Failed to generate report")
        sys.exit(1)
    
    # Print summary to console
    parser.print_summary()
    
    # Save summaries to files
    parser.save_summary_to_file()
    parser.save_detailed_json()
    
    # Print final statistics
    overview = report["overview"]
    print(f"\nANALYSIS COMPLETED:")
    print(f"   Total Issues Found: {overview.get('total_issues', 0)}")
    
    # Show severity breakdown
    severity_counts = overview.get("issues_by_severity", {})
    for severity, count in severity_counts.items():
        print(f"   {severity}: {count}")
    
    if overview.get('success', False) and overview.get('total_issues', 0) == 0:
        print(" No issues detected - Code appears secure")
    elif overview.get('total_issues', 0) > 0:
        print(" Issues detected - Review recommended")

if __name__ == "__main__":
    main()
