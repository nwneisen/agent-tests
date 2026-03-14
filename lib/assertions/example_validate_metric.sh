#!/bin/bash
#
# Example usage of validate_metric function
#

# Source the validate_metric function
source /home/nick/code/agent-test/lib/assertions/validate_metric.sh

echo "=== validate_metric Function Examples ==="
echo ""

# Example 1: Exact match
echo "Example 1: Exact match"
echo "----------------------"
validate_metric "token_count" "150" "exact:150" "true"
echo "Exit code: $?"
echo ""

# Example 2: Similarity score validation
echo "Example 2: Similarity score validation"
echo "---------------------------------------"
validate_metric "similarity" "0.87" "min:0.85,max:0.95" "true"
echo "Exit code: $?"
echo ""

# Example 3: Response time threshold
echo "Example 3: Response time threshold (GTE)"
echo "-----------------------------------------"
validate_metric "response_time" "120" "gte:100" "true"
echo "Exit code: $?"
echo ""

# Example 4: Error count limit
echo "Example 4: Error count limit (LT)"
echo "----------------------------------"
validate_metric "error_count" "0" "lt:1" "true"
echo "Exit code: $?"
echo ""

# Example 5: Completeness threshold
echo "Example 5: Completeness threshold"
echo "----------------------------------"
validate_metric "completeness" "0.92" "min:0.90" "true"
echo "Exit code: $?"
echo ""

# Example 6: Failed validation
echo "Example 6: Failed validation (similarity too low)"
echo "--------------------------------------------------"
validate_metric "similarity" "0.70" "min:0.85,max:0.95" "true"
echo "Exit code: $?"
echo ""

echo "=== All examples completed ==="