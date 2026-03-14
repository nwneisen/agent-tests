#!/bin/bash

# =============================================================================
# JSON Reporter
# =============================================================================
# Outputs test results in JSON format
# =============================================================================

# Source aggregator if available
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="${SCRIPT_DIR}/../lib"
AGGREGATOR_FILE="${LIB_DIR}/runner/test_aggregator.sh"

if [[ -f "$AGGREGATOR_FILE" ]]; then
    source "$AGGREGATOR_FILE"
    # Re-initialize aggregator state
    _aggregator_init
    aggregator_set_verbose "false"
fi

print_json_report() {
    local results_file="$1"
    
    if [[ -n "$AGGREGATOR_TOTAL_TESTS" ]] && [[ "$AGGREGATOR_ENABLE" == "true" ]]; then
        # Use aggregator data
        local report_data
        report_data=$(aggregator_prepare_report_data)
        echo "$report_data" | jq '.'
    elif [[ -f "$results_file" ]]; then
        # Fallback to file-based output
        cat "$results_file" | jq '.'
    else
        echo '{"error": "No test results found"}'
    fi
}