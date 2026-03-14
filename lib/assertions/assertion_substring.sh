#!/bin/bash
#
# assertion_substring.sh - Substring Assertion for Bash-based Prompt Testing Framework
#
# Usage:
#     ./lib/assertions/assertion_substring.sh <actual_output> <expected_value> [case_sensitive]
#
# Exit Codes:
#     0   Substring found (assertion passed)
#     1   Substring not found (assertion failed)
#

set -euo pipefail

SCRIPT_VERSION="1.0.0"

#######################################
# Substring assertion
# Checks if the actual output contains the expected substring
#
# Arguments:
#     $1  Actual output (string to search in)
#     $2  Expected substring (string to search for)
#     $3  Case sensitivity flag (true/false, default: true)
#######################################
assert_substring() {
    local actual_output="$1"
    local expected_value="$2"
    local case_sensitive="${3:-true}"
    
    if [[ "$case_sensitive" == "true" ]]; then
        # Case-sensitive check
        if [[ "$actual_output" == *"$expected_value"* ]]; then
            return 0
        else
            return 1
        fi
    else
        # Case-insensitive check
        local actual_lower="${actual_output,,}"
        local expected_lower="${expected_value,,}"
        
        if [[ "$actual_lower" == *"$expected_lower"* ]]; then
            return 0
        else
            return 1
        fi
    fi
}

#######################################
# Main function
#######################################
main() {
    local actual_output="${1:-}"
    local expected_value="${2:-}"
    local case_sensitive="${3:-true}"
    
    if [[ -z "$actual_output" || -z "$expected_value" ]]; then
        echo -e "\033[0;31m[ASSERTION ERROR] Missing required arguments\033[0m" >&2
        exit 1
    fi
    
    # Run assertion
    if assert_substring "$actual_output" "$expected_value" "$case_sensitive"; then
        exit 0
    else
        exit 1
    fi
}

# Handle help flag
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    cat << EOF
assertion_substring.sh - Substring Assertion for Bash-based Prompt Testing Framework

Usage:
    $0 <actual_output> <expected_value> [case_sensitive]

Arguments:
    actual_output     The actual output from the LLM response (string to search in)
    expected_value    The substring to search for
    case_sensitive    Case sensitivity flag: true or false (default: true)

Exit Codes:
    0   Substring found (assertion passed)
    1   Substring not found (assertion failed)
    2   Invalid arguments

Version: $SCRIPT_VERSION

Examples:
    $0 "Hello World" "hello"          # Case-sensitive, will fail
    $0 "Hello World" "hello" "false"  # Case-insensitive, will pass
    $0 "Hello World" "World"          # Case-sensitive, will pass
    $0 "Hello World" "world" "false"  # Case-insensitive, will pass

EOF
    exit 0
fi

# Execute main function with all arguments
main "$@"