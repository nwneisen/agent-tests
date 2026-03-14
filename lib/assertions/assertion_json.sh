#!/bin/bash
#
# assertion_json.sh - JSON structure assertion function
#
# Usage: source this script, then call assert_json with parameters
#
# Parameters:
#   $1: actual JSON output (string)
#   $2: expected JSON structure (string or key path pattern)
#   $3: assertion name/identifier (optional)
#   $4: verbose flag (optional, set to "true" or "1" for verbose output)
#
# Validation Modes (determined by $2 format):
#   - Exact JSON: Full JSON object for exact matching
#   - Key path: "key" or "nested.key" for existence check
#   - Key-value: "key:value" for value equality check
#   - Array length: "key.length:min:max" for array bounds validation
#
# Returns:
#   0: assertion passed
#   1: assertion failed

# Global variable for verbose mode (can be set before calling)
ASSERT_JSON_VERBOSE="${ASSERT_JSON_VERBOSE:-false}"

# Function to output messages
_assert_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$ASSERT_JSON_VERBOSE" = "true" ] || [ "$ASSERT_JSON_VERBOSE" = "1" ]; then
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

# Function to validate JSON syntax
_validate_json_syntax() {
    local json="$1"
    local json_name="$2"
    
    if ! echo "$json" | jq empty 2>/dev/null; then
        _assert_log "ERROR" "Invalid JSON syntax in $json_name"
        return 1
    fi
    return 0
}

# Function to check if a key exists at a given path
_check_key_exists() {
    local json="$1"
    local key_path="$2"
    
    # Convert dot notation to jq path
    local jq_path
    jq_path=$(echo "$key_path" | sed 's/\./\./g' | sed 's/^/./' | sed 's/\.\([^.]*\)/[\"\1\"]/g')
    
    if echo "$json" | jq -e "$jq_path != null" 2>/dev/null | grep -q "true"; then
        return 0
    fi
    return 1
}

# Function to get value at a given path
_get_json_value() {
    local json="$1"
    local key_path="$2"
    
    # Convert dot notation to jq path
    local jq_path
    jq_path=$(echo "$key_path" | sed 's/\./\./g' | sed 's/^/./' | sed 's/\.\([^.]*\)/[\"\1\"]/g')
    
    echo "$json" | jq -r "$jq_path // empty" 2>/dev/null
}

# Function to get array length at a given path
_get_array_length() {
    local json="$1"
    local key_path="$2"
    
    # Convert dot notation to jq path
    local jq_path
    jq_path=$(echo "$key_path" | sed 's/\./\./g' | sed 's/^/./' | sed 's/\.\([^.]*\)/[\"\1\"]/g')
    
    echo "$json" | jq "$jq_path | length // 0" 2>/dev/null
}

# Function to parse comparison key-value
_parse_key_value() {
    local input="$1"
    local key=""
    local value=""
    local comparison_type="exact"  # exact, contains, regex
    
    # Check for special comparison operators
    if [[ "$input" =~ ^([^.]+):([^:]+):([^:]+)$ ]]; then
        # key:type:value format
        key="${BASH_REMATCH[1]}"
        comparison_type="${BASH_REMATCH[2]}"
        value="${BASH_REMATCH[3]}"
    elif [[ "$input" =~ ^([^.]+):([^:]+)$ ]]; then
        # key:value format
        key="${BASH_REMATCH[1]}"
        value="${BASH_REMATCH[2]}"
    fi
    
    echo "$key|$value|$comparison_type"
}

# Function to compare values based on comparison type
_compare_values() {
    local actual="$1"
    local expected="$2"
    local comparison_type="$3"
    
    case "$comparison_type" in
        "exact")
            [ "$actual" = "$expected" ]
            return $?
            ;;
        "contains")
            [[ "$actual" == *"$expected"* ]]
            return $?
            ;;
        "regex")
            [[ "$actual" =~ $expected ]]
            return $?
            ;;
        *)
            [ "$actual" = "$expected" ]
            return $?
            ;;
    esac
}

# Function to display assertion details
_display_assertion() {
    local assertion_name="$1"
    local mode="$2"
    local expected="$3"
    local actual="$4"
    local status="$5"
    local details="${6:-}"
    
    # Determine assertion display name
    local display_name="${assertion_name:-unnamed_assertion}"
    
    # Output header
    echo "=========================================="
    echo "Assertion: $display_name"
    echo "Mode: $mode"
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
    
    if [ -n "$details" ]; then
        echo "Details:"
        echo "--------"
        echo "$details" | sed 's/^/    | /'
        echo ""
    fi
    
    # Verbose debug output
    if [ "$ASSERT_JSON_VERBOSE" = "true" ] || [ "$ASSERT_JSON_VERBOSE" = "1" ]; then
        echo "Debug Information:"
        echo "-------------------"
        echo "Mode: $mode"
        echo ""
    fi
    
    echo ""
}

