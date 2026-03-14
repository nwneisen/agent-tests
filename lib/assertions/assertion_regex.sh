#!/bin/bash
#
# assertion_regex.sh - Regex pattern assertion function
#
# Usage: source this script, then call assert_regex with parameters
#
# Parameters:
#   $1: actual output string
#   $2: regex pattern
#   $3: assertion name/identifier (optional)
#   $4: flags (optional, e.g., "i" for case-insensitive, "m" for multiline)
#   $5: verbose flag (optional, set to "true" or "1" for verbose output)
#
# Returns:
#   0: pattern matches
#   1: pattern does not match

# Global variable for verbose mode (can be set before calling)
ASSERT_REGEX_VERBOSE="${ASSERT_REGEX_VERBOSE:-false}"

# Function to output messages
_assert_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$ASSERT_REGEX_VERBOSE" = "true" ] || [ "$ASSERT_REGEX_VERBOSE" = "1" ]; then
                echo "[DEBUG] $message" >&2
            fi
            ;;
        "ERROR")
            echo "[ERROR] $message" >&2
            ;;
        "SUCCESS")
            echo "[SUCCESS] $message" >&2
            ;;
    esac
}

# Function to process regex flags
_process_flags() {
    local flags="$1"
    local processed_flags=""
    
    # Check for case-insensitive flag
    if [[ "$flags" =~ i ]]; then
        processed_flags+="i"
        _assert_log "DEBUG" "Case-insensitive matching enabled"
    fi
    
    # Check for multiline flag (bash doesn't fully support this, but we note it)
    if [[ "$flags" =~ m ]]; then
        _assert_log "DEBUG" "Multiline flag noted (bash has limited support)"
    fi
    
    # Check for global flag (not applicable to bash =~ but we note it)
    if [[ "$flags" =~ g ]]; then
        _assert_log "DEBUG" "Global flag noted (not applicable to bash =~)"
    fi
    
    echo "$processed_flags"
}

# Function to display comparison details
_display_comparison() {
    local assertion_name="$1"
    local pattern="$2"
    local flags="$3"
    local actual="$4"
    local status="$5"
    
    # Determine assertion display name
    local display_name="${assertion_name:-unnamed_assertion}"
    
    # Process and display flags
    local flags_display="${flags:-none}"
    if [ -n "$flags" ]; then
        flags_display="($flags)"
    fi
    
    # Output header
    echo "=========================================="
    echo "Assertion: $display_name"
    echo "Status: $status"
    echo "=========================================="
    echo ""
    echo "Pattern: $pattern $flags_display"
    echo ""
    echo "Actual value:"
    echo "------------"
    printf '%s' "$actual" | sed 's/^/    | /'
    echo ""
    
    # Verbose debug output
    if [ "$ASSERT_REGEX_VERBOSE" = "true" ] || [ "$ASSERT_REGEX_VERBOSE" = "1" ]; then
        echo "Debug Information:"
        echo "-------------------"
        echo "Pattern: $pattern"
        echo "Flags: ${flags:-none}"
        echo "Actual length: ${#actual}"
        echo ""
        
        if [ "$status" = "FAIL" ]; then
            echo "Pattern matching failed:"
            echo "  The actual output did not match the regex pattern."
            echo ""
            echo "Suggested fixes:"
            echo "  - Verify the regex pattern syntax is correct"
            echo "  - Check if escaping is needed for special characters"
            echo "  - Consider adding flags (e.g., 'i' for case-insensitive)"
            echo "  - Review the pattern anchors (^ or $) if needed"
        fi
    fi
    
    echo ""
}

# Main assertion function
# Validates if actual output matches a regex pattern
assert_regex() {
    local actual="$1"
    local pattern="$2"
    local assertion_name="${3:-unnamed_assertion}"
    local flags="${4:-}"
    local verbose="${5:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        ASSERT_REGEX_VERBOSE="$verbose"
    fi
    
    _assert_log "INFO" "Starting regex assertion: $assertion_name"
    _assert_log "DEBUG" "Pattern: $pattern, Flags: ${flags:-none}"
    
    # Process flags
    local processed_flags
    processed_flags=$(_process_flags "$flags")
    
    # Perform regex matching using bash's =~ operator
    # Note: In bash, we need to handle the pattern carefully
    local match_result=0
    
    # For case-insensitive matching, convert both to lowercase for comparison
    if [[ "$flags" =~ i ]]; then
        # Create lowercase versions for comparison
        local actual_lower="${actual,,}"
        local pattern_lower="${pattern,,}"
        
        # Check if pattern contains special regex characters
        local has_regex_chars=0
        case "$pattern_lower" in
            *\^*|*\$*|*\**|*\+*|*\?*|*\[*|*\]*|*\(*|*\)*|*\{*|*\}*|*\|*|*\.*|*\ *)
                has_regex_chars=1
                ;;
        esac
        
        # Always use regex matching for case-insensitive mode
        # Bash's =~ doesn't support case-insensitive natively, so we convert both sides
        if [[ "$actual_lower" =~ $pattern_lower ]]; then
            match_result=0
        else
            match_result=1
        fi
    else
        # Standard regex matching
        if [[ "$actual" =~ $pattern ]]; then
            match_result=0
        else
            match_result=1
        fi
    fi
    
    # Handle the result
    if [ "$match_result" -eq 0 ]; then
        _assert_log "SUCCESS" "Assertion passed: $assertion_name"
        _display_comparison "$assertion_name" "$pattern" "$flags" "$actual" "PASS"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name"
        _display_comparison "$assertion_name" "$pattern" "$flags" "$actual" "FAIL"
        return 1
    fi
}

# Export function for use when sourcing this script
export -f assert_regex
export -f _assert_log
export -f _process_flags
export -f _display_comparison

# If this script is executed directly (not sourced), run a test
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing assert_regex function..."
    echo ""
    
    # Test case 1: Matching pattern
    echo "Test 1: Basic pattern match"
    assert_regex "hello world" "hello" "test_basic_match" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 2: Non-matching pattern
    echo "Test 2: No match"
    assert_regex "hello world" "goodbye" "test_no_match" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 3: Regex with special characters
    echo "Test 3: Regex with special characters"
    assert_regex "test123test" "test[0-9]+test" "test_regex_chars" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 4: Case-insensitive matching
    echo "Test 4: Case-insensitive match"
    assert_regex "HELLO WORLD" "hello" "test_case_insensitive" "i" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 5: Pattern with anchors
    echo "Test 5: Pattern with anchors"
    assert_regex "hello world" "^hello world$" "test_anchors" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 6: Pattern with anchors (should fail)
    echo "Test 6: Pattern with anchors (should fail)"
    assert_regex "hello world extra" "^hello world$" "test_anchors_fail" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 7: No flags (default)
    echo "Test 7: No assertion name or flags"
    assert_regex "test" "test"
    echo "Exit code: $?"
    echo ""
    
    # Test case 8: Email pattern
    echo "Test 8: Email pattern"
    assert_regex "user@example.com" "^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$" "test_email" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 9: Invalid email (should fail)
    echo "Test 9: Invalid email (should fail)"
    assert_regex "not-an-email" "^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$" "test_invalid_email" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "All tests completed."
fi