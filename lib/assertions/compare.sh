#!/bin/bash
#
# compare.sh - Perform string comparison without whitespace normalization
#
# Usage: ./compare.sh <actual> <expected> <test_id>
#
# Arguments:
#   actual    - The actual value to compare
#   expected  - The expected value (can be a regex pattern enclosed in /.../)
#   test_id   - Identifier for the test (used in error messages)
#
# Exit Codes:
#   0 - Match successful
#   1 - Match failed or error occurred
#
# Description:
#   This script performs exact string comparison while preserving all whitespace
#   (spaces, tabs, newlines). It also supports regex patterns when the expected
#   value is enclosed in forward slashes (/pattern/).
#

set -o nounset  # Exit on unset variables

# Colors for output (only if stdout is a terminal)
if [[ -t 1 ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[0;33m'
    NC='\033[0m' # No Color
else
    RED=''
    GREEN=''
    YELLOW=''
    NC=''
fi

#==============================================================================
# Utility Functions
#==============================================================================

# Print error message to stderr
# Arguments:
#   message - Error message to display
#   [color] - Optional color for terminal output
print_error() {
    local message="$1"
    local color="${2:-$RED}"
    echo -e "${color}ERROR: ${NC}$message" >&2
}

# Print success message to stderr
# Arguments:
#   message - Success message to display
#   [color] - Optional color for terminal output
print_success() {
    local message="$1"
    local color="${2:-$GREEN}"
    echo -e "${color}SUCCESS: ${NC}$message" >&2
}

# Print debug message (verbose mode)
# Arguments:
#   message - Debug message to display
print_debug() {
    local message="$1"
    if [[ "${VERBOSE:-0}" == "1" ]]; then
        echo -e "${YELLOW}DEBUG: ${NC}$message" >&2
    fi
}

# Escape a string for safe display in error messages
# Shows whitespace characters visibly
# Arguments:
#   value - The value to display
# Returns:
#   Escaped string representation
escape_for_display() {
    local value="$1"
    # Use printf to safely show special characters
    # Replace tabs, newlines with visible representations
    printf '%s' "$value" | sed -e 's/\t/\\t/g' -e ':a;N;$!ba;s/\n/\\n/g'
}

# Validate argument count
validate_args() {
    local expected_count="$1"
    local actual_count="$2"
    local script_name="$3"

    if [[ "$actual_count" -ne "$expected_count" ]]; then
        print_error "Expected $expected_count arguments, got $actual_count"
        echo "Usage: $script_name <actual> <expected> <test_id>" >&2
        return 1
    fi
    return 0
}

#==============================================================================
# Comparison Functions
#==============================================================================

# Check if a string is a regex pattern (enclosed in /.../)
# Arguments:
#   value - The string to check
# Returns:
#   0 if it's a regex pattern, 1 otherwise
is_regex_pattern() {
    local value="$1"
    
    # Check if value starts and ends with /
    if [[ "${value:0:1}" == "/" && "${value: -1}" == "/" ]]; then
        # Ensure it's not just a single /
        if [[ ${#value} -gt 1 ]]; then
            return 0
        fi
    fi
    return 1
}

# Extract regex pattern from enclosed slashes
# Arguments:
#   pattern - The pattern string (e.g., "/^hello.*/")
# Returns:
#   The pattern without the enclosing slashes
extract_regex_pattern() {
    local pattern="$1"
    # Remove first and last character (the / delimiters)
    echo "${pattern:1:${#pattern}-2}"
}

# Compare strings using exact match
# Arguments:
#   actual    - The actual value
#   expected  - The expected value
# Returns:
#   0 if match, 1 if no match
compare_exact() {
    local actual="$1"
    local expected="$2"
    
    # Exact string comparison (whitespace preserved)
    if [[ "$actual" == "$expected" ]]; then
        return 0
    fi
    return 1
}

# Compare strings using regex matching
# Arguments:
#   actual    - The actual value to match
#   pattern   - The regex pattern (without delimiters)
# Returns:
#   0 if match successful
#   1 if no match
#   2 if regex is invalid (error condition)
compare_regex() {
    local actual="$1"
    local pattern="$2"
    
    # Use bash regex matching - suppress bash error messages for invalid regex
    local stderr_output
    stderr_output=$(bash -c "
        pattern='$pattern'
        actual='$actual'
        if [[ \$actual =~ \$pattern ]]; then
            echo 'matched'
        else
            echo 'no_match'
        fi
    " 2>&1)
    local regex_status=$?
    
    # Check if bash reported a regex error
    if [[ "$stderr_output" == *"regular expression"* ]] || [[ "$stderr_output" == *"Invalid"* ]] || \
       [[ "$stderr_output" == *"error"* ]] || [[ "$stderr_output" == *"Bad"* ]]; then
        return 2
    fi
    
    # Check the result
    if [[ "$stderr_output" == "matched" ]]; then
        return 0
    fi
    return 1
}

#==============================================================================
# Main Comparison Logic
#==============================================================================

# Compare function - main entry point
# Arguments:
#   actual    - The actual value
#   expected  - The expected value
#   test_id   - Identifier for the test
# Returns:
#   0 if match successful, 1 if match failed
compare_strings() {
    local actual="$1"
    local expected="$2"
    local test_id="$3"
    
    print_debug "Comparing for test: $test_id"
    print_debug "Actual length: ${#actual}"
    print_debug "Expected length: ${#expected}"
    
    # Check if expected is a regex pattern
    if is_regex_pattern "$expected"; then
        print_debug "Detected regex pattern"
        
        # Extract the pattern without delimiters
        local pattern
        pattern=$(extract_regex_pattern "$expected")
        print_debug "Extracted pattern: $pattern"
        
        # Validate regex pattern
        if ! validate_regex "$pattern"; then
            print_error "Invalid regex pattern: $expected"
            return 1
        fi
        
        # Perform regex comparison
        compare_regex "$actual" "$pattern"
        local regex_result=$?
        
        case $regex_result in
            0)
                print_success "Regex match successful for test '$test_id'"
                return 0
                ;;
            1)
                print_error "Regex match failed for test '$test_id'"
                return 1
                ;;
            2)
                print_error "Invalid regex pattern: $expected"
                return 1
                ;;
            *)
                print_error "Regex comparison error for test '$test_id'"
                return 1
                ;;
        esac
    else
        print_debug "Performing exact string comparison"
        
        # Perform exact comparison
        if compare_exact "$actual" "$expected"; then
            print_success "Exact match successful for test '$test_id'"
            return 0
        else
            print_error "Exact match failed for test '$test_id'"
            return 1
        fi
    fi
}

# Print detailed error message showing actual and expected values
# Arguments:
#   actual    - The actual value
#   expected  - The expected value
#   test_id   - Identifier for the test
print_comparison_error() {
    local actual="$1"
    local expected="$2"
    local test_id="$3"
    
    echo "" >&2
    echo "========================================" >&2
    echo "Comparison Failed: $test_id" >&2
    echo "========================================" >&2
    echo "" >&2
    echo "Expected:" >&2
    echo "  Raw:    $(escape_for_display "$expected")" >&2
    echo "  Length: ${#expected}" >&2
    echo "" >&2
    echo "Actual:" >&2
    echo "  Raw:    $(escape_for_display "$actual")" >&2
    echo "  Length: ${#actual}" >&2
    echo "" >&2
    echo "========================================" >&2
}

# Validate a regex pattern
# Arguments:
#   pattern - The regex pattern to validate
# Returns:
#   0 if valid, 1 if invalid
validate_regex() {
    local pattern="$1"
    
    # Use a simple heuristic: try to match against a known valid string
    # Invalid regex patterns will cause bash to error
    # We catch errors by using a subshell and checking for stderr output
    local stderr_output
    local result
    stderr_output=$(bash -c "
        pattern='$pattern'
        test_string='test'
        if [[ \$test_string =~ \$pattern ]]; then
            echo 'valid'
        else
            echo 'match_failed'
        fi
    " 2>&1)
    local regex_status=$?
    
    # Check for regex-related error messages
    if [[ "$stderr_output" == *"Invalid"* ]] || [[ "$stderr_output" == *"error"* ]] || \
       [[ "$stderr_output" == *"regex"* ]] || [[ "$stderr_output" == *"Bad"* ]]; then
        return 1
    fi
    
    # If the pattern causes a bash syntax error, it's invalid
    if [[ $regex_status -ne 0 ]]; then
        # But some patterns like "match_failed" are valid regex that just don't match
        if [[ "$stderr_output" == *"match_failed"* ]] || [[ "$stderr_output" == "valid" ]]; then
            return 0
        fi
        return 1
    fi
    
    return 0
}

#==============================================================================
# Test Section - Runs when script is executed directly with no arguments
#==============================================================================

run_tests() {
    local passed=0
    local failed=0
    local total=0
    
    echo "============================================"
    echo "Running compare.sh Unit Tests"
    echo "============================================"
    echo ""
    
    # Helper function to run a test case
    run_test() {
        local name="$1"
        local actual="$2"
        local expected="$3"
        local expect_success="$4"
        local test_id="test_${total}_${name}"
        
        ((total++))
        
        print_debug "Test: $name"
        print_debug "  Actual:   $(escape_for_display "$actual")"
        print_debug "  Expected: $(escape_for_display "$expected")"
        
        # Run comparison and capture exit code
        compare_strings "$actual" "$expected" "$test_id" 2>/dev/null
        local exit_code=$?
        
        if [[ "$expect_success" == "true" && $exit_code -eq 0 ]]; then
            echo -e "${GREEN}✓ PASS${NC}: $name"
            ((passed++))
        elif [[ "$expect_success" == "false" && $exit_code -ne 0 ]]; then
            echo -e "${GREEN}✓ PASS${NC}: $name (expected failure)"
            ((passed++))
        else
            echo -e "${RED}✗ FAIL${NC}: $name"
            echo "  Expected: $([[ "$expect_success" == "true" ]] && echo "success" || echo "failure")"
            echo "  Got: $([[ $exit_code -eq 0 ]] && echo "success" || echo "failure")"
            ((failed++))
        fi
        echo ""
    }
    
    # Test 1: Exact string match - simple case
    run_test "exact_simple" "hello world" "hello world" "true"
    
    # Test 2: Exact string match - different values
    run_test "exact_different" "hello world" "goodbye world" "false"
    
    # Test 3: Exact string match - trailing whitespace preserved
    run_test "exact_trailing_space" "hello world " "hello world" "false"
    
    # Test 4: Exact string match - leading whitespace preserved
    run_test "exact_leading_space" " hello world" "hello world" "false"
    
    # Test 5: Exact string match - multiple spaces preserved
    run_test "exact_multiple_spaces" "hello  world" "hello world" "false"
    
    # Test 6: Exact string match - tabs preserved
    run_test "exact_tabs" "hello	world" "hello world" "false"
    
    # Test 7: Exact string match - newlines preserved
    run_test "exact_newlines" $'hello\nworld' "hello world" "false"
    
    # Test 8: Regex match - simple pattern
    run_test "regex_simple" "hello world" "/^hello.*/" "true"
    
    # Test 9: Regex match - pattern with word boundary
    run_test "regex_word_boundary" "hello world" "/\bworld\b/" "true"
    
    # Test 10: Regex match - pattern not matching
    run_test "regex_no_match" "goodbye world" "/^hello.*/" "false"
    
    # Test 11: Regex match - with digits
    run_test "regex_digits" "test123" "/^test[0-9]+$/" "true"
    
    # Test 12: Regex match - special characters in regex
    run_test "regex_special" "hello.world" "/hello\.world/" "true"
    
    # Test 13: Invalid regex pattern
    run_test "invalid_regex" "hello world" "/[invalid/" "false"
    
    # Test 14: Empty strings - both empty
    run_test "empty_both" "" "" "true"
    
    # Test 15: Empty vs non-empty
    run_test "empty_vs_nonempty" "" "not empty" "false"
    
    # Test 16: Whitespace only comparison
    run_test "whitespace_only" "   " "   " "true"
    
    # Test 17: Regex with exact whitespace requirement
    run_test "regex_whitespace" "  hello  " "/^  hello  $/" "true"
    
    # Test 18: Multi-line regex match
    run_test "multiline_regex" $'line1\nline2\nline3' "/line2/" "true"
    
    # Test 19: Regex capturing groups
    run_test "regex_capturing" "foo bar baz" "/foo (.*) baz/" "true"
    
    # Test 20: Case-sensitive regex
    run_test "regex_case_sensitive" "Hello World" "/^hello.*/" "false"
    
    # Test 21: Single character exact match
    run_test "single_char" "a" "a" "true"
    
    # Test 22: Single character mismatch
    run_test "single_char_mismatch" "a" "b" "false"
    
    # Summary
    echo "============================================"
    echo "Test Summary"
    echo "============================================"
    echo "  Total:  $total"
    echo -e "  ${GREEN}Passed: $passed${NC}"
    echo -e "  ${RED}Failed: $failed${NC}"
    echo ""
    
    if [[ $failed -eq 0 ]]; then
        echo -e "${GREEN}All tests passed!${NC}"
        return 0
    else
        echo -e "${RED}Some tests failed.${NC}"
        return 1
    fi
}

#==============================================================================
# Main Entry Point
#==============================================================================

main() {
    local actual
    local expected
    local test_id
    
    # Validate arguments
    if ! validate_args 3 "$#" "$0"; then
        return 1
    fi
    
    actual="$1"
    expected="$2"
    test_id="$3"
    
    # Perform comparison
    compare_strings "$actual" "$expected" "$test_id"
    local result=$?
    
    # If comparison failed, print detailed error
    if [[ $result -ne 0 ]]; then
        print_comparison_error "$actual" "$expected" "$test_id"
    fi
    
    return $result
}

# Run main if script is executed directly (not sourced)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # If no arguments provided, run tests
    if [[ "$#" -eq 0 ]]; then
        run_tests
        exit $?
    fi
    main "$@"
    exit $?
fi