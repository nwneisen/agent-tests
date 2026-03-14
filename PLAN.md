# Bash Implementation: Unit Test Style Framework for Prompt Testing

## Overview

The Bash-based Unit Test Framework provides a lightweight approach to validating LLM prompt outputs using traditional testing principles. This implementation focuses on rapid prototyping, quick validation, and serving as a foundation for potential future migration to Go.

### Core Philosophy

- **Quick Prototyping**: Validate concepts rapidly using bash and common tools
- **Tool-First Approach**: Leverage existing tools (jq, yq) for parsing and validation
- **Simple Pass/Fail**: Clear validation results with deterministic outcomes
- **Migration-Ready**: Design with clear mapping to Go packages for future enhancement

## Test Case Structure

### JSON Format

Test cases are defined using JSON format with the following structure:
- `test_suite`: Identifier for the test suite
- `description`: Human-readable description
- `version`: Version string
- `test_cases`: Array of test case objects, each containing:
  - `id`: Unique test case identifier
  - `name`: Human-readable test name
  - `input`: Prompt and context configuration
  - `expected_outputs`: Expected structure and content criteria
  - `assertions`: Array of validation rules
  - `expected_metrics`: Expected metric ranges
  - `priority`: High/Medium/Low priority designation
  - `tags`: Categorization tags

### YAML Format

```yaml
test_suite:
  name: code_planning
  description: Task planning and breakdown capabilities
  test_cases:
    - id: PLAN-001
      name: Break down complex task into subtasks
      input:
        prompt: |
          Break down the following task into smaller, actionable subtasks:
          "Build a REST API for a todo application with user authentication"
        parameters:
          temperature: 0.3
          max_tokens: 2000
      validations:
        assertions:
          - type: array_length
            field: response.subtasks
            min: 5
            max: 15
          - type: field_exists
            field: response.subtasks[].id
          - type: field_exists
            field: response.subtasks[].estimated_hours
          - type: unique_values
            field: response.subtasks[].name
        
        metrics:
          - name: subtask_count
            target_min: 5
            target_max: 15
          - name: logical_order
            type: manual_review
            required: true
          - name: completeness
            threshold: 0.85

      expected_response:
        subtasks:
          - id: 1
            name: "Set up project structure"
            dependencies: []
            estimated_hours: 2
          - id: 2
            name: "Implement database models"
            dependencies: [1]
            estimated_hours: 4
          - id: 3
            name: "Create authentication system"
            dependencies: [2]
            estimated_hours: 6
```

## Core Components

### 1. Test Runners (bin/runner.sh)

Executes test cases and collects results. Responsible for:
- Running prompt generation against the LLM via opencode CLI
- Evaluating assertions against outputs
- Calculating metrics
- Collecting and aggregating results

### 2. Assertions Engine (lib/assertions/)

The assertions engine validates LLM outputs against expected criteria using bash functions:

- **contains**: Checks if output contains a specific string (with optional case sensitivity)
- **regex**: Validates output against regex patterns with configurable flags
- **metric**: Validates computed metrics against threshold conditions
- **length_range**: Validates numeric values are within specified ranges
- **field_exists**: Checks if specified fields exist in structured output
- **unique_values**: Validates that values in an array are unique
- **array_length**: Validates array lengths are within specified bounds

The engine provides bash functions that validate assertions and return clear pass/fail results with error messages.

### 3. Metrics Collection (lib/metrics/)

The metrics collection system calculates performance metrics for test execution using bash utilities:

- **token_count**: Token usage tracking via opencode CLI output parsing
- **response_time**: Response time measurement using bash date commands
- **similarity**: Basic similarity scoring (placeholder for future implementation)

The system provides functions to calculate metrics and compare against thresholds.

### 4. Parser Helpers (lib/parser/)

Parser helpers for test case files:

- **parse_yaml.sh**: Uses yq to parse YAML test case files
- **parse_json.sh**: Uses jq to parse JSON test case files
- **load_test_case.sh**: Unified loader that auto-detects format

### 5. Reporters (reporters/)

Output reporters for test results:

- **console.sh**: Color-coded console output with summary
- **json.sh**: JSON output for programmatic consumption
- **junit.sh**: JUnit XML output for CI/CD integration

## Implementation Steps

### Phase 1: Project Setup

1. **Create directory structure**
   - bin/, lib/, lib/parser/, lib/assertions/, lib/metrics/, lib/runner/, reporters/, testdata/
   - Main entry point script in bin/

2. **Set up helper utilities**
   - Source file for common functions
   - Color output utilities
   - Error handling functions

### Phase 2: Test Case Parser

1. **Implement YAML parser**
   - Use yq to extract test cases from YAML files
   - Support nested structures and arrays
   - Handle errors gracefully

2. **Implement JSON parser**
   - Use jq to extract test cases from JSON files
   - Support nested structures and arrays
   - Handle errors gracefully

3. **Create unified loader**
   - Auto-detect file format
   - Return consistent test case format
   - Support batch loading

### Phase 3: Assertion Engine

1. **String assertions**
   - contains: Check substring presence
   - exact: Check exact string match

2. **Pattern assertions**
   - regex: Validate regex patterns
   - case-insensitive option

3. **Structural assertions**
   - field_exists: Check JSON/YAML field presence
   - array_length: Validate array bounds
   - unique_values: Check uniqueness in arrays

4. **Metric assertions**
   - Compare calculated metrics against thresholds

### Phase 4: LLM Integration

1. **opencode CLI integration**
   - Execute prompts via opencode CLI
   - Capture stdout and stderr
   - Handle timeouts and errors
   - Pass temperature, max_tokens, and other parameters

### Phase 5: Metrics Calculation

1. **Basic metrics**
   - Token count tracking
   - Response time measurement

### Phase 6: Test Runner

1. **Core execution engine**
   - Load test cases from files
   - Execute prompts via opencode CLI
   - Run assertions against outputs
   - Calculate metrics
   - Collect results

2. **Result aggregation**
   - Count passed/failed tests
   - Calculate pass rates
   - Generate summary statistics

### Phase 7: Reporting

1. **Console reporter**
   - Color-coded output
   - Per-test results
   - Summary statistics

2. **JSON reporter**
   - Structured output for automation

3. **JUnit XML reporter**
   - CI/CD integration

### Phase 8: Migration Path Documentation

1. **Document bash-to-go mapping**
   - Map bash scripts to Go packages
   - Document data format compatibility
   - Identify migration priorities

## Expected Output Format for Test Results

Test results provide a simple pass/fail outcome with detailed failure information:

- **suite metadata**: Suite identifier, name, execution timestamp
- **summary statistics**: Total tests, passed/failed counts, pass rate
- **detailed test results**: Per-test data including:
  - Test identifier and name
  - Execution status (PASSED/FAILED)
  - Assertion results with type, field/pattern, expected value, and pass/fail status
  - Output text and token usage
  - Failure reasons for failed tests (expected vs actual comparison)

## Bash-to-Go Migration Path

The bash implementation is designed to map cleanly to Go packages:

| Bash Script | Go Package Equivalent |
|-------------|----------------------|
| bin/prompt-tester | cmd/prompt-tester/main.go |
| lib/parser/*.sh | pkg/parser/*.go |
| lib/assertions/*.sh | pkg/assertions/*.go |
| lib/metrics/*.sh | pkg/metrics/*.go |
| lib/runner/runner.sh | pkg/runner/runner.go |
| reporters/*.sh | pkg/reporter/*.go |

Data formats (YAML/JSON test cases) remain identical between implementations, enabling easy migration.



