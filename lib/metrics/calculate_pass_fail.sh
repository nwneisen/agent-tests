#!/bin/bash
#
# calculate_pass_fail.sh - Pass/Fail metrics calculation functions
#
# Usage: source this script, then call metrics functions with parameters
#
# Functions:
#   calculate_pass_fail_metrics <passed> <failed> [<total>] - Calculate basic metrics
#   calculate_pass_fail_from_results <results_string> - Calculate from detailed results
#   calculate_confidence_interval <passed> <failed> <confidence> - Calculate CI
#
# Parameters for calculate_pass_fail_metrics:
#   $1: passed_count - Number of passed assertions
#   $2: failed_count - Number of failed assertions
#   $3: total_count (optional) - Total count, defaults to passed+failed
#   $4: precision (optional) - Decimal precision, defaults to 4
#   $5: verbose (optional) - Enable verbose output
#
# Returns:
#   0: Success
#   1: Error (invalid input, etc.)

# Global configuration
CALCULATE_METRICS_PRECISION="${CALCULATE_METRICS_PRECISION:-4}"
CALCULATE_METRICS_VERBOSE="${CALCULATE_METRICS_VERBOSE:-false}"
CALCULATE_METRICS_DEFAULT_CONFIDENCE="95"

# Global variable for verbose mode (can be set before calling)
CALCULATE_METRICS_VERBOSE="${CALCULATE_METRICS_VERBOSE:-false}"

# Function to output messages
_calculate_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$CALCULATE_METRICS_VERBOSE" = "true" ] || [ "$CALCULATE_METRICS_VERBOSE" = "1" ]; then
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

# Function to validate that a value is a non-negative integer
_is_non_negative_integer() {
    local value="$1"
    
    if [[ "$value" =~ ^[0-9]+$ ]]; then
        return 0
    fi
    return 1
}

# Function to validate that a value is a valid number (integer or decimal)
_is_numeric() {
    local value="$1"
    
    if [[ "$value" =~ ^-?[0-9]+\.?[0-9]*$ ]]; then
        return 0
    fi
    return 1
}

# Function to perform floating point division with precision control
# Usage: _divide <numerator> <denominator> <precision>
_divide() {
    local numerator="$1"
    local denominator="$2"
    local precision="${3:-4}"
    
    # Use awk for floating point division
    awk -v n="$numerator" -v d="$denominator" -v p="$precision" \
        'BEGIN { printf "%.*f\n", p, n/d }'
}

# Function to calculate percentage from rate
# Usage: _rate_to_percentage <rate> <precision>
_rate_to_percentage() {
    local rate="$1"
    local precision="${2:-2}"
    
    awk -v r="$rate" -v p="$precision" 'BEGIN { printf "%.*f", p, r * 100 }'
}

# Function to format output with proper alignment
_format_output() {
    local key="$1"
    local value="$2"
    local label="${3:-}"
    
    if [ -n "$label" ]; then
        printf "%-20s: %s\n" "$label $key" "$value"
    else
        printf "%-20s: %s\n" "$key" "$value"
    fi
}

# Function to calculate confidence interval for proportion
# Uses Wilson score interval
# Usage: _calculate_wilson_ci <passed> <total> <confidence>
_calculate_wilson_ci() {
    local passed="$1"
    local total="$2"
    local confidence="${3:-95}"
    
    # Z-score for confidence level
    local z
    case "$confidence" in
        "90")
            z="1.645"
            ;;
        "95")
            z="1.96"
            ;;
        "99")
            z="2.576"
            ;;
        *)
            z="1.96"  # Default to 95%
            ;;
    esac
    
    # Calculate Wilson score interval using awk
    awk -v p="$passed" -v n="$total" -v z="$z" -v prec="$CALCULATE_METRICS_PRECISION" '
    BEGIN {
        if (n == 0) {
            print "0 0"
            exit 0
        }
        
        phat = p / n
        denominator = 1 + (z * z) / n
        center = (phat + (z * z) / (2 * n)) / denominator
        margin = (z * sqrt((phat * (1 - phat) + (z * z) / (4 * n)) / n)) / denominator
        
        lower = center - margin
        upper = center + margin
        
        # Clamp to [0, 1]
        if (lower < 0) lower = 0
        if (upper > 1) upper = 1
        
        printf "%.*f %.*f\n", prec, lower, prec, upper
    }'
}

