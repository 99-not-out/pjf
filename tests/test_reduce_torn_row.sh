#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Last line is torn — missing count value.
journal="$ws/topics/tally.kfmt"
printf '__offset=1\tk=x\tcount=5\n__offset=2\tk=x\tcount=6\n__offset=3\tk=x\tco' > "$journal"

# Next record should resume from count=6 (last valid row), not 5 and not
# "co" parsed as a weird count.
out=$(printf '__offset=4\tk=x\n' \
  | pjf-reduce k '@{ state["count"] = (state["count"] + 0) + 1; emit() }' "$journal")

assert_matches "$out" 'count=7' "torn last line ignored; resumed from 6→7"
