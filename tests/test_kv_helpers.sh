#!/usr/bin/env bash
source tests/lib.sh

# kv-get
assert_eq "$(printf 'a=1\tb=2\tc=3\n' | kv-get b)" "2" "get existing"
assert_eq "$(printf 'a=1\tb=2\n' | kv-get missing)" "" "get missing returns empty"
assert_eq "$(printf 'a=/foo?x=y&z=w\n' | kv-get a)" "/foo?x=y&z=w" "value with =s"

# kv-set (update existing)
out=$(printf 'a=1\tb=2\n' | kv-set b=99)
assert_eq "$out" "$(printf 'a=1\tb=99')" "set updates existing"

# kv-set (append new)
out=$(printf 'a=1\n' | kv-set c=3)
assert_eq "$out" "$(printf 'a=1\tc=3')" "set appends new"

# kv-drop
out=$(printf 'a=1\tb=2\tc=3\n' | kv-drop b)
assert_eq "$out" "$(printf 'a=1\tc=3')" "drop removes field"

# kv-strip — every \t and \n becomes a space, including a trailing newline
out=$(printf 'hello\tworld\nnext' | kv-strip)
assert_eq "$out" "hello world next" "strip replaces interior tab/newline"
