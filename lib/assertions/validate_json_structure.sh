#!/bin/bash
#
# validate_json_structure.sh - JSON structure and key value validation function
#
# Usage: source this script, then call validate_json_structure with parameters
#
# Parameters:
#   $1: actual JSON output (string)
#   $2: expected JSON structure or path pattern (string)
#   $3: comparison path (optional, for detailed validation)
#   $4: verbose flag (optional, set to "true" or "1" for verbose output)
#
# Validation Types:
#   - Exact JSON: Full JSON object for exact matching ($2 is a JSON string)
#   - Key existence: "key" or "nested.key" for existence check
#   - Key-value: "key:value" for value equality check
#   - Array indices: "key[0]" for array element access
#   - Nested paths: "response.subtasks[0].id" for deep validation
#
# Returns:
#   0: assertion passed
#   1: assertion failed

# Global variable for verbose mode (can be set before calling)
VALIDATE_JSON_VERBOSE="${VALIDATE_JSON_VERBOSE:-false}"

# Function to output messages
_validate_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$VALIDATE_JSON_VERBOSE" = "true" ] || [ "$VALIDATE_JSON_VERBOSE" = "1" ]; then
                echo "[DEBUG] $message" >&2
            fi
            ;;
        "ERROR")
            echo "[ERROR] $message" >&2
            ;;
        "SUCCESS")
            echo "[SUCCESS] $message" >&2
            ;;
        "WARN")
            echo "[WARN] $message" >&2
            ;;
    esac
}

# Function to validate JSON syntax
_validate_json_syntax() {
    local json="$1"
    local json_name="$2"
    
    if ! echo "$json" | jq empty 2>/dev/null; then
        _validate_log "ERROR" "Invalid JSON syntax in $json_name"
        return 1
    fi
    return 0
}

# Function to convert path notation to jq path
# Handles: key, key.subkey, key[0], key.subkey[1].nested
_path_to_jq() {
    local path="$1"
    local jq_path="$path"
    
    # Replace .key with .["key"]
    jq_path=$(echo "$jq_path" | sed 's/\.\([a-zA-Z_][a-zA-Z0-9_]*\)/.\["\1\"]/g')
    
    # Replace .[0] with .[0] (already correct for numbers)
    # But we need to handle mixed notation
    jq_path=$(echo "$jq_path" | sed 's/\.\["\([0-9]*\)"]/[\1]/g')
    
    # Ensure it starts with .
    if [[ ! "$jq_path" =~ ^\. ]]; then
        jq_path=".$jq_path"
    fi
    
    echo "$jq_path"
}

# Function to check if a key exists at a given path
_check_key_exists() {
    local json="$1"
    local key_path="$2"
    
    local jq_path
    jq_path=$(_path_to_jq "$key_path")
    
    if echo "$json" | jq -e "$jq_path != null" 2>/dev/null | grep -q "true"; then
        return 0
    fi
    return 1
}

# Function to get value at a given path
_get_json_value() {
    local json="$1"
    local key_path="$2"
    
    local jq_path
    jq_path=$(_path_to_jq "$key_path")
    
    echo "$json" | jq -r "$jq_path // empty" 2>/dev/null
}

# Function to get raw value (not stringified) at a given path
_get_json_value_raw() {
    local json="$1"
    local key_path="$2"
    
    local jq_path
    jq_path=$(_path_to_jq "$key_path")
    
    # Use -c for compact output, handles scalars properly
    echo "$json" | jq -c "$jq_path" 2>/dev/null
}

# Function to get array length at a given path
_get_array_length() {
    local json="$1"
    local key_path="$2"
    
    local jq_path
    jq_path=$(_path_to_jq "$key_path")
    
    echo "$json" | jq "$jq_path | length // 0" 2>/dev/null
}

# Function to check if a path points to an array
_is_array_at_path() {
    local json="$1"
    local key_path="$2"
    
    local jq_path
    jq_path=$(_path_to_jq "$key_path")
    
    local type
    type=$(echo "$json" | jq -r "$jq_path | type" 2>/dev/null)
    
    [ "$type" = "array" ]
}

