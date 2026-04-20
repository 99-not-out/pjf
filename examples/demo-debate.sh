#!/usr/bin/env bash
# Debate-Room demo on kv-line format. PJF_MOCK=1 for no API calls.
set -eu
cd "$(dirname "$0")/.."
export PJF_HOME="$PWD"
export PATH="$PWD/bin:$PATH"

command -v jq   >/dev/null 2>&1 || { echo "jq required"; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "curl required"; exit 1; }
if [ "${PJF_MOCK:-0}" != 1 ]; then
  : "${ANTHROPIC_API_KEY:?export ANTHROPIC_API_KEY, or set PJF_MOCK=1}"
fi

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
bin/pjf-graph examples/topology-debate.yml
echo

echo '>>> starting topology'
pjf-run examples/topology-debate.yml > /tmp/pjf-debate.log 2>&1 &
topo_pid=$!

sleep 0.5

echo '>>> producing 2 questions'
{
  printf 'id=q1\tquestion=Should humanity colonize Mars?\n'
  printf 'id=q2\tquestion=Is social media a net positive for society?\n'
} | pjf-produce questions.kfmt

echo '>>> waiting for routing (up to 120s)'
for i in $(seq 1 120); do
  total=0
  [ -f topics/published.kfmt ]         && total=$((total + $(wc -l < topics/published.kfmt         | tr -d ' ')))
  [ -f topics/drafts_for_review.kfmt ] && total=$((total + $(wc -l < topics/drafts_for_review.kfmt | tr -d ' ')))
  [ "$total" -ge 2 ] && break
  sleep 1
done

echo
echo '=== Counts by topic ==='
for t in questions.kfmt take_optimist.kfmt take_skeptic.kfmt take_historian.kfmt takes_for_debate.kfmt debate_pairs.kfmt verdicts.kfmt vh_merged.kfmt vh_combined.kfmt drafts.kfmt judged.kfmt published.kfmt drafts_for_review.kfmt; do
  n=0; [ -f "topics/$t" ] && n=$(wc -l < "topics/$t" | tr -d ' ')
  printf '  %-26s %s\n' "$t" "$n"
done

echo
echo '=== Published (quality >= 7) ==='
[ -s topics/published.kfmt ] && cat topics/published.kfmt || echo '(empty)'
echo
echo '=== Shelved for review (quality < 7) ==='
[ -s topics/drafts_for_review.kfmt ] && cat topics/drafts_for_review.kfmt || echo '(empty)'

echo
echo '=== Token usage by agent ==='
cat topics/take_optimist.kfmt topics/take_skeptic.kfmt topics/take_historian.kfmt \
    topics/verdicts.kfmt topics/drafts.kfmt topics/judged.kfmt 2>/dev/null \
  | awk 'BEGIN {FS="\t"}
         {
           agent=""; ti=0; to=0
           for (i=1; i<=NF; i++) {
             eq=index($i, "=")
             if (eq>0) {
               k=substr($i,1,eq-1); v=substr($i,eq+1)
               if      (k=="agent")      agent=v
               else if (k=="tokens_in")  ti=v+0
               else if (k=="tokens_out") to=v+0
             }
           }
           calls[agent]++; tin[agent]+=ti; tot[agent]+=to
         }
         END {
           printf "  %-14s %6s %8s %9s\n", "agent", "calls", "tok_in", "tok_out"
           for (a in calls) printf "  %-14s %6d %8d %9d\n", a, calls[a], tin[a], tot[a]
         }' | sort

exit 0
