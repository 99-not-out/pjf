#!/usr/bin/env bash
source tests/lib.sh

# Predicate (filter-style)
out=$(printf 'k=1\nk=2\nk=3\n' | pjf-transform '@if ((kv["k"]+0) >= 2) kv_emit()')
assert_eq "$(echo "$out" | wc -l | tr -d ' ')" "2" "filter kept 2 of 3"

# Mutation
out=$(printf 'a=1\tb=2\n' | pjf-transform '@kv["c"] = "3"; kv_emit()')
assert_contains "$out" "c=3" "mutation added field"

# Drop
out=$(printf 'a=1\tb=2\tc=3\n' | pjf-transform '@delete kv["b"]; kv_emit()')
assert_contains "$out" "a=1" "drop kept a"
assert_contains "$out" "c=3" "drop kept c"
! printf '%s' "$out" | grep -q 'b=' || {
  echo "drop did not remove b"; exit 1
}

# @-prefix stripping
out=$(printf 'x=1\n' | pjf-transform 'kv_emit()')
assert_eq "$out" "x=1" "transform without @ prefix"
