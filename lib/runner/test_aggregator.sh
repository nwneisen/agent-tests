#!/bin/bash

# =============================================================================
# Test Result Aggregator
# =============================================================================
# Centralized test result collection and summary statistics calculation
# for the prompt tester framework.
# =============================================================================

# =============================================================================
# Aggregator State Management
# =============================================================================

# Initialize aggregator state
# Sets up global variables for tracking test results
_aggregator_init() {
    AGGREGATOR_TOTAL_TESTS=0
    AGGREGATOR_PASSED_TESTS=0
    AGGREGATOR_FAILED_TESTS=0
    AGGREGATOR_SKIPPED_TESTS=0
    AGGREGATOR_TOTAL_TIME_MS=0
    AGGREGATOR_RESULTS_FILE=""
    AGGREGATOR_VERBOSE=false
    AGGREGATOR_ENABLE=true  # Can be disabled for certain operations
}

# Check if aggregator is enabled
_aggregator_is_enabled() {
    [[ "$AGGREGATOR_ENABLE" == true ]]
}

# =============================================================================
# Test Result Collection
# =============================================================================

# Initialize results storage file
aggregator_init_storage() {
    local tmp_file
    tmp_file=$(mktemp)
    AGGREGATOR_RESULTS_FILE="$tmp_file"
    
    # Initialize JSON results array
    echo '[]' > "$tmp_file"
    
    _log_aggregator "Initialized results storage: $tmp_file"
}

# Add a single test result to the aggregator
# Args:
#   test_id - Unique identifier for the test
#   test_name - Display name of the test
#   status - Test status (passed, failed, skipped, error)
#   assertions_passed - Number of assertions that passed
#   assertions_failed - Number of assertions that failed
#   execution_time_ms - Execution time in milliseconds
#   error_message - Optional error message for failed tests
aggregator_add_result() {
    local test_id="$1"
    local test_name="$2"
    local status="$3"
    local assertions_passed="${4:-0}"
    local assertions_failed="${5:-0}"
    local execution_time_ms="${6:-0}"
    local error_message="${7:-}"
    
    if !_aggregator_is_enabled; then
        return 0
    fi
    
    # Update counters
    ((AGGREGATOR_TOTAL_TESTS++))
    
    case "$status" in
        passed)
            ((AGGREGATOR_PASSED_TESTS++))
            ;;
        failed)
            ((AGGREGATOR_FAILED_TESTS++))
            ;;
        skipped)
            ((AGGREGATOR_SKIPPED_TESTS++))
            ;;
    esac
    
    # Accumulate execution time
    AGGREGATOR_TOTAL_TIME_MS=$((AGGREGATOR_TOTAL_TIME_MS + execution_time_ms))
    
    # Add to results file if storage is initialized
    if [[ -n "$AGGREGATOR_RESULTS_FILE" ]]; then
        _aggregator_add_json_result \
            "$test_id" \
            "$test_name" \
            "$status" \
            "$assertions_passed" \
            "$assertions_failed" \
            "$execution_time_ms" \
            "$error_message"
    fi
    
    _log_aggregator "Added result: $test_id -> $status (${execution_time_ms}ms)"
}

# Add multiple test results (batch operation)
# Args:
#   results_json - JSON array of test result objects
aggregator_add_batch() {
    local results_json="$1"
    
    if !_aggregator_is_enabled; then
        return 0
    fi
    
    _log_aggregator "Batch add: processing ${#results_json} results"
    
    # Parse JSON array and add each result
    local num_results
    num_results=$(echo "$results_json" | jq 'length')
    
    for ((i=0; i<num_results; i++)); do
        local result
        result=$(echo "$results_json" | jq ".[$i]")
        
        local test_id test_name status
        test_id=$(echo "$result" | jq -r '.test_id // "unknown"')
        test_name=$(echo "$result" | jq -r '.test_name // "Untitled"')
        status=$(echo "$result" | jq -r '.status // "unknown"')
        
        local assertions_passed assertions_failed execution_time_ms error_message
        assertions_passed=$(echo "$result" | jq -r '.assertions_passed // 0')
        assertions_failed=$(echo "$result" | jq -r '.assertions_failed // 0')
        execution_time_ms=$(echo "$result" | jq -r '.execution_time_ms // 0')
        error_message=$(echo "$result" | jq -r '.error_message // ""')
        
        aggregator_add_result \
            "$test_id" \
            "$test_name" \
            "$status" \
            "$assertions_passed" \
            "$assertions_failed" \
            "$execution_time_ms" \
            "$error_message"
    done
}

