#!/usr/bin/env bash
# Strictly validates the smoke-test results file before it is written to $GITHUB_OUTPUT.
# Usage: validate-results.sh <results-file>
set -euo pipefail

[ $# -eq 1 ] || { echo "Usage: $0 <results-file>" >&2; exit 3; }
file="$1"
[ -f "$file" ] || { echo "results file missing: $file" >&2; exit 1; }
[ -s "$file" ] || { echo "results file empty: $file" >&2; exit 1; }

declare -A seen=()
line_re='^([A-Z][A-Z0-9_]*)=([A-Za-z0-9_.:-]*)$'
line_number=0

while IFS= read -r line || [ -n "$line" ]; do
    line_number=$((line_number + 1))
    if ! [[ "$line" =~ $line_re ]]; then
        echo "invalid results line $line_number" >&2
        exit 1
    fi
    key="${BASH_REMATCH[1]}"
    value="${BASH_REMATCH[2]}"
    if [ -n "${seen[$key]+x}" ]; then
        echo "duplicate key: $key" >&2
        exit 1
    fi
    seen[$key]="$value"
done < "$file"

for required in QUALIFICATION_PASSED PASS_COUNT FAIL_SEMANTIC_COUNT FAIL_INFRA_COUNT PLANNED_RUNS; do
    if [ -z "${seen[$required]+x}" ]; then
        echo "missing required key: $required" >&2
        exit 1
    fi
done

case "${seen[QUALIFICATION_PASSED]}" in
    true|false) ;;
    *) echo "QUALIFICATION_PASSED must be true or false" >&2; exit 1 ;;
esac

for numeric in PASS_COUNT FAIL_SEMANTIC_COUNT FAIL_INFRA_COUNT PLANNED_RUNS; do
    if ! [[ "${seen[$numeric]}" =~ ^[0-9]+$ ]]; then
        echo "$numeric must be a non-negative integer" >&2
        exit 1
    fi
done

if [ "${seen[QUALIFICATION_PASSED]}" = "true" ]; then
    if [ "${seen[FAIL_SEMANTIC_COUNT]}" -ne 0 ] || [ "${seen[FAIL_INFRA_COUNT]}" -ne 0 ] \
        || [ "${seen[PLANNED_RUNS]}" -le 0 ] \
        || [ "${seen[PASS_COUNT]}" -ne "${seen[PLANNED_RUNS]}" ]; then
        echo "QUALIFICATION_PASSED=true is inconsistent with the counts" >&2
        exit 1
    fi
fi
