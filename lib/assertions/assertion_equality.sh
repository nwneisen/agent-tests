#!/bin/bash
#
# assertion_equality.sh - String equality assertion function
#
# Usage: source this script, then call assert_equality with parameters
#
# Parameters:
#   $1: actual output string
#   $2: expected output string
#   $3: assertion name/identifier (optional)
#   $4: verbose flag (optional, set to "true" or "1" for verbose output)
#
# Returns:
#   0: strings match
#   1: strings do not match

# Global variable for verbose mode (can be set before calling)
ASSERT_EQUALITY_VERBOSE="${ASSERT_EQUALITY_VERBOSE:-false}"

# Function to output messages
_assert_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$ASSERT_EQUALITY_VERBOSE" = "true" ] || [ "$ASSERT_EQUALITY_VERBOSE" = "1" ]; then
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

# Function to display comparison details
_display_comparison() {
    local assertion_name="$1"
    local expected="$2"
    local actual="$3"
    local status="$4"
    
    # Determine assertion display name
    local display_name="${assertion_name:-unnamed_assertion}"
    
    # Output header
    echo "=========================================="
    echo "Assertion: $display_name"
    echo "Status: $status"
    echo "=========================================="
    echo ""
    echo "Expected:"
    echo "----------"
    printf '%s' "$expected" | sed 's/^/    | /'
    echo ""
    echo "Actual:"
    echo "--------"
    printf '%s' "$actual" | sed 's/^/    | /'
    echo ""
    
    # Verbose debug output
    if [ "$ASSERT_EQUALITY_VERBOSE" = "true" ] || [ "$ASSERT_EQUALITY_VERBOSE" = "1" ]; then
        echo "Debug Information:"
        echo "-------------------"
        echo "Expected length: ${#expected}"
        echo "Actual length: ${#actual}"
        echo "Expected hex: $(printf '%s' "$expected" | xxd -p)"
        echo "Actual hex: $(printf '%s' "$actual" | xxd -p)"
        echo ""
        
        # Character-by-character comparison
        if [ "$status" = "FAIL" ]; then
            echo "Differences:"
            echo "------------"
            local max_len=${#expected}
            if [ ${#actual} -gt $max_len ]; then
                max_len=${#actual}
            fi
            
            for ((i=0; i<max_len; i++)); do
                local exp_char="${expected:$i:1}"
                local act_char="${actual:$i:1}"
                
                if [ "$exp_char" != "$act_char" ]; then
                    if [ -z "$exp_char" ]; then
                        echo "  Position $i: Expected: (empty), Actual: '$act_char'"
                    elif [ -z "$act_char" ]; then
                        echo "  Position $i: Expected: '$exp_char', Actual: (empty)"
                    else
                        echo "  Position $i: Expected: '$exp_char', Actual: '$act_char'"
                    fi
                fi
            done
        fi
    fi
    
    echo ""
}

# Main assertion function
# Performs exact string comparison between actual and expected outputs
assert_equality() {
    local actual="$1"
    local expected="$2"
    local assertion_name="${3:-unnamed_assertion}"
    local verbose="${4:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        ASSERT_EQUALITY_VERBOSE="$verbose"
    fi
    
    _assert_log "INFO" "Starting equality assertion: $assertion_name"
    
    # Perform comparison
    if [ "$actual" = "$expected" ]; then
        _assert_log "SUCCESS" "Assertion passed: $assertion_name"
        _display_comparison "$assertion_name" "$expected" "$actual" "PASS"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name"
        _display_comparison "$assertion_name" "$expected" "$actual" "FAIL"
        return 1
    fi
}

# Export function for use when sourcing this script
export -f assert_equality
export -f _assert_log
export -f _display_comparison

# If this script is executed directly (not sourced), run a test
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing assert_equality function..."
    echo ""
    
    # Test case 1: Matching strings
    echo "Test 1: Matching strings"
    assert_equality "hello world" "hello world" "test_match" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 2: Non-matching strings
    echo "Test 2: Non-matching strings"
    assert_equality "hello world" "goodbye world" "test_mismatch" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 3: Empty strings
    echo "Test 3: Empty strings"
    assert_equality "" "" "test_empty"
    echo "Exit code: $?"
    echo ""
    
    # Test case 4: No assertion name
    echo "Test 4: No assertion name"
    assert_equality "test" "test"
    echo "Exit code: $?"
fi