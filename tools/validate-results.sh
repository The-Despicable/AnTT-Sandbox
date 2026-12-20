#!/usr/bin/env bash
# Validate the strict machine-readable results file produced by run-smoke-tests.sh.
# Keys: uppercase letters, digits and underscores only.
# Values: safe charset, no '=' and no GitHub '::' command sequences.
set -euo pipefail

if [ $# -ne 1 ]; then
    echo "Usage: $0 <results-file>" >&2
    exit 2
fi

results_file="$1"
if [ ! -f "$results_file" ]; then
    echo "results file not found: $results_file" >&2
    exit 1
fi

line_number=0
while IFS= read -r line || [ -n "$line" ]; do
    line_number=$((line_number + 1))
    if [[ ! "$line" =~ ^[A-Z0-9_]+=[A-Za-z0-9_./:+-]+$ ]]; then
        echo "invalid results line $line_number (key/value charset)" >&2
        exit 1
    fi
    value="${line#*=}"
    if [[ "$value" == *"::"* ]]; then
        echo "invalid results line $line_number (contains :: sequence)" >&2
        exit 1
    fi
done < "$results_file"

printf 'validated %s result lines\n' "$line_number"