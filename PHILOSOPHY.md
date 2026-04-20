# pjf — Pipe Journal Fabric

## What it is

**Advanced Unix pipes with replay.**

A small set of shell scripts that make file-backed, line-oriented streams
durable, replayable, and wireable into a DAG — while staying inside the
ordinary Unix model where anything that can read and write lines is a
first-class participant.

- A **topic** is a file.
- A **record** is a line.
- A **consumer** is a `tail -F` with offset bookkeeping.
- A **transform** is an awk body.
- A **stateful reduce** is an awk body plus an append journal that is also the sink.
- A **topology** is a YAML file compiling to supervised `bash -c "..."` pipelines.

No broker, no schema registry, no client library. Any process that can
append a line to a file can produce; any process that can read lines
can consume.

## What it is not

Not Kafka, not Kafka-Streams. The streaming-framework shape was an early
inspiration but rebuilding Kafka-Streams in shell is not the goal and ends
in specialism creep. The goal is a small core of genuinely Unix primitives
— pipes, tails, awks, files — that happen to give you durability and replay
for free.

If you need a distributed log, use Kafka. If you need exactly-once, use
Kafka. This gives you a local, single-node, at-least-once event fabric.

## Target use cases

- LLM agent swarms on one machine (observability + replayability matter
  more than throughput).
- Log parsing and local event aggregation (anything that starts with
  `tail -F /var/log/…`).
- Prototype coordination between heterogeneous processes — shell, Python,
  Go, anything that reads and writes lines.
- Audit-first workflows where `cat topic.log` being the record of truth
  is a feature.

## Core design choices

**kv-line as transport.** Records are TAB-separated `key=value` fields
per line. Values carry anything except tab and newline (the writer strips
those). No quoting, no escaping. Awk and LLMs both produce this format
reliably — which is why the original JSON-based design was retired.

**`.kfmt` suffix marks structured topics.** Any other filename is raw —
one value per line. `tail -F /var/log/syslog > topics/syslog.log` is a
valid source with no adapter. `wrap:` and `unwrap:` ops make the format
boundary explicit in the topology.

**Small, orthogonal primitives.** The DSL has `from`, `to`, `group`,
`wrap`, `unwrap`, `transform`, `reduce`, `action`. Each expresses something
composition can't. Specialist ops (`filter`, `map`, `count`, `window_count`,
`join_table`, `pair`, `branch`, `tee`) are rejected — they're either
sugar over `transform`/`reduce`, or achievable via N pipelines sharing a
`from:`. Two ways to do the same thing is a design smell.

**At-least-once, not exactly-once.** Crash boundaries may produce duplicate
records in sinks. Reducers maintain per-key state and restart from the
journal; they may replay a tail of records across a crash. That's the
tradeoff for cross-process coordination via files.

**Append journal for state.** A reducer's sink file IS its state journal.
Each emitted line carries `__offset=<N>` plus the state snapshot for the
affected key. Restart = scan the journal for last-per-key and highest
`__offset`, resume. No temp-rename dance, no separate state files,
append-atomicity at OS level. State is a restart aid; the journal is the
source of truth. **Consequence**: reducers must call `emit()` on every
input for crash-safety. A reducer that buffers partial state without
emitting will lose that buffered state across a restart — the consumer
resumes from the journal's highest offset, which doesn't include the
unemitted records. Downstream consumers filter/dedupe the resulting
state-snapshot stream.

**Agents are pure stdin → stdout.** No topic knowledge, no offset tracking,
no consumer groups. They read kv-lines, emit kv-lines. Routing lives in
the topology. An agent port to a new language is just re-implementing the
transform.

**Everything is a file.** State, offsets, topics, config. `cat` and `ls`
reveal the entire system state. Not nostalgia — it's the cheapest
observability mechanism available.

## Honest limits

- Single node. Not distributed.
- At-least-once. Expect occasional duplicate records at crash boundaries.
- Throughput ceiling: thousands of records/sec — fsync + `tail -F` + per-record
  awk is the bottleneck.
- No schema enforcement. Missing keys downstream → silent drops (users can
  add `transform` guards at ingest).
- No ACL. Anyone with filesystem access reads everything.
- Reducer journals grow linearly; no automatic compaction (can be done
  offline with an awk last-per-key pass).
- Sparse-emit reducers (buffer-then-emit patterns like 2-way joins) lose
  any buffered partial state across a crash — durability is tied to
  emission. Emit every input if you need full durability.

## The primitives

### stateless transform
```
transform: @<awk-body>
```
Pre-parses fields into `kv[]`, provides `kv_emit()` helper. Filter and
map are just different shapes of this:
- predicate: `if (cond) kv_emit()`
- mutation:  `kv["k"] = v; kv_emit()`
- projection: `delete kv["internal"]; kv_emit()`

### stateful reduce
```
reduce: <key-field> @<awk-body>
```
Per-key state: `state[name]`. Per-record fields: `kv[name]`. Emit a
journal row with `emit()`. Sink is the journal; rehydrates on restart.
Crash-safety rule: `emit()` on every input. In-memory `committed`
advances only inside `emit()`, in lockstep with the journal.

### format boundary
```
wrap: <key>      # raw line -> <key>=<line>
unwrap: <key>    # kv-line  -> value of <key>
```

### routing
- multi-consumer fan-out: two pipelines with the same `from:`, different `group:`.
- conditional routing: two pipelines with complementary `transform:` predicates.
- n-way merge: two producers writing to the same `to:` topic.

### escape hatch
```
action: <path> [args...]
```
Any executable that reads and writes lines. Used for LLM calls, complex
parsing, anything awk-awkward.

## When not to use

- Distributed systems.
- Sustained throughput above a few thousand records/sec.
- Exactly-once semantics required.
- Untrusted input, multi-tenant, or anything with access-control needs.

## Summary

The substrate is small on purpose. If a problem looks like it needs a new
primitive, first try composing pipelines of `transform` + `reduce`. If that
doesn't work, check whether the primitive is genuinely new or is sugar in
disguise. Reject the sugar.
