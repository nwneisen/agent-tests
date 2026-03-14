# Test Case Files

This directory contains sample test files demonstrating the new simplified test case format for the prompt-tester framework.

## New Test Case Format

The new format simplifies test case creation by:
- Specifying the agent at the root level
- Using a flat structure for test cases (description, prompt, expected)
- Supporting both exact string matching and regex patterns
- Preserving whitespace for accurate comparisons

### Basic Structure

```yaml
agent: <agent-name>

test_cases:
  - description: "Test description"
    prompt: "Your prompt text"
    expected: "Expected response"
```

## Assertion Types

### 1. Exact String Matching

For exact string matches, simply provide the expected text:

```yaml
  - description: "Greeting test"
    prompt: "hello"
    expected: "hello world!"
```

The test will pass only if the response exactly matches `"hello world!"` (including whitespace).

### 2. Regex Pattern Matching

For flexible pattern matching, enclose the regex pattern in forward slashes:

```yaml
  - description: "Greeting variations"
    prompt: "hi"
    expected: "/^hello|hi|hey/"
```

The test will pass if the response matches the regex pattern.

#### Regex Examples

- **Numeric values**: `/^[0-9]+$/`
- **Email format**: `/^[a-z]+@[a-z]+\.[a-z]+$/`
- **Sentence structure**: `/^[A-Z][a-z]+[.!?]$/`
- **Date format**: `/^\d{4}-\d{2}-\d{2}$/`

## Sample Files

### basic.yaml

Basic test cases with exact string matching:

```yaml
agent: test

test_cases:
  - description: "Basic greeting test"
    prompt: "hello"
    expected: "hello world!"
  
  - description: "Regex test"
    prompt: "tell me about cats"
    expected: "/cat|feline/"
```

### regex.yaml

Test cases demonstrating regex pattern matching:

```yaml
agent: test

test_cases:
  - description: "Test exact greeting match"
    prompt: "hello"
    expected: "hello world!"
  
  - description: "Test regex pattern"
    prompt: "hi"
    expected: "/^hello|hi|hey/"
```

### edge_cases.yaml

Test cases with edge cases (empty strings, special characters, whitespace):

```yaml
agent: test

test_cases:
  - description: "Test empty string"
    prompt: "say nothing"
    expected: ""
  
  - description: "Test special characters"
    prompt: "generate special chars"
    expected: "!@#$%^&*()"
  
  - description: "Test whitespace preservation"
    prompt: "add spaces"
    expected: "  leading and trailing  "
```

## Running Tests

Run all test files in the directory:

```bash
./bin/prompt-tester -f tests/basic.yaml -v
./bin/prompt-tester -f tests/regex.yaml -v
./bin/prompt-tester -f tests/edge_cases.yaml -v
```

## Best Practices

1. **Use descriptive descriptions**: Make test descriptions clear and specific
2. **Choose appropriate assertion type**: Use exact match for precise responses, regex for patterns
3. **Preserve whitespace**: Be aware that whitespace is significant in comparisons
4. **Test edge cases**: Include tests for empty strings, special characters, and whitespace
5. **Keep tests simple**: Each test should validate a single aspect of the response

## Backward Compatibility

The old format is still supported (deprecated but functional). You can continue using it while migrating to the new format:

```yaml
# Old format (still works)
test_suite:
  name: "My Test Suite"

test_cases:
  - id: "TEST-001"
    name: "Test name"
    input:
      prompt: "Your prompt"
    expected_outputs:
      response: "Expected response"
```