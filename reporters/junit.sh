#!/bin/bash

# =============================================================================
# JUnit Reporter
# =============================================================================
# Outputs test results in JUnit XML format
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

print_junit_report() {
    local results_file="$1"
    local timestamp
    timestamp=$(date -u +"%Y-%m-%dT%H:%M:%S")
    
    # Get statistics from aggregator or fallback
    local total=0 passed=0 failed=0 skipped=0
    local timestamp_xml="${timestamp%.*}"
    
    if [[ -n "$AGGREGATOR_TOTAL_TESTS" ]] && [[ "$AGGREGATOR_ENABLE" == "true" ]]; then
        total=${AGGREGATOR_TOTAL_TESTS}
        passed=${AGGREGATOR_PASSED_TESTS}
        failed=${AGGREGATOR_FAILED_TESTS}
        skipped=${AGGREGATOR_SKIPPED_TESTS}
    fi
    
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo "<testsuites name=\"Prompt Tester\" timestamp=\"${timestamp}\" tests=\"${total}\" failures=\"${failed}\" disabled=\"0\" errors=\"0\" skipped=\"${skipped}\">"
    
    if [[ -n "$AGGREGATOR_RESULTS_FILE" ]] && [[ -f "$AGGREGATOR_RESULTS_FILE" ]]; then
        # Use aggregator results
        local num_tests
        num_tests=$(jq 'length' "$AGGREGATOR_RESULTS_FILE")
        
        for ((i=0; i<num_tests; i++)); do
            local result
            result=$(jq ".[$i]" "$AGGREGATOR_RESULTS_FILE")
            
            local test_id test_name status execution_time_ms error_message
            test_id=$(echo "$result" | jq -r '.test_id // "unknown"')
            test_name=$(echo "$result" | jq -r '.test_name // "Untitled"')
            status=$(echo "$result" | jq -r '.status // "unknown"')
            execution_time_ms=$(echo "$result" | jq -r '.execution_time_ms // 0')
            error_message=$(echo "$result" | jq -r '.error_message // ""')
            
            # Convert milliseconds to seconds for XML
            local time_sec
            time_sec=$(echo "scale=3; $execution_time_ms / 1000" | bc)
            
            # Escape XML special characters
            test_name_escaped=$(echo "$test_name" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g; s/'"'"'/\&apos;/g')
            error_message_escaped=$(echo "$error_message" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')
            
            echo "  <testsuite name=\"${test_name_escaped}\" tests=\"1\" failures=\"0\" errors=\"0\" skipped=\"0\" timestamp=\"${timestamp_xml}\">"
            echo "    <testcase classname=\"PromptTester\" name=\"${test_id}: ${test_name_escaped}\" time=\"${time_sec}\">"
            
            if [[ "$status" == "failed" ]]; then
                echo "      <failure message=\"Test failed\">${error_message_escaped}</failure>"
            elif [[ "$status" == "skipped" ]]; then
                echo "      <skipped/>"
            fi
            
            echo "    </testcase>"
            echo "  </testsuite>"
        done
    fi
    
    echo '</testsuites>'
}