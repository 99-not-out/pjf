#!/usr/bin/env bash
source tests/lib.sh

# Count per category in one pass, stateless (no journal arg).
input=$(cat <<'EOF'
id=1	category=a
id=2	category=b
id=3	category=a
id=4	category=c
id=5	category=a
EOF
)
out=$(printf '%s\n' "$input" | pjf-reduce category \
  '@{ state["count"] = (state["count"] + 0) + 1; emit() }')

# Last-per-category counts should be a=3, b=1, c=1.
assert_matches "$out" 'category=a.*count=3' "final count for a"
assert_matches "$out" 'category=b.*count=1' "final count for b"
assert_matches "$out" 'category=c.*count=1' "final count for c"

# Every emitted row has __offset=-1 (no __offset in input → committed=-1).
# But rows without input __offset use "-1" in the emit. Verify format.
emitted_lines=$(echo "$out" | wc -l | tr -d ' ')
assert_eq "$emitted_lines" "5" "one emit per input record"
