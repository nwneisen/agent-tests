#!/bin/bash
#
# load_test_case.sh - Unified Test Case Loader for Bash-based Prompt Tester Framework
#
# This script provides a unified interface for loading test cases from YAML or JSON files.
# It auto-detects the file format based on the extension and uses the appropriate parser.
#
# Usage: ./load_test_case.sh [--verbose] <file_path>
#
# Exit Codes:
#   0 - Success
#   1 - General error
#   2 - Unsupported file format
#   3 - Missing parser script
#   4 - Parser execution failure
#   5 - File not found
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
NC='\033[0m' # No Color

# Exit codes
ERR_SUCCESS=0
ERR_GENERAL=1
ERR_UNSUPPORTED_FORMAT=2
ERR_MISSING_PARSER=3
ERR_PARSER_FAILURE=4
ERR_FILE_NOT_FOUND=5

# Global variables
VERBOSE="${VERBOSE:-false}"
PARSER_DIR="${SCRIPT_DIR}"

#######################################
# Print usage information
#######################################
print_usage() {
    cat << EOF
load_test_case.sh - Unified Test Case Loader

Usage:
    $0 [--verbose] <file_path>

Arguments:
    file_path    Path to the test case file (YAML or JSON)

Options:
    --verbose    Enable verbose output for debugging
    -h, --help   Display this help message

Examples:
    $0 ./test_cases.yaml
    $0 --verbose ./test_cases.json
    $0 --verbose ./tests.yml

Supported Formats:
    .yaml, .yml  - YAML format (uses parse_yaml.sh)
    .json        - JSON format (uses parse_json.sh)

Exit Codes:
    0   Success
    2   Unsupported file format
    3   Missing parser script
    4   Parser execution failure
    5   File not found

Version: $SCRIPT_VERSION
EOF
}

#######################################
# Print verbose message if verbose mode is enabled
#######################################
log_verbose() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${BLUE}[VERBOSE] $*${NC}" >&2
    fi
}

#######################################
# Print info message
#######################################
log_info() {
    echo -e "${GREEN}[INFO] $*${NC}" >&2
}

#######################################
# Print warning message
#######################################
log_warn() {
    echo -e "${YELLOW}[WARN] $*${NC}" >&2
}

#######################################
# Print error message
#######################################
log_error() {
    echo -e "${RED}[ERROR] $*${NC}" >&2
}

#######################################
# Parse command line arguments
#######################################
parse_args() {
    local args=()
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --verbose)
                VERBOSE=true
                shift
                ;;
            -h|--help)
                print_usage
                exit $ERR_SUCCESS
                ;;
            -*)
                log_error "Unknown option: $1"
                print_usage
                exit $ERR_GENERAL
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done
    
    # Check if we have the required file path
    if [[ ${#args[@]} -lt 1 ]]; then
        log_error "Missing required argument: file_path"
        print_usage
        exit $ERR_GENERAL
    fi
    
    if [[ ${#args[@]} -gt 1 ]]; then
        log_error "Too many arguments provided"
        print_usage
        exit $ERR_GENERAL
    fi
    
    FILE_PATH="${args[0]}"
}

#######################################
# Detect file format based on extension
#######################################
detect_file_format() {
    local file="$1"
    local extension="${file##*.}"
    
    log_verbose "Detected extension: .$extension"
    
    # Normalize extension to lowercase
    extension=$(echo "$extension" | tr '[:upper:]' '[:lower:]')
    
    case "$extension" in
        yaml|yml)
            echo "yaml"
            return 0
            ;;
        json)
            echo "json"
            return 0
            ;;
        *)
            log_error "Unsupported file format: .$extension (supported: .yaml, .yml, .json)"
            return 1
            ;;
    esac
}

#######################################
# Check if parser script exists and is executable
#######################################
validate_parser() {
    local format="$1"
    local parser_path=""
    
    case "$format" in
        yaml)
            parser_path="${PARSER_DIR}/parse_yaml.sh"
            ;;
        json)
            parser_path="${PARSER_DIR}/parse_json.sh"
            ;;
    esac
    
    log_verbose "Looking for parser: $parser_path"
    
    if [[ ! -f "$parser_path" ]]; then
        log_error "Parser script not found: $parser_path"
        return 1
    fi
    
    if [[ ! -x "$parser_path" ]]; then
        log_warn "Parser script is not executable: $parser_path"
        log_warn "Attempting to run with bash..."
        chmod +x "$parser_path" 2>/dev/null || true
    fi
    
    echo "$parser_path"
}

