# Horizontal scaling register

This document owns the register of everything that keeps a service from
running as more than one instance. It is a living document, never "done":
it exists from day one so that the first single-instance assumption is
recorded when it is written, not reconstructed from an incident after the
second instance is running. `docs/ARCHITECTURE.md` §"Deployment shape"
states the replica counts; this register says why the fixed ones are fixed.

## Purpose

Every service here runs as one instance until it does not. The moment a
second one starts, everything that silently assumed it was alone breaks,
duplicates or diverges — and the assumptions are scattered across the code,
each one obvious to whoever wrote it and invisible to whoever scales it.

`AGENTS.md` §"Living documents and their owners" makes this register a
duty: whoever writes
something a second node would break, duplicate or diverge from adds it here
in the same change set. Writing it down costs a paragraph while the reasoning
is fresh; finding it again from the symptoms costs an incident.

## What belongs here

The usual shapes:

- a singleton process or supervisor that must not exist twice
- a periodic timer or scheduled job that would run twice
- an in-memory cache, counter or rate limiter that would diverge
- node-local pub/sub that a second node would not hear
- a write to the container's own filesystem
- an unclaimed poll of an upstream that rate-limits per address
- a connection the account gets exactly one of

## Register

For each entry: **what it is** (module, process, path), **what goes wrong at
two nodes**, and **what coordinating it would take** (a lease, a leader
election, an external store, a per-node shard, or a decision that the
service stays single-instance by design and the manifest says so).

| Service | What | What goes wrong at two nodes | What coordinating it would take |
| --- | --- | --- | --- |

## Lean Mac fork

One application instance owns global shortcut capture and the residency timer. HistoryStore serialises its connection in an actor; SQLite WAL and a busy timeout coordinate accidental second connections, while the app uses a distinct fork path. Starting multiple interactive instances still risks duplicate shortcut handling, so verification runs one interactive instance. The DEBUG fixture does not register a hotkey and uses a separate temporary history.

## Optional transcript files (lean Mac)

HistoryStore serialises writes in one app. Daily JSONL files additionally use nonblocking filesystem locks to coordinate another local process; a busy lock produces an export warning rather than delaying clipboard delivery indefinitely. A partial final line is repaired before the next append, while a complete line without its final newline is preserved. Individual text/JSON filenames include a result UUID and writes are atomic. These are local files, not a distributed export service: synchronisation across machines or remote filesystems is not coordinated by the app.