# Function for exact JSON structure matching
_assert_exact_json() {
    local actual_json="$1"
    local expected_json="$2"
    local assertion_name="$3"
    local verbose="$4"
    
    _assert_log "INFO" "Starting exact JSON match assertion: $assertion_name"
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        _display_assertion "$assertion_name" "exact_match" "$expected_json" "$actual_json" "FAIL" "Invalid JSON syntax in actual output"
        return 1
    fi
    
    # Validate expected JSON syntax
    if ! _validate_json_syntax "$expected_json" "expected structure"; then
        _display_assertion "$assertion_name" "exact_match" "$expected_json" "$actual_json" "FAIL" "Invalid JSON syntax in expected structure"
        return 1
    fi
    
    # Normalize JSON for comparison (sort keys, remove whitespace differences)
    local normalized_actual normalized_expected
    normalized_actual=$(echo "$actual_json" | jq -S '.')
    normalized_expected=$(echo "$expected_json" | jq -S '.')
    
    if [ "$normalized_actual" = "$normalized_expected" ]; then
        _assert_log "SUCCESS" "Assertion passed: $assertion_name"
        _display_assertion "$assertion_name" "exact_match" "$expected_json" "$actual_json" "PASS"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name"
        _display_assertion "$assertion_name" "exact_match" "$expected_json" "$actual_json" "FAIL" "JSON structures do not match"
        return 1
    fi
}

