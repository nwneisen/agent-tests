#!/bin/bash
#
# Example usage of calculate_execution_time.sh
#
# This script demonstrates how to use the execution time metrics functions.

# Source the metrics library
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/calculate_execution_time.sh"

echo "============================================"
echo "Execution Time Metrics - Usage Examples"
echo "============================================"
echo ""

# Example 1: Measure a single operation
echo "Example 1: Measure a single operation"
echo "--------------------------------------"
time_result=$(measure_execution_time "database_query" "sleep 0.1")
echo "$time_result" | grep -E "^(operation|elapsed_ms|elapsed_sec)="
echo ""

# Example 2: Calculate statistics from multiple measurements
echo "Example 2: Calculate statistics from multiple measurements"
echo "-----------------------------------------------------------"
# Simulate multiple measurements (in real scenario, these would be from actual measurements)
stats=$(calculate_timing_statistics "1200 1150 1300 1250 1180" "" "false")
echo "$stats" | grep -E "^(count|avg_ms|min_ms|max_ms)="
echo ""

# Example 3: Compare against time threshold
echo "Example 3: Compare against time threshold"
echo "------------------------------------------"
elapsed_ms=850
threshold_ms=1000
if compare_time_threshold "$elapsed_ms" "$threshold_ms" 750; then
    echo "✓ Operation completed within threshold"
else
    echo "✗ Operation exceeded threshold"
fi
echo ""

# Example 4: Measure repeated operations
echo "Example 4: Measure repeated operations"
echo "---------------------------------------"
measure_repeated_operation "loop_test" "for i in {1..10}; do true; done" 3 "" "false" | grep -E "^(operation|iterations|avg_ms|min_ms|max_ms)="
echo ""

# Example 5: Start/stop timing for complex operations
echo "Example 5: Start/stop timing for complex operations"
echo "----------------------------------------------------"
start_timing "complex_operation"
# Simulate some work
sleep 0.1
stop_timing "complex_operation"
echo ""

# Example 6: Format time with appropriate unit
echo "Example 6: Format time with appropriate unit"
echo "---------------------------------------------"
echo "500ms: $(format_time_with_unit 500)"
echo "1500ms: $(format_time_with_unit 1500)"
echo "0ms: $(format_time_with_unit 0)"
echo ""

echo "============================================"
echo "All examples completed successfully."
echo "============================================"