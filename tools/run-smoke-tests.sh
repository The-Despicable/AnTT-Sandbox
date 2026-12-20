#!/usr/bin/env bash
# Manifest-driven smoke-test harness for AnTT build qualification.
#
# Usage: run-smoke-tests.sh <antt-binary-dir> <project-dir> <results-file> <summary-file> <manifest-file>
#
# Exit-code contract assumed for "antt check" (source: antt/docs/primer.md section 2.5):
#   0 = accepted, 1 = rejected, anything else = infrastructure failure
#   (including 124 timeout and 137 killed).
# Harness exit codes:
#   0 = every planned run passed; 1 = semantic failure; 2 = infrastructure failure;
#   3 = usage, setup or manifest error.
set -euo pipefail

usage() {
    echo "Usage: $0 <antt-binary-dir> <project-dir> <results-file> <summary-file> <manifest-file>" >&2
    exit 3
}

[ $# -eq 5 ] || usage

# Resolve every path to an absolute path BEFORE changing directory.
ANTT_DIR=$(realpath -m -- "$1")
PROJECT_DIR=$(realpath -m -- "$2")
RESULTS_FILE=$(realpath -m -- "$3")
SUMMARY_FILE=$(realpath -m -- "$4")
MANIFEST_FILE=$(realpath -m -- "$5")
ANTT_BIN="$ANTT_DIR/antt"

[ -x "$ANTT_BIN" ] || { echo "antt binary not found or not executable: $ANTT_BIN" >&2; exit 3; }
[ -f "$MANIFEST_FILE" ] || { echo "manifest not found: $MANIFEST_FILE" >&2; exit 3; }
[ -f "$PROJECT_DIR/antt-project.json" ] || { echo "project config not found: $PROJECT_DIR/antt-project.json" >&2; exit 3; }
[ -d "$PROJECT_DIR/tests" ] || { echo "tests directory not found: $PROJECT_DIR/tests" >&2; exit 3; }

: > "$RESULTS_FILE"
: > "$SUMMARY_FILE"

set_result() {
    printf '%s=%s\n' "$1" "$2" >> "$RESULTS_FILE"
}

summary_line() {
    printf '%s\n' "$1" >> "$SUMMARY_FILE"
}

fail_setup() {
    echo "$1" >&2
    summary_line "SETUP_ERROR: $1"
    set_result "QUALIFICATION_PASSED" "false"
    set_result "PASS_COUNT" "0"
    set_result "FAIL_SEMANTIC_COUNT" "0"
    set_result "FAIL_INFRA_COUNT" "0"
    set_result "PLANNED_RUNS" "0"
    exit 3
}

contains_value() {
    local needle="$1"
    shift
    local item
    for item in "$@"; do
        if [ "$item" = "$needle" ]; then
            return 0
        fi
    done
    return 1
}

export PATH="$ANTT_DIR:$PATH"

PLAN_FILE=$(mktemp)
CACHE_ROOT=$(mktemp -d)
trap 'rm -rf "$CACHE_ROOT"; rm -f "$PLAN_FILE"' EXIT

# Run from the project directory so that project discovery never picks up
# an unrelated antt-project.json from the caller's working directory.
cd "$PROJECT_DIR"

# Validate the manifest and flatten it into a plan. Fields are separated by the
# ASCII unit separator (0x1f), which the validator forbids inside field values.
if ! python3 - "$MANIFEST_FILE" "$PROJECT_DIR/tests" > "$PLAN_FILE" 2> "$CACHE_ROOT/manifest-errors.txt" <<'PY'
import json
import os
import re
import sys

SEP = "\x1f"
manifest_path, tests_dir = sys.argv[1], sys.argv[2]


def fail(message):
    print("MANIFEST_ERROR: " + message, file=sys.stderr)
    sys.exit(4)


def text_field(test, key, required=False, pattern=None):
    label = test.get("id", "?")
    value = test.get(key, "")
    if not isinstance(value, str):
        fail(f"{label}: {key} must be a string")
    if required and not value:
        fail(f"{label}: {key} is required")
    if any(ch in value for ch in (SEP, "\n", "\r", "\x00")):
        fail(f"{label}: {key} contains a forbidden control character")
    if pattern and value and not re.fullmatch(pattern, value):
        fail(f"{label}: {key} does not match {pattern}")
    return value


try:
    with open(manifest_path, encoding="utf-8") as handle:
        manifest = json.load(handle)
except (OSError, ValueError) as error:
    fail(f"cannot read manifest: {error}")

tests = manifest.get("tests") if isinstance(manifest, dict) else None
if not isinstance(tests, list) or not tests:
    fail("manifest must contain a non-empty 'tests' list")

seen_ids = set()
seen_files = set()
rows = []

for test in tests:
    if not isinstance(test, dict):
        fail("every test entry must be an object")

    test_id = text_field(test, "id", required=True, pattern=r"[A-Z][A-Z0-9_]*")
    if test_id in seen_ids:
        fail(f"duplicate test id {test_id}")
    seen_ids.add(test_id)

    file_name = text_field(test, "file", required=True, pattern=r"[A-Za-z0-9_.-]+\.antt")
    if file_name == "Lib.antt":
        fail(f"{test_id}: Lib.antt is the module index, not a test")
    if file_name in seen_files:
        fail(f"{test_id}: file {file_name} is listed twice")
    seen_files.add(file_name)

    expected = text_field(test, "expected", required=True)
    if expected not in ("accept", "reject", "known_accept"):
        fail(f"{test_id}: expected must be accept, reject or known_accept (got {expected!r})")

    error_class = text_field(test, "error_class")
    message_contains = text_field(test, "msg_contains")
    rationale = text_field(test, "rationale", required=True)
    known_issue = text_field(test, "known_issue")
    if expected == "known_accept" and not known_issue:
        fail(f"{test_id}: known_accept requires a known_issue pointer to upstream documentation")
    if expected != "known_accept" and known_issue:
        fail(f"{test_id}: known_issue is only valid with expected known_accept")

    flags = test.get("flags", [])
    if not isinstance(flags, list) or not all(
        isinstance(flag, str) and re.fullmatch(r"--?[A-Za-z0-9][A-Za-z0-9_.=-]*", flag)
        for flag in flags
    ):
        fail(f"{test_id}: flags must be a list of simple command-line flags")

    runs = test.get("runs", 1)
    if not isinstance(runs, int) or isinstance(runs, bool) or not 1 <= runs <= 5:
        fail(f"{test_id}: runs must be an integer from 1 to 5")

    shared_cache = test.get("shared_cache", False)
    if not isinstance(shared_cache, bool):
        fail(f"{test_id}: shared_cache must be a boolean")

    default_allowed = [1] if expected == "reject" else [0]
    allowed = test.get("allowed_exits", default_allowed)
    if (
        not isinstance(allowed, list)
        or not allowed
        or not all(isinstance(code, int) and not isinstance(code, bool) and 0 <= code <= 255 for code in allowed)
    ):
        fail(f"{test_id}: allowed_exits must be a non-empty list of integers from 0 to 255")
    if expected == "reject" and 0 in allowed:
        fail(f"{test_id}: a reject test must not allow exit code 0")
    if expected in ("accept", "known_accept") and allowed != [0]:
        fail(f"{test_id}: an accept test must allow exactly [0]")

    rows.append([
        test_id,
        file_name,
        expected,
        error_class,
        ",".join(flags),
        str(runs),
        "true" if shared_cache else "false",
        message_contains,
        ",".join(str(code) for code in allowed),
        known_issue,
        rationale,
    ])

try:
    on_disk = {
        name for name in os.listdir(tests_dir)
        if name.endswith(".antt") and name != "Lib.antt"
    }
except OSError as error:
    fail(f"cannot list tests directory: {error}")

if on_disk != seen_files:
    fail(
        "manifest and tests directory disagree: only on disk="
        + str(sorted(on_disk - seen_files))
        + ", only in manifest="
        + str(sorted(seen_files - on_disk))
    )

for row in rows:
    print(SEP.join(row))
PY
then
    fail_setup "manifest validation failed: $(tr '\n' ' ' < "$CACHE_ROOT/manifest-errors.txt")"
fi

semantic_failures=0
infra_failures=0
passes=0
planned_runs=0
known_accept_runs=0

while IFS=$'\x1f' read -r test_id test_file expected error_class flags_csv run_count shared_cache message_contains allowed_csv known_issue rationale; do
    flag_list=()
    if [ -n "$flags_csv" ]; then
        IFS=',' read -r -a flag_list <<< "$flags_csv"
    fi
    IFS=',' read -r -a allowed_list <<< "$allowed_csv"

    planned_runs=$((planned_runs + run_count))

    summary_line "=== $test_id ($test_file) ==="
    summary_line "Expected: $expected; error class: ${error_class:-none}; runs: $run_count; shared cache: $shared_cache"
    if [ -n "$known_issue" ]; then
        summary_line "Known issue: $known_issue"
    fi
    summary_line "Rationale: $rationale"

    test_file_path="$PROJECT_DIR/tests/$test_file"
    if [ ! -f "$test_file_path" ]; then
        summary_line "FAIL_INFRA: test file missing: $test_file_path"
        infra_failures=$((infra_failures + run_count))
        set_result "${test_id}_OUTCOME" "FAIL_INFRA"
        continue
    fi

    shared_dir="$CACHE_ROOT/cache_$test_id"
    if [ "$shared_cache" = "true" ]; then
        mkdir -p "$shared_dir"
    fi

    first_exit=""
    run_index=1
    while [ "$run_index" -le "$run_count" ]; do
        if [ "$shared_cache" = "true" ]; then
            cache_dir="$shared_dir"
        else
            cache_dir="$CACHE_ROOT/cache_${test_id}_${run_index}"
            mkdir -p "$cache_dir"
        fi

        diagnostics="/tmp/${test_id}-run${run_index}-diagnostics.txt"
        time_log="/tmp/${test_id}-run${run_index}-time.log"

        test_exit=0
        set +e
        ANTT_CACHE_DIR="$cache_dir" /usr/bin/time -o "$time_log" -v \
            timeout --kill-after=5s 60s \
            "$ANTT_BIN" check "${flag_list[@]}" "$test_file_path" \
            > "$diagnostics" 2>&1 < /dev/null
        test_exit=$?
        set -e

        wall_clock=$(grep 'Elapsed (wall clock) time' "$time_log" 2>/dev/null | sed 's/.*: //' | tr -d '[:space:]' || true)
        [ -n "$wall_clock" ] || wall_clock="unknown"
        peak_rss=$(grep 'Maximum resident set size' "$time_log" 2>/dev/null | awk '{print $NF}' || true)
        [ -n "$peak_rss" ] || peak_rss="0"

        outcome="PASS"
        reason=""
        if ! contains_value "$test_exit" "${allowed_list[@]}"; then
            if [ "$test_exit" -ge 2 ]; then
                outcome="FAIL_INFRA"
                reason="exit $test_exit is not a verdict (crash, timeout or tool error)"
            elif [ "$expected" = "known_accept" ]; then
                outcome="FAIL_SEMANTIC"
                reason="documented hole is now rejected; update the manifest (known_issue: $known_issue)"
            else
                outcome="FAIL_SEMANTIC"
                reason="exit $test_exit contradicts expected '$expected'"
            fi
        fi

        if [ "$outcome" = "PASS" ] && [ -n "$error_class" ]; then
            if ! grep -Fqi -- "$error_class" "$diagnostics"; then
                outcome="FAIL_SEMANTIC"
                reason="missing expected error class: $error_class"
            fi
        fi
        if [ "$outcome" = "PASS" ] && [ -n "$message_contains" ]; then
            if ! grep -Fq -- "$message_contains" "$diagnostics"; then
                outcome="FAIL_SEMANTIC"
                reason="missing expected message: $message_contains"
            fi
        fi
        if [ "$outcome" = "PASS" ] && [ -n "$first_exit" ] && [ "$test_exit" != "$first_exit" ]; then
            outcome="FAIL_SEMANTIC"
            reason="verdicts differ between runs: $first_exit vs $test_exit"
        fi
        if [ -z "$first_exit" ]; then
            first_exit="$test_exit"
        fi

        set_result "${test_id}_RUN${run_index}_EXIT" "$test_exit"
        set_result "${test_id}_RUN${run_index}_OUTCOME" "$outcome"
        set_result "${test_id}_RUN${run_index}_WALL_CLOCK" "$wall_clock"
        set_result "${test_id}_RUN${run_index}_PEAK_RSS_KB" "$peak_rss"

        summary_line "Run $run_index: exit=$test_exit outcome=$outcome wall=$wall_clock peak_rss_kb=$peak_rss"
        if [ -n "$reason" ]; then
            summary_line "Reason: $reason"
        fi
        summary_line "--- diagnostics (run $run_index) ---"
        sed 's/^/    /' "$diagnostics" >> "$SUMMARY_FILE"
        summary_line "--- end diagnostics ---"

        case "$outcome" in
            PASS)
                passes=$((passes + 1))
                if [ "$expected" = "known_accept" ]; then
                    known_accept_runs=$((known_accept_runs + 1))
                fi
                ;;
            FAIL_SEMANTIC) semantic_failures=$((semantic_failures + 1)) ;;
            *) infra_failures=$((infra_failures + 1)) ;;
        esac

        run_index=$((run_index + 1))
    done
