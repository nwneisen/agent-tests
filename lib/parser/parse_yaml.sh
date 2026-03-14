#!/bin/bash
#
# parse_yaml.sh - YAML Parser Helper for Bash-based Prompt Tester Framework
#
# This script parses YAML test case files and extracts test metadata
# in a consistent format for the test runner.
#
# Usage: ./parse_yaml.sh <yaml_file_path>
#

set -euo pipefail

# Script version
SCRIPT_VERSION="1.0.0"

# Colors for error messages
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Fallback YAML parser - pure bash implementation
# This is used when yq is not available

#######################################
# Validate input file exists and is readable
#######################################
validate_input_file() {
    local file_path="$1"
    
    if [[ -z "$file_path" ]]; then
        echo -e "${RED}Error: No input file path provided.${NC}" >&2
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
# Simple YAML to JSON converter (pure bash)
# Handles basic YAML structures for test case files
#######################################
yaml_to_json() {
    local yaml_file="$1"
    local in_array=0
    local array_key=""
    local indent_stack=()
    local current_object=""
    local result=""
    local line_num=0
    local last_key=""
    local in_nested_object=0
    
    # Read file and process line by line
    while IFS= read -r line || [[ -n "$line" ]]; do
        ((line_num++))
        
        # Skip empty lines and comments
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        
        # Calculate indentation
        local stripped="${line#"${line%%[![:space:]]*}"}"
        local indent=$((${#line} - ${#stripped}))
        
        # Check if this is a list item
        if [[ "$stripped" =~ ^-[[:space:]]+(.*)$ ]]; then
            local item="${BASH_REMATCH[1]}"
            
            # Check if it's a simple value or key: value
            if [[ "$item" =~ ^([a-zA-Z_][a-zA-Z0-9_]*):[[:space:]]*(.*)$ ]]; then
                # This is a key: value pair in a list item
                local key="${BASH_REMATCH[1]}"
                local value="${BASH_REMATCH[2]}"
                
                # Remove quotes if present
                value="${value#\"}"
                value="${value%\"}"
                value="${value#\'}"
                value="${value%\'}"
                
                echo "\"${key}\": \"${value}\","
            else
                # Simple value
                item="${item#\"}"
                item="${item%\"}"
                item="${item#\'}"
                item="${item%\'}"
                echo "\"${item}\","
            fi
        elif [[ "$stripped" =~ ^([a-zA-Z_][a-zA-Z0-9_]*):[[:space:]]*(.*)$ ]]; then
            local key="${BASH_REMATCH[1]}"
            local value="${BASH_REMATCH[2]}"
            
            # Remove quotes if present
            value="${value#\"}"
            value="${value%\"}"
            value="${value#\'}"
            value="${value%\'}"
            
            echo "\"${key}\": \"${value}\","
        fi
    done < "$yaml_file"
}

#######################################
# Main function
#######################################
main() {
    validate_input_file "$1"
    
    # Use yq if available, otherwise use fallback
    if command -v yq &> /dev/null; then
        # Validate YAML syntax
        if ! yq '.' "$ABSOLUTE_PATH" > /dev/null 2>&1; then
            echo -e "${RED}Error: Invalid YAML syntax in file: ${ABSOLUTE_PATH}${NC}" >&2
            exit 1
        fi
        
        # Check for required fields
        if ! yq 'has("test_suite") and has("test_cases")' "$ABSOLUTE_PATH" | grep -q "true"; then
            echo -e "${RED}Error: Missing required fields: test_suite test_cases${NC}" >&2
            exit 1
        fi
        
        # Parse and output
        yq -o json '.' "$ABSOLUTE_PATH" | jq '{test_suite: .test_suite, test_cases: .test_cases}'
    else
        # Fallback: use pure bash implementation
        echo -e "${YELLOW}Warning: yq not found, using fallback YAML parser${NC}" >&2
        
        # Parse simple YAML structure manually
        local test_name=""
        local test_id=""
        local test_prompt=""
        local assertions_json="[]"
        local expected_metrics_json="{}"
        
        # Read entire file to capture nested structure
        local file_content
        file_content=$(cat "$ABSOLUTE_PATH")
        
        # Parse assertions - extract the assertions block
        # Looking for pattern: assertions:\n    - type: ...\n      value: ...\n      description: ...
        local in_assertions=0
        local assertions_indent=0
        local assertion_items=""
        local current_indent=0
        local in_test_case=0
        local test_case_indent=0
        local in_input=0
        local input_indent=0
        local in_parameters=0
        local parameters_indent=0
        
        # Store file lines in array for line-by-line processing
        local file_lines=()
        while IFS= read -r line || [[ -n "$line" ]]; do
            file_lines+=("$line")
        done < "$ABSOLUTE_PATH"
        
        local total_lines=${#file_lines[@]}
        local line_idx=0
        
        while [[ $line_idx -lt $total_lines ]]; do
            local line="${file_lines[$line_idx]}"
            ((line_idx++)) || true
            
            # Skip empty lines and comments
            [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
            
            # Calculate indentation
            local stripped="${line#"${line%%[![:space:]]*}"}"
            current_indent=$((${#line} - ${#stripped}))
            
            # Check for test_case key
            if [[ "$line" =~ ^[[:space:]]*test_case:[[:space:]]*$ ]] || [[ "$line" =~ ^[[:space:]]*test_case:$ ]]; then
                in_test_case=1
                test_case_indent=$current_indent
                continue
            fi
            
            # Check for assertions key
            if [[ "$line" =~ ^[[:space:]]*assertions:[[:space:]]*$ ]] || [[ "$line" =~ ^[[:space:]]*assertions:$ ]]; then
                in_assertions=1
                assertions_indent=$current_indent
                continue
            fi
            
            # Check for input key
            if [[ "$line" =~ ^[[:space:]]*input:[[:space:]]*$ ]] || [[ "$line" =~ ^[[:space:]]*input:$ ]]; then
                in_input=1
                input_indent=$current_indent
                continue
            fi
            
            # Extract test_id
            if [[ $in_test_case -eq 1 ]] && [[ "$line" =~ ^[[:space:]]+id:[[:space:]]*(.*)$ ]]; then
                test_id="${BASH_REMATCH[1]}"
                test_id="${test_id#\"}"
                test_id="${test_id%\"}"
                test_id="${test_id#\'}"
                test_id="${test_id%\'}"
            fi
            
            # Extract test_name
            if [[ $in_test_case -eq 1 ]] && [[ "$line" =~ ^[[:space:]]+name:[[:space:]]*(.*)$ ]]; then
                test_name="${BASH_REMATCH[1]}"
                test_name="${test_name#\"}"
                test_name="${test_name%\"}"
                test_name="${test_name#\'}"
                test_name="${test_name%\'}"
            fi
            
            # Extract test_prompt
            if [[ $in_input -eq 1 ]] && [[ "$line" =~ ^[[:space:]]+prompt:[[:space:]]*(.*)$ ]]; then
                test_prompt="${BASH_REMATCH[1]}"
                test_prompt="${test_prompt#\"}"
                test_prompt="${test_prompt%\"}"
                test_prompt="${test_prompt#\'}"
                test_prompt="${test_prompt%\'}"
            fi
            
            # Check if we're still in assertions block
            if [[ $in_assertions -eq 1 ]]; then
                # If we hit a line at same or lower indent that's not a list item, we're out of assertions
                if [[ $current_indent -le $assertions_indent ]] && [[ ! "$line" =~ ^[[:space:]]+-[[:space:]] ]]; then
                    in_assertions=0
                elif [[ "$line" =~ ^[[:space:]]+-[[:space:]]+type:[[:space:]]*(.*)$ ]]; then
                    # New assertion item starting
                    item_type="${BASH_REMATCH[1]}"
                    item_type="${item_type#\"}"
                    item_type="${item_type%\"}"
                    item_type="${item_type#\'}"
                    item_type="${item_type%\'}"
                    
                    # Read next lines for value, description, and case_sensitive
                    local value=""
                    local desc=""
                    local case_sensitive=""
                    local found_value=0
                    local found_desc=0
                    local found_type=0
                    local found_case_sensitive=0
                    
                    # Look ahead for value, description, and case_sensitive in subsequent lines
                    while [[ $line_idx -lt $total_lines ]]; do
                        local temp_line="${file_lines[$line_idx]}"
                        ((line_idx++)) || true
                        
                        # Skip empty lines
                        [[ -z "$temp_line" ]] && continue
                        
                        local temp_stripped="${temp_line#"${temp_line%%[![:space:]]*}"}"
                        local temp_indent=$((${#temp_line} - ${#temp_stripped}))
                        
                        # Check if we're still in the same assertion item (indented more than assertions_indent)
                        if [[ $temp_indent -le $assertions_indent ]]; then
                            # We've left the assertions block
                            break
                        fi
                        
                        # Check for new assertion item (starts with -)
                        if [[ "$temp_line" =~ ^[[:space:]]+-[[:space:]] ]]; then
                            # This is a new assertion item, put it back by decrementing index
                            ((line_idx--))
                            break
                        fi
                        
                        # Check for value
                        if [[ "$temp_line" =~ ^[[:space:]]+value:[[:space:]]*(.*)$ ]]; then
                            value="${BASH_REMATCH[1]}"
                            value="${value#\"}"
                            value="${value%\"}"
                            value="${value#\'}"
                            value="${value%\'}"
                            found_value=1
                        elif [[ "$temp_line" =~ ^[[:space:]]+description:[[:space:]]*(.*)$ ]]; then
                            desc="${BASH_REMATCH[1]}"
                            desc="${desc#\"}"
                            desc="${desc%\"}"
                            desc="${desc#\'}"
                            desc="${desc%\'}"
                            found_desc=1
                        elif [[ "$temp_line" =~ ^[[:space:]]+case_sensitive:[[:space:]]*(.*)$ ]]; then
                            case_sensitive="${BASH_REMATCH[1]}"
                            case_sensitive="${case_sensitive#\"}"
                            case_sensitive="${case_sensitive%\"}"
                            case_sensitive="${case_sensitive#\'}"
                            case_sensitive="${case_sensitive%\'}"
                            found_case_sensitive=1
                        fi
                    done
                    
                    # Build assertion JSON item
                    if [[ $found_value -eq 1 ]]; then
                        if [[ -n "$assertion_items" ]]; then
                            assertion_items="${assertion_items},"
                        fi
                        assertion_items="${assertion_items}{\"type\": \"${item_type}\", \"value\": \"${value}\""
                        if [[ $found_desc -eq 1 ]]; then
                            assertion_items="${assertion_items}, \"description\": \"${desc}\""
                        fi
                        if [[ $found_case_sensitive -eq 1 ]]; then
                            assertion_items="${assertion_items}, \"case_sensitive\": ${case_sensitive,,}"
                        fi
                        assertion_items="${assertion_items}}"
                    fi
                elif [[ "$line" =~ ^[[:space:]]+-[[:space:]] ]]; then
                    # Other list item - might be end of assertions
                    in_assertions=0
                fi
            fi
        done
        
        assertions_json="[$assertion_items]"
        
        # Output parsed data as JSON
        if [[ -n "$test_id" ]]; then
            echo "{\"test_suite\": {\"name\": \"Fallback Parsed\", \"description\": \"Parsed using fallback parser\", \"version\": \"1.0.0\"}, \"test_cases\": [{\"id\": \"${test_id}\", \"name\": \"${test_name}\", \"input\": {\"prompt\": \"${test_prompt}\"}, \"assertions\": ${assertions_json}, \"expected_metrics\": ${expected_metrics_json}}]}" | jq .
        else
            echo -e "${YELLOW}Warning: No test case found in file${NC}" >&2
            echo "{\"test_suite\": {\"name\": \"Fallback Parsed\", \"description\": \"Parsed using fallback parser\", \"version\": \"1.0.0\"}, \"test_cases\": []}" | jq .
        fi
    fi
}

# Handle help flag
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    cat << EOF
parse_yaml.sh - YAML Parser Helper for Bash-based Prompt Tester Framework

Usage:
    $0 <yaml_file_path>

Arguments:
    yaml_file_path    Path to the YAML test case file to parse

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
          "assertions": [...],
          "expected_metrics": {...}
        }
      ]
    }

Examples:
    $0 ./test_cases.yaml
    cat test_cases.yaml | $0 -

Exit Codes:
    0   Success
    1   Error (missing file, invalid YAML, missing required fields, etc.)

Version: $SCRIPT_VERSION
EOF
    exit 0
fi

# Execute main function with all arguments
main "$@"
