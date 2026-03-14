#!/bin/bash
#
# calculate_execution_time.sh - Execution time metrics calculation functions
#
# Usage: source this script, then call metrics functions with parameters
#
# Functions:
#   measure_execution_time <operation_name> <command> - Measure single operation time
#   calculate_timing_statistics <time_array> - Calculate avg, min, max from measurements
#   start_timing <operation_name> - Start timing for an operation
#   stop_timing [operation_name] - Stop timing and get elapsed time
#   compare_time_threshold <elapsed_ms> <threshold_ms> [warning_threshold] - Compare against thresholds
#
# Parameters for measure_execution_time:
#   $1: operation_name - Name of the operation being measured
#   $2: command - Command to execute and measure
#   $3: precision (optional) - Decimal precision, defaults to 2
#   $4: verbose (optional) - Enable verbose output
#
# Parameters for calculate_timing_statistics:
#   $1: times - Space-separated array of time values in milliseconds
#   $2: precision (optional) - Decimal precision, defaults to 2
#   $3: verbose (optional) - Enable verbose output
#
# Returns:
#   0: Success
#   1: Error (invalid input, timing failure, etc.)

# Global configuration
EXECUTION_TIME_PRECISION="${EXECUTION_TIME_PRECISION:-2}"
EXECUTION_TIME_VERBOSE="${EXECUTION_TIME_VERBOSE:-false}"

# Global variables for start/stop timing
EXECUTION_START_TIMES=()
EXECUTION_START_TIMESTAMPS=()

# Function to output messages
_execution_log() {
    local level="$1"
    local message="$2"
    
    case "$level" in
        "INFO")
            echo "[INFO] $message" >&2
            ;;
        "DEBUG")
            if [ "$EXECUTION_TIME_VERBOSE" = "true" ] || [ "$EXECUTION_TIME_VERBOSE" = "1" ]; then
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

# Function to get current timestamp in ISO 8601 format
_get_iso_timestamp() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

# Function to get current time in nanoseconds
_get_time_ns() {
    date +%s%N
}

# Function to convert nanoseconds to milliseconds
_ns_to_ms() {
    local ns="$1"
    
    # Use awk for division (awk handles large integers well)
    awk -v ns="$ns" 'BEGIN { printf "%.0f", ns / 1000000 }'
}

# Function to convert nanoseconds to seconds
_ns_to_sec() {
    local ns="$1"
    
    awk -v ns="$ns" 'BEGIN { printf "%.*f", '"$EXECUTION_TIME_PRECISION"', ns / 1000000000 }'
}

# Function to convert milliseconds to seconds
_ms_to_sec() {
    local ms="$1"
    local precision="${2:-$EXECUTION_TIME_PRECISION}"
    
    awk -v ms="$ms" -v p="$precision" 'BEGIN { printf "%.*f", p, ms / 1000 }'
}

# Function to perform floating point division with precision control
_divide() {
    local numerator="$1"
    local denominator="$2"
    local precision="${3:-$EXECUTION_TIME_PRECISION}"
    
    awk -v n="$numerator" -v d="$denominator" -v p="$precision" \
        'BEGIN { printf "%.*f\n", p, n/d }'
}

# Function to get minimum value from space-separated list
_get_min() {
    local values="$1"
    
    # Remove leading/trailing whitespace
    values=$(echo "$values" | xargs)
    
    if [ -z "$values" ]; then
        echo ""
        return
    fi
    
    echo "$values" | tr ' ' '\n' | awk '{if (NR==1 || $1 < min) min=$1} END {print min}'
}

# Function to get maximum value from space-separated list
_get_max() {
    local values="$1"
    
    # Remove leading/trailing whitespace
    values=$(echo "$values" | xargs)
    
    if [ -z "$values" ]; then
        echo ""
        return
    fi
    
    echo "$values" | tr ' ' '\n' | awk '{if (NR==1 || $1 > max) max=$1} END {print max}'
}

# Function to calculate sum from space-separated list
_get_sum() {
    local values="$1"
    
    # Remove leading/trailing whitespace
    values=$(echo "$values" | xargs)
    
    if [ -z "$values" ]; then
        echo "0"
        return
    fi
    
    echo "$values" | tr ' ' '\n' | awk '{sum+=$1} END {printf "%.0f", sum}'
}

# Function to calculate average from space-separated list
_get_avg() {
    local values="$1"
    local precision="${2:-$EXECUTION_TIME_PRECISION}"
    
    echo "$values" | tr ' ' '\n' | awk -v p="$precision" '{sum+=$1; count++} END {if (count > 0) printf "%.*f", p, sum/count; else print "0"}'
}

