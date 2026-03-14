#!/bin/bash
#
# test_parse_yaml.sh - Unit tests for YAML parser
#
# Usage: ./test_parse_yaml.sh
#

set -uo pipefail

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Test directory
TEST_DIR="/home/nick/code/agent-test"
PARSER="${TEST_DIR}/lib/parser/parse_yaml.sh"
TEMP_DIR=$(mktemp -d)

# Test counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

print_result() {
    local test_name="$1"
    local passed="$2"
    
    TESTS_RUN=$((TESTS_RUN + 1))
    
    if [[ "$passed" == "true" ]]; then
        echo -e "${GREEN}✓ PASS${NC}: ${test_name}"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        echo -e "${RED}✗ FAIL${NC}: ${test_name}"
        TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
}

create_test_file() {
    local filename="$1"
    local content="$2"
    echo "$content" > "${TEMP_DIR}/${filename}"
    echo "${TEMP_DIR}/${filename}"
}

# Test: Single assertion extraction
test_single_assertion() {
    local file=$(create_test_file "single_assertion.yaml" 'test_case:
  id: "test-001"
  name: "Single assertion test"
  input:
    prompt: "Hello world"
  assertions:
    - type: substring
      value: "world"
      description: "Contains world"
')
    
    local output
    output=$(bash "$PARSER" "$file" 2>/dev/null || echo "")
    
    local length
    length=$(echo "$output" | jq '.test_cases[0].assertions | length' 2>/dev/null || echo "-1")
    
    if [[ "$length" == "1" ]]; then
        print_result "Single assertion extraction" "true"
    else
        print_result "Single assertion extraction" "false"
    fi
}

# Test: Multiple assertions extraction
test_multiple_assertions() {
    local file=$(create_test_file "multiple_assertions.yaml" 'test_case:
  id: "test-002"
  name: "Multiple assertions test"
  input:
    prompt: "Test input"
  assertions:
    - type: substring
      value: "test"
      description: "Contains test"
    - type: regex
      value: "test|input"
      description: "Matches regex"
')
    
    local output
    output=$(bash "$PARSER" "$file" 2>/dev/null || echo "")
    
    local length
    length=$(echo "$output" | jq '.test_cases[0].assertions | length' 2>/dev/null || echo "-1")
    
    if [[ "$length" == "2" ]]; then
        print_result "Multiple assertions extraction" "true"
    else
        print_result "Multiple assertions extraction" "false"
    fi
}

# Test: Empty assertions
test_empty_assertions() {
    local file=$(create_test_file "empty_assertions.yaml" 'test_case:
  id: "test-003"
  name: "No assertions test"
  input:
    prompt: "No assertions here"
  assertions: []
')
    
    local output
    output=$(bash "$PARSER" "$file" 2>/dev/null || echo "")
    
    local length
    length=$(echo "$output" | jq '.test_cases[0].assertions | length' 2>/dev/null || echo "-1")
    
    if [[ "$length" == "0" ]]; then
        print_result "Empty assertions handling" "true"
    else
        print_result "Empty assertions handling" "false"
    fi
}

# Test: No assertions key
test_no_assertions() {
    local file=$(create_test_file "no_assertions.yaml" 'test_case:
  id: "test-004"
  name: "No assertions key test"
  input:
    prompt: "No assertions key"
')
    
    local output
    output=$(bash "$PARSER" "$file" 2>/dev/null || echo "")
    
    local length
    length=$(echo "$output" | jq '.test_cases[0].assertions | length' 2>/dev/null || echo "-1")
    
    if [[ "$length" == "0" ]]; then
        print_result "Missing assertions key handling" "true"
    else
        print_result "Missing assertions key handling" "false"
    fi
}

# Test: Assertion without description
test_assertion_no_description() {
    local file=$(create_test_file "no_description.yaml" 'test_case:
  id: "test-005"
  name: "Assertion without description"
  input:
    prompt: "Test"
  assertions:
    - type: substring
      value: "test"
')
    
    local output
    output=$(bash "$PARSER" "$file" 2>/dev/null || echo "")
    
    local type_val
    type_val=$(echo "$output" | jq -r '.test_cases[0].assertions[0].type' 2>/dev/null || echo "")
    
    if [[ "$type_val" == "substring" ]]; then
        print_result "Assertion without description" "true"
    else
        print_result "Assertion without description" "false"
    fi
}

# Test: Integration with existing test files
test_integration() {
    local file="${TEST_DIR}/testdata/parallel_test3_fail.yaml"
    
    if [[ ! -f "$file" ]]; then
        print_result "Integration test - existing file" "false"
        return
    fi
    
    local output
    output=$(bash "$PARSER" "$file" 2>/dev/null || echo "")
    
    local id_val
    id_val=$(echo "$output" | jq -r '.test_cases[0].id' 2>/dev/null || echo "")
    
    if [[ "$id_val" == "parallel-test-003" ]]; then
        print_result "Integration test - existing file" "true"
    else
        print_result "Integration test - existing file" "false"
    fi
}

print_summary() {
    echo ""
    echo "========================================"
    echo "Test Summary"
    echo "========================================"
    echo -e "Tests Run:    ${BLUE}${TESTS_RUN}${NC}"
    echo -e "Tests Passed: ${GREEN}${TESTS_PASSED}${NC}"
    echo -e "Tests Failed: ${RED}${TESTS_FAILED}${NC}"
    echo ""
    
    if [[ $TESTS_FAILED -eq 0 ]]; then
        echo -e "${GREEN}All tests passed!${NC}"
        rm -rf "$TEMP_DIR"
        exit 0
    else
        echo -e "${RED}Some tests failed!${NC}"
        rm -rf "$TEMP_DIR"
        exit 1
    fi
}

main() {
    echo -e "${BLUE}Running YAML Parser Unit Tests${NC}"
    echo ""
    
    test_single_assertion
    test_multiple_assertions
    test_empty_assertions
    test_no_assertions
    test_assertion_no_description
    test_integration
    
    print_summary
}

main "$@"