#!/bin/bash

# =============================================================================
# YAML Parser Wrapper
# =============================================================================
# Provides run_yaml_tests function for the main entry point
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARSER_SCRIPT="${SCRIPT_DIR}/parse_yaml.sh"

# Source the parser
if [[ -f "$PARSER_SCRIPT" ]]; then
    source "$PARSER_SCRIPT"
else
    echo "Error: Parser script not found: $PARSER_SCRIPT" >&2
    exit 1
fi

# Function to run YAML tests
run_yaml_tests() {
    local test_file="$1"
    
    # Parse the YAML file and output JSON
    parse_yaml "$test_file"
}