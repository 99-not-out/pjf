#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

cat > "$ws/topo.yml" <<'EOF'
t:
  from: src.kfmt
  reduce: k @{ state["n"] = (state["n"] + 0) + 1; emit() }
  to: sink.kfmt
EOF

pjf-run "$ws/topo.yml" > /dev/null 2>&1 &
run_pid=$!
sleep 0.5

printf 'k=a\nk=b\nk=a\n' | pjf-produce src.kfmt
sleep 0.5
before=$(wc -l < "$ws/topics/sink.kfmt" | tr -d ' ')
assert_eq "$before" "3" "3 journal rows after phase 1"

# Kill the runner and wait.
kill -TERM "$run_pid" 2>/dev/null
wait "$run_pid" 2>/dev/null || true

# Functional check: the actual property we care about is "no writes
# happen to the journal after shutdown". Produce more records and verify
# the journal stays fixed. This doesn't depend on pgrep behaviour
# (some sandboxes restrict process enumeration), so the test is portable.
printf 'k=c\nk=d\n' | pjf-produce src.kfmt
sleep 0.5
after=$(wc -l < "$ws/topics/sink.kfmt" | tr -d ' ')
assert_eq "$after" "3" "journal unchanged during dead window"
