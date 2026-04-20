#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Produce 5, consume via group, kill; offset should be 5. Produce 2 more,
# resume group: should see only the 2 new records.
printf 'k=1\nk=2\nk=3\nk=4\nk=5\n' | pjf-produce t.kfmt

out1=$(mktemp)
( pjf-consume t.kfmt g1 > "$out1" 2>/dev/null ) &
pid1=$!
wait_for_lines "$out1" 5 || true
stop_bg "$pid1"
wait "$pid1" 2>/dev/null || true

lines1=$(wc -l < "$out1" | tr -d ' ')
assert_eq "$lines1" "5" "first run emitted 5 records"
committed=$(cat "$ws/offsets/g1__t.kfmt" 2>/dev/null || echo 0)
assert_eq "$committed" "5" "committed offset = 5"

# Append 2 more (pipeline is dead; these accumulate in source only).
printf 'k=6\nk=7\n' | pjf-produce t.kfmt

out2=$(mktemp)
( pjf-consume t.kfmt g1 > "$out2" 2>/dev/null ) &
pid2=$!
wait_for_lines "$out2" 2 || true
stop_bg "$pid2"
wait "$pid2" 2>/dev/null || true

out=$(cat "$out2")
rm -f "$out1" "$out2"
assert_eq "$out" "$(printf 'k=6\nk=7')" "resume emits only new records"
