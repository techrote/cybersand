# Persistence and reconstruction decision

**Disposition:** synthesis candidate / Draft / HOLD. No save-format change.

CyberSand should keep durable state in CyberSand's existing contracts and rebuild
Rapier state behind its owner interface. The selected owner-thread integration
does not require old files to contain Rapier handles, contact caches or opaque
snapshots. The candidate also repairs loss of a completed cellular response when
the ordinary Web owner exports a CYSD1 level. Reconstruction is a mechanical contract; it must never be presented
as exact continuation of a previous solver trajectory.

## Evidence intake

The independently reviewed R02 donor is [PR #811](https://github.com/techrote/cybersand/pull/811),
head `469399ac95ff0c4c00b7ddf69ab49e77f62aaa19`, based on accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Its 17 changed files are research,
apparatus and workflows; it does not implement a production persistence upgrade.
The relevant executable campaign is source
`d652e9c296d2358d4a6b458dca6b59ca28fd09b1`, Actions run `46441444800`, artifact
`15389404250`. The [retained donor record](https://github.com/techrote/cybersand/blob/469399ac95ff0c4c00b7ddf69ab49e77f62aaa19/docs/research/rapier-renaissance-r02/runtime-evidence-linux-2026-11-30.md)
distinguishes that Linux execution from earlier prepared-but-unexecuted fixtures.

The donor established these bounded results, which this synthesis consumes as
historical evidence rather than relabelling them as newly executed tests:

- Same-build StateManager restore reproduced lossless body traces for its rest,
  moving, dense-contact, geometry-resize and articulated fixtures. Repeated and
  fresh-process restore were included.
- Pose/velocity/sleep reconstruction did not preserve exact continuation. On the
  isolated 0.36.1 candidate, maximum vertical-velocity differences reached
  `97.2611465454` in the rest/contact case and `83.8441009521` after geometry
  change. Those are fixture observations, not product acceptance tolerances.
- Every one of the 13 emitted 0.35.2 snapshots was refused by 0.36.1. All Bincode
  cases failed in both directions. Two reverse-direction moving JSON examples
  happened to load; this is not a supported migration contract.
- A separately source-bound separation-ray follow-up at `66aa7ccd2eb58a464e99758fac584f8106e8fd09`
  refused every StateManager export encoding on both backends because the custom
  shape could not be serialized. This occurs before the separately documented
  dispatcher-restoration issue can be exercised.

The current accepted source was independently checked in
`demo_save_codec.gd`, `web_demo_controller.gd`, `demo_snapshot.hpp`,
`persistent_area_continuation.hpp` and the existing native continuation fixture.
Their contracts agree with R02's narrower conclusions.

## Authoritative state and migration

| Existing contract | Authoritative contents | Derived or omitted state | Effect of this candidate |
|---|---|---|---|
| CYSD1 level | Native five-byte material/state/temperature tuples; supported metadata; at most three fixed Physics Pit body projections | Native tick/activity/event history, arbitrary body/joint graph, masks, Rapier contacts/islands/solver caches | Same reader and writer; no byte conversion. Import reconstructs, and native clock resets. |
| Workbench named Save / Flatten | Authored material baseline, acknowledged edits, actor definitions/options and provenance | Evolved body motion, controller/equipment runtime, constraints' warm starts, host queues | Same authored reconstruction; no mechanical-resume promise. |
| Native CYPS | Native continuation state within the admitted format and solver domain | Rapier runtime, controllers, transient body occupancy and combined host frontier | Unchanged native semantics. A native hash does not identify the complete coupled application. |
| Persistent-area CYPS2 profile | Exact admitted native capsule, tick/hash identity and authored/profile manifest | Live actor/Rapier/controller graphs and unsupported solver state | Keep strict runtime/profile identity and body-mask refusal. Backend independence does not authorize weakening admission. |
| Proposed optional backend capsule | Backend-private state under an exact runtime identity | Whole-application state unless explicitly captured elsewhere | Not added by this candidate. Unknown build/version/features/custom shapes must refuse if exact continuation is requested. |

No existing save requires conversion because the candidate changes neither these
readers/writers nor their admitted domains. A future backend upgrade can continue
to parse the same authored/level bytes while producing different contact,
sleeping, CCD or articulated trajectories. That change needs mechanical
qualification. Existing strict runtime-digest checks remain binding even when a
file's schema is unchanged.

CYSD1 body identities are their fixed-model positions in the bounded array. It
does not already contain a general stable entity/shape/material graph. Future
vehicle or ObjectShard continuation therefore needs deliberate application
state, including stable identity, canonical geometry/material ownership and
controller/constraint state where relevant. This mission does not pretend that
such a general save format already exists.

## Capture and reconstruction boundary

Capture must occur after completed owner work, with exclusive native ownership
and no partly applied geometry or command transaction. `demo::copy_level` is not
a const query: it clears transient obstacles to read stored temperatures. The
next native step must rebuild body masks from the accepted physical projection.
Clearing masks also clears transient contact accumulators. The owner must retain
the completed cellular response before export and consume it at its ordinary
next physical-step boundary. The witness therefore separates uninterrupted,
capture-only and restored arms.

Decode and validate the complete supported representation before changing live
authority. Native `import_level` constructs a private replacement before its
ownership swap; invalid codec/native inputs preserve the live World. This is
not a promise of rollback after arbitrary later scene allocation/backend failure.
The synthesis owner's command-generation fence is a separate runtime authority:
reconstruction mints a fresh generation and never revives RIDs, queued commands,
leases or publication receipts from a retired owner.

An exact checkpoint request cannot silently degrade to approximate
reconstruction. When canonical state is insufficient, or a version, material,
identity, joint topology or required backend cannot be represented, refuse. A
completed native checkpoint is not proof of a completed combined physics cut.

## New real-application witness

`godot/tests/test_rapier_synthesis_reconstruction.gd` exercises the ordinary Web
host on desktop with its real native World, actual Rapier bridge and CYSD1
controller paths. This is useful application evidence for shared semantics; it
does not establish execution in an actual browser.

`tools/rapier_synthesis/run_reconstruction.py` registers these modes:

- uninterrupted control and capture-only control;
- live scene retirement followed by import;
- repeated import and fresh-process reconstruction from the same file;
- invalid version, interrupted/truncated file, checksum/trailing data, reserved
  native material identity, malformed body metadata and unavailable backend;
- explicit refusal of unrepresentable Wave state without live-state mutation.

Moving, contact/rest and changed-terrain cases run with native workers 1 and 4.
The original 32-arm corpus is retained; two additional rest/contact arms repeat
capture before advancing, specifically to test preservation of the first
completed response.
The witness checks stored native tuples, body values within the existing `1e-5`
boundary tolerance, sleeping flags, fresh native generations, finite subsequent
states and exactly one native/physical step per explicit advance. It measures
capture, reconstruction and scene teardown and records post-restore differences
without treating those differences as automatic failures of the level format.

Reproduction after the ordinary project import:

```sh
python3 tools/rapier_synthesis/run_reconstruction.py \
  --godot /absolute/path/to/Godot \
  --out /absolute/new/reconstruction-evidence
```

The runner binds source HEAD, tracked delta, fixture/controller/bridge hashes,
actual loaded-library file hashes and engine executable hash. Nonzero process
exit, script error and timeout remain failures even if a result marker exists.
It does not admit the upstream editor-shutdown abort as a successful test.

## Execution status and retained failures

The first local attempt parsed successfully using Godot 4.7.2 and the selected
0.35.2 Rapier library. Every executed real-host process was then killed by
`SIGKILL` immediately after backend registration, before host initialization or
the first observation. The existing persistent-area native continuation fixture
was independently killed in the same way. A bounded resource probe recorded
`131952 KiB` maximum child resident size and no application assertion output.

These are retained environment/execution failures, not successful reconstruction
evidence or a demonstrated physics defect. The initial campaign is
`reconstruction-quick-01`; no fresh reconstruction result exists in that attempt.
Temporary raw logs from this first attempt did not survive the executor reset;
the tool-visible outcomes are retained in the boundary-regression record. The
subsequent qualified campaigns below retain their own source/runtime scopes.


### Recovered Linux baseline and native continuation

After the first environment reset, the actual Godot 4.7 runtime executed
**32/32 process runs successfully against the stated stored-state/refusal
contract**. These are deliberately labelled pre-capture-fix results. They
demonstrate mechanical reconstruction, generation retirement, malformed-input
refusal and healthy continued execution; they do not demonstrate identical
solver continuation or transparent capture.

The [pre-fix matrix](evidence/persistence-linux-before-capture-fix.json) binds
accepted base `2e8d81dd9510657e537e52a6e9e493e9576bf89c` and actual fixture/runtime bytes.
The engine executable SHA-256 is `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`,
selected Rapier is `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`,
and the accepted native extension is `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d`.

All 15 case/mode trajectory pairs match across native workers 1 and 4 in this
corpus. The rest case contains an actually sleeping body. At the reconstructed
boundary, native tuples and the supported body fields satisfy the existing
contract. Over 120 subsequent steps, restored trajectories differ from the
uninterrupted controls:

| Case | Maximum position delta (x / y) | Maximum velocity delta (x / y) |
|---|---:|---:|
| Moving, then contacting material/terrain | 0.054916 / 1.317230 | 1.158674 / 102.063332 |
| Rest/contact | 0.020477 / 0.006500 | 1.064319 / 0.445155 |
| Removed terrain support | 0.752686 / 0.744843 | 6.525166 / 2.338926 |

Repeated same-process imports and fresh-process imports can also diverge after
matching the stored boundary. The ordinary controller retires its bridge but
retains its fixed RigidBody2D nodes. The fresh-process arm creates a new backend
graph. Neither arm claims solver-history equivalence.

The inherited native persistent-area fixture independently passes **136
assertions**, including 65 ticks of exact native continuation, live/late
body-mask refusal, invalid identity/schema refusal and cancellation. Its
[separate record](evidence/persistence-boundary-regressions-linux.json) must not
be conflated with the non-exact combined native/Rapier CYSD1 result.

Advisory medians on this shared Linux host were 59.60 ms for capture, 77.26 ms for
reconstruction and 25.72 ms for scene teardown. These are not measurements of
the owner's Windows hardware.

### Preserved capture negative and implemented repair

The rest/contact capture-only arm had identical body bits and native hash
before export. Export itself changed no body bits, but its first subsequent
physical step diverged, reproducibly with native workers 1 and 4. Over the
registered horizon, its maximum position differences were 0.024139 pixels in x
and 0.006470 in y. The moving/geometry capture controls happened to match; those
successes did not generalize.

Source inspection traces the destructive boundary: `demo::copy_level` calls
`World::clear_transient_obstacles`, which also resets transient contacts and
ballistic body impulses. The ordinary host previously requested
`rigid_body_results()` on the following step, after export had cleared those
contact terms.

The candidate repairs this in the synchronous host without changing native code,
body laws or the CYSD1 schema:

- Before export, retain the completed packed cellular response as transient owner
  state. Do not apply it during capture.
- Repeated saves at the same boundary retain the first response, rather than
  replacing it with a read of cleared accumulators.
- At the next ordinary physical boundary, consume it once only if native object,
  native generation, bridge object, completed native tick and completed Rapier
  step identities still match.
- Replacement and exit retire the record. A rejected import preserves it along
  with the current World. A stale record falls back to the current response;
  it cannot replay retired authority.

The [focused repair receipts](evidence/persistence-capture-repair-focused.json)
preserve source scopes. An intermediate fix completed six real-host processes
and restored bit-identical body/sleep traces for the 120-step rest capture
control. The final guard then passed **51 adversarial assertions**, including
repeated capture, every identity fence, one consumption, no replay, no early
application, refused-import retention and replacement. These passes are not
silently promoted to full final-source platform qualification.

The final runner retains all original 32 arms and adds two repeated-capture rest
arms, for **34 processes**. Capture-only comparisons now gate body-bit and sleep
identity and native hash equality after the next mask rebuild. The first final
local orchestrated attempt was interrupted by another executor failure; that
failure remains in the historical focused receipt.

### Final Linux capture-repair qualification

After restoring the pinned Godot 4.7 executable and the same selected Linux
runtime objects, the complete fixed-host matrix passed **34/34 processes**.
The [final source-bound record](evidence/persistence-linux-final-capture-fixed.json)
starts at published checkpoint `deb53e5ed02b1ef84f311dc3ce89256fbe72519e` and binds
the unchanged production host, fixture, codec, legacy bridge and actual runtime
bytes. Its only reconstruction-runner change strengthens failure detection for
ordinary engine `ERROR:` and `FATAL:` diagnostics. That runner is Git blob
`f1d240c7228243dcd29a8906f3dfb0e7656e79ee`, SHA-256
`29864ef4d93b016eb4dbddae00ae1f575b4eeb555c664d325e8b1e3210d1a1c4`.
This is source-file-bound local Linux execution, not an assertion that the
complete evolving branch was already a clean hosted qualification.

Every process exited zero, with no script, parse, ordinary engine or fatal
diagnostics. All eight capture-transparency checks passed: moving, rest/contact,
repeated rest capture and changed terrain at native workers 1 and 4. Body bits and
sleeping flags remain identical to uninterrupted controls across the 120-step
horizon. Native physical hashes differ immediately after capture because export
removes masks, then match at every recorded step after the ordinary mask rebuild.
All 16 nonempty trajectory pairs also match between the two worker counts.
Each adversarial process completes 51 checks, including three report-write checks;
the serialized report contains the preceding 48 checks. The rest fixture begins
with sleeping flags `[true, false, false]`.

The stricter runner was independently challenged with successful-looking fake
processes that emitted script, parse, ordinary engine and fatal diagnostics. All
four were rejected, and a clean success was admitted. The
[five-control record](evidence/reconstruction-runner-diagnostic-gate.json) retains
those results. No fixture requires an exception for intentional engine errors.

The full matrix consumed 124.99 cumulative process seconds on this shared host.
Advisory medians were 47.17 ms for capture, 64.25 ms for reconstruction and
22.86 ms for scene teardown. Reconstructed trajectories still show the recorded
differences from uninterrupted execution; capture transparency does not turn
CYSD1 into an exact solver checkpoint. Raw reports, saves, logs and their hashes
are retained under `build/rapier-synthesis/reconstruction-final-local03`,
together with acquisition receipts and the diagnostic controls. The committed
evidence retains the summary, input identities and raw-file hash manifest;
archives and logs are not committed. Hosted campaign artifacts provide their
separately identified raw execution evidence with 90-day retention.
Committed-source hosted qualification, Windows execution, actual browser
execution and the owner's physical evaluation remain distinct gates.

### Owner prototype was falsified and repaired

The owned-session regression passes **78 assertions** on actual Rapier,
including deferred copied commands, strict whole-batch admission,
sequence/step/generation refusal, detached observations, foreign-thread API
refusal, two independent World2D spaces, removed bodies, real query-flush
callback retirement and complete lease cleanup.

The independent test first demonstrated that owner source SHA-256
`1dcf98380fe7696db0cdc1a2a3c98ee4210cb233ba9b1979c747a410bb7e5637` stepped and
consumed queued commands with terrain installation pending. The same unchanged
regression passes after the explicit terrain barrier at source SHA-256
`574a4a5d640deabef6a48131ff939ba5e08e18f916ee2843d931da50a3ca2eb5`.
The regression hash is
`c82acb6e03fe76e8c9a42a1b31c2fbce637ed43b71a87f725b951b3455d52b19`.
Complete and partial pending terrain now refuse before command consumption;
finishing installation releases the original admitted batch. Both negative and
fixed receipts are retained in the boundary-regression record.

## Concrete consumer handoff

ObjectShard should retain native material/inventory and geometry authority and
use the selected owner interface for generation-bound body operations and
observations. Its next implementation step is to connect its existing bridge to
that owner and verify retirement, geometry acknowledgement and no duplicate
inventory during promotion/demotion. Its existing live-continuation refusal
remains; authored reopen must not be renamed a live checkpoint.

Pixelboats, PixelTanks and PixelFlyers should share the same runtime owner and
logical body/command generation contract. Native fluids, fuel/material payloads
and structural material remain application authority. Rapier contact caches and
backend handles remain reconstructible runtime detail. Durable articulated
resume is a separate capability requiring all needed body, joint, geometry,
controller and coupling-frontier state, with explicit mechanical acceptance.
