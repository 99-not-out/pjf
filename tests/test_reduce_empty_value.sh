#!/usr/bin/env bash
source tests/lib.sh

# A record with key=<empty> must be accepted (previously treated as missing).
out=$(printf 'id=1\tcategory=\nid=2\tcategory=\n' \
  | pjf-reduce category '@{ state["n"] = (state["n"] + 0) + 1; emit() }')

# Two records, both with category="", count should reach 2.
assert_matches "$out" 'n=2' "empty-string key value is a valid grouping"
