#!/usr/bin/env bash
# Regression test for review finding #3: awk bodies containing apostrophes
# must survive passage through the runner's shell-building layer.
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

# Topology with an apostrophe in a double-quoted YAML value.
cat > "$ws/topo.yml" <<'EOF'
echo:
  from: src.kfmt
  group: g
  transform: "@kv[\"msg\"] = \"it's fine\"; kv_emit()"
  to: sink.kfmt
EOF

pjf-run "$ws/topo.yml" > /dev/null 2>&1 &
run_pid=$!
sleep 0.3

printf 'n=1\n' | pjf-produce src.kfmt
sleep 0.5

kill -TERM "$run_pid" 2>/dev/null
wait "$run_pid" 2>/dev/null || true

# The sink should contain the mutated record with the apostrophe intact.
out=$(cat "$ws/topics/sink.kfmt" 2>/dev/null)
assert_contains "$out" "msg=it's fine" "apostrophe-bearing body ran without quoting break"