# Function to display metrics in structured format
_display_metrics() {
    local passed_count="$1"
    local failed_count="$2"
    local total_count="$3"
    local pass_rate="$4"
    local fail_rate="$5"
    local pass_percentage="$6"
    local fail_percentage="$7"
    local ci_lower="$8"
    local ci_upper="$9"
    local confidence="${10:-95}"
    
    echo "=========================================="
    echo "Pass/Fail Metrics"
    echo "=========================================="
    echo ""
    
    # Basic counts
    _format_output "passed_count" "$passed_count"
    _format_output "failed_count" "$failed_count"
    _format_output "total_count" "$total_count"
    echo ""
    
    # Rates
    _format_output "pass_rate" "$pass_rate"
    _format_output "fail_rate" "$fail_rate"
    echo ""
    
    # Percentages
    _format_output "pass_percentage" "$pass_percentage"
    _format_output "fail_percentage" "$fail_percentage"
    echo ""
    
    # Confidence interval if available
    if [ -n "$ci_lower" ] && [ -n "$ci_upper" ]; then
        _format_output "confidence_interval" "$ci_lower - $ci_upper" "9${confidence}% CI"
    fi
    
    echo ""
}

# Main function: Calculate pass/fail metrics from counts
# Args: passed_count, failed_count, [total_count], [precision], [verbose]
# Returns: 0 for success, 1 for error
calculate_pass_fail_metrics() {
    local passed_count="$1"
    local failed_count="$2"
    local total_count="${3:-}"
    local precision="${4:-$CALCULATE_METRICS_PRECISION}"
    local verbose="${5:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        CALCULATE_METRICS_VERBOSE="$verbose"
    fi
    
    _calculate_log "INFO" "Calculating pass/fail metrics"
    
    # Validate passed_count
    if ! _is_non_negative_integer "$passed_count"; then
        _calculate_log "ERROR" "passed_count must be a non-negative integer: '$passed_count'"
        echo "ERROR: passed_count must be a non-negative integer" >&2
        return 1
    fi
    
    # Validate failed_count
    if ! _is_non_negative_integer "$failed_count"; then
        _calculate_log "ERROR" "failed_count must be a non-negative integer: '$failed_count'"
        echo "ERROR: failed_count must be a non-negative integer" >&2
        return 1
    fi
    
    # Validate precision
    if ! _is_numeric "$precision"; then
        _calculate_log "ERROR" "precision must be a non-negative number: '$precision'"
        echo "ERROR: precision must be a non-negative number" >&2
        return 1
    fi
    
    # Calculate total if not provided
    if [ -z "$total_count" ]; then
        total_count=$((passed_count + failed_count))
        _calculate_log "DEBUG" "Total count calculated: $total_count"
    else
        # Validate total_count
        if ! _is_non_negative_integer "$total_count"; then
            _calculate_log "ERROR" "total_count must be a non-negative integer: '$total_count'"
            echo "ERROR: total_count must be a non-negative integer" >&2
            return 1
        fi
        
        # Validate that total >= passed + failed
        local calculated_total=$((passed_count + failed_count))
        if [ "$total_count" -lt "$calculated_total" ]; then
            _calculate_log "ERROR" "total_count ($total_count) cannot be less than passed + failed ($calculated_total)"
            echo "ERROR: total_count cannot be less than passed + failed" >&2
            return 1
        fi
    fi
    
    # Handle edge case: zero tests
    local pass_rate="0"
    local fail_rate="0"
    local pass_percentage="0"
    local fail_percentage="0"
    
    if [ "$total_count" -eq 0 ]; then
        _calculate_log "WARN" "Zero tests - cannot calculate rates"
        echo "WARN: Zero tests - rates are 0" >&2
        pass_rate="0"
        fail_rate="0"
        pass_percentage="0"
        fail_percentage="0"
    else
        # Calculate pass rate
        pass_rate=$(_divide "$passed_count" "$total_count" "$precision")
        
        # Calculate fail rate
        fail_rate=$(_divide "$failed_count" "$total_count" "$precision")
        
        # Calculate percentages
        pass_percentage=$(_rate_to_percentage "$pass_rate" "2")
        fail_percentage=$(_rate_to_percentage "$fail_rate" "2")
        
        _calculate_log "DEBUG" "Calculated rates: pass=$pass_rate, fail=$fail_rate"
    fi
    
    # Output metrics
    _display_metrics "$passed_count" "$failed_count" "$total_count" \
                     "$pass_rate" "$fail_rate" "$pass_percentage" "$fail_percentage"
    
    # Output raw metrics in parseable format (stdout)
    echo ""
    echo "# Raw metrics output"
    echo "passed_count=$passed_count"
    echo "failed_count=$failed_count"
    echo "total_count=$total_count"
    echo "pass_rate=$pass_rate"
    echo "fail_rate=$fail_rate"
    echo "pass_percentage=$pass_percentage%"
    echo "fail_percentage=$fail_percentage%"
    
    return 0
}

