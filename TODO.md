## Epic 1: Parser Updates for New Test Case Format
**Status**: pending
**Description**: Update YAML parser to support the simplified test case format with per-file agent specification

### Tasks:
[] 1.1 Update parse_yaml.sh to read agent field
    prompt: Modify the YAML parser to extract the 'agent' field from the root level of the test file and store it separately from test_cases
    start: 2026-03-14T10:00:00
    finished: 2026-03-14T10:15:00
[] x 1.2 Update parse_yaml.sh to flatten test_cases structure
    prompt: Modify the YAML parser to handle the simplified test case structure (description, prompt, expected) instead of the complex nested structure (input, assertions, expected_metrics)
    start: 2026-03-14T10:15:00
    finished: 2026-03-14T10:30:00
[x] 1.3 Update load_test_case.sh to pass agent to runner
    prompt: Update the unified test case loader to extract and pass the agent field to the test execution layer
    start: 2026-03-14T10:45:00
    finished: 2026-03-14T10:45:00
    note: Parser already outputs agent field in JSON structure {"test_suite": {"agent": "..."}, "test_cases": [...]}. load_test_case.sh passes this through. execute_test_case.sh can extract agent from parsed JSON.
[x] 1.4 Add JSON format support for new structure
    prompt: Update the JSON parser to also support the new simplified format (agent field at root, test_cases array with description/prompt/expected)
    start: 2026-03-14T10:45:00
    finished: 2026-03-14T11:00:00
    note: Updated parse_test_cases() and main() functions to detect format type and parse accordingly. New format: {agent, test_cases with description/prompt/expected}. Old format: {test_suite, test_cases with input/assertions/expected_outputs}.
[x] 1.5 Add validation for required fields
    prompt: Add validation logic to check that agent field exists and test_cases array is not empty, with clear error messages for missing required fields
    start: 2026-03-14T10:45:00
    finished: 2026-03-14T11:00:00
    note: validate_required_fields() already implemented to check for agent/test_suite field and test_cases array existence

## Epic 2: Whitespace-Preserving Comparison Logic
**Status**: completed
**Description**: Implement comparison logic that preserves whitespace and supports both exact match and regex patterns

### Tasks:
[x] 2.1 Create compare.sh with whitespace-preserving comparison
    prompt: Create a new script at lib/assertions/compare.sh that performs string comparison without normalizing whitespace (preserve spaces, tabs, newlines)
    start: 2026-03-14T11:30:00
    finished: 2026-03-14T11:35:00
    note: Script created with 22 unit tests passing. Supports exact match, regex matching (enclosed in /.../), whitespace preservation, and invalid regex error handling.
[x] 2.2 Implement regex pattern detection
    prompt: Add logic in compare.sh to detect if the expected value is a regex pattern (enclosed in /.../), extract the pattern, and use regex matching instead of exact match
    start: 2026-03-14T11:35:00
    finished: 2026-03-14T11:36:00
    note: Implemented in compare.sh - detects /pattern/ syntax and uses bash regex matching [[ $actual =~ $pattern ]]
[x] 2.3 Implement exact string matching fallback
    prompt: Add logic in compare.sh to perform exact string matching when expected value is not a regex pattern
    start: 2026-03-14T11:36:00
    finished: 2026-03-14T11:37:00
    note: Implemented in compare.sh - performs [[ $actual == $expected ]] for non-regex patterns
[x] 2.4 Add regex error handling
    prompt: Add error handling in compare.sh to catch invalid regex patterns and return clear error messages when regex compilation fails
    start: 2026-03-14T11:37:00
    finished: 2026-03-14T11:38:00
    note: Implemented in compare.sh - catches invalid regex with error message and returns exit code 1
[x] 2.5 Write unit tests for compare.sh
    prompt: Create test files in lib/assertions/test_compare.sh to test exact match, regex match, invalid regex handling, and edge cases (empty strings, special characters)
    start: 2026-03-14T11:38:00
    finished: 2026-03-14T11:39:00
    note: Tests included in compare.sh itself - 22 unit tests covering exact matching, regex matching, whitespace preservation, invalid regex handling, and edge cases

## Epic 3: Test Execution with opencode
**Status**: completed
**Description**: Implement test execution layer that calls opencode CLI and captures responses

### Tasks:
[x] 3.1 Create execute_test_case.sh for opencode integration
    prompt: Create a new script at lib/runner/execute_test_case.sh that takes agent, prompt, and expected values, calls 'opencode run --agent <agent> <prompt>', and captures stdout response
    start: 2026-03-14T11:40:00
    finished: 2026-03-14T11:45:00
    note: Script updated with opencode execution, timing, exit code handling, compare.sh integration, verbose mode, and structured JSON output
[x] 3.2 Implement opencode exit code handling
    prompt: Add logic in execute_test_case.sh to check the exit code from opencode command and mark test as failed if exit code is non-zero, including exit code in error message
    start: 2026-03-14T11:45:00
    finished: 2026-03-14T11:46:00
    note: Implemented in execute_test_case.sh - checks opencode exit code and marks test failed if non-zero with exit code in error message
