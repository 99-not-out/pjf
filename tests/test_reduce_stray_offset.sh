#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Stray __offset=99 on a row by itself must NOT be accepted as progress.
journal="$ws/topics/tally.kfmt"
printf '__offset=1\tk=a\tcount=1\n__offset=99\n' > "$journal"

# Reduce rehydration should treat committed=1, not 99.
# Feed a record at __offset=2; it should be processed (since committed=1).
out=$(printf '__offset=2\tk=a\n' \
  | pjf-reduce k '@{ state["count"] = (state["count"] + 0) + 1; emit() }' "$journal")

assert_matches "$out" '__offset=2' "record at offset 2 was processed"
assert_matches "$out" 'count=2'     "count advanced from 1 to 2"
