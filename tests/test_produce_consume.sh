#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Produce 3 lines; consume into a buffer file (letting tail -F drain fully),
# then check the first 3 lines of the captured buffer.
printf 'k=1\nk=2\nk=3\n' | pjf-produce t.kfmt

out_file=$(mktemp)
trap 'cleanup_workspace "$ws"; rm -f "$out_file"' EXIT
( pjf-consume t.kfmt > "$out_file" 2>/dev/null ) &
consume_pid=$!
wait_for_lines "$out_file" 3 || true
stop_bg "$consume_pid"
wait "$consume_pid" 2>/dev/null || true

out=$(head -3 "$out_file")
assert_eq "$out" "$(printf 'k=1\nk=2\nk=3')" "3-line consume"
