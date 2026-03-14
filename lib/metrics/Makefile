.PHONY: test test-quick test-unit clean help

# Default test target
test: test-quick

# Run all tests
test-quick:
	@echo "Running pass/fail metrics calculator tests..."
	@bash $(CURDIR)/calculate_pass_fail.sh

# Run a specific test case (usage: make test-case TEST_CASE=1)
test-case:
	@echo "Running test case $(TEST_CASE)..."
	@bash -c '\
		if [ "$(TEST_CASE)" = "1" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_pass_fail_metrics 15 3; \
		elif [ "$(TEST_CASE)" = "2" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_pass_fail_metrics 10 0; \
		elif [ "$(TEST_CASE)" = "3" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_pass_fail_metrics 0 10; \
		elif [ "$(TEST_CASE)" = "4" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_pass_fail_metrics 0 0; \
		elif [ "$(TEST_CASE)" = "5" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_pass_fail_metrics 5 2 10; \
		elif [ "$(TEST_CASE)" = "6" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_pass_fail_metrics 7 3 "" 8; \
		elif [ "$(TEST_CASE)" = "7" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_confidence_interval 90 10 95; \
		elif [ "$(TEST_CASE)" = "8" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && calculate_weighted_metrics "passed:15.5,failed:4.5"; \
		elif [ "$(TEST_CASE)" = "9" ]; then \
			source $(CURDIR)/calculate_pass_fail.sh && export_metrics_json 18 2; \
		else \
			echo "Unknown test case: $(TEST_CASE)"; \
			exit 1; \
		fi'

# Unit tests (programmatic testing)
test-unit:
	@echo "Running unit tests via script's built-in test suite..."
	@bash $(CURDIR)/calculate_pass_fail.sh

# Check syntax
syntax-check:
	@echo "Checking bash syntax..."
	@bash -n $(CURDIR)/calculate_pass_fail.sh && echo "Syntax OK"

# Run tests with coverage
test-coverage:
	@echo "Running tests with verbose output..."
	@bash -c 'source $(CURDIR)/calculate_pass_fail.sh; calculate_pass_fail_metrics 15 3 "" "" "true"'

# Help
help:
	@echo "Makefile for pass/fail metrics calculator"
	@echo ""
	@echo "Targets:"
	@echo "  test         - Run all tests (quick)"
	@echo "  test-quick   - Run all tests"
	@echo "  test-unit    - Run unit tests"
	@echo "  test-case N  - Run specific test case (1-9)"
	@echo "  syntax-check - Check bash syntax"
	@echo "  test-coverage - Run tests with verbose output"
	@echo "  help         - Show this help message"