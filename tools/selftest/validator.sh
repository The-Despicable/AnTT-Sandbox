#!/usr/bin/env bash
# Self-test for tools/validate-results.sh with hostile and malformed inputs.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
validator="$repo_root/tools/validate-results.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0

good=$'QUALIFICATION_PASSED=true\nPASS_COUNT=2\nFAIL_SEMANTIC_COUNT=0\nFAIL_INFRA_COUNT=0\nPLANNED_RUNS=2'

# expect <name> <want: ok|bad> <content>
expect() {
    local name="$1" want="$2" content="$3" got="ok"
    printf '%s' "$content" > "$work/results.txt"
    "$validator" "$work/results.txt" > /dev/null 2>&1 || got="bad"
    if [ "$got" != "$want" ]; then
        echo "FAIL: $name (got $got, want $want)" >&2
        failures=$((failures + 1))
    else
        echo "ok: $name"
    fi
}

expect "valid file" ok "$good"$'\n'
expect "valid file without trailing newline" ok "$good"
expect "lowercase key" bad "$good"$'\nfoo=bar\n'
expect "value with a space" bad "$good"$'\nNOTE=a b\n'
expect "output-injection style line" bad "$good"$'\n::set-output name=x::y\n'
expect "duplicate key" bad "$good"$'\nQUALIFICATION_PASSED=true\n'
expect "carriage return" bad "${good}"$'\r\n'
expect "missing required key" bad $'QUALIFICATION_PASSED=true\nPASS_COUNT=2\n'
expect "non-boolean qualification" bad "${good/QUALIFICATION_PASSED=true/QUALIFICATION_PASSED=maybe}"$'\n'
expect "non-numeric count" bad "${good/PASS_COUNT=2/PASS_COUNT=two}"$'\n'
expect "true with semantic failures" bad "${good/FAIL_SEMANTIC_COUNT=0/FAIL_SEMANTIC_COUNT=1}"$'\n'
expect "true with zero planned runs" bad $'QUALIFICATION_PASSED=true\nPASS_COUNT=0\nFAIL_SEMANTIC_COUNT=0\nFAIL_INFRA_COUNT=0\nPLANNED_RUNS=0\n'
expect "true with pass count below planned" bad "${good/PASS_COUNT=2/PASS_COUNT=1}"$'\n'
expect "false is allowed with failures" ok $'QUALIFICATION_PASSED=false\nPASS_COUNT=1\nFAIL_SEMANTIC_COUNT=1\nFAIL_INFRA_COUNT=0\nPLANNED_RUNS=2\n'
expect "empty file" bad ""

if [ "$failures" -ne 0 ]; then
    echo "$failures validator self-test case(s) failed" >&2
    exit 1
fi
echo "all validator self-tests passed"