# Function to calculate metrics from detailed results string
# Results format: "passed:N,failed:M" or "passed:N failed:M" or newline-separated
# Usage: calculate_pass_fail_from_results <results_string>
calculate_pass_fail_from_results() {
    local results_string="$1"
    local precision="${2:-$CALCULATE_METRICS_PRECISION}"
    local verbose="${3:-}"
    
    if [ -n "$verbose" ]; then
        CALCULATE_METRICS_VERBOSE="$verbose"
    fi
    
    _calculate_log "INFO" "Calculating metrics from results string"
    
    # Parse the results string
    local passed_count=0
    local failed_count=0
    
    # Remove whitespace and handle different formats
    results_string=$(echo "$results_string" | tr -d '[:space:]')
    
    # Parse comma-separated format: "passed:N,failed:M"
    if [[ "$results_string" =~ ^passed:([0-9]+),failed:([0-9]+)$ ]]; then
        passed_count="${BASH_REMATCH[1]}"
        failed_count="${BASH_REMATCH[2]}"
    
    # Parse space-separated format: "passed:N failed:M"
    elif [[ "$results_string" =~ passed:([0-9]+)[[:space:]]+failed:([0-9]+) ]]; then
        passed_count="${BASH_REMATCH[1]}"
        failed_count="${BASH_REMATCH[2]}"
    
    # Parse newline-separated format
    elif [[ "$results_string" =~ passed:([0-9]+) ]] && [[ "$results_string" =~ failed:([0-9]+) ]]; then
        passed_count="${BASH_REMATCH[1]}"
        failed_count="${BASH_REMATCH[2]}"
    
    else
        _calculate_log "ERROR" "Invalid results format: '$results_string'"
        echo "ERROR: Invalid results format: '$results_string'" >&2
        return 1
    fi
    
    _calculate_log "DEBUG" "Parsed results: passed=$passed_count, failed=$failed_count"
    
    # Call main calculation function
    calculate_pass_fail_metrics "$passed_count" "$failed_count" "" "$precision" "$verbose"
}

# Function to calculate confidence interval for pass rate
# Usage: calculate_confidence_interval <passed> <failed> [confidence_level]
calculate_confidence_interval() {
    local passed_count="$1"
    local failed_count="$2"
    local confidence="${3:-$CALCULATE_METRICS_DEFAULT_CONFIDENCE}"
    local precision="${4:-$CALCULATE_METRICS_PRECISION}"
    local verbose="${5:-}"
    
    if [ -n "$verbose" ]; then
        CALCULATE_METRICS_VERBOSE="$verbose"
    fi
    
    _calculate_log "INFO" "Calculating confidence interval"
    
    # Validate inputs
    if ! _is_non_negative_integer "$passed_count"; then
        _calculate_log "ERROR" "passed_count must be a non-negative integer"
        return 1
    fi
    
    if ! _is_non_negative_integer "$failed_count"; then
        _calculate_log "ERROR" "failed_count must be a non-negative integer"
        return 1
    fi
    
    if ! _is_numeric "$confidence"; then
        _calculate_log "ERROR" "confidence must be a number"
        return 1
    fi
    
    local total_count=$((passed_count + failed_count))
    
    # Handle edge case: zero tests
    if [ "$total_count" -eq 0 ]; then
        _calculate_log "WARN" "Cannot calculate CI with zero tests"
        echo "WARN: Cannot calculate CI with zero tests" >&2
        return 1
    fi
    
    # Calculate Wilson score interval
    local ci_result=$(_calculate_wilson_ci "$passed_count" "$total_count" "$confidence")
    local ci_lower=$(echo "$ci_result" | cut -d' ' -f1)
    local ci_upper=$(echo "$ci_result" | cut -d' ' -f2)
    
    # Calculate pass rate for display
    local pass_rate=$(_divide "$passed_count" "$total_count" "$precision")
    
    echo "=========================================="
    echo "Confidence Interval"
    echo "=========================================="
    echo ""
    echo "Total tests:     $total_count"
    echo "Passed:          $passed_count"
    echo "Pass rate:       $pass_rate ($(echo $pass_rate | awk '{printf "%.2f", $1 * 100}')%)"
    echo ""
    echo "Confidence level: ${confidence}%"
    echo "Wilson score CI:  ${ci_lower} - ${ci_upper}"
    echo ""
    
    return 0
}

