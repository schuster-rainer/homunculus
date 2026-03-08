#!/bin/bash
# Donjure test runner — errors-only output for fast debugging
# Usage: ./test/donjure/run_tests.sh [filter]
# Examples:
#   ./test/donjure/run_tests.sh              # all tests
#   ./test/donjure/run_tests.sh phase2       # only phase2
#   ./test/donjure/run_tests.sh bootstrap    # only bootstrap

FILTER="${1:-}"
ARGS=""

if [ -n "$FILTER" ]; then
  ARGS="--plain-name $FILTER"
fi

flutter test test/donjure/ $ARGS 2>&1 | grep -E "^\d.*-\d|FAIL|ERROR|failed to load|Some tests failed|All tests passed|^\s+Expected:|^\s+Actual:|reason:" | head -50
