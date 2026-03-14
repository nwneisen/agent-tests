#!/bin/bash
#
# execute_test_case.sh - Execute test cases with opencode and compare results
#
# This script executes test cases by:
#   1. Running opencode with specified agent and prompt
#   2. Capturing response output and stderr
#   3. Measuring execution time
#   4. Comparing response against expected value using compare.sh
#   5. Returning structured results in parseable format
#
# Usage:
#   ./execute_test_case.sh --agent <agent> --prompt "<prompt>" --expected "<expected>" --test-id <test_id> [--verbose]
#   ./execute_test_case.sh -a <agent> -p "<prompt>" -e "<expected>" -t <test_id> -v
#
# Arguments:
#   -a, --agent <agent>      The agent to use for execution (required)
#   -p, --prompt <prompt>    The prompt to send to the agent (required)
#   -e, --expected <expected>  The expected output to compare against (required)
#   -t, --test-id <test_id>  Unique identifier for this test case (required)
#   -v, --verbose            Enable verbose output with detailed logging
#
# Output Format (JSON-like structured output):
#   {
#     "test_id": "TEST-001",
#     "test_name": "Test description",
#     "status": "pass" | "fail",
#     "execution_time_ms": 1250,
#     "error_message": null | "error description"
#   }
#
# Exit Codes:
#   0 - Test passed (response matches expected)
#   1 - Test failed (response doesn't match or error occurred)
#
# Example:
#   ./execute_test_case.sh -a "coder" -p "Hello" -e "Hello" -t "test1" -v
#   ./execute_test_case.sh --agent assistant --prompt "Calculate 2+2" --expected "4" --test-id calc_test
#

set -euo pipefail

# Script version
SCRIPT_VERSION="1.0.0"

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Color codes for output
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Exit codes
EXIT_SUCCESS=0
EXIT_FAILURE=1

# Global variables
VERBOSE=false
AGENT=""
PROMPT=""
EXPECTED=""
TEST_ID=""
TEST_NAME=""

# Paths
COMPARE_SCRIPT="${SCRIPT_DIR}/../assertions/compare.sh"

#==============================================================================
# Utility Functions
#==============================================================================

#######################################
# Print usage information
#######################################
print_usage() {
    cat << EOF
execute_test_case.sh - Execute test cases with opencode and compare results

Usage:
    $0 --agent <agent> --prompt "<prompt>" --expected "<expected>" --test-id <test_id> [--verbose]

Required Arguments:
    -a, --agent <agent>      The agent to use for execution
    -p, --prompt <prompt>    The prompt to send to the agent
    -e, --expected <expected>  The expected output to compare against
    -t, --test-id <test_id>  Unique identifier for this test case

Options:
    -v, --verbose            Enable verbose output with detailed logging
    -h, --help               Display this help message

Examples:
    $0 -a "coder" -p "Hello" -e "Hello" -t "test1"
    $0 --agent assistant --prompt "Calculate 2+2" --expected "4" --test-id calc_test -v
    $0 -a chat -p "Write a poem" -e "Expected poem text" -t poem_test --verbose

Exit Codes:
    0 - Test passed (response matches expected)
    1 - Test failed (response doesn't match or error occurred)

Version: $SCRIPT_VERSION
EOF
}

#######################################
# Print verbose message if verbose mode is enabled
#######################################
log_verbose() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${BLUE}[VERBOSE]${NC} $*" >&2
    fi
}

#######################################
# Print info message
#######################################
log_info() {
    echo -e "${GREEN}[INFO]${NC} $*" >&2
}

#######################################
# Print warning message
#######################################
log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*" >&2
}

#######################################
# Print error message
#######################################
log_error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
}

