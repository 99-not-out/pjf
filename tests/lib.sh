#!/usr/bin/env bash
# Shared test helpers. Sourced by each test_*.sh.
# The runner sets PJF_HOME / PATH; tests may override PJF_HOME via
# fresh_workspace() for isolation.
set -eu

assert_eq() {
  local got=$1 want=$2 msg=${3:-}
  if [ "$got" != "$want" ]; then
    echo "assert_eq FAILED${msg:+ ($msg)}"
    echo "  want: [$want]"
    echo "  got:  [$got]"
    return 1
  fi
}

assert_contains() {
  local haystack=$1 needle=$2 msg=${3:-}
  if ! printf '%s' "$haystack" | grep -qF -- "$needle"; then
    echo "assert_contains FAILED${msg:+ ($msg)}"
    echo "  needle:  [$needle]"
    echo "  in:      [$haystack]"
    return 1
  fi
}

assert_matches() {
  local haystack=$1 regex=$2 msg=${3:-}
  if ! printf '%s' "$haystack" | grep -qE -- "$regex"; then
    echo "assert_matches FAILED${msg:+ ($msg)}"
    echo "  regex: [$regex]"
    echo "  in:    [$haystack]"
    return 1
  fi
}

assert_fails() {
  # Runs the given command; asserts it exits non-zero.
  if "$@" >/dev/null 2>&1; then
    echo "assert_fails FAILED — command succeeded: $*"
    return 1
  fi
}

fresh_workspace() {
  local d
  d=$(mktemp -d /tmp/pjf-test.XXXXXX)
  mkdir -p "$d/topics" "$d/offsets" "$d/state"
  echo "$d"
}

# Poll for a file's line count to reach N, or timeout after max_tenths*0.1s.
# Returns 0 on success, 1 on timeout. More reliable than fixed sleeps.
wait_for_lines() {
  local file=$1 want=$2 max_tenths=${3:-30}
  local i n
  for i in $(seq 1 "$max_tenths"); do
    n=0; [ -f "$file" ] && n=$(wc -l < "$file" | tr -d ' ')
    [ "$n" -ge "$want" ] && return 0
    sleep 0.1
  done
  return 1
}

# Recursively SIGTERM a pid and all its descendants, then force-kill anything
# still alive. Use on the backgrounded pid returned by $! — it catches the
# subshell wrapper AND the consume-shell + tail + awk descendants in one go.
stop_bg() {
  local pid=$1 kid
  [ -n "${pid:-}" ] || return 0
  kill -0 "$pid" 2>/dev/null || return 0
  for kid in $(pgrep -P "$pid" 2>/dev/null); do stop_bg "$kid"; done
  kill -TERM "$pid" 2>/dev/null || true
  sleep 0.05
  if kill -0 "$pid" 2>/dev/null; then
    kill -KILL "$pid" 2>/dev/null || true
  fi
}

# Catch any remaining processes referencing the workspace path in argv.
stop_workspace() {
  local ws=$1
  pkill -f "$ws" 2>/dev/null || true
  sleep 0.1
}

cleanup_workspace() {
  stop_workspace "$1"
  rm -rf "$1"
}

# Strict process-existence check that distinguishes pgrep's normal
# "no matches" (exit 1) from actual errors (exit != 0,1).
# Prints nothing on success; fails the test if any match exists OR if
# pgrep itself cannot enumerate processes.
assert_no_processes() {
  local pattern=$1 msg=${2:-}
  local out rc
  out=$(pgrep -f "$pattern" 2>&1) || rc=$?
  rc=${rc:-0}
  if [ "$rc" = 0 ] && [ -n "$out" ]; then
    echo "assert_no_processes FAILED${msg:+ ($msg)}"
    echo "  matching processes still alive:"
    echo "$out" | sed 's/^/    /'
    return 1
  fi
  if [ "$rc" != 0 ] && [ "$rc" != 1 ]; then
    echo "assert_no_processes FAILED — pgrep error (rc=$rc)${msg:+ ($msg)}"
    echo "$out" | sed 's/^/    /'
    return 1
  fi
}
