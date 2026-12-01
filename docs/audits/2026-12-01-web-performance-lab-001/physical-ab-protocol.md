---
title: Physical Web performance A/B protocol for Web Renaissance
status: Planned
document-kind: runbook
scope: Owner hardware follow-up for selected performance changes; no owner evaluation performed
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [hosted-7aa-render-memory.md, render-memory.md, ../../operations/web-performance-lab.md]
---

# Physical Web performance A/B protocol

**Consumer: WEB-RENAISSANCE-002. Status: prepared, not executed.**
This measurement supplement follows the integration owner's evaluator and
browser policy. WEB-RENAISSANCE-002 chooses the candidate, approved execution
route and acceptance criteria. It does not create a second owner evaluator.

The [hosted results](hosted-7aa-render-memory.md) cannot qualify the owner's
Windows, Firefox or TITAN RTX performance. A successful launch or request for
the default rendering backend also does not prove that the intended GPU
rendered the workload.

## Seal the pair and the execution route

Start with one integration-approved baseline. Apply one candidate change to
that exact base. Preserve immutable source commits or a complete content
manifest for local changes. An older application with unrelated differences
is not an A/B baseline for a newer application.

| Identity | Required receipt |
| --- | --- |
| Application | Source commit/tree, local delta, application-source manifest and SHA256, build-info seal, native WASM and PCK hashes |
| Candidate | Exact patch/hash, affected files, intended behavior and unchanged simulation contracts |
| Build | Godot, Emscripten, native dependencies, compiler options, profile, toolchain lock and thread setting |
| Harness | Harness commit/file hashes, command/options, corpus identity and actual served-file hashes |
| Machine/browser | Exact browser version/channel and automation revision, OS build, CPU/RAM, GPU and driver |
| Display/run | Canvas backing size, viewport, device-pixel ratio, zoom, refresh rate, visibility/focus, quality/overlays and power/thermal conditions |

Keep both arms on the same browser/driver, geometry and machine conditions.
Name the application seal separately from the harness seal: a newer observer
may test an older sealed export, but both identities must remain explicit.

Use the owner-approved automation or manual route. A Playwright Firefox
harness requires a compatible supported browser build; an arbitrary stock
Firefox executable path does not establish compatibility. Qualification of
the owner's installed Firefox through a separate approved route remains
WEB-RENAISSANCE-002's responsibility. Do not label bundled automation
Firefox as the owner's browser.

## Verify actual GPU rendering

Use a sealed harness revision supporting the explicit
`--render-backend software|default` selector. Software remains the cloud
reproducibility control. Select **default** for the physical GPU experiment
and use headed operation through the supported route. Record parsed options
and final launch arguments/preferences; exact CLI spelling follows that
runner's help.

Default mode omits software-forcing settings. It does not bypass browser
compatibility decisions or prove hardware use. Record renderer/vendor from
the application's actual WebGL context where available, browser graphics
diagnostics, and GPU-process/OS evidence identifying the intended adapter.
Retain Godot's renderer/adapter observations too.

SwiftShader, llvmpipe or another software renderer means this is still a
software-rendering measurement. Missing or contradictory adapter evidence
means hardware use is unverified. Keep unrelated tabs, background GPU work
and diagnostic capture outside measured windows under the owner's procedure.

## Match state and preserve correctness

Use identical world/save/fixture bytes, seed, dimensions, material options,
input sequence, worker request and fixed native step policy. Record actual
resolved workers and native readback, not only Auto. Keep the selected
Rapier execution architecture unchanged.

Run the common correctness corpus: empty/resting, Wave512, representative
and active 1024, sparse and dense 2048, an active material front, and modest
active/sleeping actor cases. Predeclare the timed subset for the candidate,
including useful work and a negative control. Retain every correctness result.

Compare authoritative state at the **same native tick index**, using existing
hashes/checkpoints and promised deterministic contracts. Preserve material
and quantity checks, body identity and save compatibility. For wall-clock
throughput windows, restore the same initial checkpoint and replay the same
tick-indexed actions. Different completed tick counts at equal wall time are
throughput results, not equivalent terminal states.

