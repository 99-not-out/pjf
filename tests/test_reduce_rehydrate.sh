#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Seed a journal from pass 1 and verify pass 2 resumes state from it.
journal="$ws/topics/tally.kfmt"
printf '__offset=3\tk=a\tcount=2\n__offset=5\tk=b\tcount=1\n' > "$journal"

# Pass 2 feeds tagged input starting at __offset=6; verify counts continue.
out=$(printf '__offset=6\tk=a\n__offset=7\tk=b\n' \
  | pjf-reduce k '@{ state["count"] = (state["count"] + 0) + 1; emit() }' "$journal")

assert_contains "$out" "__offset=6"
assert_matches  "$out" 'k=a.*count=3' "a continued from 2 to 3"
assert_matches  "$out" 'k=b.*count=2' "b continued from 1 to 2"