done < "$PLAN_FILE"

qualification="false"
if [ "$semantic_failures" -eq 0 ] && [ "$infra_failures" -eq 0 ] \
    && [ "$planned_runs" -gt 0 ] && [ "$passes" -eq "$planned_runs" ]; then
    qualification="true"
fi

set_result "QUALIFICATION_PASSED" "$qualification"
set_result "PASS_COUNT" "$passes"
set_result "FAIL_SEMANTIC_COUNT" "$semantic_failures"
set_result "FAIL_INFRA_COUNT" "$infra_failures"
set_result "PLANNED_RUNS" "$planned_runs"
set_result "KNOWN_ACCEPT_RUNS" "$known_accept_runs"

summary_line ""
summary_line "Qualification passed: $qualification"
summary_line "PASS=$passes PLANNED=$planned_runs FAIL_SEMANTIC=$semantic_failures FAIL_INFRA=$infra_failures KNOWN_ACCEPT_RUNS=$known_accept_runs"
summary_line "These tests qualify a build; they do not establish kernel soundness."

if [ "$semantic_failures" -gt 0 ]; then
    exit 1
fi
if [ "$infra_failures" -gt 0 ]; then
    exit 2
fi
if [ "$qualification" != "true" ]; then
    exit 2
fi
exit 0
