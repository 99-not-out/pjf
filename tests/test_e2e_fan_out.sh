#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Two pipelines reading the same source with different consumer groups +
# different transforms. Verifies multi-consumer fan-out (broadcast) — each
# pipeline sees every record from the source independently.
cat > "$ws/topo.yml" <<'EOF'
evens:
  from: src.kfmt
  group: evens
  transform: '@if ((kv["n"]+0) % 2 == 0) kv_emit()'
  to: evens.kfmt

odds:
  from: src.kfmt
  group: odds
  transform: '@if ((kv["n"]+0) % 2 == 1) kv_emit()'
  to: odds.kfmt
EOF

pjf-run "$ws/topo.yml" > /dev/null 2>&1 &
run_pid=$!
sleep 0.3

printf 'n=1\nn=2\nn=3\nn=4\nn=5\n' | pjf-produce src.kfmt
sleep 0.5

kill -TERM "$run_pid" 2>/dev/null
wait "$run_pid" 2>/dev/null || true

assert_eq "$(wc -l < "$ws/topics/evens.kfmt" | tr -d ' ')" "2" "2 evens"
assert_eq "$(wc -l < "$ws/topics/odds.kfmt"  | tr -d ' ')" "3" "3 odds"