# =============================================================================
# Summary Statistics Calculation
# =============================================================================

# Calculate pass rate percentage
# Returns: Pass rate as integer percentage (0-100)
aggregator_get_pass_rate() {
    if [[ $AGGREGATOR_TOTAL_TESTS -eq 0 ]]; then
        echo "0"
        return
    fi
    
    local rate=$((AGGREGATOR_PASSED_TESTS * 100 / AGGREGATOR_TOTAL_TESTS))
    echo "$rate"
}

# Calculate average execution time per test
# Returns: Average time in milliseconds (integer)
aggregator_get_avg_time_ms() {
    if [[ $AGGREGATOR_TOTAL_TESTS -eq 0 ]]; then
        echo "0"
        return
    fi
    
    local avg=$((AGGREGATOR_TOTAL_TIME_MS / AGGREGATOR_TOTAL_TESTS))
    echo "$avg"
}

# Get test statistics as JSON
aggregator_get_statistics_json() {
    local pass_rate avg_time
    pass_rate=$(aggregator_get_pass_rate)
    avg_time=$(aggregator_get_avg_time_ms)
    
    cat << EOF
{
  "total_tests": $AGGREGATOR_TOTAL_TESTS,
  "passed_tests": $AGGREGATOR_PASSED_TESTS,
  "failed_tests": $AGGREGATOR_FAILED_TESTS,
  "skipped_tests": $AGGREGATOR_SKIPPED_TESTS,
  "total_time_ms": $AGGREGATOR_TOTAL_TIME_MS,
  "pass_rate_percent": $pass_rate,
  "avg_time_ms": $avg_time
}
EOF
}

# Get test statistics as formatted text
aggregator_get_statistics_text() {
    local pass_rate avg_time
    pass_rate=$(aggregator_get_pass_rate)
    avg_time=$(aggregator_get_avg_time_ms)
    
    cat << EOF
=========================================
TEST SUITE STATISTICS
=========================================
Total tests:    $AGGREGATOR_TOTAL_TESTS
Passed:         $AGGREGATOR_PASSED_TESTS
Failed:         $AGGREGATOR_FAILED_TESTS
Skipped:        $AGGREGATOR_SKIPPED_TESTS
-----------------------------------------
Pass rate:      ${pass_rate}%
Total time:     ${AGGREGATOR_TOTAL_TIME_MS}ms
Avg time/test:  ${avg_time}ms
=========================================
EOF
}

# =============================================================================
# Results File Management
# =============================================================================

# Get the results file path
aggregator_get_results_file() {
    echo "$AGGREGATOR_RESULTS_FILE"
}

# Get all results as JSON
aggregator_get_results_json() {
    if [[ -n "$AGGREGATOR_RESULTS_FILE" ]] && [[ -f "$AGGREGATOR_RESULTS_FILE" ]]; then
        cat "$AGGREGATOR_RESULTS_FILE"
    else
        echo '[]'
    fi
}

# Save results to a file
# Args:
#   output_file - Path to output file
aggregator_save_results() {
    local output_file="$1"
    
    if [[ -n "$AGGREGATOR_RESULTS_FILE" ]] && [[ -f "$AGGREGATOR_RESULTS_FILE" ]]; then
        cp "$AGGREGATOR_RESULTS_FILE" "$output_file"
        _log_aggregator "Saved results to: $output_file"
    else
        _log_aggregator "No results to save"
        return 1
    fi
}

