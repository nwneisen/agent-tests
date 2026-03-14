#!/bin/bash
# test_parser.sh - Test script for parser validation

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARSER_DIR="$SCRIPT_DIR/lib/parser"

echo "=========================================="
echo "Testing Parser for New Test Case Format"
echo "=========================================="

# Test YAML parser
echo ""
echo "1. Testing YAML parser with new format..."
echo "-------------------------------------------"
if bash "$PARSER_DIR/parse_yaml.sh" "$SCRIPT_DIR/tests/basic.yaml"; then
    echo "✓ YAML parser test PASSED"
else
    echo "✗ YAML parser test FAILED"
    exit 1
fi

# Test JSON parser
echo ""
echo "2. Testing JSON parser with new format..."
echo "-------------------------------------------"
if bash "$PARSER_DIR/parse_json.sh" "$SCRIPT_DIR/tests/basic.json"; then
    echo "✓ JSON parser test PASSED"
else
    echo "✗ JSON parser test FAILED"
    exit 1
fi

# Test JSON parser with old format
echo ""
echo "3. Testing JSON parser with old format (backward compatibility)..."
echo "-------------------------------------------"
OLD_FORMAT_JSON=$(mktemp)
cat > "$OLD_FORMAT_JSON" << 'EOF'
{
  "test_suite": {
    "agent": "test",
    "name": "Old Format Test",
    "version": "1.0.0"
  },
  "test_cases": [
    {
      "id": "test-old-format",
      "name": "Old format test",
      "input": {
        "prompt": "hello"
      },
      "expected_outputs": {
        "response": "hello world!"
      },
      "assertions": [
        {
          "type": "response",
          "value": "hello world!"
        }
      ]
    }
  ]
}
EOF

if bash "$PARSER_DIR/parse_json.sh" "$OLD_FORMAT_JSON"; then
    echo "✓ Old format JSON parser test PASSED"
else
    echo "✗ Old format JSON parser test FAILED"
    exit 1
fi
rm -f "$OLD_FORMAT_JSON"

# Validate output structure
echo ""
echo "4. Validating output structure..."
echo "-------------------------------------------"
YAML_OUTPUT=$(bash "$PARSER_DIR/parse_yaml.sh" "$SCRIPT_DIR/tests/basic.yaml")

# Check if agent field is present
if echo "$YAML_OUTPUT" | jq -e '.test_suite.agent' >/dev/null 2>&1; then
    echo "✓ Agent field found in output"
else
    echo "✗ Agent field missing in output"
    exit 1
fi

# Check if test_cases array is present
if echo "$YAML_OUTPUT" | jq -e '.test_cases | type == "array"' >/dev/null 2>&1; then
    echo "✓ test_cases array found in output"
else
    echo "✗ test_cases array missing in output"
    exit 1
fi

# Check if new format fields are present (description, prompt, expected)
if echo "$YAML_OUTPUT" | jq -e '.test_cases[0].description and .test_cases[0].prompt and .test_cases[0].expected' >/dev/null 2>&1; then
    echo "✓ New format fields (description, prompt, expected) found in output"
else
    echo "✗ New format fields missing in output"
    exit 1
fi

echo ""
echo "=========================================="
echo "All parser tests PASSED!"
echo "=========================================="