#!/usr/bin/env bash
# Regression test for the "committed must only advance inside emit()"
# contract. If a reducer emits on every input, crash mid-stream and
# restart must resume correctly without data loss or double-counting.
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

journal="$ws/topics/tally.kfmt"
body='@{ state["count"] = (state["count"] + 0) + 1; emit() }'

# Phase 1: reduce writes its journal rows to stdout; we append to the
# journal file ourselves (in the topology this is pjf-produce's job).
printf '__offset=1\tk=a\n__offset=2\tk=b\n__offset=3\tk=a\n' \
  | pjf-reduce k "$body" "$journal" >> "$journal"

lines=$(wc -l < "$journal" | tr -d ' ')
assert_eq "$lines" "3" "3 journal rows after phase 1"

# Phase 2: resume — committed is rehydrated to 3, so offsets ≤ 3 are
# dedup-skipped; offset=4 should continue a's count from 2 to 3.
out=$(printf '__offset=2\tk=b\n__offset=3\tk=a\n__offset=4\tk=a\n' \
  | pjf-reduce k "$body" "$journal")

echo "$out" | grep -q 'count=3' || {
  echo "expected count=3 for key a after resume; got:"; echo "$out"; exit 1
}
# No count=4 — that would indicate offset=3 was double-processed.
if echo "$out" | grep -q 'count=4'; then
  echo "FAIL: offset=3 was double-processed (count advanced to 4)"
  echo "$out"; exit 1
fi