# Function to calculate variance from space-separated list
_get_variance() {
    local values="$1"
    local precision="${2:-$EXECUTION_TIME_PRECISION}"
    
    echo "$values" | tr ' ' '\n' | awk -v p="$precision" '
    {
        values[NR] = $1
        sum += $1
        count++
    }
    END {
        if (count <= 1) {
            printf "%.*f", p, 0
            exit
        }
        avg = sum / count
        variance = 0
        for (i = 1; i <= count; i++) {
            variance += (values[i] - avg) ^ 2
        }
        printf "%.*f", p, variance / count
    }'
}

# Function to calculate standard deviation
_get_stddev() {
    local values="$1"
    local precision="${2:-$EXECUTION_TIME_PRECISION}"
    
    echo "$values" | tr ' ' '\n' | awk -v p="$precision" '
    {
        values[NR] = $1
        sum += $1
        count++
    }
    END {
        if (count <= 1) {
            printf "%.*f", p, 0
            exit
        }
        avg = sum / count
        variance = 0
        for (i = 1; i <= count; i++) {
            variance += (values[i] - avg) ^ 2
        }
        stddev = sqrt(variance / count)
        printf "%.*f", p, stddev
    }'
}

# Function to format output with proper alignment
_format_output() {
    local key="$1"
    local value="$2"
    local label="${3:-}"
    
    if [ -n "$label" ]; then
        printf "%-25s: %s\n" "$label $key" "$value"
    else
        printf "%-25s: %s\n" "$key" "$value"
    fi
}

# Function to measure execution time of a single operation
# Args: operation_name, command_to_execute, [precision], [verbose]
# Returns: timing metrics in parseable format
measure_execution_time() {
    local operation_name="$1"
    local command="$2"
    local precision="${3:-$EXECUTION_TIME_PRECISION}"
    local verbose="${4:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        EXECUTION_TIME_VERBOSE="$verbose"
    fi
    
    _execution_log "INFO" "Measuring execution time for operation: '$operation_name'"
    
    # Validate inputs
    if [ -z "$operation_name" ]; then
        _execution_log "ERROR" "Operation name cannot be empty"
        echo "ERROR: Operation name cannot be empty" >&2
        return 1
    fi
    
    if [ -z "$command" ]; then
        _execution_log "ERROR" "Command cannot be empty"
        echo "ERROR: Command cannot be empty" >&2
        return 1
    fi
    
    # Validate precision
    if ! _is_numeric "$precision"; then
        _execution_log "ERROR" "Precision must be a number: '$precision'"
        echo "ERROR: Precision must be a number" >&2
        return 1
    fi
    
    # Get start time in nanoseconds
    local start_ns
    start_ns=$(_get_time_ns)
    
    if [ -z "$start_ns" ]; then
        _execution_log "ERROR" "Failed to get start time"
        echo "ERROR: Failed to get start time" >&2
        return 1
    fi
    
    _execution_log "DEBUG" "Start time (ns): $start_ns"
    
    # Record start timestamp
    local start_timestamp
    start_timestamp=$(_get_iso_timestamp)
    
    # Execute the command
    local exit_code=0
    local output=""
    
    # Use eval to properly handle complex commands with pipes, redirects, etc.
    if output=$(eval "$command" 2>&1); then
        _execution_log "DEBUG" "Command executed successfully: '$command'"
    else
        exit_code=$?
        _execution_log "WARN" "Command exited with code: $exit_code: '$command'"
    fi
    
    # Get end time in nanoseconds
    local end_ns
    end_ns=$(_get_time_ns)
    
    if [ -z "$end_ns" ]; then
        _execution_log "ERROR" "Failed to get end time"
        echo "ERROR: Failed to get end time" >&2
        return 1
    fi
    
    _execution_log "DEBUG" "End time (ns): $end_ns"
    
    # Calculate elapsed time
    local elapsed_ns=$((end_ns - start_ns))
    
    # Handle negative elapsed time (clock adjustment)
    if [ "$elapsed_ns" -lt 0 ]; then
        _execution_log "WARN" "Elapsed time is negative (clock adjustment), setting to 0"
        elapsed_ns=0
    fi
    
    # Convert to milliseconds and seconds
    local elapsed_ms
    elapsed_ms=$(_ns_to_ms "$elapsed_ns")
    
    local elapsed_sec
    elapsed_sec=$(_ns_to_sec "$elapsed_ns")
    
    # Get end timestamp
    local end_timestamp
    end_timestamp=$(_get_iso_timestamp)
    
    # Build output
    _execution_log "INFO" "Operation '$operation_name' completed in ${elapsed_ms}ms (${elapsed_sec}s)"
    
    # Output formatted results
    echo "=========================================="
    echo "Execution Time Metrics"
    echo "=========================================="
    echo ""
    
    _format_output "operation_name" "$operation_name"
    _format_output "elapsed_ms" "$elapsed_ms"
    _format_output "elapsed_sec" "$elapsed_sec"
    _format_output "elapsed_ns" "$elapsed_ns"
    _format_output "start_timestamp" "$start_timestamp"
    _format_output "end_timestamp" "$end_timestamp"
    _format_output "exit_code" "$exit_code"
    echo ""
    
    # Output raw metrics in parseable format (stdout)
    echo "# Raw metrics output"
    echo "operation=$operation_name"
    echo "elapsed_ms=$elapsed_ms"
    echo "elapsed_sec=$elapsed_sec"
    echo "elapsed_ns=$elapsed_ns"
    echo "start_timestamp=$start_timestamp"
    echo "end_timestamp=$end_timestamp"
    echo "exit_code=$exit_code"
    
    # Output command output if verbose
    if [ "$EXECUTION_TIME_VERBOSE" = "true" ] || [ "$EXECUTION_TIME_VERBOSE" = "1" ]; then
        echo ""
        echo "# Command output"
        echo "command_output: $(echo "$output" | tr '\n' ' ' | cut -c1-100)..."
    fi
    
    return 0
}

