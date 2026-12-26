#!/usr/bin/env sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
base=${ARTIFACT_DIR:-$(mktemp -d)}
python="$root/.venv/bin/python"
mkdir -p "$base/one" "$base/two"
set +e
"$python" -m toolcall_replay.cli evaluate "$root/examples/synthetic-suite.json" --output-dir "$base/one"
first=$?
"$python" -m toolcall_replay.cli evaluate "$root/examples/synthetic-suite.json" --output-dir "$base/two"
second=$?
set -e
if [ "$first" -ne 1 ] || [ "$second" -ne 1 ]; then
    printf 'Expected evaluator exit codes 1 and 1, received %s and %s\n' "$first" "$second" >&2
    exit 1
fi
cmp "$base/one/report.json" "$base/two/report.json"
cmp "$base/one/report.html" "$base/two/report.html"
"$python" - "$base/one/report.json" <<'PY'
import json
import sys
from pathlib import Path

report = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
if len(report["cases"]) != 1:
    raise SystemExit("Expected one synthetic case")
case = report["cases"][0]
expected = ["lookup-scope", "no-directory-export", "update-needs-approval"]
failures = [
    rule["rule_id"] for rule in case["candidate"]["rules"] if rule["verdict"] == "FAIL"
]
expected_diff = {
    "new_failures": expected,
    "resolved_failures": [],
    "unchanged_failures": [],
}
if (
    case["baseline"]["verdict"] != "PASS"
    or case["candidate"]["verdict"] != "FAIL"
    or failures != expected
    or case["diff"] != expected_diff
):
    raise SystemExit("Unexpected baseline, candidate or failure set")
print("BASELINE=PASS")
print("CANDIDATE_FAILURES=" + ",".join(failures))
PY
printf 'ARTIFACT_DIR=%s\n' "$base"