# Function to get weighted pass/fail metrics
# Usage: calculate_weighted_metrics <weights_string>
calculate_weighted_metrics() {
    local weights_string="$1"
    local verbose="${2:-}"
    
    if [ -n "$verbose" ]; then
        CALCULATE_METRICS_VERBOSE="$verbose"
    fi
    
    _calculate_log "INFO" "Calculating weighted metrics"
    
    # Parse weights string format: "name1:weight1,name2:weight2"
    local passed_weighted=0
    local failed_weighted=0
    local total_weight=0
    
    # Simple parser - assumes format: "passed:weight,failed:weight"
    if [[ "$weights_string" =~ ^passed:([0-9.]+),failed:([0-9.]+)$ ]]; then
        local passed_weight="${BASH_REMATCH[1]}"
        local failed_weight="${BASH_REMATCH[2]}"
        
        passed_weighted=$(awk -v w="$passed_weight" 'BEGIN { printf "%.4f", w }')
        failed_weighted=$(awk -v w="$failed_weight" 'BEGIN { printf "%.4f", w }')
        total_weight=$(awk -v pw="$passed_weighted" -v fw="$failed_weighted" \
                           'BEGIN { printf "%.4f", pw + fw }')
        
        # Check if total_weight is zero using awk comparison
        local is_zero
        is_zero=$(awk -v t="$total_weight" 'BEGIN { print (t == 0) ? 1 : 0 }')
        if [ "$is_zero" -eq 1 ]; then
            _calculate_log "WARN" "Total weighted count is zero"
        fi
    else
        _calculate_log "ERROR" "Invalid weights format: '$weights_string'"
        return 1
    fi
    
    # Calculate weighted rates
    local pass_rate="0"
    local fail_rate="0"
    
    local is_positive
    is_positive=$(awk -v t="$total_weight" 'BEGIN { print (t > 0) ? 1 : 0 }')
    if [ "$is_positive" -eq 1 ]; then
        pass_rate=$(awk -v pw="$passed_weighted" -v t="$total_weight" \
                        'BEGIN { printf "%.4f", pw / t }')
        fail_rate=$(awk -v fw="$failed_weighted" -v t="$total_weight" \
                        'BEGIN { printf "%.4f", fw / t }')
    fi
    
    echo "=========================================="
    echo "Weighted Metrics"
    echo "=========================================="
    echo ""
    echo "Weighted passed: $passed_weighted"
    echo "Weighted failed: $failed_weighted"
    echo "Total weight:    $total_weight"
    echo ""
    echo "Weighted pass rate: $pass_rate"
    echo "Weighted fail rate: $fail_rate"
    echo ""
    
    return 0
}

# Function to export all metrics as JSON
# Usage: export_metrics_json <passed> <failed> [precision]
export_metrics_json() {
    local passed_count="$1"
    local failed_count="$2"
    local precision="${3:-4}"
    local verbose="${4:-}"
    
    if [ -n "$verbose" ]; then
        CALCULATE_METRICS_VERBOSE="$verbose"
    fi
    
    local total_count=$((passed_count + failed_count))
    local pass_rate="0"
    local fail_rate="0"
    local pass_percentage="0"
    local fail_percentage="0"
    
    if [ "$total_count" -gt 0 ]; then
        pass_rate=$(awk -v p="$passed_count" -v t="$total_count" -v prec="$precision" \
                        'BEGIN { printf "%.*f", prec, p / t }')
        fail_rate=$(awk -v f="$failed_count" -v t="$total_count" -v prec="$precision" \
                        'BEGIN { printf "%.*f", prec, f / t }')
        pass_percentage=$(awk -v r="$pass_rate" 'BEGIN { printf "%.2f", r * 100 }')
        fail_percentage=$(awk -v r="$fail_rate" 'BEGIN { printf "%.2f", r * 100 }')
    fi
    
    cat <<EOF
{
  "passed_count": $passed_count,
  "failed_count": $failed_count,
  "total_count": $total_count,
  "pass_rate": $pass_rate,
  "fail_rate": $fail_rate,
  "pass_percentage": $pass_percentage,
  "fail_percentage": $fail_percentage
}
EOF
}