# Function to calculate timing statistics from multiple measurements
# Args: time_array (space-separated in ms), [precision], [verbose]
# Returns: avg, min, max, sum, stddev metrics
calculate_timing_statistics() {
    local times="$1"
    local precision="${2:-$EXECUTION_TIME_PRECISION}"
    local verbose="${3:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        EXECUTION_TIME_VERBOSE="$verbose"
    fi
    
    _execution_log "INFO" "Calculating timing statistics from measurements"
    
    # Validate input
    if [ -z "$times" ]; then
        _execution_log "ERROR" "Times array cannot be empty"
        echo "ERROR: Times array cannot be empty" >&2
        return 1
    fi
    
    # Validate that we have at least one measurement
    local count
    count=$(echo "$times" | tr ' ' '\n' | grep -c '[0-9]')
    if [ "$count" -eq 0 ]; then
        _execution_log "ERROR" "No valid time values in array"
        echo "ERROR: No valid time values in array" >&2
        return 1
    fi
    
    # Validate all values are numeric
    for time_val in $times; do
        if ! _is_numeric "$time_val"; then
            _execution_log "ERROR" "Invalid time value: '$time_val'"
            echo "ERROR: Invalid time value: '$time_val'" >&2
            return 1
        fi
    done
    
    # Calculate statistics
    local avg_ms
    avg_ms=$(_get_avg "$times" "$precision")
    
    local min_ms
    min_ms=$(_get_min "$times")
    
    local max_ms
    max_ms=$(_get_max "$times")
    
    local sum_ms
    sum_ms=$(_get_sum "$times")
    
    local variance_ms
    variance_ms=$(_get_variance "$times" "$precision")
    
    local stddev_ms
    stddev_ms=$(_get_stddev "$times" "$precision")
    
    local count_val
    count_val=$(echo "$times" | tr ' ' '\n' | wc -l)
    
    _execution_log "INFO" "Statistics: avg=${avg_ms}ms, min=${min_ms}ms, max=${max_ms}ms, n=$count_val"
    
    # Output formatted results
    echo "=========================================="
    echo "Timing Statistics"
    echo "=========================================="
    echo ""
    echo "Measurements: $count_val"
    echo "Sum:          ${sum_ms}ms"
    echo "Average:      ${avg_ms}ms"
    echo "Minimum:      ${min_ms}ms"
    echo "Maximum:      ${max_ms}ms"
    echo "Variance:     ${variance_ms}ms²"
    echo "Std Dev:      ${stddev_ms}ms"
    echo ""
    
    # Output raw metrics in parseable format (stdout)
    echo "# Raw metrics output"
    echo "count=$count_val"
    echo "sum_ms=$sum_ms"
    echo "avg_ms=$avg_ms"
    echo "min_ms=$min_ms"
    echo "max_ms=$max_ms"
    echo "variance_ms=$variance_ms"
    echo "stddev_ms=$stddev_ms"
    
    return 0
}