# Function to parse comparison key-value
_parse_key_value() {
    local input="$1"
    local key=""
    local value=""
    local comparison_type="exact"  # exact, contains, starts-with, ends-with, regex, not-equal, numeric-gt, numeric-gte, numeric-lt, numeric-lte
    
    # Define known comparison types
    local comparison_types="exact|contains|starts-with|ends-with|regex|not-equal|numeric-gt|numeric-gte|numeric-lt|numeric-lte"
    
    # Check if the input ends with a comparison type (e.g., key:value:contains)
    # Use a more robust check with word boundaries
    if [[ "$input" =~ :($comparison_types)$ ]]; then
        comparison_type="${BASH_REMATCH[1]}"
        # Remove the comparison type suffix
        input="${input%:$comparison_type}"
    fi
    
    # Now parse key:value
    # We need to find the LAST colon that separates key from value
    # because keys can contain dots (e.g., data.user.name)
    
    # Check if there's a colon in the input
    if [[ "$input" == *":"* ]]; then
        # Split on the last colon
        key="${input%:*}"
        value="${input##*:}"
    else
        # No colon found, treat entire input as key
        key="$input"
        value=""
    fi
    
    # Handle array index notation in key (e.g., items[0])
    if [[ "$key" =~ ^(.+)\[([0-9]+)\]$ ]]; then
        # Extract the base key (before [index])
        key="${BASH_REMATCH[1]}"
    fi
    
    echo "$key|$value|$comparison_type"
}

# Function to compare values based on comparison type
_compare_values() {
    local actual="$1"
    local expected="$2"
    local comparison_type="$3"
    
    _validate_log "DEBUG" "Comparing: actual='$actual', expected='$expected', type='$comparison_type'"
    
    case "$comparison_type" in
        "exact")
            [ "$actual" = "$expected" ]
            return $?
            ;;
        "contains")
            [[ "$actual" == *"$expected"* ]]
            return $?
            ;;
        "starts-with")
            [[ "$actual" == "$expected"* ]]
            return $?
            ;;
        "ends-with")
            [[ "$actual" == *"$expected" ]]
            return $?
            ;;
        "regex")
            [[ "$actual" =~ $expected ]]
            return $?
            ;;
        "not-equal")
            [ "$actual" != "$expected" ]
            return $?
            ;;
        "numeric-gt")
            [ "$actual" -gt "$expected" ]
            return $?
            ;;
        "numeric-gte")
            [ "$actual" -ge "$expected" ]
            return $?
            ;;
        "numeric-lt")
            [ "$actual" -lt "$expected" ]
            return $?
            ;;
        "numeric-lte")
            [ "$actual" -le "$expected" ]
            return $?
            ;;
        *)
            [ "$actual" = "$expected" ]
            return $?
            ;;
    esac
}

# Function to validate JSON structure and key values
# Args: actual_json, expected_json_or_path, [path_to_compare]
# Returns: 0 for pass, 1 for fail
validate_json_structure() {
    local actual_json="$1"
    local expected_json="$2"
    local comparison_path="${3:-}"
    local verbose="${4:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        VALIDATE_JSON_VERBOSE="$verbose"
    fi
    
    _validate_log "INFO" "Starting JSON structure validation"
    
    # Validate actual output is not empty
    if [ -z "$actual_json" ]; then
        _validate_log "ERROR" "Actual output is empty"
        _display_validation_result "FAIL" "Actual JSON output is empty"
        return 1
    fi
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        _display_validation_result "FAIL" "Invalid JSON syntax in actual output"
        return 1
    fi
    
    local validation_type="unknown"
    local result=0
    
    # Determine validation type based on expected parameter format
    
    # Type 1: Partial JSON structure matching (starts with { or [)
    if [[ "$expected_json" == "{"* ]] || [[ "$expected_json" == "["* ]]; then
        validation_type="partial_json"
        _validate_json_structure_partial "$actual_json" "$expected_json" "$comparison_path"
        result=$?
    # Type 2: Key-value validation (contains a colon)
    elif [[ "$expected_json" == *":"* ]]; then
        validation_type="key_value"
        _validate_json_structure_key_value "$actual_json" "$expected_json" "$comparison_path"
        result=$?
    # Type 3: Key existence validation (simple path)
    else
        validation_type="key_exists"
        _validate_json_structure_key_exists "$actual_json" "$expected_json" "$comparison_path"
        result=$?
    fi
    
    return $result
}

