#!/bin/bash
set -euo pipefail

cd /home/nick/code/agent-test

echo "Testing YAML parser..."
bash lib/parser/parse_yaml.sh tests/basic.yaml

echo ""
echo "Testing JSON parser..."
bash lib/parser/parse_json.sh tests/basic.json

echo ""
echo "Testing old format JSON (backward compatibility)..."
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

bash lib/parser/parse_json.sh "$OLD_FORMAT_JSON"
rm -f "$OLD_FORMAT_JSON"

echo ""
echo "All tests completed!"