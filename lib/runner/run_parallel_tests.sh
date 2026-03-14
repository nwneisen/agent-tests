#!/bin/bash
#
# run_parallel_tests.sh - Parallel Test Execution for Bash-based Prompt Testing Framework
#
# This script runs multiple test cases in parallel for improved performance.
#
# Usage:
#   source this script, then call run_parallel_tests with parameters
#   OR
#   ./run_parallel_tests.sh [options] [test_case_files...]
#
# Features:
#   - Run multiple test cases concurrently using background jobs
#   - Configurable number of parallel jobs (default: 4)
#   - Support for test case files or directory scanning
#   - Track job PIDs and results in temporary files
#   - Collect results from all parallel executions
#   - Handle job failures gracefully without stopping other jobs
#   - Provide progress feedback and aggregated summary
#
# Exit Codes:
#   0 - All tests passed
#   1 - One or more tests failed
#   2 - Invalid arguments or configuration error
#   3 - No test cases provided

set -euo pipefail

# Script version
SCRIPT_VERSION="1.0.0"

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source the test case executor
readonly TEST_CASE_EXECUTOR="${SCRIPT_DIR}/execute_test_case.sh"

# Color codes for output
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Exit codes
ERR_SUCCESS=0
ERR_FAILURE=1
ERR_INVALID_ARGS=2
ERR_NO_TESTS=3

# Global variables
VERBOSE=false
CONCURRENCY=4
NUM_JOBS=0
FAILED_COUNT=0
PASSED_COUNT=0
TOTAL_START_TIME=0
TEMP_DIR=""
RESULTS_DIR=""
JOB_INDEX=0
TOTAL_COUNT=0
declare -a TEST_FILES=()
declare -a JOB_PIDS=()
declare -a JOB_FILES=()
declare -a JOB_RESULTS=()
declare -a ACTIVE_JOBS=()
OUTPUT_FILE=""