# Function for exact JSON structure matching
_validate_json_structure_exact() {
    local actual_json="$1"
    local expected_json="$2"
    local comparison_path="$3"
    
    _validate_log "INFO" "Starting exact JSON structure validation"
    
    # Validate expected JSON syntax
    if ! _validate_json_syntax "$expected_json" "expected structure"; then
        _display_validation_result "FAIL" "Invalid JSON syntax in expected structure"
        return 1
    fi
    
    # Normalize JSON for comparison (sort keys, remove whitespace differences)
    local normalized_actual normalized_expected
    normalized_actual=$(echo "$actual_json" | jq -S '.')
    normalized_expected=$(echo "$expected_json" | jq -S '.')
    
    if [ "$normalized_actual" = "$normalized_expected" ]; then
        _validate_log "SUCCESS" "Exact JSON structure validation passed"
        _display_validation_result "PASS" "JSON structures match exactly"
        return 0
    else
        _validate_log "ERROR" "Exact JSON structure validation failed"
        _display_validation_result "FAIL" "JSON structures do not match exactly"
        return 1
    fi
}

# Function for partial JSON structure validation
# Validates that expected JSON structure exists as a subset within actual JSON
_validate_json_structure_partial() {
    local actual_json="$1"
    local expected_json="$2"
    local comparison_path="$3"
    
    _validate_log "INFO" "Starting partial JSON structure validation"
    
    # Validate expected JSON syntax
    if ! _validate_json_syntax "$expected_json" "expected structure"; then
        _display_validation_result "FAIL" "Invalid JSON syntax in expected structure"
        return 1
    fi
    
    # If comparison_path is provided, extract that path from actual JSON
    # and compare it with the expected JSON (which should match that path)
    if [ -n "$comparison_path" ]; then
        # Get the value at comparison_path from actual JSON
        local actual_value
        actual_value=$(_get_json_value_raw "$actual_json" "$comparison_path")
        
        if [ -z "$actual_value" ] || [ "$actual_value" = "null" ]; then
            _display_validation_result "FAIL" "Path '$comparison_path' not found in JSON"
            return 1
        fi
        
        _validate_log "DEBUG" "Comparing actual JSON at path '$comparison_path' with expected JSON"
        
        # Normalize both for comparison
        local normalized_actual normalized_expected
        normalized_actual=$(echo "$actual_value" | jq -S '.' 2>/dev/null)
        normalized_expected=$(echo "$expected_json" | jq -S '.' 2>/dev/null)
        
        if [ "$normalized_actual" = "$normalized_expected" ]; then
            _validate_log "SUCCESS" "Partial JSON structure validation passed at path '$comparison_path'"
            _display_validation_result "PASS" "JSON at '$comparison_path' matches expected structure"
            return 0
        else
            _validate_log "ERROR" "Partial JSON structure validation failed at path '$comparison_path'"
            _display_validation_result "FAIL" "JSON at '$comparison_path' does not match expected structure"
            return 1
        fi
    else
        # No comparison_path: validate that expected JSON is a subset of actual JSON
        _validate_log "DEBUG" "Validating that expected JSON is a subset of actual JSON"
        
        # Extract all key-value pairs from expected JSON and verify they exist in actual JSON
        local all_keys
        all_keys=$(echo "$expected_json" | jq -r 'paths(scalars) | join(".")' 2>/dev/null)
        
        local all_exist=true
        local missing_keys=""
        
        while IFS= read -r key_path; do
            [ -z "$key_path" ] && continue
            
            local expected_value actual_value
            expected_value=$(echo "$expected_json" | jq -r ".${key_path}" 2>/dev/null)
            actual_value=$(echo "$actual_json" | jq -r ".${key_path}" 2>/dev/null)
            
            # Compare values (normalize numbers and strings)
            if [ "$actual_value" != "$expected_value" ]; then
                all_exist=false
                missing_keys="$missing_keys\n  '$key_path': expected '$expected_value', got '$actual_value'"
            fi
        done <<< "$all_keys"
        
        if [ "$all_exist" = "true" ]; then
            _validate_log "SUCCESS" "Partial JSON structure validation passed (expected is subset of actual)"
            _display_validation_result "PASS" "Expected JSON structure is a subset of actual JSON"
            return 0
        else
            _validate_log "ERROR" "Partial JSON structure validation failed (missing keys):$missing_keys"
            _display_validation_result "FAIL" "Expected JSON structure is not a subset of actual JSON:$missing_keys"
            return 1
        fi
    fi
}