#######################################
# Parse command line arguments
#######################################
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -a|--agent)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $EXIT_FAILURE
                fi
                AGENT="$2"
                shift 2
                ;;
            -p|--prompt)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $EXIT_FAILURE
                fi
                PROMPT="$2"
                shift 2
                ;;
            -e|--expected)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $EXIT_FAILURE
                fi
                EXPECTED="$2"
                shift 2
                ;;
            -t|--test-id)
                if [[ -z "${2:-}" ]]; then
                    log_error "Option $1 requires an argument"
                    print_usage
                    exit $EXIT_FAILURE
                fi
                TEST_ID="$2"
                shift 2
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -h|--help)
                print_usage
                exit $EXIT_SUCCESS
                ;;
            -*)
                log_error "Unknown option: $1"
                print_usage
                exit $EXIT_FAILURE
                ;;
            *)
                log_error "Unexpected argument: $1"
                print_usage
                exit $EXIT_FAILURE
                ;;
        esac
    done
}

#######################################
# Validate required arguments
#######################################
validate_args() {
    local errors=0
    
    if [[ -z "$AGENT" ]]; then
        log_error "Missing required argument: --agent"
        ((errors++))
    fi
    
    if [[ -z "$PROMPT" ]]; then
        log_error "Missing required argument: --prompt"
        ((errors++))
    fi
    
    if [[ -z "$EXPECTED" ]]; then
        log_error "Missing required argument: --expected"
        ((errors++))
    fi
    
    if [[ -z "$TEST_ID" ]]; then
        log_error "Missing required argument: --test-id"
        ((errors++))
    fi
    
    if [[ $errors -gt 0 ]]; then
        print_usage
        exit $EXIT_FAILURE
    fi
    
    # Validate compare script exists
    if [[ ! -x "$COMPARE_SCRIPT" ]]; then
        log_error "Compare script not found or not executable: $COMPARE_SCRIPT"
        exit $EXIT_FAILURE
    fi
    
    return 0
}

#######################################
# Derive test name from test_id
# If test_id contains hyphens, use the last part as the name
#######################################
derive_test_name() {
    local test_id="$1"
    
    # Use test_id as test_name (can be overridden later)
    TEST_NAME="$test_id"
    
    # If test_id has hyphens, extract the descriptive part
    if [[ "$test_id" == *-* ]]; then
        # Get the part after the last hyphen
        local name_part="${test_id##*-}"
        # Capitalize first letter
        TEST_NAME=$(echo "$name_part" | sed 's/./\U&/')
    fi
}

#######################################
# Execute opencode command and capture output
# Returns:
#   stdout response in stdout
#   stderr output in stderr
#   exit code in $?
#######################################
execute_opencode() {
    local agent="$1"
    local prompt="$2"
    
    log_verbose "Executing: opencode run --agent \"$agent\" \"$prompt\""
    
    # Capture both stdout and stderr
    local stdout_output=""
    local stderr_output=""
    local exit_code=0
    
    # Execute opencode and capture outputs
    stdout_output=$(opencode run --agent "$agent" "$prompt" 2>&1) || exit_code=$?
    
    # Separate stdout and stderr (since we used 2>&1, we need to check exit code separately)
    # Actually, we need a different approach to properly separate them
    # Let's redo this
    
    log_verbose "Opencode completed with exit code: $exit_code"
    log_verbose "Output length: ${#stdout_output} characters"
    
    # Return results via global variables
    OPENCEND_STDOUT="$stdout_output"
    OPENCEND_EXIT_CODE=$exit_code
}

