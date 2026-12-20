#!/usr/bin/env bash
# Manifest-driven smoke-test harness for AnTT build qualification.
# Executes every test exactly once per configured run, capturing diagnostics and
# resource measurements in that same execution.
# Usage: run-smoke-tests.sh <antt-binary-dir> <project-dir> <results-file> <summary-file> <manifest-file>
set -euo pipefail

usage() {
    echo "Usage: $0 <antt-binary-dir> <project-dir> <results-file> <summary-file> <manifest-file>" >&2
    exit 3
}

[ $# -eq 5 ] || usage

ANTT_DIR="$1"
PROJECT_DIR="$2"
RESULTS_FILE="$3"
SUMMARY_FILE="$4"
MANIFEST_FILE="$5"

ANTT_BIN="$ANTT_DIR/antt"

if [ ! -x "$ANTT_BIN" ]; then
    echo "antt binary not found or not executable: $ANTT_BIN" >&2
    exit 3
fi
if [ ! -f "$MANIFEST_FILE" ]; then
    echo "manifest not found: $MANIFEST_FILE" >&2
    exit 3
fi
if [ ! -f "$PROJECT_DIR/antt-project.json" ]; then
    echo "project config not found: $PROJECT_DIR/antt-project.json" >&2
    exit 3
fi

export PATH="$ANTT_DIR:$PATH"

PLAN_FILE=$(mktemp)
CACHE_ROOT=$(mktemp -d)
trap 'rm -rf "$CACHE_ROOT"; rm -f "$PLAN_FILE"' EXIT

: > "$RESULTS_FILE"
: > "$SUMMARY_FILE"

set_result() {
    printf '%s=%s\n' "$1" "$2" >> "$RESULTS_FILE"
}

summary_line() {
    printf '%s\n' "$1" >> "$SUMMARY_FILE"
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

# Flatten the JSON manifest into a tab-separated plan. Python is present on the
# GitHub-hosted Ubuntu runner; no AnTT syntax is invented here.
python3 - "$MANIFEST_FILE" > "$PLAN_FILE" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    manifest = json.load(handle)

for test in manifest["tests"]:
    row = [
        test["id"],
        test["file"],
        test["expected"],
        test.get("error_class", ""),
        ",".join(test.get("flags", [])),
        str(test.get("runs", 1)),
        "true" if test.get("shared_cache") else "false",
        test.get("msg_contains", ""),
        ",".join(str(code) for code in test.get("allowed_exits", [0, 1])),
        test.get("rationale", "").replace("|", "/").replace("\n", " "),
    ]
    print("|".join(row))
PY

semantic_failures=0
infra_failures=0
passes=0

while IFS='|' read -r test_id test_file expected error_class flags_csv runs_csv shared_csv message_contains allowed_csv rationale; do
    [ -n "$test_id" ] || continue

    flag_list=()
    if [ -n "$flags_csv" ]; then
        IFS=',' read -r -a flag_list <<< "$flags_csv"
    fi

    allowed_list=()
    if [ -n "$allowed_csv" ]; then
        IFS=',' read -r -a allowed_list <<< "$allowed_csv"
    fi

    run_count="$runs_csv"
    shared_cache="$shared_csv"

    summary_line "=== $test_id ($test_file) ==="
    summary_line "Expected: $expected; error class: ${error_class:-none}; runs: $run_count; shared cache: $shared_cache"
    summary_line "Rationale: $rationale"

    first_exit=""
    test_file_path="$PROJECT_DIR/tests/$test_file"
    if [ ! -f "$test_file_path" ]; then
        summary_line "FAIL_INFRA: test file missing: $test_file_path"
        infra_failures=$((infra_failures + 1))
        set_result "${test_id}_OUTCOME" "FAIL_INFRA"
        continue
    fi

    shared_dir="$CACHE_ROOT/cache_$test_id"
    if [ "$shared_cache" = "true" ]; then
        mkdir -p "$shared_dir"
    fi

    run_index=1
    while [ "$run_index" -le "$run_count" ]; do
        if [ "$shared_cache" = "true" ]; then
            cache_dir="$shared_dir"
        else
            cache_dir="$CACHE_ROOT/cache_${test_id}_${run_index}"
            mkdir -p "$cache_dir"
        fi
        export ANTT_CACHE_DIR="$cache_dir"

        diagnostics="/tmp/${test_id}-run${run_index}-diagnostics.txt"
        time_log="/tmp/${test_id}-run${run_index}-time.log"
        test_exit=0
        set +e
        /usr/bin/time -o "$time_log" -v timeout --kill-after=5s 60s \
            "$ANTT_BIN" check "${flag_list[@]}" "$test_file_path" > "$diagnostics" 2>&1
        test_exit=$?
        set -e
        unset ANTT_CACHE_DIR

        wall_clock=$(grep 'Elapsed (wall clock) time' "$time_log" 2>/dev/null | sed 's/.*: //' | tr -d '[:space:]' || true)
        [ -n "$wall_clock" ] || wall_clock="unknown"
        peak_rss=$(grep 'Maximum resident set size' "$time_log" 2>/dev/null | awk '{print $NF}' || true)
        [ -n "$peak_rss" ] || peak_rss="0"

        outcome="PASS"
        if ! contains_value "$test_exit" "${allowed_list[@]}"; then
            if [ "$test_exit" -eq 2 ] || [ "$test_exit" -eq 3 ] || [ "$test_exit" -eq 124 ] || [ "$test_exit" -gt 3 ]; then
                outcome="FAIL_INFRA"
            else
                outcome="FAIL_SEMANTIC"
            fi
        elif [ "$expected" = "accept" ] && [ "$test_exit" -ne 0 ]; then
            outcome="FAIL_SEMANTIC"
        elif [ "$expected" = "reject" ] && [ "$test_exit" -eq 0 ]; then
            outcome="FAIL_SEMANTIC"
        fi

        if [ "$outcome" = "PASS" ] && [ -n "$error_class" ]; then
            if ! grep -qi -- "$error_class" "$diagnostics"; then
                outcome="FAIL_SEMANTIC"
                summary_line "Missing expected error class: $error_class"
            fi
        fi
        if [ "$outcome" = "PASS" ] && [ -n "$message_contains" ]; then
            if ! grep -Fq -- "$message_contains" "$diagnostics"; then
                outcome="FAIL_SEMANTIC"
                summary_line "Missing expected message: $message_contains"
            fi
        fi

        if [ "$outcome" = "PASS" ] && [ -n "$first_exit" ] && [ "$test_exit" != "$first_exit" ]; then
            outcome="FAIL_SEMANTIC"
            summary_line "Verdicts differ between runs: $first_exit vs $test_exit"
        fi
        if [ -z "$first_exit" ]; then
            first_exit="$test_exit"
        fi

        set_result "${test_id}_RUN${run_index}_EXIT" "$test_exit"
        set_result "${test_id}_RUN${run_index}_OUTCOME" "$outcome"
        set_result "${test_id}_RUN${run_index}_DIAGNOSTICS" "$diagnostics"
        set_result "${test_id}_RUN${run_index}_TIME_LOG" "$time_log"
        set_result "${test_id}_RUN${run_index}_WALL_CLOCK" "$wall_clock"
        set_result "${test_id}_RUN${run_index}_PEAK_RSS_KB" "$peak_rss"

        summary_line "Run $run_index: exit=$test_exit outcome=$outcome wall=$wall_clock peak_rss_kb=$peak_rss"
        summary_line "--- diagnostics (run $run_index) ---"
        while IFS= read -r diag_line; do
            summary_line "$diag_line"
        done < "$diagnostics"
        summary_line "--- end diagnostics ---"

        if [ "$outcome" = "PASS" ]; then
            passes=$((passes + 1))
        elif [ "$outcome" = "FAIL_SEMANTIC" ]; then
            semantic_failures=$((semantic_failures + 1))
        else
            infra_failures=$((infra_failures + 1))
        fi

        run_index=$((run_index + 1))
    done
done < "$PLAN_FILE"

if [ "$semantic_failures" -eq 0 ] && [ "$infra_failures" -eq 0 ]; then
    qualification="true"
else
    qualification="false"
fi

set_result "QUALIFICATION_PASSED" "$qualification"
set_result "PASS_COUNT" "$passes"
set_result "FAIL_SEMANTIC_COUNT" "$semantic_failures"
set_result "FAIL_INFRA_COUNT" "$infra_failures"

summary_line ""
summary_line "Qualification passed: $qualification"
summary_line "PASS=$passes FAIL_SEMANTIC=$semantic_failures FAIL_INFRA=$infra_failures"
summary_line "These tests qualify a build; they do not establish kernel soundness."

if [ "$semantic_failures" -gt 0 ]; then
    exit 1
fi
if [ "$infra_failures" -gt 0 ]; then
    exit 2
fi
exit 0