#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

cat > "$ws/bad.yml" <<'EOF'
bad:
  from: x.kfmt
  reduce: k @{ emit() }
  transform: '@kv_emit()'
  to: y.kfmt
EOF

out=$(pjf-run "$ws/bad.yml" 2>&1 || true)
assert_contains "$out" "cannot follow 'reduce'" "clear terminal-reduce error"
