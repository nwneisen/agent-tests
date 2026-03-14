#!/bin/bash
#
# parse_json.sh - JSON Parser Helper for Bash-based Prompt Tester Framework
#
# This script parses JSON test case files and extracts test metadata
# in a consistent format for the test runner.
#
# Usage: ./parse_json.sh <json_file_path>
#

set -euo pipefail

# Script version
SCRIPT_VERSION="1.0.0"

# Colors for error messages
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Required jq version
REQUIRED_JQ_VERSION="1.6"

#######################################
# Validate jq is installed and meets version requirements
#######################################
validate_jq() {
    if ! command -v jq &> /dev/null; then
        echo -e "${RED}Error: jq is not installed.${NC}" >&2
        echo "Please install jq using: sudo apt-get install jq" >&2
        exit 1
    fi

    local jq_version
    jq_version=$(jq --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+')
    
    if [[ -z "$jq_version" ]]; then
        echo -e "${RED}Error: Could not determine jq version.${NC}" >&2
        exit 1
    fi

    # Compare versions using sort -V
    if ! echo -e "${jq_version}\n${REQUIRED_JQ_VERSION}" | sort -V | head -n1 | grep -q "${REQUIRED_JQ_VERSION}"; then
        echo -e "${RED}Error: jq version ${jq_version} is installed, but ${REQUIRED_JQ_VERSION} or higher is required.${NC}" >&2
        exit 1
    fi
}

#######################################
# Validate input file exists and is readable
#######################################
validate_input_file() {
    local file_path="$1"
    
    if [[ -z "$file_path" ]]; then
        echo -e "${RED}Error: No input file path provided.${NC}" >&2
        echo "Usage: $0 <json_file_path>" >&2
        exit 1
    fi
    
    if [[ ! -e "$file_path" ]]; then
        echo -e "${RED}Error: File does not exist: ${file_path}${NC}" >&2
        exit 1
    fi
    
    if [[ ! -f "$file_path" ]]; then
        echo -e "${RED}Error: Path is not a file: ${file_path}${NC}" >&2
        exit 1
    fi
    
    if [[ ! -r "$file_path" ]]; then
        echo -e "${RED}Error: File is not readable: ${file_path}${NC}" >&2
        exit 1
    fi
    
    # Get absolute path
    ABSOLUTE_PATH=$(cd "$(dirname "$file_path")" && pwd)/$(basename "$file_path")
}

#######################################
# Validate JSON syntax
#######################################
validate_json_syntax() {
    local file_path="$1"
    
    if ! jq empty "$file_path" 2>/dev/null; then
        echo -e "${RED}Error: Invalid JSON syntax in file: ${file_path}${NC}" >&2
        echo "Please check the JSON syntax and try again." >&2
        jq "$file_path" 2>&1 | head -n 5 >&2
        exit 1
    fi
}

#######################################
# Parse test suite metadata
#######################################
parse_test_suite() {
    local file_path="$1"
    
    jq '{
        name: (.test_suite.name // "Unnamed Test Suite"),
        description: (.test_suite.description // ""),
        version: (.test_suite.version // "1.0.0")
    }' "$file_path"
}

#######################################
# Parse test cases with proper handling of nested structures
#######################################
parse_test_cases() {
    local file_path="$1"
    
    jq '[
        .test_cases[] | {
            id: (.id // .test_id // "unknown"),
            name: (.name // .test_name // "Unnamed Test"),
            input: (.input // {}),
            expected_outputs: (.expected_outputs // .expected_output // {}),
            assertions: (.assertions // .assertions_list // []),
            expected_metrics: (.expected_metrics // {})
        }
    ]' "$file_path"
}

#######################################
# Validate required fields
#######################################
validate_required_fields() {
    local file_path="$1"
    local missing_fields=()
    
    # Check if test_suite exists
    if ! jq -e '.test_suite' "$file_path" >/dev/null 2>&1; then
        missing_fields+=("test_suite")
    fi
    
    # Check if test_cases array exists
    if ! jq -e '.test_cases' "$file_path" >/dev/null 2>&1; then
        missing_fields+=("test_cases")
    fi
    
    # Check if test_cases is an array
    if [[ ${#missing_fields[@]} -eq 0 ]]; then
        local is_array
        is_array=$(jq -e '.test_cases | type == "array"' "$file_path")
        if [[ "$is_array" != "true" ]]; then
            echo -e "${YELLOW}Warning: test_cases is not an array. Attempting to parse anyway.${NC}" >&2
        fi
    fi
    
    if [[ ${#missing_fields[@]} -gt 0 ]]; then
        echo -e "${RED}Error: Missing required fields: ${missing_fields[*]}${NC}" >&2
        echo "Please ensure your JSON file contains the following structure:" >&2
        echo '  {' >&2
        echo '    "test_suite": {' >&2
        echo '      "name": "...",' >&2
        echo '      "description": "...",' >&2
        echo '      "version": "..."' >&2
        echo '    },' >&2
        echo '    "test_cases": [' >&2
        echo '      {' >&2
        echo '        "id": "...",' >&2
        echo '        "name": "...",' >&2
        echo '        "input": {...},' >&2
        echo '        "expected_outputs": {...},' >&2
        echo '        "assertions": [...],' >&2
        echo '        "expected_metrics": {...}' >&2
        echo '      }' >&2
        echo '    ]' >&2
        echo '  }' >&2
        exit 1
    fi
}

#######################################
# Main function
#######################################
main() {
    # Validate jq
    validate_jq
    
    # Validate input file
    validate_input_file "$1"
    
    # Validate JSON syntax
    validate_json_syntax "$ABSOLUTE_PATH"
    
    # Validate required fields
    validate_required_fields "$ABSOLUTE_PATH"
    
    # Parse and output the complete structure
    jq -n --slurpfile suite "$ABSOLUTE_PATH" '
        {
            test_suite: (
                $suite[0].test_suite // {
                    name: "Unnamed Test Suite",
                    description: "",
                    version: "1.0.0"
                } | {
                    name: .name // "Unnamed Test Suite",
                    description: .description // "",
                    version: .version // "1.0.0"
                }
            ),
            test_cases: (
                $suite[0].test_cases // [] | map({
                    id: (.id // .test_id // "unknown"),
                    name: (.name // .test_name // "Unnamed Test"),
                    input: (.input // {}),
                    expected_outputs: (.expected_outputs // .expected_output // {}),
                    assertions: (.assertions // .assertions_list // []),
                    expected_metrics: (.expected_metrics // {})
                })
            )
        }
    '
}

# Handle help flag
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    cat << EOF
parse_json.sh - JSON Parser Helper for Bash-based Prompt Tester Framework

Usage:
    $0 <json_file_path>

Arguments:
    json_file_path    Path to the JSON test case file to parse

Output:
    Returns parsed test metadata in JSON format with the following structure:
    {
      "test_suite": {
        "name": "...",
        "description": "...",
        "version": "..."
      },
      "test_cases": [
        {
          "id": "...",
          "name": "...",
          "input": {...},
          "expected_outputs": {...},
          "assertions": [...],
          "expected_metrics": {...}
        }
      ]
    }

Examples:
    $0 ./test_cases.json
    cat test_cases.json | $0 -

Exit Codes:
    0   Success
    1   Error (missing file, invalid JSON, missing required fields, etc.)

Version: $SCRIPT_VERSION
EOF
    exit 0
fi

# Execute main function with all arguments
main "$@"