# Function for key-value validation
_validate_json_structure_key_value() {
    local actual_json="$1"
    local expected_json="$2"
    local comparison_path="$3"
    
    _validate_log "INFO" "Starting key-value validation"
    
    # Parse key-value pattern
    local parsed
    parsed=$(_parse_key_value "$expected_json")
    local key="${parsed%%|*}"
    local rest="${parsed#*|}"
    local value="${rest%%|*}"
    local comparison_type="${rest##*|}"
    
    _validate_log "DEBUG" "Parsed: key='$key', value='$value', type='$comparison_type'"
    
    # Check if key exists
    if ! _check_key_exists "$actual_json" "$key"; then
        _display_validation_result "FAIL" "Key '$key' not found in JSON"
        return 1
    fi
    
    # Get actual value
    local actual_value
    actual_value=$(_get_json_value "$actual_json" "$key")
    
    _validate_log "DEBUG" "Actual value: '$actual_value', Expected: '$value', Type: '$comparison_type'"
    
    # Compare values
    if _compare_values "$actual_value" "$value" "$comparison_type"; then
        _validate_log "SUCCESS" "Key-value validation passed"
        _display_validation_result "PASS" "Key '$key' has value '$actual_value' (matching '$value' with type '$comparison_type')"
        return 0
    else
        _validate_log "ERROR" "Key-value validation failed"
        _display_validation_result "FAIL" "Key '$key' value mismatch (expected '$value', got '$actual_value')"
        return 1
    fi
}

# Function for key existence validation
_validate_json_structure_key_exists() {
    local actual_json="$1"
    local expected_json="$2"
    local comparison_path="$3"
    
    _validate_log "INFO" "Starting key existence validation (path: '$expected_json')"
    
    # Check if key exists
    if _check_key_exists "$actual_json" "$expected_json"; then
        local value
        value=$(_get_json_value "$actual_json" "$expected_json")
        _validate_log "SUCCESS" "Key existence validation passed (key: '$expected_json', value: '$value')"
        _display_validation_result "PASS" "Key '$expected_json' exists with value '$value'"
        return 0
    else
        _validate_log "ERROR" "Key existence validation failed (key not found: '$expected_json')"
        _display_validation_result "FAIL" "Key '$expected_json' not found in JSON"
        return 1
    fi
}

# Function to display validation result
_display_validation_result() {
    local status="$1"
    local message="$2"
    
    echo "=========================================="
    echo "JSON Structure Validation"
    echo "Status: $status"
    echo "Message: $message"
    echo "=========================================="
    
    if [ "$VALIDATE_JSON_VERBOSE" = "true" ] || [ "$VALIDATE_JSON_VERBOSE" = "1" ]; then
        echo ""
        echo "Debug Information:"
        echo "-------------------"
        echo "Verbose mode enabled"
        echo ""
    fi
}