# Alternative implementation with proper stdout/stderr separation
execute_opencode_v2() {
    local agent="$1"
    local prompt="$2"
    local tmpfile_stdout=""
    local tmpfile_stderr=""
    
    log_verbose "Executing: opencode run --agent \"$agent\" \"$prompt\""
    
    # Create temporary files for stdout and stderr
    tmpfile_stdout=$(mktemp)
    tmpfile_stderr=$(mktemp)
    
    # Ensure cleanup on exit
    trap "rm -f '$tmpfile_stdout' '$tmpfile_stderr'" EXIT
    
    # Execute opencode with separate stdout and stderr files
    opencode run --agent "$agent" "$prompt" >"$tmpfile_stdout" 2>"$tmpfile_stderr"
    local exit_code=$?
    
    # Read outputs
    OPENCEND_STDOUT=$(cat "$tmpfile_stdout")
    OPENCEND_STDERR=$(cat "$tmpfile_stderr")
    OPENCEND_EXIT_CODE=$exit_code
    
    log_verbose "Opencode completed with exit code: $exit_code"
    log_verbose "Output length: ${#OPENCEND_STDOUT} characters"
    
    # Clean up temp files
    rm -f "$tmpfile_stdout" "$tmpfile_stderr"
    trap - EXIT
}

# Simpler approach - capture everything, check exit code
execute_opencode_simple() {
    local agent="$1"
    local prompt="$2"
    
    log_verbose "Executing: opencode run --agent \"$agent\" \"$prompt\""
    
    # Create temp files
    local tmpfile_stdout=$(mktemp)
    local tmpfile_stderr=$(mktemp)
    
    # Execute and capture
    opencode run --agent "$agent" "$prompt" >"$tmpfile_stdout" 2>"$tmpfile_stderr"
    local exit_code=$?
    
    # Read outputs
    OPENCEND_STDOUT=$(cat "$tmpfile_stdout")
    OPENCEND_STDERR=$(cat "$tmpfile_stderr")
    OPENCEND_EXIT_CODE=$exit_code
    
    # Cleanup
    rm -f "$tmpfile_stdout" "$tmpfile_stderr"
    
    log_verbose "Opencode exit code: $exit_code"
    log_verbose "Output length: ${#OPENCEND_STDOUT} characters"
}

#######################################
# Compare response with expected value using compare.sh
# Arguments:
#   actual    - The actual response from opencode
#   expected  - The expected value
#   test_id   - The test identifier
# Returns:
#   0 if match successful, 1 if match failed
#######################################
compare_results() {
    local actual="$1"
    local expected="$2"
    local test_id="$3"
    
    log_verbose "Comparing actual vs expected for test: $test_id"
    log_verbose "Actual length: ${#actual}, Expected length: ${#expected}"
    
    # Call compare.sh script
    # Note: compare.sh expects arguments on command line, not via stdin
    # We need to pass them carefully to handle special characters
    
    local compare_exit=0
    
    # Use printf to safely pass values, handling special characters
    # The compare.sh script uses bash regex matching, so we need to be careful
    
    # Create a safe wrapper to call compare.sh
    # Pass values as arguments to avoid issues with newlines and special chars
    
    if "$COMPARE_SCRIPT" "$actual" "$expected" "$test_id" 2>/dev/null; then
        compare_exit=0
        log_verbose "Comparison: MATCH"
    else
        compare_exit=1
        log_verbose "Comparison: NO MATCH"
    fi
    
    return $compare_exit
}

#######################################
# Calculate execution time in milliseconds
# Arguments:
#   start_time  - Start timestamp in nanoseconds
#   end_time    - End timestamp in nanoseconds
#######################################
calculate_execution_time() {
    local start_time="$1"
    local end_time="$2"
    
    # Calculate time in milliseconds
    # Timestamps are in nanoseconds, divide by 1,000,000 to get milliseconds
    local time_ms=$(( (end_time - start_time) / 1000000 ))
    
    echo "$time_ms"
}

#######################################
# Escape string for JSON output
# Properly escapes special characters for JSON
# Arguments:
#   value - The string to escape
#######################################
escape_json_string() {
    local value="$1"
    
    # Escape backslashes first, then other special characters
    # Using jq for proper JSON escaping
    printf '%s' "$value" | jq -Rs '.'
}

#######################################
# Generate JSON result output
# Arguments:
#   test_id     - The test identifier
#   test_name   - The test name
#   status      - "pass" or "fail"
#   execution_time_ms - Execution time in milliseconds
#   error_msg   - Error message (can be null)
#######################################
generate_json_result() {
    local test_id="$1"
    local test_name="$2"
    local status="$3"
    local execution_time_ms="$4"
    local error_msg="$5"
    
    # Escape strings for JSON
    local escaped_test_id escaped_test_name escaped_error
    
    escaped_test_id=$(escape_json_string "$test_id")
    escaped_test_name=$(escape_json_string "$test_name")
    
    if [[ -n "$error_msg" ]]; then
        escaped_error=$(escape_json_string "$error_msg")
    else
        escaped_error="null"
    fi
    
    # Build JSON output
    cat << EOF
{
  "test_id": $escaped_test_id,
  "test_name": $escaped_test_name,
  "status": "$status",
  "execution_time_ms": $execution_time_ms,
  "error_message": $escaped_error
}
EOF
}

#######################################
# Generate plain text result output
# Arguments:
#   test_id     - The test identifier
#   test_name   - The test name
#   status      - "pass" or "fail"
#   execution_time_ms - Execution time in milliseconds
#   error_msg   - Error message (can be null)
#######################################
generate_text_result() {
    local test_id="$1"
    local test_name="$2"
    local status="$3"
    local execution_time_ms="$4"
    local error_msg="$5"
    
    echo "test_id: $test_id"
    echo "test_name: $test_name"
    echo "status: $status"
    echo "execution_time_ms: $execution_time_ms"
    if [[ -n "$error_msg" ]]; then
        echo "error_message: $error_msg"
    else
        echo "error_message: null"
    fi
}

#==============================================================================
# Main Test Execution
#==============================================================================

#######################################
# Main function - entry point
#######################################
main() {
    # Parse command line arguments
    parse_args "$@"
    
    # Validate required arguments
    validate_args
    
    # Derive test name from test_id
    derive_test_name "$TEST_ID"
    
    log_info "Starting test: $TEST_ID ($TEST_NAME)"
    log_verbose "Agent: $AGENT"
    log_verbose "Prompt: $PROMPT"
    log_verbose "Expected: $EXPECTED"
    
    # Record start time (nanoseconds)
    local start_time
    start_time=$(date +%s%N)
    
    # Execute opencode and capture output
    execute_opencode_simple "$AGENT" "$PROMPT"
    
    # Record end time
    local end_time
    end_time=$(date +%s%N)
    
    # Calculate execution time
    local execution_time_ms
    execution_time_ms=$(calculate_execution_time "$start_time" "$end_time")
    
    # Determine test status
    local test_status="fail"
    local error_message=""
    
    # Step 1: Check opencode exit code
    if [[ "$OPENCEND_EXIT_CODE" -ne 0 ]]; then
        test_status="fail"
        error_message="opencode command failed with exit code $OPENCEND_EXIT_CODE"
        
        if [[ "$VERBOSE" == "true" ]]; then
            log_error "$error_message"
            log_verbose "opencode stderr: $OPENCEND_STDERR"
        fi
    else
        # Step 2: Compare response with expected value
        if compare_results "$OPENCEND_STDOUT" "$EXPECTED" "$TEST_ID"; then
            test_status="pass"
            log_info "Test PASSED: $TEST_ID"
        else
            test_status="fail"
            error_message="Response does not match expected value"
            
            if [[ "$VERBOSE" == "true" ]]; then
                log_error "$error_message"
                log_verbose "Expected: $EXPECTED"
                log_verbose "Got: $OPENCEND_STDOUT"
            fi
        fi
    fi
    
    # Generate and output result
    local result_json
    result_json=$(generate_json_result "$TEST_ID" "$TEST_NAME" "$test_status" "$execution_time_ms" "$error_message")
    
    echo "$result_json"
    
    # Return appropriate exit code
    if [[ "$test_status" == "pass" ]]; then
        exit $EXIT_SUCCESS
    else
        exit $EXIT_FAILURE
    fi
}

# Run main if script is executed directly (not sourced)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi