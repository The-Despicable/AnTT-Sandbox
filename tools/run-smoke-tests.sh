#!/usr/bin/env bash
# Canonical smoke-test harness for AnTT sandbox qualification.
# Invoked once by the workflow. Executes T01 and T02 exactly once each.
# Usage: ./tools/run-smoke-tests.sh <antt-binary-dir> <test-dir> <std-lib-dir> <results-file>
set -euo pipefail

if [ $# -lt 4 ]; then
    echo "Usage: $0 <antt-binary-dir> <test-dir> <std-lib-dir> <results-file>" >&2
    exit 2
fi

ANTT_DIR="$1"
TEST_DIR="$2"
STD_LIB_DIR="$3"
RESULTS_FILE="$4"

export PATH="$ANTT_DIR:$PATH"

ANTT_BIN="$ANTT_DIR/antt"

# Qualification results
QUALIFICATION_PASSED=true
FAILURE_REASON=""

# Cleanup trap for cache directories
cleanup() {
    if [ -n "${SMOKE_CACHE_DIR:-}" ]; then
        rm -rf "$SMOKE_CACHE_DIR"
    fi
}
trap cleanup EXIT

# Write result variable to results file
set_result() {
    local key="$1"
    local value="$2"
    echo "${key}=${value}" >> "$RESULTS_FILE"
}

run_test_once() {
    local test_name="$1"
    local test_file="$2"
    local diagnostics_file="$3"
    local time_log="$4"
    local expected_exit="$5"

    # All human-readable output goes to stderr; only exit code goes to stdout
    echo "=== $test_name ===" >&2
    echo "Test file: $test_file" >&2
    echo "Diagnostics: $diagnostics_file" >&2

    export SMOKE_CACHE_DIR=$(mktemp -d)
    export ANTT_CACHE_DIR="$SMOKE_CACHE_DIR"

    # Execute exactly once, capture exit status without masking
    if timeout --kill-after=5s 60s "$ANTT_BIN" check "$test_file" > "$diagnostics_file" 2>&1; then
        TEST_EXIT=0
    else
        TEST_EXIT=$?
    fi

    echo "$test_name exit: $TEST_EXIT (expected $expected_exit)" >&2
    echo "--- Diagnostics ---" >&2
    cat "$diagnostics_file" >&2
    echo "--- End diagnostics ---" >&2

    # Capture resource measurements from a second execution
    /usr/bin/time -v "$ANTT_BIN" check "$test_file" > /dev/null 2> "$time_log" || true

    # Cleanup cache for this test
    rm -rf "$SMOKE_CACHE_DIR"
    unset ANTT_CACHE_DIR
    unset SMOKE_CACHE_DIR

    # Only exit code goes to stdout (captured by caller)
    echo "$TEST_EXIT"
}

# ---- T01: Valid arithmetic identity ----
T01_DIAGNOSTICS="/tmp/t01-diagnostics.txt"
T01_TIME_LOG="/tmp/t01-time.log"

T01_EXIT=$(run_test_once \
    "T01: Valid arithmetic identity" \
    "$TEST_DIR/tests/T01_ValidArithmetic.antt" \
    "$T01_DIAGNOSTICS" \
    "$T01_TIME_LOG" \
    "0")

set_result "T01_EXIT" "$T01_EXIT"
set_result "T01_DIAGNOSTICS" "$T01_DIAGNOSTICS"
set_result "T01_TIME_LOG" "$T01_TIME_LOG"

if [ "$T01_EXIT" -ne 0 ]; then
    echo "QUALIFICATION FAILED: T01 rejected (exit $T01_EXIT)" >&2
    FAILURE_REASON="T01 rejected with exit $T01_EXIT"
    QUALIFICATION_PASSED=false
fi

echo "" >&2

# ---- T02: Invalid arithmetic proposition ----
T02_DIAGNOSTICS="/tmp/t02-diagnostics.txt"
T02_TIME_LOG="/tmp/t02-time.log"

T02_EXIT=$(run_test_once \
    "T02: Invalid arithmetic proposition" \
    "$TEST_DIR/tests/T02_InvalidProposition.antt" \
    "$T02_DIAGNOSTICS" \
    "$T02_TIME_LOG" \
    "1")

set_result "T02_EXIT" "$T02_EXIT"
set_result "T02_DIAGNOSTICS" "$T02_DIAGNOSTICS"
set_result "T02_TIME_LOG" "$T02_TIME_LOG"

# T02 must be rejected with exit 1 (semantic rejection)
if [ "$T02_EXIT" -eq 0 ]; then
    echo "QUALIFICATION FAILED: T02 accepted (exit $T02_EXIT)" >&2
    FAILURE_REASON="T02 accepted with exit 0 (invalid proof not rejected)"
    QUALIFICATION_PASSED=false
elif [ "$T02_EXIT" -eq 2 ]; then
    echo "QUALIFICATION FAILED: T02 infrastructure failure (exit $T02_EXIT)" >&2
    FAILURE_REASON="T02 infrastructure failure (exit 2)"
    QUALIFICATION_PASSED=false
elif [ "$T02_EXIT" -eq 3 ]; then
    echo "QUALIFICATION FAILED: T02 could not tell (exit $T02_EXIT)" >&2
    FAILURE_REASON="T02 resource limit or internal bug (exit 3)"
    QUALIFICATION_PASSED=false
elif [ "$T02_EXIT" -ne 1 ]; then
    echo "QUALIFICATION FAILED: T02 unexpected exit code ($T02_EXIT)" >&2
    FAILURE_REASON="T02 unexpected exit code $T02_EXIT"
    QUALIFICATION_PASSED=false
fi

# Verify diagnostic contains expected mathematical type-mismatch
if [ "$QUALIFICATION_PASSED" = true ]; then
    if ! grep -qi 'TypeMismatch' "$T02_DIAGNOSTICS"; then
        echo "QUALIFICATION FAILED: T02 diagnostic does not contain TypeMismatch" >&2
        FAILURE_REASON="T02 missing TypeMismatch diagnostic"
        QUALIFICATION_PASSED=false
    fi
fi

echo "" >&2

echo "=== Qualification Result ===" >&2
if [ "$QUALIFICATION_PASSED" = true ]; then
    echo "PASS: T01 accepted (exit 0), T02 rejected (exit 1) with TypeMismatch diagnostic" >&2
    set_result "QUALIFICATION_PASSED" "true"
    exit 0
else
    echo "FAIL: $FAILURE_REASON" >&2
    set_result "QUALIFICATION_PASSED" "false"
    set_result "FAILURE_REASON" "$FAILURE_REASON"
    exit 1
fi