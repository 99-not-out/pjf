#!/usr/bin/env bash
source tests/lib.sh
ws=$(fresh_workspace); export PJF_HOME="$ws"
trap 'cleanup_workspace "$ws"' EXIT

cat > "$ws/bad.yml" <<'EOF'
bad:
  from: x.kfmt
  reduce: k @{ emit() }
  reduce: j @{ emit() }
  to: y.kfmt
EOF

out=$(pjf-run "$ws/bad.yml" 2>&1 || true)
assert_contains "$out" "multiple 'reduce'" "clear multi-reduce error"