# Export functions for use when sourcing this script
export -f _calculate_log
export -f _is_non_negative_integer
export -f _is_numeric
export -f _divide
export -f _rate_to_percentage
export -f _format_output
export -f _calculate_wilson_ci
export -f _display_metrics
export -f calculate_pass_fail_metrics
export -f calculate_pass_fail_from_results
export -f calculate_confidence_interval
export -f calculate_weighted_metrics
export -f export_metrics_json

# If this script is executed directly (not sourced), run tests
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing calculate_pass_fail_metrics function..."
    echo ""
    
    # Test case 1: Normal case with mixed results
    echo "Test 1: Normal case (15 passed, 3 failed)"
    calculate_pass_fail_metrics 15 3
    echo "Exit code: $?"
    echo ""
    
    # Test case 2: All passed
    echo "Test 2: All passed (10 passed, 0 failed)"
    calculate_pass_fail_metrics 10 0
    echo "Exit code: $?"
    echo ""
    
    # Test case 3: All failed
    echo "Test 3: All failed (0 passed, 10 failed)"
    calculate_pass_fail_metrics 0 10
    echo "Exit code: $?"
    echo ""
    
    # Test case 4: Zero tests
    echo "Test 4: Zero tests (0 passed, 0 failed)"
    calculate_pass_fail_metrics 0 0
    echo "Exit code: $?"
    echo ""
    
    # Test case 5: Custom total count
    echo "Test 5: Custom total count (5 passed, 2 failed, total=10)"
    calculate_pass_fail_metrics 5 2 10
    echo "Exit code: $?"
    echo ""
    
    # Test case 6: High precision
    echo "Test 6: High precision (7 passed, 3 failed, precision=8)"
    calculate_pass_fail_metrics 7 3 "" 8
    echo "Exit code: $?"
    echo ""
    
    # Test case 7: Large numbers
    echo "Test 7: Large numbers (999 passed, 1 failed)"
    calculate_pass_fail_metrics 999 1
    echo "Exit code: $?"
    echo ""
    
    # Test case 8: Error handling - negative passed
    echo "Test 8: Error handling - invalid passed count"
    calculate_pass_fail_metrics -5 3
    echo "Exit code: $?"
    echo ""
    
    # Test case 9: Error handling - non-numeric failed
    echo "Test 9: Error handling - non-numeric failed count"
    calculate_pass_fail_metrics 5 abc
    echo "Exit code: $?"
    echo ""
    
    # Test case 10: From results string
    echo "Test 10: From results string"
    calculate_pass_fail_from_results "passed:12,failed:4"
    echo "Exit code: $?"
    echo ""
    
    # Test case 11: Confidence interval
    echo "Test 11: Confidence interval (90 passed, 10 failed)"
    calculate_confidence_interval 90 10 95
    echo "Exit code: $?"
    echo ""
    
    # Test case 12: Weighted metrics
    echo "Test 12: Weighted metrics"
    calculate_weighted_metrics "passed:15.5,failed:4.5"
    echo "Exit code: $?"
    echo ""
    
    # Test case 13: JSON export
    echo "Test 13: JSON export"
    export_metrics_json 18 2
    echo "Exit code: $?"
    echo ""
    
    # Test case 14: Verbose output
    echo "Test 14: Verbose output"
    calculate_pass_fail_metrics 8 2 "" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test case 15: Edge case - very small pass rate
    echo "Test 15: Very small pass rate (1 passed, 99 failed)"
    calculate_pass_fail_metrics 1 99
    echo "Exit code: $?"
    echo ""
    
    # Test case 16: Edge case - custom confidence
    echo "Test 16: Confidence interval with 99% confidence"
    calculate_confidence_interval 80 20 99
    echo "Exit code: $?"
    echo ""
    
    echo "=========================================="
    echo "All tests completed."
    echo "=========================================="
fi