# Function for partial JSON structure validation
_assert_partial_json() {
    local actual_json="$1"
    local expected_json="$2"
    local assertion_name="$3"
    local verbose="$4"
    
    _assert_log "INFO" "Starting partial JSON match assertion: $assertion_name"
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        _display_assertion "$assertion_name" "partial_match" "$expected_json" "$actual_json" "FAIL" "Invalid JSON syntax in actual output"
        return 1
    fi
    
    # Validate expected JSON syntax
    if ! _validate_json_syntax "$expected_json" "expected structure"; then
        _display_assertion "$assertion_name" "partial_match" "$expected_json" "$actual_json" "FAIL" "Invalid JSON syntax in expected structure"
        return 1
    fi
    
    # Create a temp file for the jq filter
    local filter_file
    filter_file=$(mktemp)
    
    # Generate jq filter for recursive comparison
    cat > "$filter_file" << 'JQFILTER'
. as $actual |
def check($a; $e):
    if ($e | type) == "object" then
        ($e | keys) as $keys |
        ($keys | all(. as $k | check($a[$k]; $e[$k])))
    elif ($e | type) == "array" then
        ($e | length) as $len |
        ($a | length) == $len and
        ($e | to_entries | all(.key as $k | check($a[$k]; .value)))
    else
        $a == $e
    end;
check($actual; $expected)
JQFILTER

    # Substitute the expected JSON into the filter
    local jq_filter
    # Read filter from file
    jq_filter=$(cat "$filter_file")
    rm -f "$filter_file"
    
    # Escape special characters in expected_json for sed replacement
    local escaped_expected
    escaped_expected=$(echo "$expected_json" | jq -R .)
    
    # Use parameter expansion and careful escaping instead of complex nested sed
    # First, escape forward slashes and backslashes in the expected value
    escaped_expected=${escaped_expected//\\/\\\\}
    escaped_expected=${escaped_expected//\//\\/}
    
    # Build the replacement using printf to avoid quoting issues
    local replacement
    replacement=$(printf '%s' "$escaped_expected")
    
    # Apply the substitution more carefully
    jq_filter="${jq_filter//\$expected/$replacement}"
    
    local result
    result=$(echo "$actual_json" | jq "$jq_filter" 2>/dev/null)
    
    if [ "$result" = "true" ]; then
        _assert_log "SUCCESS" "Assertion passed: $assertion_name"
        _display_assertion "$assertion_name" "partial_match" "$expected_json" "$actual_json" "PASS"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name"
        _display_assertion "$assertion_name" "partial_match" "$expected_json" "$actual_json" "FAIL" "JSON structure does not match expected pattern"
        return 1
    fi
}

# Function for key existence validation
_assert_key_exists() {
    local actual_json="$1"
    local key_path="$2"
    local assertion_name="$3"
    local verbose="$4"
    
    _assert_log "INFO" "Starting key existence assertion: $assertion_name (key: $key_path)"
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        _display_assertion "$assertion_name" "key_exists" "$key_path" "$actual_json" "FAIL" "Invalid JSON syntax in actual output"
        return 1
    fi
    
    if _check_key_exists "$actual_json" "$key_path"; then
        local value
        value=$(_get_json_value "$actual_json" "$key_path")
        _assert_log "SUCCESS" "Assertion passed: $assertion_name (key exists)"
        _display_assertion "$assertion_name" "key_exists" "$key_path" "$actual_json" "PASS" "Value: $value"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name (key not found: $key_path)"
        _display_assertion "$assertion_name" "key_exists" "$key_path" "$actual_json" "FAIL" "Key '$key_path' not found in JSON"
        return 1
    fi
}

# Function for key-value equality validation
_assert_key_value() {
    local actual_json="$1"
    local key_value_pattern="$2"
    local assertion_name="$3"
    local verbose="$4"
    
    _assert_log "INFO" "Starting key-value assertion: $assertion_name"
    
    # Parse key-value pattern
    local parsed
    parsed=$(_parse_key_value "$key_value_pattern")
    local key="${parsed%%|*}"
    local rest="${parsed#*|}"
    local value="${rest%%|*}"
    local comparison_type="${rest##*|}"
    
    _assert_log "DEBUG" "Parsed: key=$key, value=$value, type=$comparison_type"
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        _display_assertion "$assertion_name" "key_value" "$key_value_pattern" "$actual_json" "FAIL" "Invalid JSON syntax in actual output"
        return 1
    fi
    
    # Get actual value
    local actual_value
    actual_value=$(_get_json_value "$actual_json" "$key")
    
    _assert_log "DEBUG" "Actual value: '$actual_value', Expected: '$value', Type: '$comparison_type'"
    
    # Compare values
    if _compare_values "$actual_value" "$value" "$comparison_type"; then
        _assert_log "SUCCESS" "Assertion passed: $assertion_name"
        _display_assertion "$assertion_name" "key_value" "$key_value_pattern" "$actual_json" "PASS" "Value matched"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name"
        _display_assertion "$assertion_name" "key_value" "$key_value_pattern" "$actual_json" "FAIL" "Expected '$value' but got '$actual_value'"
        return 1
    fi
}

# Function for array length validation
_assert_array_length() {
    local actual_json="$1"
    local length_pattern="$2"
    local assertion_name="$3"
    local verbose="$4"
    
    _assert_log "INFO" "Starting array length assertion: $assertion_name"
    
    # Parse length pattern: key:length:min:max
    local key min max
    IFS=':' read -r key min max <<< "$length_pattern"
    
    _assert_log "DEBUG" "Parsed: key=$key, min=$min, max=$max"
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        _display_assertion "$assertion_name" "array_length" "$length_pattern" "$actual_json" "FAIL" "Invalid JSON syntax in actual output"
        return 1
    fi
    
    # Get array length
    local array_length
    array_length=$(_get_array_length "$actual_json" "$key")
    
    _assert_log "DEBUG" "Array length: $array_length, Min: $min, Max: $max"
    
    # Validate length is within bounds
    if [ "$array_length" -ge "$min" ] && [ "$array_length" -le "$max" ]; then
        _assert_log "SUCCESS" "Assertion passed: $assertion_name (length $array_length within [$min, $max])"
        _display_assertion "$assertion_name" "array_length" "$length_pattern" "$actual_json" "PASS" "Array length: $array_length (expected: $min-$max)"
        return 0
    else
        _assert_log "ERROR" "Assertion failed: $assertion_name (length $array_length not within [$min, $max])"
        _display_assertion "$assertion_name" "array_length" "$length_pattern" "$actual_json" "FAIL" "Array length: $array_length (expected: $min-$max)"
        return 1
    fi
}

# Main assertion function
# Validates JSON structure and key values in actual output
# Automatically detects the validation mode based on the expected structure parameter
assert_json() {
    local actual="$1"
    local expected="$2"
    local assertion_name="${3:-unnamed_assertion}"
    local verbose="${4:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        ASSERT_JSON_VERBOSE="$verbose"
    fi
    
    _assert_log "INFO" "Starting JSON assertion: $assertion_name"
    
    # Validate actual output is not empty
    if [ -z "$actual" ]; then
        _assert_log "ERROR" "Assertion failed: $assertion_name - actual output is empty"
        _display_assertion "$assertion_name" "unknown" "$expected" "" "FAIL" "Actual output is empty"
        return 1
    fi
    
    # Detect validation mode based on expected parameter format
    local mode="unknown"
    local result=0
    
    # Mode 1: Exact JSON matching (starts with { or [)
    if [[ "$expected" == "{"* ]] || [[ "$expected" == "["* ]]; then
        mode="exact_match"
        _assert_exact_json "$actual" "$expected" "$assertion_name" "$verbose"
        result=$?
    # Mode 2: Array length validation (contains .length: pattern)
    elif [[ "$expected" == *".length:"* ]]; then
        mode="array_length"
        _assert_array_length "$actual" "$expected" "$assertion_name" "$verbose"
        result=$?
    # Mode 3: Key-value validation (contains a colon that's not a full JSON)
    elif [[ "$expected" == *":"* ]]; then
        mode="key_value"
        _assert_key_value "$actual" "$expected" "$assertion_name" "$verbose"
        result=$?
    # Mode 4: Key existence validation (simple path)
    else
        mode="key_exists"
        _assert_key_exists "$actual" "$expected" "$assertion_name" "$verbose"
        result=$?
    fi
    
    return $result
}

# Helper functions exposed for use when sourcing this script
export -f assert_json
export -f _assert_log
export -f _validate_json_syntax
export -f _check_key_exists
export -f _get_json_value
export -f _get_array_length
export -f _parse_key_value
export -f _compare_values
export -f _assert_exact_json
export -f _assert_partial_json
export -f _assert_key_exists
export -f _assert_key_value
export -f _assert_array_length
export -f _display_assertion

# Alias functions for convenience
get_json_value() {
    _get_json_value "$@"
}

parse_key_value() {
    _parse_key_value "$@"
}

# Usage example
usage() {
    cat << 'EOF'
Usage: source this script, then call assert_json with parameters

Parameters:
  $1: actual JSON output (string)
  $2: expected JSON structure (string or key path pattern)
  $3: assertion name/identifier (optional)
  $4: verbose flag (optional, set to "true" or "1" for verbose output)

Validation Modes:
  1. Exact JSON: assert_json '{"a": 1}' '{"a": 1}' "test"
  2. Key path: assert_json '{"a": 1}' "a" "test"
  3. Key-value: assert_json '{"a": 1}' "a:1" "test"
  4. Array length: assert_json '{"a": [1,2,3]}' "a.length:3:3" "test"

Examples:
  # Check if key exists
  assert_json "$json_output" "data.user.name" "user_name_exists"
  
  # Check nested key value
  assert_json "$json_output" "data.status:success" "status_check"
  
  # Validate array length
  assert_json "$json_output" "data.items.length:5:10" "items_count"
  
  # Exact JSON match
  assert_json "$json_output" '{"status": "ok"}' "exact_match"
EOF
}

# If this script is executed directly (not sourced), run tests
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing assert_json function..."
    echo ""
    
    # Test JSON data
    test_json='{
        "status": "success",
        "data": {
            "user": {
                "name": "John Doe",
                "age": 30
            },
            "items": [
                {"id": 1, "name": "Item 1"},
                {"id": 2, "name": "Item 2"},
                {"id": 3, "name": "Item 3"}
            ]
        },
        "metadata": {
            "count": 3,
            "page": 1
        }
    }'
    
    # Test case 1: Exact JSON match
    echo "Test 1: Exact JSON match (should PASS)"
    assert_json "$test_json" '{"status": "success"}' "exact_match_test" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 2: Nested key existence
    echo "Test 2: Nested key existence (should PASS)"
    assert_json "$test_json" "data.user.name" "nested_key_test" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 3: Missing key
    echo "Test 3: Missing key (should FAIL)"
    assert_json "$test_json" "data.missing.key" "missing_key_test" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 4: Key-value exact match
    echo "Test 4: Key-value exact match (should PASS)"
    assert_json "$test_json" "status:success" "key_value_test" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 5: Key-value mismatch
    echo "Test 5: Key-value mismatch (should FAIL)"
    assert_json "$test_json" "status:failure" "key_value_mismatch_test" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 6: Array length validation
    echo "Test 6: Array length within bounds (should PASS)"
    assert_json "$test_json" "data.items.length:3:3" "array_length_test" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 7: Array length out of bounds
    echo "Test 7: Array length out of bounds (should FAIL)"
    assert_json "$test_json" "data.items.length:5:10" "array_length_fail_test" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "All tests completed."
fi