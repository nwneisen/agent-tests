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
SCRIPT_VERSION="1.1.0"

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
# Check if file uses new format (has 'agent' at root level)
#######################################
is_new_format() {
    local yaml_file="$1"
    
    # Check for agent field at root level
    if yq 'has("agent")' "$yaml_file" 2>/dev/null | grep -q "true"; then
        return 0
    fi
    
    return 1
}

#######################################
# Detect YAML format and validate
# Returns: 0 for new format, 1 for old format, 2 for invalid
#######################################
detect_yaml_format() {
    local yaml_file="$1"
    
    # Check for new format first (agent field at root)
    if yq 'has("agent")' "$yaml_file" 2>/dev/null | grep -q "true"; then
        # Validate new format has required fields
        if yq 'has("test_cases")' "$yaml_file" 2>/dev/null | grep -q "true"; then
            return 0  # New format
        fi
    fi
    
    # Check for old format (test_suite)
    if yq 'has("test_suite")' "$yaml_file" 2>/dev/null | grep -q "true"; then
        if yq '.test_suite | has("test_cases")' "$yaml_file" 2>/dev/null | grep -q "true"; then
            return 1  # Old format
        fi
    fi
    
    return 2  # Invalid format
}

#######################################
# Parse new format YAML (simplified)
# Format:
#   agent: test
#   test_cases:
#     - description: "Basic greeting test"
#       prompt: "hello"
#       expected: "hello world!"
#######################################
parse_new_format() {
    local yaml_file="$1"
    
    # Extract agent at root level
    local agent
    agent=$(yq '.agent // ""' "$yaml_file" 2>/dev/null)
    agent="${agent#\"}"
    agent="${agent%\"}"
    agent="${agent#\'}"
    agent="${agent%\'}"
    
    # Extract test cases
    local test_cases_json
    test_cases_json=$(yq '.test_cases | to_entries | map({
      id: (.value.id // (["test", (.value.description | gsub("[^a-zA-Z0-9]" ; "-") | ltrimstr("-"))]),
      name: .value.description,
      input: {prompt: .value.prompt},
      expected: .value.expected,
      assertions: [{type: "response", value: .value.expected}]
    }) | {test_suite: {agent: .test_suite.agent}, test_cases: .test_cases}' "$yaml_file" 2>/dev/null)
    
    # Extract test cases using jq
    test_cases_json=$(yq -o json '.' "$yaml_file" 2>/dev/null | jq --arg agent "$agent" '
        .test_cases | map({
            id: (.id // ("test-" + (.description | gsub("[^a-zA-Z0-9]" ; "-") | gsub("^-+"; "") | ascii_downcase))),
            name: .description,
            input: {prompt: .prompt},
            expected: .expected,
            assertions: [{type: "response", value: .expected}]
        }) as $cases | {test_suite: {agent: $agent}, test_cases: $cases}
    ' 2>/dev/null)
    
    echo "$test_cases_json" | jq .
}

#######################################
# Parse old format YAML (legacy)
# Format:
#   test_suite:
#     name: "Suite Name"
#     test_cases:
#       - id: "unique_id"
#         name: "Human-readable description"
#         input:
#           prompt: "The actual LLM prompt template"
#         assertions:
#           - type: ...
#             value: ...
#######################################
parse_old_format() {
    local yaml_file="$1"
    
    # Validate old format has required fields
    if ! yq 'has("test_suite") and has("test_cases")' "$yaml_file" | grep -q "true"; then
        echo -e "${RED}Error: Missing required fields: test_suite test_cases${NC}" >&2
        exit 1
    fi
    
    # Parse and output
    yq -o json '.' "$yaml_file" | jq '{test_suite: .test_suite, test_cases: .test_cases}'
}

#######################################
# Parse YAML with pure bash fallback
#######################################
parse_yaml_fallback() {
    local yaml_file="$1"
    
    # Detect format and extract data using pure bash
    local agent=""
    local test_suite_name=""
    local in_new_format=0
    local in_test_cases_block=0
    local test_cases_json="["
    local first_tc=1
    
    # Arrays to hold current test case data for new format
    local tc_description=""
    local tc_prompt=""
    local tc_expected=""
    local in_new_tc=0
    local current_tc_indent=-1
    
    # Arrays to hold current test case data for old format
    local tc_id=""
    local tc_name=""
    local tc_input_prompt=""
    local tc_assertion_type=""
    local tc_assertion_value=""
    local in_old_tc=0
    local in_old_assertion=0
    local current_old_tc_indent=-1
    local current_assertion_indent=-1
    
    # Read file line by line
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip empty lines and comments
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        
        # Calculate indentation
        local stripped="${line#"${line%%[![:space:]]*}"}"
        local indent=$((${#line} - ${#stripped}))
        
        # Check for agent at root level (new format) - must be at indent 0
        if [[ "$line" =~ ^agent:[[:space:]]*(.*)$ ]] && [[ $indent -eq 0 ]]; then
            in_new_format=1
            agent="${BASH_REMATCH[1]}"
            agent="${agent#\"}"
            agent="${agent%\"}"
            agent="${agent#\'}"
            agent="${agent%\'}"
        fi
        
        # Check for test_suite.name (old format)
        if [[ $in_new_format -eq 0 ]] && [[ $indent -gt 0 ]] && [[ "$line" =~ ^[[:space:]]+name:[[:space:]]*(.*)$ ]]; then
            test_suite_name="${BASH_REMATCH[1]}"
            test_suite_name="${test_suite_name#\"}"
            test_suite_name="${test_suite_name%\"}"
            test_suite_name="${test_suite_name#\'}"
            test_suite_name="${test_suite_name%\'}"
        fi
        
        # Detect test_cases block start (can be at indent 0 for new format or >0 for old format)
        if [[ "$stripped" == "test_cases:" ]]; then
            in_test_cases_block=1
            continue
        fi
        
        if [[ $in_test_cases_block -eq 1 ]]; then
            # Detect test case start (new format: - description)
            if [[ "$stripped" =~ ^-[[:space:]]+description:[[:space:]]*(.*)$ ]]; then
                # Save previous new format test case if exists
                if [[ $in_new_tc -eq 1 ]] && [[ -n "$tc_description" ]]; then
                    local gen_id="test-$(echo "$tc_description" | tr ' ' '-' | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9-]//g' | sed 's/-$//')"
                    if [[ $first_tc -eq 0 ]]; then
                        test_cases_json="${test_cases_json}, "
                    fi
                    first_tc=0
                    test_cases_json="${test_cases_json}{\"id\": \"$gen_id\", \"name\": \"$tc_description\", \"input\": {\"prompt\": \"$tc_prompt\"}, \"expected\": \"$tc_expected\", \"assertions\": [{\"type\": \"response\", \"value\": \"$tc_expected\"}]}"
                fi
                
                # Start new test case (new format)
                in_new_tc=1
                current_tc_indent=$indent
                tc_description="${BASH_REMATCH[1]}"
                tc_description="${tc_description#\"}"
                tc_description="${tc_description%\"}"
                tc_description="${tc_description#\'}"
                tc_description="${tc_description%\'}"
                tc_prompt=""
                tc_expected=""
                in_old_tc=0
                continue
            fi
            
            # Detect test case start (old format: - id:)
            if [[ "$stripped" =~ ^-[[:space:]]+id:[[:space:]]*(.*)$ ]]; then
                # Save previous new format test case if exists
                if [[ $in_new_tc -eq 1 ]] && [[ -n "$tc_description" ]]; then
                    local gen_id="test-$(echo "$tc_description" | tr ' ' '-' | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9-]//g' | sed 's/-$//')"
                    if [[ $first_tc -eq 0 ]]; then
                        test_cases_json="${test_cases_json}, "
                    fi
                    first_tc=0
                    test_cases_json="${test_cases_json}{\"id\": \"$gen_id\", \"name\": \"$tc_description\", \"input\": {\"prompt\": \"$tc_prompt\"}, \"expected\": \"$tc_expected\", \"assertions\": [{\"type\": \"response\", \"value\": \"$tc_expected\"}]}"
                fi
                
                # Save previous old format test case if exists
                if [[ $in_old_tc -eq 1 ]] && [[ -n "$tc_name" ]]; then
                    if [[ $first_tc -eq 0 ]]; then
                        test_cases_json="${test_cases_json}, "
                    fi
                    first_tc=0
                    test_cases_json="${test_cases_json}{\"id\": \"$tc_id\", \"name\": \"$tc_name\", \"input\": {\"prompt\": \"$tc_input_prompt\"}, \"expected\": \"$tc_assertion_value\", \"assertions\": [{\"type\": \"$tc_assertion_type\", \"value\": \"$tc_assertion_value\"}]}"
                fi
                
                # Start new test case (old format)
                in_old_tc=1
                in_new_tc=0
                current_old_tc_indent=$indent
                tc_id="${BASH_REMATCH[1]}"
                tc_id="${tc_id#\"}"
                tc_id="${tc_id%\"}"
                tc_id="${tc_id#\'}"
                tc_id="${tc_id%\'}"
                tc_name=""
                tc_input_prompt=""
                tc_assertion_type=""
                tc_assertion_value=""
                in_old_assertion=0
                continue
            fi
            
            # New format: Extract prompt within test case
            if [[ $in_new_tc -eq 1 ]] && [[ $indent -gt $current_tc_indent ]] && [[ "$line" =~ ^[[:space:]]+prompt:[[:space:]]*(.*)$ ]]; then
                tc_prompt="${BASH_REMATCH[1]}"
                tc_prompt="${tc_prompt#\"}"
                tc_prompt="${tc_prompt%\"}"
                tc_prompt="${tc_prompt#\'}"
                tc_prompt="${tc_prompt%\'}"
            fi
            
            # New format: Extract expected within test case
            if [[ $in_new_tc -eq 1 ]] && [[ $indent -gt $current_tc_indent ]] && [[ "$line" =~ ^[[:space:]]+expected:[[:space:]]*(.*)$ ]]; then
                tc_expected="${BASH_REMATCH[1]}"
                tc_expected="${tc_expected#\"}"
                tc_expected="${tc_expected%\"}"
                tc_expected="${tc_expected#\'}"
                tc_expected="${tc_expected%\'}"
            fi
            
            # Old format: Extract name within test case
            if [[ $in_old_tc -eq 1 ]] && [[ $indent -gt $current_old_tc_indent ]] && [[ "$line" =~ ^[[:space:]]+name:[[:space:]]*(.*)$ ]]; then
                tc_name="${BASH_REMATCH[1]}"
                tc_name="${tc_name#\"}"
                tc_name="${tc_name%\"}"
                tc_name="${tc_name#\'}"
                tc_name="${tc_name%\'}"
            fi
            
            # Old format: Extract input.prompt within test case
            if [[ $in_old_tc -eq 1 ]] && [[ $indent -gt $current_old_tc_indent ]] && [[ "$line" =~ ^[[:space:]]+prompt:[[:space:]]*(.*)$ ]]; then
                tc_input_prompt="${BASH_REMATCH[1]}"
                tc_input_prompt="${tc_input_prompt#\"}"
                tc_input_prompt="${tc_input_prompt%\"}"
                tc_input_prompt="${tc_input_prompt#\'}"
                tc_input_prompt="${tc_input_prompt%\'}"
            fi
            
            # Old format: Start assertions block
            if [[ $in_old_tc -eq 1 ]] && [[ "$line" =~ ^[[:space:]]+assertions:[[:space:]]*$ ]]; then
                in_old_assertion=1
                current_assertion_indent=$indent
                continue
            fi
            
            # Old format: Extract assertion type and value
            if [[ $in_old_assertion -eq 1 ]] && [[ $indent -gt $current_assertion_indent ]]; then
                if [[ "$line" =~ ^[[:space:]]+type:[[:space:]]*(.*)$ ]]; then
                    tc_assertion_type="${BASH_REMATCH[1]}"
                    tc_assertion_type="${tc_assertion_type#\"}"
                    tc_assertion_type="${tc_assertion_type%\"}"
                    tc_assertion_type="${tc_assertion_type#\'}"
                    tc_assertion_type="${tc_assertion_type%\'}"
                fi
                if [[ "$line" =~ ^[[:space:]]+value:[[:space:]]*(.*)$ ]]; then
                    tc_assertion_value="${BASH_REMATCH[1]}"
                    tc_assertion_value="${tc_assertion_value#\"}"
                    tc_assertion_value="${tc_assertion_value%\"}"
                    tc_assertion_value="${tc_assertion_value#\'}"
                    tc_assertion_value="${tc_assertion_value%\'}"
                fi
            fi
            
            # Check for new list item at same or higher indent to save current test case
            if [[ "$stripped" =~ ^-[[:space:]] ]] && [[ $indent -ge $current_old_tc_indent ]] && [[ $in_old_tc -eq 1 ]]; then
                # Save previous old format test case
                if [[ -n "$tc_name" ]]; then
                    if [[ $first_tc -eq 0 ]]; then
                        test_cases_json="${test_cases_json}, "
                    fi
                    first_tc=0
                    test_cases_json="${test_cases_json}{\"id\": \"$tc_id\", \"name\": \"$tc_name\", \"input\": {\"prompt\": \"$tc_input_prompt\"}, \"expected\": \"$tc_assertion_value\", \"assertions\": [{\"type\": \"$tc_assertion_type\", \"value\": \"$tc_assertion_value\"}]}"
                fi
                
                # Reset for next test case
                in_old_tc=0
                in_old_assertion=0
                tc_name=""
                tc_input_prompt=""
                tc_assertion_type=""
                tc_assertion_value=""
            fi
            
            if [[ "$stripped" =~ ^-[[:space:]] ]] && [[ $indent -ge $current_tc_indent ]] && [[ $in_new_tc -eq 1 ]]; then
                # Save current new format test case
                if [[ -n "$tc_description" ]]; then
                    local gen_id="test-$(echo "$tc_description" | tr ' ' '-' | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9-]//g' | sed 's/-$//')"
                    if [[ $first_tc -eq 0 ]]; then
                        test_cases_json="${test_cases_json}, "
                    fi
                    first_tc=0
                    test_cases_json="${test_cases_json}{\"id\": \"$gen_id\", \"name\": \"$tc_description\", \"input\": {\"prompt\": \"$tc_prompt\"}, \"expected\": \"$tc_expected\", \"assertions\": [{\"type\": \"response\", \"value\": \"$tc_expected\"}]}"
                fi
                
                # Reset for next test case
                in_new_tc=0
                tc_description=""
                tc_prompt=""
                tc_expected=""
            fi
        fi
        
        # Check for new top-level key to end test cases block
        if [[ $indent -eq 0 ]] && [[ "$line" =~ ^[a-zA-Z_] ]] && [[ $in_test_cases_block -eq 1 ]]; then
            in_test_cases_block=0
        fi
    done < "$yaml_file"
    
    # Save last test case if exists (new format)
    if [[ $in_new_tc -eq 1 ]] && [[ -n "$tc_description" ]]; then
        local gen_id="test-$(echo "$tc_description" | tr ' ' '-' | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9-]//g' | sed 's/-$//')"
        if [[ $first_tc -eq 0 ]]; then
            test_cases_json="${test_cases_json}, "
        fi
        test_cases_json="${test_cases_json}{\"id\": \"$gen_id\", \"name\": \"$tc_description\", \"input\": {\"prompt\": \"$tc_prompt\"}, \"expected\": \"$tc_expected\", \"assertions\": [{\"type\": \"response\", \"value\": \"$tc_expected\"}]}"
    fi
    
    # Save last test case if exists (old format)
    if [[ $in_old_tc -eq 1 ]] && [[ -n "$tc_name" ]]; then
        if [[ $first_tc -eq 0 ]]; then
            test_cases_json="${test_cases_json}, "
        fi
        test_cases_json="${test_cases_json}{\"id\": \"$tc_id\", \"name\": \"$tc_name\", \"input\": {\"prompt\": \"$tc_input_prompt\"}, \"expected\": \"$tc_assertion_value\", \"assertions\": [{\"type\": \"$tc_assertion_type\", \"value\": \"$tc_assertion_value\"}]}"
    fi
    
    test_cases_json="${test_cases_json}]"
    
    # Build and output JSON
    local suite_val
    if [[ $in_new_format -eq 1 ]]; then
        suite_val="\"$agent\""
    else
        suite_val="\"$test_suite_name\""
    fi
    
    echo "{\"test_suite\": {\"agent\": ${suite_val}}, \"test_cases\": ${test_cases_json}}" | jq .
}

#######################################
# Main function
#######################################
main() {
    validate_input_file "$1"
    
    # Check if yq is available
    if command -v yq &> /dev/null; then
        # Validate YAML syntax
        if ! yq '.' "$ABSOLUTE_PATH" > /dev/null 2>&1; then
            echo -e "${RED}Error: Invalid YAML syntax in file: ${ABSOLUTE_PATH}${NC}" >&2
            exit 1
        fi
        
        # Detect format
        local format
        if is_new_format "$ABSOLUTE_PATH"; then
            format="new"
        else
            format=$(detect_yaml_format "$ABSOLUTE_PATH")
            if [[ "$format" -eq 0 ]]; then
                format="new"
            elif [[ "$format" -eq 1 ]]; then
                format="old"
            elif [[ "$format" -eq 2 ]]; then
                echo -e "${RED}Error: Unknown YAML format. Expected either 'agent' at root level or 'test_suite' with nested 'test_cases'.$NC" >&2
                exit 1
            fi
        fi
        
        # Parse based on format
        if [[ "$format" == "new" ]]; then
            echo -e "${YELLOW}Info: Detected new format (agent at root level)${NC}" >&2
            parse_new_format "$ABSOLUTE_PATH"
        else
            echo -e "${YELLOW}Info: Detected old format (test_suite with test_cases)${NC}" >&2
            parse_old_format "$ABSOLUTE_PATH"
        fi
    else
        # Fallback when yq is not found
        echo -e "${YELLOW}Warning: yq not found, using fallback YAML parser${NC}" >&2
        parse_yaml_fallback "$ABSOLUTE_PATH"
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
        "name": "...",      # Old format
        "agent": "..."      # New format
      },
      "test_cases": [
        {
          "id": "...",
          "name": "...",
          "input": {
            "prompt": "..."
          },
          "expected": "...",  # New format
          "assertions": [...]
        }
      ]
    }

Supported Formats:

NEW FORMAT (simplified):
    agent: test
    test_cases:
      - description: "Basic greeting test"
        prompt: "hello"
        expected: "hello world!"

OLD FORMAT (legacy):
    test_suite:
      name: "Suite Name"
      test_cases:
        - id: "unique_id"
          name: "Human-readable description"
          input:
            prompt: "The actual LLM prompt template"
          assertions:
            - type: response
              value: "expected output"

Output Structure (normalized):
    - test_suite.agent (new format) or test_suite.name (old format)
    - test_cases[].id (auto-generated from description if not present)
    - test_cases[].name (from description in new format, name in old format)
    - test_cases[].input.prompt
    - test_cases[].expected (new format's expected field)
    - test_cases[].assertions (converted from expected in new format)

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