# =============================================================================
# Test State Management
# =============================================================================

# Disable aggregator (useful for dry-run or simulation modes)
aggregator_disable() {
    AGGREGATOR_ENABLE=false
    _log_aggregator "Aggregator disabled"
}

# Enable aggregator
aggregator_enable() {
    AGGREGATOR_ENABLE=true
    _log_aggregator "Aggregator enabled"
}

# Set verbose mode
aggregator_set_verbose() {
    AGGREGATOR_VERBOSE="$1"
}

# =============================================================================
# Report Generation Helpers
# =============================================================================

# Prepare data for report generation
# Returns: Combined statistics and results JSON
aggregator_prepare_report_data() {
    local stats_json results_json
    
    stats_json=$(aggregator_get_statistics_json)
    results_json=$(aggregator_get_results_json)
    
    cat << EOF
{
  "statistics": $stats_json,
  "results": $results_json
}
EOF
}

# =============================================================================
# Utility Functions
# =============================================================================

# Log aggregator messages (only in verbose mode)
_aggregator_log() {
    if [[ "${AGGREGATOR_VERBOSE:-false}" == "true" ]]; then
        echo "[AGGREGATOR] $*"
    fi
}

_log_aggregator() {
    _aggregator_log "$*"
}

# Add JSON result to results file
_aggregator_add_json_result() {
    local test_id="$1"
    local test_name="$2"
    local status="$3"
    local assertions_passed="$4"
    local assertions_failed="$5"
    local execution_time_ms="$6"
    local error_message="$7"
    
    if [[ -z "$AGGREGATOR_RESULTS_FILE" ]] || [[ ! -f "$AGGREGATOR_RESULTS_FILE" ]]; then
        return 1
    fi
    
    local json_entry
    json_entry=$(jq -n \
        --arg test_id "$test_id" \
        --arg test_name "$test_name" \
        --arg status "$status" \
        --argjson assertions_passed "$assertions_passed" \
        --argjson assertions_failed "$assertions_failed" \
        --argjson execution_time_ms "$execution_time_ms" \
        --arg error_message "$error_message" \
        '{
            test_id: $test_id,
            test_name: $test_name,
            status: $status,
            assertions_passed: $assertions_passed,
            assertions_failed: $assertions_failed,
            execution_time_ms: $execution_time_ms,
            error_message: $error_message
        }')
    
    # Append to results array
    local temp_file
    temp_file=$(mktemp)
    jq ". + [$json_entry]" "$AGGREGATOR_RESULTS_FILE" > "$temp_file"
    mv "$temp_file" "$AGGREGATOR_RESULTS_FILE"
}

# =============================================================================
# Export functions for use in other scripts
# =============================================================================

# Public API
export -f _aggregator_init
export -f _aggregator_is_enabled
export -f aggregator_init_storage
export -f aggregator_add_result
export -f aggregator_add_batch
export -f aggregator_get_pass_rate
export -f aggregator_get_avg_time_ms
export -f aggregator_get_statistics_json
export -f aggregator_get_statistics_text
export -f aggregator_get_results_file
export -f aggregator_get_results_json
export -f aggregator_save_results
export -f aggregator_disable
export -f aggregator_enable
export -f aggregator_set_verbose
export -f aggregator_prepare_report_data

# Export variables
export AGGREGATOR_TOTAL_TESTS
export AGGREGATOR_PASSED_TESTS
export AGGREGATOR_FAILED_TESTS
export AGGREGATOR_SKIPPED_TESTS
export AGGREGATOR_TOTAL_TIME_MS
export AGGREGATOR_RESULTS_FILE
export AGGREGATOR_VERBOSE
export AGGREGATOR_ENABLE