#!/usr/bin/env bash
# Append-journal reduce: kill mid-run, produce more, restart, verify counts
# continue monotonically across the gap.
set -eu
cd "$(dirname "$0")/.."
export PJF_HOME="$PWD"
export PATH="$PWD/bin:$PATH"

pkill -f 'pjf-'              2>/dev/null || true
pkill -f 'tail -n.*pjf/top'  2>/dev/null || true
sleep 0.3

rm -rf topics offsets state
mkdir -p topics offsets state

kill_tree() {
  local pid=$1 kid
  for kid in $(pgrep -P "$pid" 2>/dev/null); do kill_tree "$kid"; done
  kill "$pid" 2>/dev/null || true
}
start_topology() {
  pjf-run examples/topology-tally.yml > /tmp/pjf-tally.log 2>&1 &
  topo_pid=$!
}
stop_topology() {
  kill_tree "$topo_pid" 2>/dev/null
  wait 2>/dev/null || true
}
trap 'stop_topology' EXIT

echo '=== Topology ==='
bin/pjf-graph examples/topology-tally.yml
echo

echo '--- phase 1: start, produce 6 events ---'
start_topology
sleep 1
{
  printf 'id=e1\tcategory=click\n'
  printf 'id=e2\tcategory=view\n'
  printf 'id=e3\tcategory=click\n'
  printf 'id=e4\tcategory=buy\n'
  printf 'id=e5\tcategory=view\n'
  printf 'id=e6\tcategory=click\n'
} | pjf-produce events.kfmt
sleep 1

echo 'tallies.kfmt (journal):'
cat topics/tallies.kfmt

echo
echo '--- phase 2: KILL, produce 4 more events ---'
stop_topology
{
  printf 'id=e7\tcategory=buy\n'
  printf 'id=e8\tcategory=click\n'
  printf 'id=e9\tcategory=view\n'
  printf 'id=e10\tcategory=click\n'
} | pjf-produce events.kfmt
echo "source lines: $(wc -l < topics/events.kfmt)"
echo "journal lines (unchanged):   $(wc -l < topics/tallies.kfmt)"

echo
echo '--- phase 3: RESTART — reduce rehydrates from journal ---'
start_topology
sleep 2
echo 'final tallies.kfmt:'
cat topics/tallies.kfmt

echo
echo '=== verification ==='
expected=$(awk 'BEGIN{FS="\t"}
  {
    for (i=1;i<=NF;i++) { eq=index($i,"="); if(eq>0) kv[substr($i,1,eq-1)]=substr($i,eq+1) }
    c[kv["category"]]++
  }
  END { for (k in c) printf "  %-8s %d\n", k, c[k] }' topics/events.kfmt | sort)
final=$(awk 'BEGIN{FS="\t"}
  {
    delete kv
    for (i=1;i<=NF;i++) { eq=index($i,"="); if(eq>0) kv[substr($i,1,eq-1)]=substr($i,eq+1) }
    last[kv["category"]] = kv["count"]
  }
  END { for (k in last) printf "  %-8s %s\n", k, last[k] }' topics/tallies.kfmt | sort)

echo 'expected (from source):'
echo "$expected"
echo 'final state (last-per-key in journal):'
echo "$final"
if [ "$expected" = "$final" ]; then echo 'PASS'; else echo 'FAIL'; fi

exit 0
