#!/usr/bin/env bash
# Minimal test runner — discovers tests/test_*.sh, runs each in isolation,
# prints pass/fail with captured stderr on failure.
set -u
cd "$(dirname "$0")/.."
export PJF_HOME="$PWD"
export PATH="$PWD/bin:$PATH"

pass=0; fail=0; failed=()
for t in tests/test_*.sh; do
  [ -f "$t" ] || continue
  name=$(basename "$t" .sh)
  start=$SECONDS
  if out=$(bash "$t" 2>&1); then
    elapsed=$((SECONDS - start))
    printf 'PASS  %s  (%ss)\n' "$name" "$elapsed"
    pass=$((pass+1))
  else
    elapsed=$((SECONDS - start))
    printf 'FAIL  %s  (%ss)\n' "$name" "$elapsed"
    printf '%s\n' "$out" | sed 's/^/  | /'
    fail=$((fail+1))
    failed+=("$name")
  fi
done

# Safety sweep — anything testing left behind.
pkill -f '/tmp/pjf-test' 2>/dev/null || true

printf '\n%d pass, %d fail\n' "$pass" "$fail"
[ "$fail" = 0 ]
