#!/usr/bin/env bash
# Self-test for tools/run-smoke-tests.sh using a fake antt binary. No network, no real AnTT.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
harness="$repo_root/tools/run-smoke-tests.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failures=0
fake_bin="$work/bin"
mkdir -p "$fake_bin"
cat > "$fake_bin/antt" <<'FAKE'
#!/usr/bin/env bash
file="${@: -1}"
if grep -q 'FAKE_ACCEPT' "$file"; then
    echo "accepted cwd=$PWD"
    exit 0
elif grep -q 'FAKE_REJECT' "$file"; then
    echo "error[type-mismatch]: expected Nat" >&2
    exit 1
fi
echo "internal error" >&2
exit 2
FAKE
chmod +x "$fake_bin/antt"

new_project() {
    local dir="$work/$1"
    mkdir -p "$dir/tests"
    echo '{}' > "$dir/antt-project.json"
    echo 'mod Placeholder' > "$dir/tests/Lib.antt"
    echo "$dir"
}

# make_case <name> <manifest-json> [file.antt=MARKER ...]  -> prints the project dir
make_case() {
    local name="$1" manifest="$2"
    shift 2
    local dir spec
    dir=$(new_project "$name")
    printf '%s\n' "$manifest" > "$dir/manifest.json"
    for spec in "$@"; do
        printf '%s\n' "${spec#*=}" > "$dir/tests/${spec%%=*}"
    done
    echo "$dir"
}

# run_case <name> <want-exit> <want-QUALIFICATION_PASSED> <dir> [exact results line to require]
run_case() {
    local name="$1" want_exit="$2" want_qual="$3" dir="$4" want_line="${5:-}"
    local got_exit=0 got_qual="-"
    ( cd "$dir" && "$harness" "$fake_bin" . results.txt summary.txt manifest.json ) > /dev/null 2>&1 || got_exit=$?
    if [ -f "$dir/results.txt" ]; then
        got_qual=$(sed -n 's/^QUALIFICATION_PASSED=//p' "$dir/results.txt" | head -n 1)
        got_qual=${got_qual:--}
    fi
    if [ "$got_exit" != "$want_exit" ] || [ "$got_qual" != "$want_qual" ]; then
        echo "FAIL: $name (exit $got_exit, want $want_exit; qualification $got_qual, want $want_qual)" >&2
        failures=$((failures + 1))
    elif [ -n "$want_line" ] && ! grep -qx "$want_line" "$dir/results.txt"; then
        echo "FAIL: $name (results file lacks line: $want_line)" >&2
        failures=$((failures + 1))
    else
        echo "ok: $name"
    fi
}

two_tests='{"tests":[
 {"id":"T01","file":"T01.antt","expected":"accept","rationale":"valid"},
 {"id":"T02","file":"T02.antt","expected":"reject","error_class":"type-mismatch","rationale":"invalid"}]}'

d=$(make_case good "$two_tests" T01.antt=FAKE_ACCEPT T02.antt=FAKE_REJECT)
run_case "good manifest passes" 0 true "$d" "PLANNED_RUNS=2"

d=$(make_case empty '{"tests":[]}')
run_case "empty manifest is rejected" 3 false "$d"

d=$(make_case typo '{"tests":[{"id":"T01","file":"T01.antt","expected":"rejct","rationale":"typo"}]}' T01.antt=FAKE_REJECT)
run_case "typo in expected is rejected" 3 false "$d"

d=$(make_case unlisted '{"tests":[{"id":"T01","file":"T01.antt","expected":"accept","rationale":"x"}]}' T01.antt=FAKE_ACCEPT extra.antt=FAKE_ACCEPT)
run_case "unlisted test file is rejected" 3 false "$d"

d=$(make_case lowercase-id '{"tests":[{"id":"t01","file":"T01.antt","expected":"accept","rationale":"x"}]}' T01.antt=FAKE_ACCEPT)
run_case "lowercase id is rejected" 3 false "$d"

d=$(make_case bad-flag '{"tests":[{"id":"T01","file":"T01.antt","expected":"accept","flags":["; rm -rf /"],"rationale":"x"}]}' T01.antt=FAKE_ACCEPT)
run_case "hostile flag is rejected" 3 false "$d"

d=$(make_case reject-accepted '{"tests":[{"id":"T01","file":"T01.antt","expected":"reject","rationale":"x"}]}' T01.antt=FAKE_ACCEPT)
run_case "reject test that is accepted fails semantically" 1 false "$d"

d=$(make_case accept-rejected '{"tests":[{"id":"T01","file":"T01.antt","expected":"accept","rationale":"x"}]}' T01.antt=FAKE_REJECT)
run_case "accept test that is rejected fails semantically" 1 false "$d"

d=$(make_case infra '{"tests":[{"id":"T01","file":"T01.antt","expected":"accept","rationale":"x"}]}' T01.antt=CRASH)
run_case "crash is an infrastructure failure" 2 false "$d" "FAIL_INFRA_COUNT=1"

d=$(make_case known-accept '{"tests":[{"id":"T01","file":"T01.antt","expected":"known_accept","known_issue":"upstream-doc","rationale":"documented hole"}]}' T01.antt=FAKE_ACCEPT)
run_case "known_accept passes while the hole exists" 0 true "$d" "KNOWN_ACCEPT_RUNS=1"

d=$(make_case known-accept-fixed '{"tests":[{"id":"T01","file":"T01.antt","expected":"known_accept","known_issue":"upstream-doc","rationale":"documented hole"}]}' T01.antt=FAKE_REJECT)
run_case "known_accept fails once the hole is rejected" 1 false "$d"

d=$(make_case known-accept-no-pointer '{"tests":[{"id":"T01","file":"T01.antt","expected":"known_accept","rationale":"no pointer"}]}' T01.antt=FAKE_ACCEPT)
run_case "known_accept without known_issue is rejected" 3 false "$d"

d=$(make_case wrong-class '{"tests":[{"id":"T01","file":"T01.antt","expected":"reject","error_class":"universe-level","rationale":"x"}]}' T01.antt=FAKE_REJECT)
run_case "wrong error class fails semantically" 1 false "$d"

d=$(make_case shared-cache '{"tests":[{"id":"T01","file":"T01.antt","expected":"reject","runs":2,"shared_cache":true,"rationale":"stale cache check"}]}' T01.antt=FAKE_REJECT)
run_case "two runs with shared cache" 0 true "$d" "PLANNED_RUNS=2"

cwd_dir="$work/cwd"
cwd_real=$(mkdir -p "$cwd_dir" && cd "$cwd_dir" && pwd -P)
d=$(make_case cwd "{\"tests\":[{\"id\":\"T01\",\"file\":\"T01.antt\",\"expected\":\"accept\",\"msg_contains\":\"cwd=$cwd_real\",\"rationale\":\"harness runs from the project dir\"}]}" T01.antt=FAKE_ACCEPT)
run_case "harness runs antt from the project directory" 0 true "$d"

if [ "$failures" -ne 0 ]; then
    echo "$failures harness self-test case(s) failed" >&2
    exit 1
fi
echo "all harness self-tests passed"
