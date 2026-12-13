---
title: Workbench interfaces to the separate native performance programme
status: Current
document-kind: audit
scope: Read-only comparison of prepared admission, Restore, copied observations and runtime seams
canonical-for: []
last-reviewed: 2026-12-03
related-documents: [native-performance-interface-review.json]
---

# Native performance interface review

The ordinary Workbench remains independent of #815 and #800. This review imports
no donor implementation and grants no combined runtime or performance acceptance.
GitHub readback confirmed both donor heads remain open Draft PRs at the exact
commits below. [Issue #838](https://github.com/techrote/cybersand/issues/838) owns
their performance convergence, including protected ancestry and fresh combined
qualification. Its current discussion still separates native scheduling from
prepared admission and leaves physical owner acceptance outstanding.

| Reviewed role | Exact commit |
| --- | --- |
| Accepted main | `7b991938a2b66e3d82e062873eac654eada02282` |
| Ordinary Workbench checkpoint | `092913d6a4778010c6eb164af434e9733859669b` |
| #815 production performance | `dcb3d450e14232cea143ff8b2227b9e9f2792c05` |
| #800 prepared admission | `485cb89e7e50bdddb7681abfc6b271ed430cfc84` |

## Concrete compatibility findings

**The current Workbench retains the existing native boundary.** At the reviewed
ordinary checkpoint, `simulation_worker.gd`, `microscenario_host.gd`,
`prepared_physical_session.gd` and the four inspected native adapter/bridge files
are byte-identical to accepted main. There is no difference in `native/`,
`godot/native_extension/` or `third_party/`. Main's two prepared advance/adopt
functions and Setup's rectangle compiler also remain unchanged. The accompanying
JSON records the exact blob identities and function comparisons. This is source
compatibility evidence; the principal's runtime-custody comparison and actual
application qualification remain separate.

**Keep #815's worker polling and its native binding together.** The donor changes
three existing delay calls to `CyberNativeCellWorld.precise_delay_usec`, while
retaining their predicates and 100/250 µs intervals. Its new binding is native
code. Copying only the worker script would introduce a method unavailable in the
retained ordinary runtime. Future convergence must preserve request, epoch,
pause/manual-step and physical acknowledgment fences; the helper does not create
semantic ticks or justify a higher reported native rate. See the
[worker calls](https://github.com/techrote/cybersand/blob/dcb3d450e14232cea143ff8b2227b9e9f2792c05/godot/scripts/simulation_worker.gd#L1803)
and [native binding](https://github.com/techrote/cybersand/blob/dcb3d450e14232cea143ff8b2227b9e9f2792c05/godot/native_extension/cyber_native_cell_world.cpp#L160).

**Preserve one prepared transaction and its copied facts.** #800 delays retained
World fact capture until a refusal actually needs it, but retains healthy
completed-boundary validation, the retained fingerprint and final commit guard.
It reuses the private candidate's physical hash only after its final construction
write and before commit/discard; continuations retain their uncached fallback.
New command-status, workspace or diagnostic refreshes should not add another
whole-World capture or fingerprint. Recovered proposals still need fresh native
admission; this private frozen-candidate reuse does not authorize reuse of an old
proposal's permissions. See
[preparation](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/native_extension/cyber_prepared_liquid_world.hpp#L126),
[candidate values](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/native_extension/cyber_demo_bridge.hpp#L887)
and [commit guard](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/native_extension/cyber_prepared_liquid_world.hpp#L1178).

**Restore memoization has a specific companion change.** #800's one-entry memo
keys exact extent plus a private deep copy of edits, returns copied runs and is
Main-thread only. Its paint capacity probe deliberately calls the uncached
compiler so a temporary append/pop cannot copy into or evict the installed
start's memo. The ordinary candidate still has the original uncached compiler
and calls `Setup.rectangles` in that probe. If the memo is adopted later, adopt
that probe adjustment with it; keep failed compilations, edit/extent invalidation,
the independent compiler and 32,768-rectangle bound. The current seven-writer
change only touches Setup's writer and does not require another geometry cache.
See [memo](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/scripts/workbench_setup.gd#L647)
and [paint probe](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/scripts/shared_workbench.gd#L1862).

**Terrain preparation and its observations have different authority.** #800's
larger 128-chunk/4 ms terrain budget applies only to a frozen prepared Workbench
owner. It is not a general render budget or a workspace preference. Token-bound
typed timing marks travel beside identity/readiness data, and commit marks are
published only after successful application. Preserve those distinctions when
reconciling Main: cancellation or a superseded owner must not publish an old
commit as current. Avoid fetching an entire prepared terrain publication just
to show timing labels. See
[Main preparation](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/scripts/main.gd#L6235),
[worker commit](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/scripts/simulation_worker.gd#L695)
and [bounded mark copying](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/scripts/prepared_physical_session.gd#L160).

**Diagnostic telemetry and runtime-file evidence must remain separate.** The
held NetGraph owner already consumes `host.latest_snapshot`, existing counters
and cached upload metrics; it does not need a new native observation per label.
#800's faster runtime-file SHA-256 still reads the file afresh on every explicit
evidence request, through bounded chunks. Caching that digest would alter the
evidence contract; calling it on the HUD's scheduled path would add avoidable
file I/O. Keep the original native, physical, publication and draw clocks
distinct. See [copied observations](https://github.com/techrote/cybersand/blob/8f44c4fda235bdf9b845cc4792b37e524d078694/godot/scripts/workbench_netgraph.gd#L282)
and [fresh file observation](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/godot/native_extension/cyber_demo_bridge.hpp#L639).

## Admission consequence

There is no source-level reason to make ordinary A/B/C maintenance wait for
either performance donor. Future #838 integration should compare the actual
combined prepared admission, repeated Restore, refusal/cancellation, worker
completion and teardown paths with matching rebuilt runtimes. Do not sum donor
speedups, import donor runtime claims into this application or remove retained
fingerprint/commit guards. The donor source review does not establish cumulative
Windows cadence, memory behavior or physical acceptance.