# Helper function for testing multiple assertions at once
validate_json_batch() {
    local actual_json="$1"
    local validations="$2"  # JSON array of validation objects
    local verbose="${3:-}"
    
    if [ -n "$verbose" ]; then
        VALIDATE_JSON_VERBOSE="$verbose"
    fi
    
    _validate_log "INFO" "Starting batch validation"
    
    # Validate actual JSON syntax
    if ! _validate_json_syntax "$actual_json" "actual output"; then
        return 1
    fi
    
    # Parse validations and run each one
    local num_validations
    num_validations=$(echo "$validations" | jq 'length')
    
    local all_passed=true
    local failed_validations=""
    
    for ((i=0; i<num_validations; i++)); do
        local validation
        validation=$(echo "$validations" | jq ".[$i]")
        
        local type field expected comparison_type
        type=$(echo "$validation" | jq -r '.type')
        field=$(echo "$validation" | jq -r '.field')
        expected=$(echo "$validation" | jq -r '.expected // empty')
        comparison_type=$(echo "$validation" | jq -r '.comparison_type // "exact"')
        
        _validate_log "INFO" "Running validation #$((i+1)): type=$type, field=$field"
        
        local passed=false
        local result_msg=""
        
        case "$type" in
            "exists")
                if _check_key_exists "$actual_json" "$field"; then
                    passed=true
                    result_msg="Field '$field' exists"
                else
                    result_msg="Field '$field' does not exist"
                fi
                ;;
            "value")
                local actual_value
                actual_value=$(_get_json_value "$actual_json" "$field")
                if _compare_values "$actual_value" "$expected" "$comparison_type"; then
                    passed=true
                    result_msg="Field '$field' matches '$expected' (type: $comparison_type)"
                else
                    result_msg="Field '$field' mismatch (expected '$expected', got '$actual_value')"
                fi
                ;;
            "type")
                local actual_type
                actual_type=$(echo "$actual_json" | jq -r "$(_path_to_jq "$field") | type" 2>/dev/null)
                if [ "$actual_type" = "$expected" ]; then
                    passed=true
                    result_msg="Field '$field' is of type '$actual_type'"
                else
                    result_msg="Field '$field' type mismatch (expected '$expected', got '$actual_type')"
                fi
                ;;
            "length")
                local arr_length
                arr_length=$(_get_array_length "$actual_json" "$field")
                if [ "$arr_length" -ge "$expected" ]; then
                    passed=true
                    result_msg="Array '$field' has length $arr_length (expected >= $expected)"
                else
                    result_msg="Array '$field' length mismatch (expected >= $expected, got $arr_length)"
                fi
                ;;
            *)
                result_msg="Unknown validation type: $type"
                ;;
        esac
        
        if [ "$passed" = "true" ]; then
            _validate_log "SUCCESS" "Validation #$((i+1)) passed: $result_msg"
        else
            _validate_log "ERROR" "Validation #$((i+1)) failed: $result_msg"
            all_passed=false
            failed_validations="$failed_validations\n  #$((i+1)): $result_msg"
        fi
    done
    
    if [ "$all_passed" = "true" ]; then
        _validate_log "SUCCESS" "Batch validation passed"
        _display_validation_result "PASS" "All validations passed"
        return 0
    else
        _validate_log "ERROR" "Batch validation failed"
        _display_validation_result "FAIL" "Some validations failed:$failed_validations"
        return 1
    fi
}

# Export functions for use when sourcing this script
export -f validate_json_structure
export -f _validate_log
export -f _validate_json_syntax
export -f _path_to_jq
export -f _check_key_exists
export -f _get_json_value
export -f _get_json_value_raw
export -f _get_array_length
export -f _is_array_at_path
export -f _parse_key_value
export -f _compare_values
export -f _validate_json_structure_exact
export -f _validate_json_structure_partial
export -f _validate_json_structure_key_value
export -f _validate_json_structure_key_exists
export -f _display_validation_result
export -f validate_json_batch