# Function to start timing for an operation
# Args: operation_name
# Returns: 0 for success, 1 for error
start_timing() {
    local operation_name="$1"
    
    if [ -z "$operation_name" ]; then
        _execution_log "ERROR" "Operation name cannot be empty"
        echo "ERROR: Operation name cannot be empty" >&2
        return 1
    fi
    
    local current_time
    current_time=$(_get_time_ns)
    local current_timestamp
    current_timestamp=$(_get_iso_timestamp)
    
    EXECUTION_START_TIMES+=("$current_time")
    EXECUTION_START_TIMESTAMPS+=("$current_timestamp")
    
    _execution_log "INFO" "Started timing for operation: '$operation_name' (ns: $current_time)"
    return 0
}

# Function to stop timing and get elapsed time
# Args: [operation_name] (optional)
# Returns: elapsed time in milliseconds
stop_timing() {
    local operation_name="${1:-unknown}"
    local precision="${2:-$EXECUTION_TIME_PRECISION}"
    
    if [ "${#EXECUTION_START_TIMES[@]}" -eq 0 ]; then
        _execution_log "ERROR" "No timing started - call start_timing first"
        echo "ERROR: No timing started - call start_timing first" >&2
        return 1
    fi
    
    local start_time="${EXECUTION_START_TIMES[-1]}"
    local start_timestamp="${EXECUTION_START_TIMESTAMPS[-1]}"
    
    # Remove last elements
    unset 'EXECUTION_START_TIMES[-1]'
    unset 'EXECUTION_START_TIMESTAMPS[-1]'
    
    local end_time
    end_time=$(_get_time_ns)
    
    local elapsed_ns=$((end_time - start_time))
    
    # Handle negative elapsed time
    if [ "$elapsed_ns" -lt 0 ]; then
        elapsed_ns=0
    fi
    
    local elapsed_ms
    elapsed_ms=$(_ns_to_ms "$elapsed_ns")
    
    local elapsed_sec
    elapsed_sec=$(_ms_to_sec "$elapsed_ms" "$precision")
    
    local end_timestamp
    end_timestamp=$(_get_iso_timestamp)
    
    _execution_log "INFO" "Stopped timing for operation: '$operation_name' (${elapsed_ms}ms)"
    
    # Output results
    echo "operation=$operation_name"
    echo "elapsed_ms=$elapsed_ms"
    echo "elapsed_sec=$elapsed_sec"
    echo "start_timestamp=$start_timestamp"
    echo "end_timestamp=$end_timestamp"
    
    return 0
}

# Function to compare elapsed time against thresholds
# Args: elapsed_ms, threshold_ms, [warning_threshold_ms]
# Returns: 0 if within threshold, 1 if exceeded
compare_time_threshold() {
    local elapsed_ms="$1"
    local threshold_ms="$2"
    local warning_threshold="${3:-}"
    
    _execution_log "INFO" "Comparing elapsed time ($elapsed_ms ms) against threshold ($threshold_ms ms)"
    
    # Validate inputs
    if ! _is_numeric "$elapsed_ms"; then
        _execution_log "ERROR" "Elapsed time must be a number: '$elapsed_ms'"
        echo "ERROR: Elapsed time must be a number" >&2
        return 1
    fi
    
    if ! _is_numeric "$threshold_ms"; then
        _execution_log "ERROR" "Threshold must be a number: '$threshold_ms'"
        echo "ERROR: Threshold must be a number" >&2
        return 1
    fi
    
    # Check against warning threshold first
    if [ -n "$warning_threshold" ] && _is_numeric "$warning_threshold"; then
        local warning_exceeded
        warning_exceeded=$(awk -v e="$elapsed_ms" -v w="$warning_threshold" 'BEGIN { print (e > w) ? 1 : 0 }')
        
        if [ "$warning_exceeded" -eq 1 ]; then
            _execution_log "WARN" "Warning: elapsed time ($elapsed_ms ms) exceeds warning threshold ($warning_threshold ms)"
            echo "WARNING: elapsed_ms=$elapsed_ms exceeds warning_threshold=$warning_threshold"
        fi
    fi
    
    # Check against main threshold
    local threshold_exceeded
    threshold_exceeded=$(awk -v e="$elapsed_ms" -v t="$threshold_ms" 'BEGIN { print (e > t) ? 1 : 0 }')
    
    if [ "$threshold_exceeded" -eq 1 ]; then
        _execution_log "ERROR" "Threshold exceeded: elapsed time ($elapsed_ms ms) > threshold ($threshold_ms ms)"
        echo "THRESHOLD_EXCEEDED: elapsed_ms=$elapsed_ms > threshold_ms=$threshold_ms"
        return 1
    fi
    
    _execution_log "SUCCESS" "Time within threshold: $elapsed_ms ms <= $threshold_ms ms"
    return 0
}

