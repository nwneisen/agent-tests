# Design Overview: Bash Unit Test Framework for Prompt Testing

## System Architecture

This document outlines the architectural design of a Bash-based unit test framework for validating LLM prompt outputs. The system follows a modular design with clear separation of concerns.

## Component Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                        Test Input Layer                         │
│  ┌──────────────┐              ┌──────────────┐                │
│  │  YAML Files  │              │  JSON Files  │                │
│  └──────┬───────┘              └──────┬───────┘                │
└─────────┼────────────────────────────┼────────────────────────┘
          │                            │
          ▼                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                        Parser Layer                             │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │              Unified Test Case Loader                   │   │
│  │  ┌──────────────┐    ┌──────────────┐                   │   │
│  │  │ parse_yaml.sh│    │ parse_json.sh│                   │   │
│  │  │   (via yq)   │    │   (via jq)   │                   │   │
│  │  └──────────────┘    └──────────────┘                   │   │
│  └─────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
          │
          ▼
┌─────────────────────────────────────────────────────────────────┐
│                        Runner Layer                             │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                   runner.sh                             │   │
│  │  - Test orchestration                                   │   │
│  │  - Assertion execution                                  │   │
│  │  - Metrics collection                                   │   │
│  └─────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
          │                    │                    │
          ▼                    ▼                    ▼
┌────────────────────┐ ┌────────────────────┐ ┌────────────────────┐
│   Assertions       │ │    Metrics         │ │  LLM Integration   │
│   Engine           │ │    Collection      │ │   (opencode CLI)   │
│ ┌─────────────────┐│ │ ┌─────────────────┐│ │ ┌─────────────────┐│
│ │ contains        ││ │ │ token_count     ││ │ │ prompt execution││
│ │ regex           ││ │ │ response_time   ││ │ │ parameter passing││
│ │ field_exists    ││ │ │ similarity*     ││ │ │ timeout handling││
│ │ array_length    ││ │ └─────────────────┘│ │ └─────────────────┘│
│ │ unique_values   ││ │                                                     │
│ │ length_range    ││ │                                                     │
│ └─────────────────┘│ │                                                     │
└────────────────────┘ └────────────────────┘ └────────────────────┘
          │                    │                    │
          └────────────────────┼────────────────────┘
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│                       Reporter Layer                            │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐      │
│  │ console.sh   │    │ json.sh      │    │ junit.sh     │      │
│  │ (colorized)  │    │ (structured) │    │ (XML output) │      │
│  └──────────────┘    └──────────────┘    └──────────────┘      │
└─────────────────────────────────────────────────────────────────┘
```

## Directory Structure

```
project/
├── bin/
│   └── runner.sh              # Main entry point
├── lib/
│   ├── parser/
│   │   ├── parse_yaml.sh      # YAML parsing via yq
│   │   ├── parse_json.sh      # JSON parsing via jq
│   │   └── load_test_case.sh  # Unified loader
│   ├── assertions/
│   │   ├── contains.sh        # Substring validation
│   │   ├── regex.sh           # Pattern matching
│   │   ├── field_exists.sh    # Field presence check
│   │   ├── array_length.sh    # Array bounds validation
│   │   ├── unique_values.sh   # Uniqueness validation
│   │   └── length_range.sh    # Numeric range validation
│   ├── metrics/
│   │   ├── token_count.sh     # Token usage tracking
│   │   ├── response_time.sh   # Timing measurements
│   │   └── similarity.sh      # Similarity scoring (placeholder)
│   └── runner/
│       └── runner.sh          # Core execution engine
├── reporters/
│   ├── console.sh             # Color-coded terminal output
│   ├── json.sh                # JSON structured output
│   └── junit.sh               # JUnit XML for CI/CD
├── testdata/
│   └── [test case files]      # YAML/JSON test definitions
└── lib/
    ├── colors.sh              # Color output utilities
    └── common.sh              # Shared functions
