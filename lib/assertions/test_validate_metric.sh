#!/bin/bash
#
# test_validate_metric.sh - Integration test for validate_metric function
#

# Source the validate_metric function
source /home/nick/code/agent-test/lib/assertions/validate_metric.sh

# Track test results
PASSED=0
FAILED=0

# Helper function to run a test
run_test() {
    local test_name="$1"
    local metric_name="$2"
    local actual_value="$3"
    local expected_condition="$4"
    local should_pass="$5"
    
    validate_metric "$metric_name" "$actual_value" "$expected_condition" > /dev/null 2>&1
    local exit_code=$?
    
    if [ "$should_pass" = "true" ] && [ "$exit_code" -eq 0 ]; then
        echo "✓ PASS: $test_name"
        ((PASSED++))
    elif [ "$should_pass" = "false" ] && [ "$exit_code" -ne 0 ]; then
        echo "✓ PASS: $test_name (expected failure)"
        ((PASSED++))
    else
        echo "✗ FAIL: $test_name (expected $should_pass, got exit code $exit_code)"
        ((FAILED++))
    fi
}

echo "Running integration tests for validate_metric..."
echo ""

# Test exact match
run_test "Exact match (integer)" "tokens" "150" "exact:150" "true"
run_test "Exact match (decimal)" "score" "0.87" "exact:0.87" "true"
run_test "Exact match (negative)" "delta" "-10" "exact:-10" "true"

# Test min/gte
run_test "Min threshold" "accuracy" "0.90" "min:0.85" "true"
run_test "Min threshold (boundary)" "accuracy" "0.85" "min:0.85" "true"
run_test "Min threshold (below)" "accuracy" "0.80" "min:0.85" "false"

# Test max/lte
run_test "Max threshold" "latency" "50" "max:100" "true"
run_test "Max threshold (boundary)" "latency" "100" "max:100" "true"
run_test "Max threshold (above)" "latency" "150" "max:100" "false"

# Test gte/lte
run_test "GTE" "response_time" "200" "gte:100" "true"
run_test "GTE (boundary)" "response_time" "100" "gte:100" "true"
run_test "GTE (below)" "response_time" "99" "gte:100" "false"
run_test "LTE" "error_count" "5" "lte:10" "true"
run_test "LTE (boundary)" "error_count" "10" "lte:10" "true"
run_test "LTE (above)" "error_count" "11" "lte:10" "false"

# Test gt/lt
run_test "GT" "score" "100" "gt:50" "true"
run_test "GT (boundary - equal)" "score" "50" "gt:50" "false"
run_test "LT" "error_count" "0" "lt:1" "true"
run_test "LT (boundary - equal)" "error_count" "1" "lt:1" "false"

# Test range
run_test "Range (middle)" "confidence" "0.75" "min:0.70,max:0.80" "true"
run_test "Range (min boundary)" "confidence" "0.70" "min:0.70,max:0.80" "true"
run_test "Range (max boundary)" "confidence" "0.80" "min:0.70,max:0.80" "true"
run_test "Range (below min)" "confidence" "0.65" "min:0.70,max:0.80" "false"
run_test "Range (above max)" "confidence" "0.85" "min:0.70,max:0.80" "false"

# Test not equal
run_test "Not equal" "status" "404" "!=200" "true"
run_test "Not equal (equal)" "status" "200" "!=200" "false"

# Test complex scenarios
run_test "High similarity" "similarity" "0.95" "gte:0.90" "true"
run_test "Low similarity" "similarity" "0.75" "gte:0.90" "false"
run_test "Token count" "token_count" "150" "range:100,200" "true"
run_test "Negative delta" "temperature_change" "-2.5" "gte:-10" "true"
run_test "Small decimal" "precision" "0.001" "lt:0.01" "true"

# Test error cases
run_test "Invalid condition" "test" "100" "invalid" "false"
run_test "Non-numeric value" "test" "abc" "exact:100" "false"

echo ""
echo "=========================================="
echo "Test Summary: $PASSED passed, $FAILED failed"
echo "=========================================="

if [ "$FAILED" -eq 0 ]; then
    exit 0
else
    exit 1
fi