# Usage example
usage() {
    cat << 'EOF'
Usage: source this script, then call validate_json_structure with parameters

Parameters:
  $1: actual JSON output (string)
  $2: expected JSON structure or path pattern (string)
  $3: comparison path (optional, for detailed validation)
  $4: verbose flag (optional, set to "true" or "1" for verbose output)

Validation Types:
  1. Exact JSON: validate_json_structure '{"a": 1}' '{"a": 1}'
  2. Key existence: validate_json_structure '{"a": 1}' "a"
  3. Key-value: validate_json_structure '{"a": 1}' "a:1"
  4. Nested path: validate_json_structure '{"a":{"b":1}}' "a.b"
  5. Array index: validate_json_structure '{"a":[1,2,3]}' "a[0]"
  6. Partial match: validate_json_structure '{"a":1}' '{"a":1}' "a"

Examples:
  # Check if key exists
  validate_json_structure "$json_output" "data.user.name"

  # Check nested key value (dot notation)
  validate_json_structure "$json_output" "data.status:success"

  # Check array element
  validate_json_structure "$json_output" "items[0].id:1"

  # Check nested array path
  validate_json_structure "$json_output" "response.subtasks[0].id"

  # Exact JSON match
  validate_json_structure "$json_output" '{"status": "ok"}'

  # Partial JSON match with comparison path
  validate_json_structure "$json_output" '{"status": "ok"}' "response.status"

  # Batch validation
  validations='[
    {"type": "exists", "field": "data"},
    {"type": "value", "field": "status", "expected": "success"},
    {"type": "length", "field": "items", "expected": 1}
  ]'
  validate_json_batch "$json_output" "$validations"

  # Verbose output
  validate_json_structure "$json_output" "status:success" "" "true"
EOF
}

# If this script is executed directly (not sourced), run tests
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing validate_json_structure function..."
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
        "response": {
            "subtasks": [
                {"id": "task-1", "status": "pending"},
                {"id": "task-2", "status": "completed"}
            ]
        }
    }'
    
    echo "=== Test 1: Key existence (should PASS) ==="
    validate_json_structure "$test_json" "data.user.name" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 2: Key existence - missing key (should FAIL) ==="
    validate_json_structure "$test_json" "data.missing.key" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 3: Key-value exact match (should PASS) ==="
    validate_json_structure "$test_json" "status:success" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 4: Key-value mismatch (should FAIL) ==="
    validate_json_structure "$test_json" "status:failure" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 5: Nested key value (should PASS) ==="
    validate_json_structure "$test_json" "data.user.name:John Doe" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 6: Array index access (should PASS) ==="
    validate_json_structure "$test_json" "data.items[0].id:1" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 7: Nested array path validation (should PASS) ==="
    validate_json_structure "$test_json" "response.subtasks[0].id:task-1" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 8: Partial JSON match (should PASS) ==="
    validate_json_structure "$test_json" '{"status": "success"}' "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 9: Nested JSON partial match (should PASS) ==="
    validate_json_structure "$test_json" '{"data":{"user":{"name":"John Doe"}}}' "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 10: Contains validation (should PASS) ==="
    validate_json_structure "$test_json" "data.user.name:John Doe:contains" "" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 11: Partial match with comparison path (should PASS) ==="
    validate_json_structure "$test_json" '{"name": "John Doe", "age": 30}' "data.user" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 12: Batch validation (should PASS) ==="
    batch_validations='[
        {"type": "exists", "field": "data"},
        {"type": "value", "field": "status", "expected": "success"},
        {"type": "value", "field": "data.user.name", "expected": "John Doe"}
    ]'
    validate_json_batch "$test_json" "$batch_validations" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "=== Test 13: Batch validation with failure (should FAIL) ==="
    batch_validations_fail='[
        {"type": "value", "field": "status", "expected": "success"},
        {"type": "value", "field": "data.user.age", "expected": 100}
    ]'
    validate_json_batch "$test_json" "$batch_validations_fail" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "All tests completed."
fi