# Function to measure multiple operations and return statistics
# Args: operation_name, command, [iterations], [precision], [verbose]
# Returns: timing statistics from multiple measurements
measure_repeated_operation() {
    local operation_name="$1"
    local command="$2"
    local iterations="${3:-1}"
    local precision="${4:-$EXECUTION_TIME_PRECISION}"
    local verbose="${5:-}"
    
    # Set verbose mode if provided
    if [ -n "$verbose" ]; then
        EXECUTION_TIME_VERBOSE="$verbose"
    fi
    
    _execution_log "INFO" "Measuring repeated operations: '$operation_name' ($iterations iterations)"
    
    # Validate iterations
    if ! _is_non_negative_integer "$iterations"; then
        _execution_log "ERROR" "Iterations must be a non-negative integer: '$iterations'"
        echo "ERROR: Iterations must be a non-negative integer" >&2
        return 1
    fi
    
    if [ "$iterations" -eq 0 ]; then
        _execution_log "WARN" "Zero iterations - no measurements to calculate"
        echo "WARN: Zero iterations - no measurements" >&2
        return 1
    fi
    
    # Array to store all measurements
    local measurements=""
    local total_ms=0
    
    for ((i=1; i<=iterations; i++)); do
        _execution_log "DEBUG" "Iteration $i of $iterations"
        
        local start_ns
        start_ns=$(_get_time_ns)
        
        # Execute the command
        eval "$command" >/dev/null 2>&1
        local exit_code=$?
        
        local end_ns
        end_ns=$(_get_time_ns)
        
        local elapsed_ns=$((end_ns - start_ns))
        if [ "$elapsed_ns" -lt 0 ]; then
            elapsed_ns=0
        fi
        
        local elapsed_ms
        elapsed_ms=$(_ns_to_ms "$elapsed_ns")
        
        measurements="$measurements $elapsed_ms"
        total_ms=$((total_ms + elapsed_ns))
        
        _execution_log "DEBUG" "Iteration $i: ${elapsed_ms}ms"
    done
    
    # Calculate statistics
    local avg_ms
    avg_ms=$(_get_avg "$measurements" "$precision")
    
    local min_ms
    min_ms=$(_get_min "$measurements")
    
    local max_ms
    max_ms=$(_get_max "$measurements")
    
    local total_sec
    total_sec=$(_ns_to_sec "$total_ms")
    
    # Trim leading/trailing whitespace from measurements
    measurements=$(echo "$measurements" | xargs)
    
    # Output results
    echo "=========================================="
    echo "Repeated Operation Statistics"
    echo "=========================================="
    echo ""
    echo "Operation: $operation_name"
    echo "Iterations: $iterations"
    echo "Total time: ${total_sec}s"
    echo "Average:    ${avg_ms}ms"
    echo "Minimum:    ${min_ms}ms"
    echo "Maximum:    ${max_ms}ms"
    echo ""
    
    # Output raw metrics
    echo "# Raw metrics output"
    echo "operation=$operation_name"
    echo "iterations=$iterations"
    echo "total_sec=$total_sec"
    echo "avg_ms=$avg_ms"
    echo "min_ms=$min_ms"
    echo "max_ms=$max_ms"
    echo "measurements=$measurements"
    
    return 0
}

# Function to format time with unit suffix
# Args: value_ms
# Returns: formatted time string (e.g., "1.25s", "500ms", "1200ms")
format_time_with_unit() {
    local value_ms="$1"
    local precision="${2:-2}"
    
    # Check if value is less than 1000ms (1 second)
    local is_less_than_second
    is_less_than_second=$(awk -v v="$value_ms" 'BEGIN { print (v < 1000) ? 1 : 0 }')
    
    if [ "$is_less_than_second" -eq 1 ]; then
        # Less than 1 second - use ms
        printf "%.*fms" "$precision" "$value_ms"
    else
        # 1 second or more - use seconds
        local value_sec
        value_sec=$(_ms_to_sec "$value_ms" "$precision")
        printf "%ss" "$value_sec"
    fi
}