#######################################
# Print usage information
#######################################
print_usage() {
    cat << EOF
run_parallel_tests.sh - Parallel Test Execution for Bash-based Prompt Testing Framework

Usage:
    $0 [options] [test_case_files...]

Arguments:
    test_case_files    One or more test case files to execute in parallel

Options:
    -j, --jobs <n>     Number of parallel jobs (default: 4)
    -d, --directory <dir>  Run all test cases in a directory
    -v, --verbose      Enable verbose output for debugging
    -o, --output <file>  Save results to a file
    --help, -h         Display this help message
    --version          Display version information

Examples:
    # Run specific test files in parallel with 4 concurrent jobs
    $0 test1.yaml test2.yaml test3.yaml

    # Run with custom concurrency level
    $0 -j 8 test1.yaml test2.yaml test3.yaml

    # Run all tests in a directory
    $0 -d ./testdata/*.yaml

    # Run with verbose output
    $0 -v test1.yaml test2.yaml

    # Run with results saved to file
    $0 -o results.txt test1.yaml test2.yaml test3.yaml

Supported File Formats:
    .yaml, .yml  - YAML format
    .json        - JSON format

Exit Codes:
    0   All tests passed
    1   One or more tests failed
    2   Invalid arguments or configuration error
    3   No test cases provided

Version: $SCRIPT_VERSION
EOF
}

#######################################
# Print version information
#######################################
print_version() {
    echo "run_parallel_tests.sh version $SCRIPT_VERSION"
}

#######################################
# Print verbose message if verbose mode is enabled
#######################################
log_verbose() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${CYAN}[PARALLEL] [VERBOSE] $*${NC}" >&2
    fi
}

#######################################
# Print info message
#######################################
log_info() {
    echo -e "${GREEN}[PARALLEL] [INFO] $*${NC}" >&2
}

#######################################
# Print warning message
#######################################
log_warn() {
    echo -e "${YELLOW}[PARALLEL] [WARN] $*${NC}" >&2
}

#######################################
# Print error message
#######################################
log_error() {
    echo -e "${RED}[PARALLEL] [ERROR] $*${NC}" >&2
}

#######################################
# Print debug message
#######################################
log_debug() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${BLUE}[PARALLEL] [DEBUG] $*${NC}" >&2
    fi
}

#######################################
# Print job status message
#######################################
print_job_status() {
    local job_num="$1"
    local file="$2"
    local status="$3"
    local result="$4"
    
    if [[ "$result" == "PASSED" ]]; then
        echo -e "Job $job_num: $file [$status] - ${GREEN}PASSED${NC}" >&2
    elif [[ "$result" == "FAILED" ]]; then
        echo -e "Job $job_num: $file [$status] - ${RED}FAILED${NC}" >&2
    else
        echo -e "Job $job_num: $file [$status]" >&2
    fi
}

#######################################
# Parse command line arguments
#######################################
parse_args() {
    local args=()
    local directory=""
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -j|--jobs)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $ERR_INVALID_ARGS
                fi
                CONCURRENCY="$2"
                if ! [[ "$CONCURRENCY" =~ ^[0-9]+$ ]] || [[ "$CONCURRENCY" -lt 1 ]]; then
                    log_error "Invalid concurrency value: $CONCURRENCY (must be positive integer)"
                    exit $ERR_INVALID_ARGS
                fi
                shift 2
                ;;
            -d|--directory)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $ERR_INVALID_ARGS
                fi
                directory="$2"
                shift 2
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -o|--output)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $ERR_INVALID_ARGS
                fi
                OUTPUT_FILE="$2"
                shift 2
                ;;
            --help|-h)
                print_usage
                exit $ERR_SUCCESS
                ;;
            --version)
                print_version
                exit $ERR_SUCCESS
                ;;
            -*)
                log_error "Unknown option: $1"
                print_usage
                exit $ERR_INVALID_ARGS
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done
    
    # Store positional arguments
    TEST_FILES=("${args[@]:-}")
    
    # Handle directory option
    if [[ -n "$directory" ]]; then
        if [[ ! -d "$directory" ]]; then
            log_error "Directory not found: $directory"
            exit $ERR_INVALID_ARGS
        fi
        # Find all test files in directory
        while IFS= read -r -d '' file; do
            TEST_FILES+=("$file")
        done < <(find "$directory" -type f \( -name "*.yaml" -o -name "*.yml" -o -name "*.json" \) -print0 2>/dev/null)
    fi
    
    # Validate we have test files
    if [[ ${#TEST_FILES[@]} -eq 0 ]]; then
        log_error "No test cases provided"
        print_usage
        exit $ERR_NO_TESTS
    fi
    
    # Set default output file if not specified
    OUTPUT_FILE="${OUTPUT_FILE:-}"
}

#######################################
# Cleanup temporary files and processes
#######################################
cleanup() {
    log_verbose "Cleaning up temporary files"
    
    # Kill any remaining background jobs
    for pid in "${JOB_PIDS[@]:-}"; do
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null || true
        fi
    done
    
    # Remove temporary directory
    if [[ -n "$TEMP_DIR" ]] && [[ -d "$TEMP_DIR" ]]; then
        rm -rf "$TEMP_DIR"
    fi
}

#######################################
# Set up trap for cleanup on exit
#######################################
set_cleanup_trap() {
    trap cleanup EXIT INT TERM
}

#######################################
# Initialize temporary directories
#######################################
init_temp_dirs() {
    TEMP_DIR=$(mktemp -d)
    RESULTS_DIR="$TEMP_DIR/results"
    mkdir -p "$RESULTS_DIR"
    
    log_verbose "Created temporary directory: $TEMP_DIR"
    log_verbose "Results directory: $RESULTS_DIR"
}

#######################################
# Execute a single test case in a subshell
# Arguments:
#   $1 - Job index
#   $2 - Test file path
#   $3 - Results directory
#######################################
execute_single_test() {
    local job_index="$1"
    local test_file="$2"
    local results_dir="$3"
    local verbose_flag=""
    
    # Pass verbose flag if enabled
    if [[ "$VERBOSE" == "true" ]]; then
        verbose_flag="--verbose"
    fi
    
    local test_name
    test_name=$(basename "$test_file")
    
    log_debug "Starting test: $test_name (Job $job_index)"
    
    # Execute the test case
    local exit_code=0
    local test_output=""
    
    # Source and run the test case executor (use set +e to capture exit code)
    set +e
    if [[ "$VERBOSE" == "true" ]]; then
        test_output=$(bash "$TEST_CASE_EXECUTOR" --file "$test_file" --verbose 2>&1)
        exit_code=$?
    else
        test_output=$(bash "$TEST_CASE_EXECUTOR" --file "$test_file" 2>&1)
        exit_code=$?
    fi
    set -e
    
    # Determine pass/fail status
    local result="FAILED"
    if [[ $exit_code -eq 0 ]]; then
        result="PASSED"
    fi
    
    # Write result to file
    local result_file="$results_dir/job_${job_index}.result"
    cat > "$result_file" << EOF
job_index: $job_index
test_file: $test_file
test_name: $test_name
exit_code: $exit_code
result: $result
timestamp: $(date +%s)
EOF
    
    # Write full output to file if verbose
    if [[ "$VERBOSE" == "true" ]]; then
        local output_file="$results_dir/job_${job_index}.output"
        echo "$test_output" > "$output_file"
    fi
    
    log_debug "Completed test: $test_name (Job $job_index) - $result"
    
    return $exit_code
}

#######################################
# Run a single test in parallel
# This function is called by the background job
#######################################
run_parallel_job() {
    local job_index="$1"
    local test_file="$2"
    local results_dir="$3"
    
    log_debug "run_parallel_job called: job_index=$job_index, test_file=$test_file"
    
    # Execute the test case
    execute_single_test "$job_index" "$test_file" "$results_dir"
}

#######################################
# Wait for all jobs and collect results
#######################################
wait_for_jobs() {
    log_verbose "Waiting for all jobs to complete"
    
    local all_exit_codes=0
    
    for i in "${!JOB_PIDS[@]}"; do
        local pid="${JOB_PIDS[$i]}"
        local test_file="${JOB_FILES[$i]}"
        
        if [[ -n "$pid" ]]; then
            wait "$pid" || true
            
            # Read the result file
            local result_file="$RESULTS_DIR/job_${i}.result"
            if [[ -f "$result_file" ]]; then
                local result
                result=$(grep "^result:" "$result_file" | cut -d' ' -f2)
                local test_name
                test_name=$(grep "^test_name:" "$result_file" | cut -d' ' -f2-)
                
                JOB_RESULTS+=("$result")
                
                if [[ "$result" == "PASSED" ]]; then
                    ((PASSED_COUNT++))
                else
                    ((FAILED_COUNT++))
                    all_exit_codes=1
                fi
            fi
        fi
    done
    
    return $all_exit_codes
}

#######################################
# Display progress and results
#######################################
display_results() {
    local total_time="$1"
    
    echo ""
    echo "======================================"
    echo "Parallel Test Execution Summary"
    echo "======================================"
    echo "Total tests: $TOTAL_COUNT"
    echo "Passed: $PASSED_COUNT"
    echo "Failed: $FAILED_COUNT"
    
    local success_rate=0
    if [[ $TOTAL_COUNT -gt 0 ]]; then
        success_rate=$((PASSED_COUNT * 100 / TOTAL_COUNT))
    fi
    echo "Success rate: ${success_rate}%"
    echo "Total time: ${total_time}s"
    echo "======================================"
    
    # Color code the summary
    if [[ $FAILED_COUNT -eq 0 ]]; then
        echo -e "${GREEN}All tests passed!${NC}" >&2
    else
        echo -e "${RED}Some tests failed!${NC}" >&2
    fi
    
    # Save results to file if specified
    if [[ -n "$OUTPUT_FILE" ]]; then
        save_results_to_file "$total_time"
    fi
    
    # Return appropriate exit code
    if [[ $FAILED_COUNT -eq 0 ]]; then
        return $ERR_SUCCESS
    else
        return $ERR_FAILURE
    fi
}

#######################################
# Save results to output file
#######################################
save_results_to_file() {
    local total_time="$1"
    
    local output_file="$OUTPUT_FILE"
    
    {
        echo "======================================"
        echo "Parallel Test Execution Summary"
        echo "======================================"
        echo "Total tests: $TOTAL_COUNT"
        echo "Passed: $PASSED_COUNT"
        echo "Failed: $FAILED_COUNT"
        
        local success_rate=0
        if [[ $TOTAL_COUNT -gt 0 ]]; then
            success_rate=$((PASSED_COUNT * 100 / TOTAL_COUNT))
        fi
        echo "Success rate: ${success_rate}%"
        echo "Total time: ${total_time}s"
        echo "======================================"
        
        if [[ $FAILED_COUNT -eq 0 ]]; then
            echo "Result: All tests passed!"
        else
            echo "Result: Some tests failed!"
        fi
        
        echo ""
        echo "Detailed Results:"
        echo "-----------------"
        
        for i in "${!JOB_RESULTS[@]}"; do
            echo "Job $((i + 1)): ${JOB_FILES[$i]} - ${JOB_RESULTS[$i]}"
        done
        
        echo ""
        echo "Timestamp: $(date -Iseconds)"
    } > "$output_file"
    
    log_info "Results saved to: $output_file"
}

#######################################
# Main function - parallel test execution
#######################################
run_parallel_tests() {
    # Parse command line arguments
    parse_args "$@"
    
    # Set cleanup trap
    set_cleanup_trap
    
    # Initialize temporary directories
    init_temp_dirs
    
    # Record start time
    TOTAL_START_TIME=$(date +%s)
    
    TOTAL_COUNT=${#TEST_FILES[@]}
    
    log_info "Starting parallel test execution with $CONCURRENCY concurrent jobs..."
    log_info "Total test cases: $TOTAL_COUNT"
    
    # Print starting messages
    local running_count=0
    local current_job=0
    
    # Process test files with concurrency control
    local job_count=0
    local job_index=0
    
    for test_file in "${TEST_FILES[@]}"; do
        job_index=$((job_index + 1))
        local test_name
        test_name=$(basename "$test_file")
        
        log_info "Starting job $job_index/$TOTAL_COUNT: $test_name"
        
        # Wait if we've reached the concurrency limit
        while [[ $job_count -ge $CONCURRENCY ]]; do
            # Wait for any job to complete
            wait -n 2>/dev/null || true
            job_count=$((job_count - 1))
        done
        
        # Run test in background
        (
            execute_single_test "$job_index" "$test_file" "$RESULTS_DIR"
        ) &
        
        job_count=$((job_count + 1))
    done
    
    # Wait for all remaining jobs to complete
    wait
    
    # Collect results from all completed jobs
    log_info "Collecting results from $TOTAL_COUNT jobs"
    for ((i=1; i<=TOTAL_COUNT; i++)); do
        local result_file="$RESULTS_DIR/job_${i}.result"
        if [[ -f "$result_file" ]]; then
            local result
            result=$(grep "^result:" "$result_file" | cut -d' ' -f2)
            local test_name
            test_name=$(grep "^test_name:" "$result_file" | cut -d' ' -f2-)
            local test_file
            test_file=$(grep "^test_file:" "$result_file" | cut -d' ' -f2-)
            
            print_job_status "$i" "$test_name" "completed" "$result"
            
            if [[ "$result" == "PASSED" ]]; then
                ((PASSED_COUNT++)) || true
            else
                ((FAILED_COUNT++)) || true
            fi
        else
            log_warn "Result file not found for job $i"
            ((FAILED_COUNT++)) || true
        fi
    done
    
    # Calculate total time
    local total_end_time
    total_end_time=$(date +%s)
    local total_time=$((total_end_time - TOTAL_START_TIME))
    
    # Display results summary
    display_results "$total_time"
    
    # Return appropriate exit code
    if [[ $FAILED_COUNT -eq 0 ]]; then
        return $ERR_SUCCESS
    else
        return $ERR_FAILURE
    fi
}

#######################################
# Main function - entry point when executed directly
#######################################
main() {
    # Parse command line arguments
    parse_args "$@"
    
    # Run parallel tests
    run_parallel_tests "${TEST_FILES[@]:-}"
    local exit_code=$?
    
    exit $exit_code
}

# If this script is executed directly (not sourced), run main
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
else
    # When sourced, export functions for use in other scripts
    export -f run_parallel_tests
    export -f parse_args
    export -f execute_single_test
    export -f run_parallel_job
    export -f wait_for_jobs
    export -f display_results
    export -f save_results_to_file
    export -f cleanup
    export -f set_cleanup_trap
    export -f init_temp_dirs
    export -f log_verbose
    export -f log_info
    export -f log_warn
    export -f log_error
    export -f print_job_status
    export -f print_usage
    export -f print_version
fi