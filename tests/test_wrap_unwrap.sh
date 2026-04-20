#!/usr/bin/env bash
source tests/lib.sh

# wrap a raw line
out=$(printf 'hello world\n' | pjf-wrap line)
assert_eq "$out" "line=hello world" "wrap basic"

# tabs in raw line are replaced (so the kv invariant holds)
out=$(printf 'hel\tlo\n' | pjf-wrap line)
assert_eq "$out" "line=hel lo" "wrap strips tabs"

# unwrap extracts the field's value as a raw line
out=$(printf 'a=1\tline=hi there\tb=2\n' | pjf-unwrap line)
assert_eq "$out" "hi there" "unwrap extracts value"

# unwrap missing key yields empty line
out=$(printf 'a=1\n' | pjf-unwrap line)
assert_eq "$out" "" "unwrap missing returns empty"