```

## Data Flow

1. **Input Phase**: Test cases are loaded from YAML or JSON files via the unified loader
2. **Parsing Phase**: Files are parsed using appropriate tools (yq for YAML, jq for JSON)
3. **Execution Phase**: Runner orchestrates test execution:
   - Invoke opencode CLI with prompt parameters
   - Capture LLM response
   - Run assertions against response
   - Collect metrics
4. **Reporting Phase**: Results are formatted and output via selected reporter

## Design Principles

### 1. Tool-First Approach
- Leverage existing command-line tools (jq, yq, date)
- Avoid reinventing parsing/validation logic
- Maintain compatibility with existing workflows

### 2. Clear Separation of Concerns
- Parser handles input format conversion
- Assertions engine validates output structure/content
- Metrics collection measures performance
- Reporters format output for different audiences

### 3. Migration-Ready Architecture
- Modular design enables direct mapping to Go packages
- Data formats remain consistent across implementations
- Clear boundaries between components simplify refactoring

### 4. Simple Pass/Fail Model
- Deterministic validation outcomes
- Clear error messages for failures
- Aggregated statistics for overall assessment

## Test Case Schema

### YAML Format
```yaml
test_suite:
  name: string                    # Suite identifier
  description: string             # Human-readable description
  version: string                 # Version identifier
  test_cases:
    - id: string                  # Unique test ID
      name: string                # Test description
      input:
        prompt: string            # Prompt text
        parameters:
          temperature: float      # LLM temperature
          max_tokens: int         # Token limit
      validations:
        assertions:
          - type: string          # Assertion type
            field: string         # Target field
            [additional params]
        metrics:
          - name: string          # Metric name
            target_min: float     # Minimum threshold
            target_max: float     # Maximum threshold
```

### JSON Format
Equivalent structure using JSON syntax with the same logical organization.

## Assertion Types

| Type | Description | Use Case |
|------|-------------|----------|
| contains | Substring presence check | Verify key phrases |
| regex | Pattern matching | Validate format/structure |
| field_exists | JSON field presence | Ensure required fields |
| array_length | Array size bounds | Validate response complexity |
| unique_values | Uniqueness in arrays | Prevent duplicates |
| length_range | Numeric range validation | Measure output size |
| metric | Custom metric thresholds | Performance validation |

## Metrics System

### Built-in Metrics
- **token_count**: Total tokens used (input + output)
- **response_time**: Time from prompt to response
- **similarity**: Text similarity scoring (future implementation)

### Custom Metrics
- Support for user-defined metric calculations
- Threshold-based pass/fail evaluation
- Manual review flags for subjective criteria

## Reporting Formats

### Console Reporter
- Real-time color-coded output (green/pass, red/fail)
- Per-test detailed results
- Final summary with pass rate

### JSON Reporter
- Structured output for programmatic consumption
- Compatible with CI/CD pipelines
- Enables custom analysis tools

### JUnit Reporter
- XML format for CI/CD integration
- Compatible with Jenkins, GitHub Actions
- Enables trend analysis over time

## Migration Path to Go

The bash implementation is designed as a stepping stone to a Go-based system:

| Bash Component | Go Equivalent |
|----------------|---------------|
| bin/runner.sh | cmd/prompt-tester/main.go |
| lib/parser/*.sh | pkg/parser/*.go |
| lib/assertions/*.sh | pkg/assertions/*.go |
| lib/metrics/*.sh | pkg/metrics/*.go |
| reporters/*.sh | pkg/reporter/*.go |

**Key Benefits:**
- Identical test case formats (YAML/JSON)
- Same assertion logic, different implementation
- Easier parallelization and performance
- Better type safety and IDE support

## Extensibility

### Adding New Assertion Types
1. Create new file in `lib/assertions/`
2. Implement validation logic
3. Update runner to call new assertion
4. Document in test case schema

### Adding New Reporters
1. Create new file in `reporters/`
2. Implement output formatting
3. Update runner to support reporter selection
4. Add CLI flag for reporter choice

### Adding New Metrics
1. Create new file in `lib/metrics/`
2. Implement calculation logic
3. Integrate with assertion engine
4. Add to test case schema

## Error Handling

- **Parser errors**: Clear messages about file format issues
- **Assertion failures**: Detailed comparison of expected vs actual
- **LLM errors**: Timeout handling, connection failures
- **System errors**: Graceful degradation with summary output

## Future Enhancements

1. **Similarity scoring**: Implement semantic similarity metrics
2. **Parallel execution**: Run multiple tests concurrently
3. **Caching**: Cache LLM responses for reproducible tests
4. **Template support**: Parameterized test cases
5. **Custom metrics**: Plugin system for metric definitions
6. **Go migration**: Full implementation in Go with same interface