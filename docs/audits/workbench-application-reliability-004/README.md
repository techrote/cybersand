# WORKBENCH-APPLICATION-RELIABILITY-004 — initial application candidate

Disposition: Draft/HOLD. Exact starting source `44f87dbc6f6e23126842429fd7f2d188ffde4a32`, tree `b3a39de17f6e2395079dfa6077593dc51f68a10b`.
Predecessor #935 focused run 47479101778: three completed successful jobs
(plan, Windows, Linux). Historical Windows 44/45 natural exits and earlier
cold presentation observations remain separate and unresolved.

## Implemented scope

- Track live non-persistent positive-serial scenario admissions in a mutex-owned
  bounded 32-entry receipt map. Bind outcomes to caller serial and admission
  revision; refuse capacity or duplicate serial rather than evict receipts.
  Retain existing native snapshot/hash/generation adoption conditions.
- Explicitly record unlatched scene-command and reset supersession, preparation
  refusal, worker-side completion, and outstanding retirement after Stop joins.
  Deferred physical candidates remain pending until commit or retirement.
- Main observes unsuccessful receipts even without a fresh snapshot. A stopped
  owner that committed but did not provide an adoptable snapshot is reported
  separately rather than pretending to roll back the native world.
  Block overlapping legacy Tower/Water replacements from discarding Main's
  pending scenario transaction. Persistent staging retains its own protocol.
- Opt-in startup phase markers cover initial native construction, Main entry,
  shader selection, initial image/textures, appearance LUTs, glow, Workbench
  setup, first process, render callbacks and matching scenario observation.
  Render post-draw is not physical visibility and is not a readiness gate.
- Preserve all 19 predecessor lifecycle assertions; add seven assertions for
  successful receipt acknowledgement, overlapping Main admission, live
  successor and Stop retirement. Outcome race is intentionally adjudicated:
  a committed result is not mislabeled as cancellation. Original six
  focused fixtures per OS and original watchdogs are unchanged; candidate
  campaign records startup instrumentation and requires 26 assertions.

## Evidence boundary and handoff

Implementation is source-reviewed only at publication. The hosted campaign
must execute against this exact new source. No performance gain, cold first
visible frame, complete terminal-outcome population, broad historical
reliability recovery, native/runtime rebuild, portable Windows evaluator or
physical owner acceptance is asserted. Persistent hot stage, standalone
legacy Water exit/apply, direct non-scenario commands, ordinary Stop UI
population, additional repeated session and cumulative/Web qualification
remain separately required. No engine, native source, LFS payload, default
material or deadline change.

Integrators: review this narrow delta against #935 before applying application
and fixture changes to cumulative desktop or Web; no changes to those branches.
Design choice: preserve the existing snapshot adoption handshake rather than
using receipt completion as an alternate readiness path. A full queue returns
refusal, not silent loss. Legacy overlapping Tower/Water transitions wait for
the existing admitted scene owner; reversing this requires a qualified
replacement/cancellation handshake, not a bare dictionary clear.

## Follow-up generation and timing fence

Bind successful worker receipts to the exact physics World generation and first
matching snapshot publication. If the latest immutable snapshot proves that
a newer generation overtook an unadopted commit, retire the pending graph and
pause; do not claim rollback of an already committed native World. Record the
receipt clock at Main retirement and the first upload/draw callback for each
observed replacement generation. Explicitly pass the diagnostic selector into
the isolated paint/lifecycle child environments. A post-draw callback is not
physical scanout; multiple uploads before one draw may coalesce. These are
source changes requiring the fresh exact-head focused campaign.