For shader/upload changes, compare actual pixels/bytes, including blend
boundaries, view clipping, quality modes and the expensive control path.
Readback/hashing belongs outside timing windows. Isolated shader parity does
not qualify product overlays, UI or final composition.

## Balance order and distinguish cold from warm

Report browser/process startup, first world construction/adoption, first
material activation, first Rapier use and settled operation separately.
Use the same declared conditioning in both arms. A new tab is not a fresh
browser process; a fresh process does not prove that OS, network and driver
caches are cold. Record what was actually reset.

For warm comparisons, disclose a fixed warmup and restore identical semantic
starting states. For resting worlds, reach and record equivalent settled
activity. Do not warm one arm longer because its result looks worse.

Use complete balanced blocks, such as ABBA followed by BAAB, restoring the
world/checkpoint before each arm. Start with at least three complete blocks
for each predeclared important comparison. Keep failures and regressions.
If order effects or machine variation exceed the apparent change, report
inconclusive evidence; the integration owner decides whether more blocks
are worthwhile.

Use bounded wall windows for rates, retain actual elapsed time and counters,
and cap stress runs and the session. Treat paired blocks as comparison
units. Adjacent frame intervals are not independent repetitions of the
experiment.

## Keep clocks, interaction and memory scopes distinct

| Scope | Capture and interpretation |
| --- | --- |
| Native semantics | Native ticks/s, completed ticks, fixed game-time progression, activity/chunks and native phase timings |
| Physics | Physics steps/s, duration, bodies/contacts/sleeping; separate Rapier from material work |
| Browser | Process callbacks/s, RAF intervals, timer lateness, supported Long Tasks, visibility and callback wait |
| Preparation/upload | Native copy/preparation, Image preparation and texture-update API admission separately |
| Drawing/presentation | Renderer CPU submission, valid supported GPU timing, rendered frames and presentation opportunities separately |
| Interaction | Browser event, command admission, native state change and first rendered/acknowledged change, with endpoint and clock |
| Memory | WASM capacity/limit, available native live counters, JS heap and separately named process-memory observations |

Report median, p95, p99, max and sample count for every available clock.
Unavailable or disjoint GPU timing stays unavailable. CPU API admission and
post-draw callbacks do not establish GPU completion. Keep deliberate fences
and their cost separate from ordinary throughput.

Replay a fixed harmless interaction sequence under the same load and verify
authoritative state as well as responsiveness. Browser event-to-render
acknowledgement is a latency proxy, not measured input-to-photon latency.
Measure bounded large-world responsiveness even when semantic throughput is
poor. Presentation cadence may improve responsiveness without improving
native throughput; report those outcomes separately.

Compare diagnostics enabled/disabled as its own balanced experiment.
Preserve publication/collection/serialization cost. The hosted RG8 fixture
measured hundreds of milliseconds in diagnostic readback: screenshots,
pixel reads and hashes must stay outside timed intervals.

For replacement memory, match constructor/adoption overlap, ticks, render-copy
scope, sequence and retirement boundaries. Missing counters remain null.
Name OS measurements precisely, identify processes and avoid double-counting
shared pages. WASM capacity, JS heap and process memory are not automatically
additive. Stable capacity can conceal retained live allocations; growth can
reflect reusable capacity, fragmentation or caches. A leak verdict needs
a repeatable live-use trend and appropriate release boundary.

## Retain evidence and defer acceptance to integration

Keep original receipts, artifact/file SHA256 values, source seals, hardware
and browser diagnostics, per-arm samples, correctness/pixel results, order,
failures and cold/warm labels. Show paired differences and per-block spread;
disclose timer resolution and insufficient tail sample sizes.

Promotion remains with WEB-RENAISSANCE-002 and its existing correctness and
platform gates. A browser-specific improvement with another browser's
regression remains scoped evidence. Preserve rejected and inconclusive
results as completely as successes. Presentation or observer changes must
not alter simulation laws, fixed steps, authoritative state, body identity,
persistence or save compatibility.

The physical receipt must name the hardware and route that actually ran.
Until it exists, the owner-hardware result is **pending**.