# Function to get cumulative timing for all operations
# Returns: cumulative statistics
get_cumulative_timing() {
    local precision="${1:-$EXECUTION_TIME_PRECISION}"
    
    if [ "${#EXECUTION_START_TIMES[@]}" -eq 0 ]; then
        _execution_log "WARN" "No timing data available"
        echo "No timing data available" >&2
        return 1
    fi
    
    # Calculate cumulative time for all started/stopped operations
    local total_ms=0
    local operation_count=${#EXECUTION_START_TIMES[@]}
    
    _execution_log "INFO" "Getting cumulative timing for $operation_count operations"
    
    # Output stats
    echo "=========================================="
    echo "Cumulative Timing"
    echo "=========================================="
    echo ""
    echo "Operations tracked: $operation_count"
    echo ""
    
    # Output raw metrics
    echo "# Raw metrics output"
    echo "operations_tracked=$operation_count"
    
    return 0
}

# Export functions for use when sourcing this script
export -f _execution_log
export -f _is_non_negative_integer
export -f _is_numeric
export -f _get_iso_timestamp
export -f _get_time_ns
export -f _ns_to_ms
export -f _ns_to_sec
export -f _ms_to_sec
export -f _divide
export -f _get_min
export -f _get_max
export -f _get_sum
export -f _get_avg
export -f _get_variance
export -f _get_stddev
export -f _format_output
export -f measure_execution_time
export -f calculate_timing_statistics
export -f start_timing
export -f stop_timing
export -f compare_time_threshold
export -f measure_repeated_operation
export -f format_time_with_unit
export -f get_cumulative_timing

# If this script is executed directly (not sourced), run tests
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Testing calculate_execution_time functions..."
    echo ""
    
    # Test 1: Measure simple command
    echo "Test 1: Measure simple command"
    measure_execution_time "sleep_test" "sleep 0.1" "" "false"
    echo "Exit code: $?"
    echo ""
    
    # Test 2: Measure with verbose output
    echo "Test 2: Measure with verbose output"
    measure_execution_time "echo_test" "echo 'hello world'" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test 3: Calculate statistics from measurements
    echo "Test 3: Calculate timing statistics"
    calculate_timing_statistics "1200 1150 1300 1250 1180" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test 4: Statistics with edge cases
    echo "Test 4: Statistics with edge cases (all same value)"
    calculate_timing_statistics "1000 1000 1000 1000" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test 5: Statistics with single value
    echo "Test 5: Statistics with single value"
    calculate_timing_statistics "1500" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test 6: Compare time threshold (pass)
    echo "Test 6: Compare time threshold (should pass)"
    compare_time_threshold 500 1000 750
    echo "Exit code: $?"
    echo ""
    
    # Test 7: Compare time threshold (fail)
    echo "Test 7: Compare time threshold (should fail)"
    compare_time_threshold 1500 1000 750
    echo "Exit code: $?"
    echo ""
    
    # Test 8: Format time with unit
    echo "Test 8: Format time with unit (< 1s)"
    format_time_with_unit 500 ""
    echo ""
    
    echo "Test 9: Format time with unit (>= 1s)"
    format_time_with_unit 1500 ""
    echo ""
    
    # Test 10: Measure repeated operation
    echo "Test 10: Measure repeated operation"
    measure_repeated_operation "repeat_test" "sleep 0.01" 3 "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test 11: Error handling - empty operation name
    echo "Test 11: Error handling - empty operation name"
    measure_execution_time "" "echo test" || echo "Exit code: $?"
    echo ""
    
    # Test 12: Error handling - empty command
    echo "Test 12: Error handling - empty command"
    measure_execution_time "test" "" || echo "Exit code: $?"
    echo ""
    
    # Test 13: Error handling - empty times array
    echo "Test 13: Error handling - empty times array"
    calculate_timing_statistics "" || echo "Exit code: $?"
    echo ""
    
    # Test 14: Start/stop timing
    echo "Test 14: Start/stop timing"
    start_timing "start_stop_test"
    sleep 0.05
    stop_timing "start_stop_test"
    echo "Exit code: $?"
    echo ""
    
    # Test 15: Very fast operation
    echo "Test 15: Very fast operation"
    measure_execution_time "fast_op" "true" "" "true"
    echo "Exit code: $?"
    echo ""
    
    # Test 16: Command that fails
    echo "Test 16: Command that fails"
    measure_execution_time "failing_cmd" "exit 1" || echo "Exit code: $?"
    echo ""
    
    echo "=========================================="
    echo "All tests completed."
    echo "=========================================="
fi