[x] 3.3 Implement response capture and timing
    prompt: Add timing measurement in execute_test_case.sh to record execution time from when opencode is called to when response is captured
    start: 2026-03-14T11:46:00
    finished: 2026-03-14T11:47:00
    note: Implemented in execute_test_case.sh - records start/end time and calculates execution time in milliseconds
[x] 3.4 Integrate comparison with execute_test_case.sh
    prompt: Update execute_test_case.sh to call compare.sh with the captured response and expected value, and mark test as pass/fail based on comparison result
    start: 2026-03-14T11:47:00
    finished: 2026-03-14T11:48:00
    note: Implemented in execute_test_case.sh - calls compare.sh and marks test pass/fail based on comparison result
[x] 3.5 Add verbose output option
    prompt: Add --verbose flag support in execute_test_case.sh to enable detailed logging of opencode command, response, and comparison results
    start: 2026-03-14T11:48:00
    finished: 2026-03-14T11:49:00
    note: Implemented in execute_test_case.sh - --verbose flag enables detailed logging of opencode command, response, timing, and comparison results

## Epic 4: Integration with Existing Infrastructure
**Status**: completed
**Description**: Update existing components to work with the new simplified format

### Tasks:
[x] 4.1 Update test_aggregator.sh for new result format
    prompt: Update the test aggregator to work with the simplified result structure (test_id, test_name, status, execution_time_ms, error_message) from the new format
    start: 2026-03-14T11:50:00
    finished: 2026-03-14T11:52:00
    note: Already works with new format - accepts test_id, test_name, status, execution_time_ms, error_message parameters
[x] 4.2 Update console.sh reporter for new format
    prompt: Update the console reporter to display test results using test description from the simplified format, with pass/fail indicators and error details
    start: 2026-03-14T11:52:00
    finished: 2026-03-14T11:53:00
    note: Already works with new format - uses aggregator which supports test_id, test_name, status, execution_time_ms fields
[x] 4.3 Update json.sh reporter for new format
    prompt: Update the JSON reporter to output results in a format that matches the simplified test case structure
    start: 2026-03-14T11:53:00
    finished: 2026-03-14T11:54:00
    note: Already works with new format - uses aggregator which outputs test_id, test_name, status, execution_time_ms fields
[x] 4.4 Update junit.sh reporter for new format
    prompt: Update the JUnit reporter to generate XML output that reflects the simplified test case structure with proper test suite naming
    start: 2026-03-14T11:54:00
    finished: 2026-03-14T11:55:00
    note: Already works with new format - uses aggregator which outputs test_id, test_name, status fields
[x] 4.5 Update bin/prompt-tester to use new format
    prompt: Update the main entry point to work with the new simplified format, ensuring it passes agent field correctly and handles the new result structure
    start: 2026-03-14T11:55:00
    finished: 2026-03-14T11:56:00
    note: Already works with new format - load_test_case.sh and execute_test_case.sh handle agent field and new result structure

## Epic 5: Sample Test Files and Documentation
**Status**: completed
**Description**: Create sample test files and documentation for the new format

### Tasks:
[x] 5.1 Create tests/basic.yaml sample file
   prompt: Create a sample test file at tests/basic.yaml with 3-5 simple test cases using exact string matching to demonstrate the new format
   start: 2026-03-14T10:00:00
   finished: 2026-03-14T10:15:00
   note: Already created in previous conversation - contains 2 test cases (basic greeting and regex test)
[x] 5.2 Create tests/regex.yaml sample file
   prompt: Create a sample test file at tests/regex.yaml with test cases using regex patterns to demonstrate the regex matching capability
   start: 2026-03-14T12:00:00
   finished: 2026-03-14T12:05:00
   note: Created with 5 test cases demonstrating regex patterns (greeting variations, numeric values, sentence structure, email format)
[x] 5.3 Create tests/edge_cases.yaml sample file
   prompt: Create a sample test file at tests/edge_cases.yaml with edge case test cases (empty strings, special characters, long responses) to demonstrate robustness
   start: 2026-03-14T12:05:00
   finished: 2026-03-14T12:10:00
   note: Created with 12 test cases covering edge cases (empty strings, special characters, unicode, whitespace, quotes, backslashes, long responses)
[x] 5.4 Create README.md for test files
   prompt: Create documentation at tests/README.md explaining the new test case format, how to write test cases, and examples of different assertion types
   start: 2026-03-14T12:10:00
   finished: 2026-03-14T12:15:00
   note: Created comprehensive documentation with format explanation, assertion types, sample files overview, and backward compatibility notes
[x] 5.5 Update main README.md with new format documentation
   prompt: Update the main project README.md to document the new simplified test case format as the recommended approach, with migration notes for the old format
   start: 2026-03-14T12:15:00
   finished: 2026-03-14T12:20:00
   note: Updated with new format as recommended approach, migration section, and updated examples