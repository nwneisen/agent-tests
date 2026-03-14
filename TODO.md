# TODO: Bash Implementation

## Epic #1: Project Setup
**Status**: completed
**Description**: Initialize bash project structure and create necessary directories

### Tasks:
[x] 1.1 Create project directory structure
   prompt: Create the basic directory structure for the bash-based prompt tester framework including bin/, lib/, lib/parser/, lib/assertions/, lib/metrics/, lib/runner/, reporters/, and testdata/ directories.

[x] 1.2 Create main entry point script
    prompt: Create the main bash entry point script in bin/ that handles command-line argument parsing and routes to appropriate functions.
    completed: 2026-03-13

## Epic #2: Test Case Parser
**Status**: completed
**Description**: Implement YAML and JSON test case file parsing in bash

### Tasks:
[x] 2.1 Create YAML parser helper
    prompt: Create a bash script that uses yq or similar tools to parse YAML test case files and extract test metadata, prompts, expected outputs, and criteria.
    completed: 2026-03-13

[x] 2.2 Create JSON parser helper
    prompt: Create a bash script that uses jq to parse JSON test case files and extract test metadata, prompts, expected outputs, and criteria.
    completed: 2026-03-13

[x] 2.3 Create unified test case loader
   prompt: Create a unified loader that detects file format (YAML/JSON) and uses the appropriate parser, returning test cases in a consistent format.
   completed: 2026-03-13

## Epic #3: Assertion Engine
**Status**: completed
**Description**: Implement assertion types for validating LLM outputs

### Tasks:
[x] 3.1 Create string equality assertion
    prompt: Create a bash function that performs exact string comparison between actual and expected outputs.
    completed: 2026-03-13

[x] 3.2 Create regex pattern assertion
   prompt: Create a bash function that validates if actual output matches a given regex pattern.
   completed: 2026-03-13

[x] 3.3 Create substring assertion
    prompt: Create a bash function that checks if the actual output contains a required substring.
    completed: 2026-03-13

[x] 3.4 Create JSON structure assertion
     prompt: Create a bash function that validates JSON structure and key values in the actual output.
     completed: 2026-03-13

[x] 3.5 Create metrics-based assertion
     prompt: Create a bash function that validates numeric metrics (similarity scores, etc.) against thresholds.
     completed: 2026-03-13

## Epic #4: Metrics Calculation
**Status**: completed
**Description**: Implement metrics calculation for test results

### Tasks:
[x] 4.1 Create pass/fail metric calculator
     prompt: Create a bash function that calculates pass/fail rates based on assertion results.
     completed: 2026-03-13

[x] 4.2 Create execution time metric calculator
   prompt: Create a bash function that measures and reports test execution times.
   completed: 2026-03-13

## Epic #5: Test Runner
**Status**: completed
**Description**: Implement the core test execution engine

### Tasks:
[x] 5.1 Create test case executor
      prompt: Create a bash function that loads test cases from files and executes them against the assertion engine.
      completed: 2026-03-14

[x] 5.2 Fix code changes from parallel execution attempt
     prompt: Review and revert any code changes made during the parallel execution attempt. Ensure the test runner works correctly with sequential execution only.
     completed: 2026-03-13

[x] 5.3 Create test result aggregator
      prompt: Create a bash function that collects results from all test cases and prepares summary statistics.
      completed: 2026-03-13

## Epic #6: Reporters
**Status**: completed
**Description**: Implement output reporting for test results

### Tasks:
[x] 6.1 Create console reporter
    prompt: Create a bash script that outputs test results to the console with color coding and summary statistics.
    completed: 2026-03-13

[x] 6.2 Create JSON reporter
    prompt: Create a bash script that outputs test results in JSON format for programmatic consumption.
    completed: 2026-03-13

[x] 6.3 Create JUnit XML reporter
    prompt: Create a bash script that outputs test results in JUnit XML format for CI/CD integration.
    completed: 2026-03-13

## Epic #7: Integration and Migration Path
**Status**: in_progress
**Description**: Ensure bash implementation can be migrated to Go

### Tasks:
[x] 7.1 Document bash-to-go mapping
    prompt: Create documentation that maps bash scripts to their corresponding Go package equivalents for future migration.
    completed: 2026-03-13

[ ] 7.2 Create Go interface compatibility layer
    prompt: Create bash scripts that output data in formats compatible with Go struct definitions.
    status: in_progress

[ ] 7.3 Validate test case format compatibility
    prompt: Verify that YAML/JSON test case formats work identically in both bash and Go implementations.
    status: in_progress

