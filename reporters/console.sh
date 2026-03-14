#!/bin/bash

# =============================================================================
# Console Reporter
# =============================================================================
# Displays test results in a human-readable console format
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

print_console_report() {
    local results_file="$1"
    
    echo ""
    echo "========================================"
    echo "Prompt Tester Results"
    echo "========================================"
    echo ""
    
    if [[ -f "$results_file" ]]; then
        cat "$results_file"
    else
        echo "No test results found."
    fi
    
    echo ""
    echo "========================================"
    echo "Summary"
    echo "========================================"
    
    local total=0
    local passed=0
    local failed=0
    local pass_rate=0
    local total_time=0
    local avg_time=0
    
    # Use aggregator if available
    if [[ -n "$AGGREGATOR_TOTAL_TESTS" ]] && [[ "$AGGREGATOR_ENABLE" == "true" ]]; then
        total=${AGGREGATOR_TOTAL_TESTS}
        passed=${AGGREGATOR_PASSED_TESTS}
        failed=${AGGREGATOR_FAILED_TESTS}
        total_time=${AGGREGATOR_TOTAL_TIME_MS}
        pass_rate=$(aggregator_get_pass_rate)
        avg_time=$(aggregator_get_avg_time_ms)
    else
        # Fallback to file-based parsing
        if [[ -f "$results_file" ]]; then
            total=$(grep -c '"status":' "$results_file" 2>/dev/null || echo "0")
            passed=$(grep -c '"status": "PASSED"' "$results_file" 2>/dev/null || echo "0")
            failed=$(grep -c '"status": "FAILED"' "$results_file" 2>/dev/null || echo "0")
        fi
        
        if [[ $total -gt 0 ]]; then
            pass_rate=$((passed * 100 / total))
            # Estimate avg time (would need to parse from results)
            avg_time=0
        fi
    fi
    
    echo "Total Tests:  $total"
    echo "Passed:       $passed"
    echo "Failed:       $failed"
    echo "Skipped:      ${AGGREGATOR_SKIPPED_TESTS:-0}"
    echo "Pass Rate:    ${pass_rate}%"
    echo "Total Time:   ${total_time}ms"
    echo "Avg Time:     ${avg_time}ms"
    echo "========================================"
    
    if [[ $failed -gt 0 ]]; then
        exit 1
    fi
}