#######################################
# Validate input file exists and is readable
#######################################
validate_file() {
    local file="$1"
    
    log_verbose "Validating file: $file"
    
    if [[ ! -e "$file" ]]; then
        log_error "File not found: $file"
        return 1
    fi
    
    if [[ ! -f "$file" ]]; then
        log_error "Path is not a file: $file"
        return 1
    fi
    
    if [[ ! -r "$file" ]]; then
        log_error "File is not readable: $file"
        return 1
    fi
    
    # Get absolute path
    ABSOLUTE_PATH="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
    log_verbose "Resolved absolute path: $ABSOLUTE_PATH"
    
    echo "$ABSOLUTE_PATH"
}

#######################################
# Load test cases using the appropriate parser
#######################################
load_test_cases() {
    local file_path="$1"
    local parser_path="$2"
    local format="$3"
    
    log_info "Loading test cases from: $file_path"
    log_info "Using parser: $parser_path (format: $format)"
    log_verbose "Parser command: bash $parser_path $file_path"
    
    local result
    local exit_code=0
    
    # Execute the parser and capture output
    # stdout goes to result (JSON), stderr goes to log_output
    local log_output=""
    local exit_code=0
    
    if [[ "$VERBOSE" == "true" ]]; then
        log_verbose "Executing parser with verbose output enabled"
        # Create temp files to capture stdout and stderr separately
        local tmp_stdout=$(mktemp)
        local tmp_stderr=$(mktemp)
        
        # Run parser, capturing stdout and stderr separately
        bash "$parser_path" "$file_path" > "$tmp_stdout" 2> "$tmp_stderr"
        exit_code=$?
        
        # Read captured outputs
        result=$(cat "$tmp_stdout")
        log_output=$(cat "$tmp_stderr")
        
        # Clean up temp files
        rm -f "$tmp_stdout" "$tmp_stderr"
    else
        # Capture stdout only (JSON output)
        result=$(bash "$parser_path" "$file_path" 2>/dev/null)
        exit_code=$?
        # Capture stderr only (log messages)
        log_output=$(bash "$parser_path" "$file_path" 2>&1 >/dev/null)
    fi
    
    # Display log output if verbose mode is enabled
    if [[ "$VERBOSE" == "true" && -n "$log_output" ]]; then
        echo "$log_output" >&2
    fi
    
    if [[ $exit_code -ne 0 ]]; then
        log_error "Parser execution failed with exit code: $exit_code"
        log_error "Parser output: $result"
        return 1
    fi
    
    # Validate that output is valid JSON
    if ! echo "$result" | jq empty 2>/dev/null; then
        log_error "Parser did not produce valid JSON output"
        log_error "Output received: $result"
        return 1
    fi
    
    echo "$result"
    return 0
}

#######################################
# Main function
#######################################
main() {
    # Parse command line arguments
    parse_args "$@"
    
    log_verbose "Starting test case loader"
    log_verbose "File path: $FILE_PATH"
    log_verbose "Verbose mode: $VERBOSE"
    
    # Validate file
    local resolved_path
    if ! resolved_path=$(validate_file "$FILE_PATH"); then
        exit $ERR_FILE_NOT_FOUND
    fi
    
    # Detect file format
    local file_format
    if ! file_format=$(detect_file_format "$FILE_PATH"); then
        exit $ERR_UNSUPPORTED_FORMAT
    fi
    
    log_info "Detected file format: $file_format"
    
    # Validate parser exists
    local parser_path
    if ! parser_path=$(validate_parser "$file_format"); then
        exit $ERR_MISSING_PARSER
    fi
    
    # Load test cases
    local output
    if ! output=$(load_test_cases "$resolved_path" "$parser_path" "$file_format"); then
        exit $ERR_PARSER_FAILURE
    fi
    
    # Output the result
    echo "$output"
    
    log_info "Successfully loaded test cases"
    exit $ERR_SUCCESS
}

# Execute main function with all arguments
# Execute main function if not sourced (direct execution)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi