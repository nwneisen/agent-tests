#!/bin/bash
#
# validate_metric.sh - Numeric metric validation function
#
# Usage: source this script, then call validate_metric with parameters
#
# Parameters:
#   $1: metric_name - Name/identifier of the metric being validated
#   $2: actual_value - The numeric value to validate
#   $3: expected_condition - The threshold condition to validate against
#   $4: verbose flag (optional, set to "true" or "1" for verbose output)
#
# Condition formats:
#   exact:N - Value must equal N
#   min:N   - Value must be >= N
#   max:N   - Value must be <= N
#   range:N:M - Value must be between N and M (inclusive)
#   gte:N   - Greater than or equal to N
#   lte:N   - Less than or equal to N
#   gt:N    - Greater than N
#   lt:N    - Less than N
#   !=N     - Not equal to N
#
# Returns:
#   0: validation passed
#   1: validation failed

# Global variable for verbose mode (can be set before calling)
VALIDATE_METRIC_VERBOSE="${VALIDATE_METRIC_VERBOSE:-false}"

# Function to output messages
_assert_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$VALIDATE_METRIC_VERBOSE" = "true" ] || [ "$VALIDATE_METRIC_VERBOSE" = "1" ]; then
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

# Function to validate that a value is numeric
_is_numeric() {
    local value="$1"
    
    # Check if value is an integer or decimal number (including negative)
    if [[ "$value" =~ ^-?[0-9]+\.?[0-9]*$ ]]; then
        return 0
    fi
    return 1
}

# Function to compare two numeric values
# Returns 0 if comparison passes, 1 if fails
# Usage: _compare_values <value1> <operator> <value2>
_compare_values() {
    local val1="$1"
    local operator="$2"
    local val2="$3"
    
    # Use awk for floating point comparison (more portable than bc)
    case "$operator" in
        "eq")
            if awk -v v1="$val1" -v v2="$val2" 'BEGIN { exit (v1 == v2) ? 0 : 1 }'; then
                return 0
            fi
            ;;
        "ne")
            if awk -v v1="$val1" -v v2="$val2" 'BEGIN { exit (v1 != v2) ? 0 : 1 }'; then
                return 0
            fi
            ;;
        "gt")
            if awk -v v1="$val1" -v v2="$val2" 'BEGIN { exit (v1 > v2) ? 0 : 1 }'; then
                return 0
            fi
            ;;
        "lt")
            if awk -v v1="$val1" -v v2="$val2" 'BEGIN { exit (v1 < v2) ? 0 : 1 }'; then
                return 0
            fi
            ;;
        "ge")
            if awk -v v1="$val1" -v v2="$val2" 'BEGIN { exit (v1 >= v2) ? 0 : 1 }'; then
                return 0
            fi
            ;;
        "le")
            if awk -v v1="$val1" -v v2="$val2" 'BEGIN { exit (v1 <= v2) ? 0 : 1 }'; then
                return 0
            fi
            ;;
    esac
    
    return 1
}

# Function to parse and validate the expected condition
# Returns the parsed condition type and values via global variables
_parse_condition() {
    local condition="$1"
    local condition_type=""
    local condition_value1=""
    local condition_value2=""
    
    # Parse different condition types
    # First check for range format: min:N,max:M or range:N:M
    if [[ "$condition" =~ ^min:([^,]+),max:(.+)$ ]]; then
        condition_type="range"
        condition_value1="${BASH_REMATCH[1]}"
        condition_value2="${BASH_REMATCH[2]}"
    
    elif [[ "$condition" =~ ^range:([^,]+),(.+)$ ]]; then
        condition_type="range"
        condition_value1="${BASH_REMATCH[1]}"
        condition_value2="${BASH_REMATCH[2]}"
    
    elif [[ "$condition" =~ ^exact:(.+)$ ]]; then
        condition_type="exact"
        condition_value1="${condition#exact:}"
    
    elif [[ "$condition" =~ ^min:(.+)$ ]]; then
        condition_type="min"
        condition_value1="${condition#min:}"
    
    elif [[ "$condition" =~ ^max:(.+)$ ]]; then
        condition_type="max"
        condition_value1="${condition#max:}"
    
    elif [[ "$condition" =~ ^gte:(.+)$ ]]; then
        condition_type="gte"
        condition_value1="${condition#gte:}"
    
    elif [[ "$condition" =~ ^lte:(.+)$ ]]; then
        condition_type="lte"
        condition_value1="${condition#lte:}"
    
    elif [[ "$condition" =~ ^gt:(.+)$ ]]; then
        condition_type="gt"
        condition_value1="${condition#gt:}"
    
    elif [[ "$condition" =~ ^lt:(.+)$ ]]; then
        condition_type="lt"
        condition_value1="${condition#lt:}"
    
    elif [[ "$condition" =~ ^!=([^=]+)$ ]]; then
        condition_type="ne"
        condition_value1="${condition#!=}"
    
    else
        _assert_log "ERROR" "Invalid condition format: '$condition'"
        return 1
    fi
    
    # Validate that parsed values are numeric
    if [[ "$condition_type" != "range" ]]; then
        if ! _is_numeric "$condition_value1"; then
            _assert_log "ERROR" "Condition value must be numeric: '$condition_value1'"
            return 1
        fi
    else
        if ! _is_numeric "$condition_value1" || ! _is_numeric "$condition_value2"; then
            _assert_log "ERROR" "Range values must be numeric: '$condition_value1', '$condition_value2'"
            return 1
        fi
    fi
    
    # Export parsed values
    VALIDATE_METRIC_CONDITION_TYPE="$condition_type"
    VALIDATE_METRIC_CONDITION_VALUE1="$condition_value1"
    VALIDATE_METRIC_CONDITION_VALUE2="$condition_value2"
    
    _assert_log "DEBUG" "Parsed condition: type=$condition_type, value1=$condition_value1, value2=$condition_value2"
    return 0
}

# Function to display validation details
_display_validation() {
    local metric_name="$1"
    local actual_value="$2"
    local condition_type="$3"
    local condition_value1="$4"
    local condition_value2="$5"
    local status="$6"
    
    # Determine condition display
    local condition_display=""
    case "$condition_type" in
        "exact")
            condition_display="exact:$condition_value1"
            ;;
        "min")
            condition_display="min:$condition_value1"
            ;;
        "max")
            condition_display="max:$condition_value1"
            ;;
        "range")
            condition_display="range:$condition_value1:$condition_value2"
            ;;
        "gte")
            condition_display="gte:$condition_value1"
            ;;
        "lte")
            condition_display="lte:$condition_value1"
            ;;
        "gt")
            condition_display="gt:$condition_value1"
            ;;
        "lt")
            condition_display="lt:$condition_value1"
            ;;
        "ne")
            condition_display="!= $condition_value1"
            ;;
    esac
    
    # Output header
    echo "=========================================="
    echo "Metric: $metric_name"
    echo "Status: $status"
    echo "=========================================="
    echo ""
    echo "Condition: $condition_display"
    echo ""
    echo "Actual value: $actual_value"
    echo ""
    
    # Verbose debug output
    if [ "$VALIDATE_METRIC_VERBOSE" = "true" ] || [ "$VALIDATE_METRIC_VERBOSE" = "1" ]; then
        echo "Debug Information:"
        echo "-------------------"
        echo "Condition type: $condition_type"
        echo "Expected value: $condition_value1"
        echo "Second value (if range): $condition_value2"
        echo "Actual value: $actual_value"
        echo ""
        
        if [ "$status" = "FAIL" ]; then
            echo "Validation failed:"
            echo "  The metric '$metric_name' with value '$actual_value'"
            echo "  does not meet the required condition."
            echo ""
            echo "Suggested fixes:"
            echo "  - Review the metric value"
            echo "  - Adjust the threshold condition if appropriate"
            echo "  - Check if the metric is being calculated correctly"
        fi
    fi
    
    echo ""
}

# Main assertion function
# Validates numeric metrics against thresholds
# Args: metric_name, actual_value, expected_condition, verbose
# Returns: 0 for pass, 1 for fail
validate_metric() {
    local metric_name="$1"
    local actual_value="$2"
    local expected_condition="$3"
    local verbose="${4:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        VALIDATE_METRIC_VERBOSE="$verbose"
    fi
    
    _assert_log "INFO" "Starting metric validation: $metric_name"
    
    # Validate actual_value is numeric
    if ! _is_numeric "$actual_value"; then
        _assert_log "ERROR" "Actual value must be numeric: '$actual_value'"
        _display_validation "$metric_name" "$actual_value" "" "" "" "FAIL"
        return 1
    fi
    
    # Parse the expected condition
    if ! _parse_condition "$expected_condition"; then
        _display_validation "$metric_name" "$actual_value" "" "" "" "FAIL"
        return 1
    fi
    
    local condition_type="$VALIDATE_METRIC_CONDITION_TYPE"
    local condition_value1="$VALIDATE_METRIC_CONDITION_VALUE1"
    local condition_value2="$VALIDATE_METRIC_CONDITION_VALUE2"
    
    local validation_passed=0
    
    # Perform validation based on condition type
    case "$condition_type" in
        "exact")
            if _compare_values "$actual_value" "eq" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "min")
            if _compare_values "$actual_value" "ge" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "max")
            if _compare_values "$actual_value" "le" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "range")
            if _compare_values "$actual_value" "ge" "$condition_value1" && \
               _compare_values "$actual_value" "le" "$condition_value2"; then
                validation_passed=1
            fi
            ;;
        "gte")
            if _compare_values "$actual_value" "ge" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "lte")
            if _compare_values "$actual_value" "le" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "gt")
            if _compare_values "$actual_value" "gt" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "lt")
            if _compare_values "$actual_value" "lt" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
        "ne")
            if _compare_values "$actual_value" "ne" "$condition_value1"; then
                validation_passed=1
            fi
            ;;
    esac
    
    # Handle the result
    if [ "$validation_passed" -eq 1 ]; then
        _assert_log "SUCCESS" "Validation passed: $metric_name"
        _display_validation "$metric_name" "$actual_value" "$condition_type" "$condition_value1" "$condition_value2" "PASS"
        return 0
    else
        _assert_log "ERROR" "Validation failed: $metric_name"
        _display_validation "$metric_name" "$actual_value" "$condition_type" "$condition_value1" "$condition_value2" "FAIL"
        
        # Provide specific failure message
        case "$condition_type" in
            "exact")
                _assert_log "ERROR" "Expected exact value: $condition_value1, got: $actual_value"
                ;;
            "min")
                _assert_log "ERROR" "Expected minimum value: $condition_value1, got: $actual_value"
                ;;
            "max")
                _assert_log "ERROR" "Expected maximum value: $condition_value1, got: $actual_value"
                ;;
            "range")
                _assert_log "ERROR" "Expected range: $condition_value1 to $condition_value2, got: $actual_value"
                ;;
            "gte")
                _assert_log "ERROR" "Expected >= $condition_value1, got: $actual_value"
                ;;
            "lte")
                _assert_log "ERROR" "Expected <= $condition_value1, got: $actual_value"
                ;;
            "gt")
                _assert_log "ERROR" "Expected > $condition_value1, got: $actual_value"
                ;;
            "lt")
                _assert_log "ERROR" "Expected < $condition_value1, got: $actual_value"
                ;;
            "ne")
                _assert_log "ERROR" "Expected != $condition_value1, got: $actual_value"
                ;;
        esac
        
        return 1
    fi
}

# Export function for use when sourcing this script
export -f validate_metric
export -f _assert_log
export -f _is_numeric
export -f _compare_values
export -f _parse_condition
export -f _display_validation

# If this script is executed directly (not sourced), run a test
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing validate_metric function..."
    echo ""
    
    # Test case 1: Exact match (integer)
    echo "Test 1: Exact match (integer)"
    validate_metric "token_count" "150" "exact:150" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 2: Exact match (decimal)
    echo "Test 2: Exact match (decimal)"
    validate_metric "similarity" "0.87" "exact:0.87" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 3: Range validation (pass)
    echo "Test 3: Range validation (pass)"
    validate_metric "similarity" "0.87" "min:0.85,max:0.95" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 4: Range validation (fail - below min)
    echo "Test 4: Range validation (fail - below min)"
    validate_metric "similarity" "0.80" "min:0.85,max:0.95" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 5: Range validation (fail - above max)
    echo "Test 5: Range validation (fail - above max)"
    validate_metric "similarity" "0.98" "min:0.85,max:0.95" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 6: Greater than or equal (pass)
    echo "Test 6: Greater than or equal (pass)"
    validate_metric "response_time" "120" "gte:100" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 7: Greater than or equal (fail)
    echo "Test 7: Greater than or equal (fail)"
    validate_metric "response_time" "90" "gte:100" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 8: Less than (pass)
    echo "Test 8: Less than (pass)"
    validate_metric "error_count" "0" "lt:1" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 9: Less than (fail)
    echo "Test 9: Less than (fail)"
    validate_metric "error_count" "5" "lt:1" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 10: Greater than (pass)
    echo "Test 10: Greater than (pass)"
    validate_metric "score" "100" "gt:50" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 11: Greater than (fail - equal)
    echo "Test 11: Greater than (fail - equal)"
    validate_metric "score" "50" "gt:50" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 12: Less than or equal (pass)
    echo "Test 12: Less than or equal (pass)"
    validate_metric "temperature" "25" "lte:30" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 13: Less than or equal (fail)
    echo "Test 13: Less than or equal (fail)"
    validate_metric "temperature" "35" "lte:30" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 14: Not equal (pass)
    echo "Test 14: Not equal (pass)"
    validate_metric "status" "404" "!=200" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 15: Not equal (fail)
    echo "Test 15: Not equal (fail)"
    validate_metric "status" "200" "!=200" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 16: Decimal comparison (similarity score)
    echo "Test 16: Decimal comparison (similarity score)"
    validate_metric "completeness" "0.92" "min:0.90" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 17: Decimal comparison (boundary)
    echo "Test 17: Decimal comparison (boundary)"
    validate_metric "accuracy" "0.85" "exact:0.85" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 18: Negative numbers
    echo "Test 18: Negative numbers"
    validate_metric "delta" "-5" "gte:-10" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 19: Invalid condition format
    echo "Test 19: Invalid condition format"
    validate_metric "test" "100" "invalid" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 20: Non-numeric value
    echo "Test 20: Non-numeric value"
    validate_metric "test" "abc" "exact:100" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 21: No verbose flag
    echo "Test 21: No verbose flag"
    validate_metric "simple" "50" "exact:50"
    echo "Exit code: $?"
    echo ""
    
    # Test case 22: Complex range with decimals
    echo "Test 22: Complex range with decimals"
    validate_metric "confidence" "0.75" "range:0.70,0.80" "true"
    echo "Exit code: $?"
    echo ""
    
    echo "All tests completed."
fi