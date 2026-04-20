#!/usr/bin/env bash
# Log-parsing demo using the simplified core: transform + reduce, no
# specialist filter/map/count ops.
set -eu
cd "$(dirname "$0")/.."
export PJF_HOME="$PWD"
export PATH="$PWD/bin:$PATH"

pkill -f 'pjf-'              2>/dev/null || true
pkill -f 'examples/agents'      2>/dev/null || true
pkill -f 'tail -n.*pjf/top'  2>/dev/null || true
sleep 0.3

rm -rf topics offsets state
mkdir -p topics offsets state

kill_tree() {
  local pid=$1 kid
  for kid in $(pgrep -P "$pid" 2>/dev/null); do kill_tree "$kid"; done
  kill "$pid" 2>/dev/null || true
}
trap 'kill_tree "$topo_pid" 2>/dev/null; wait 2>/dev/null; true' EXIT

echo '=== Topology ==='
bin/pjf-graph examples/topology-logs.yml
echo

pjf-run examples/topology-logs.yml > /tmp/pjf-logs.log 2>&1 &
topo_pid=$!

sleep 0.5

cat examples/data/access.log | pjf-produce access.log

for i in $(seq 1 20); do
  [ -f topics/access.kfmt ] && [ "$(wc -l < topics/access.kfmt | tr -d ' ')" -ge 10 ] && sleep 1 && break
  sleep 0.5
done

echo
echo '=== Counts ==='
for t in access.log access.kfmt errors.kfmt slow.kfmt counts_by_status.kfmt counts_by_ip.kfmt; do
  n=0; [ -f "topics/$t" ] && n=$(wc -l < "topics/$t" | tr -d ' ')
  printf '  %-26s %s\n' "$t" "$n"
done

echo
echo '=== Errors (status >= 400) ==='
cat topics/errors.kfmt 2>/dev/null || echo '(empty)'

echo
echo '=== Slow responses (size >= 10000) ==='
cat topics/slow.kfmt 2>/dev/null || echo '(empty)'

last_per_key() {
  awk -v field="$1" '
    BEGIN { FS = "\t" }
    {
      delete kv
      for (i = 1; i <= NF; i++) { eq = index($i, "="); if (eq > 0) kv[substr($i,1,eq-1)] = substr($i,eq+1) }
      k = kv[field]
      if (k != "") last[k] = kv["count"]
    }
    END { for (k in last) printf "  %s=%-16s count=%s\n", field, k, last[k] }
  ' "$2" | sort
}

echo
echo '=== Status code counts (final) ==='
last_per_key status topics/counts_by_status.kfmt

echo
echo '=== IP counts (final) ==='
last_per_key ip topics/counts_by_ip.kfmt

exit 0
