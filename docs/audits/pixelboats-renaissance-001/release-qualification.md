# Pixelboats Renaissance release qualification — 2026-12-01

Historical engineering evidence for **PIXELBOATS-RENAISSANCE-001**. This record
qualifies the exact source and artifacts below; it grants no authority for a
different build or future change.

## Disposition

**HOLD — owner physical evaluation remains required. No automatic mainline merge.**

The integrated candidate is **4a86ff073231651fb3a0a6db94e360dbc68f5d6f**
(candidate 8), on
[integration/pixelboats-renaissance-001](https://github.com/techrote/cybersand/pull/816).
The seven selectable canvases, principal Long Coast, vessel mechanics,
conservative flooding, live voyages and Physics Lab use the ordinary CyberSand
native World, Workbench and retained Rapier integration.

**All final Pixelboats-specific automated gates passed:** pinned Linux/Windows runtime build, native and targeted sanitizer regressions, both complete source-application campaigns, and the independently extracted Windows application. The actual distributed owner entry launched twice; the copied runtime modules, altered-source refusal and restored seal also passed. The evaluator is ready for the owner's physical assessment. The current evidence does **not** establish responsive real-time presentation on the target hardware, complete execution of every Lab preset, or a long-duration leak-free soak.

The documentation checkpoint `569b7d83c3b5ad33c97e0672d3e7b02b14ae94e6` is
separate from the tested application commit. It records results, corrects two
stale shared-canvas documentation limits and removes eight newly added generated
logs from the current tree. Its [Documentation/provenance run](https://github.com/techrote/cybersand/actions/runs/46579719947)
passed. A subsequent integration correction refreshes only the intentional portable
Godot class cache for the two new canvas classes, as explained below. That cache is
excluded from the sealed evaluator. Gameplay, native, launcher, fixture and
qualification-driver bytes remain the tested candidate 8 bytes. Original
logs remain recoverable by immutable Git objects and original CI artifact hashes;
[generated-log-custody.json](generated-log-custody.json) records that boundary.
The four inherited Pixelboats audit logs remain unchanged.

## Exact delivery identities

| Item | Identity |
| --- | --- |
| Tested application commit | `4a86ff073231651fb3a0a6db94e360dbc68f5d6f` |
| Tested source tree | `f3c710a1eed86dc94f79612f0054f96cfd6acb7b` |
| Completed qualification | [Run 46567484613](https://github.com/techrote/cybersand/actions/runs/46567484613) |
| Windows evaluator | [Artifact 15451396886](https://github.com/techrote/cybersand/actions/runs/46567484613/artifacts/15451396886), containing `CyberSand-Pixelboats-Windows.zip`, 97,199,570 bytes |
| Evaluator inner ZIP SHA-256 | `fea7d2cb8f0cc524c0c2d9123e5e53f0b62fb756914516bc93bc337442b84081` |
| Sealed manifest SHA-256 | `cf5df14991f2e2452043c301a8d15eaed26b8ff06877a7ae796a779d7c929b74` |
| Windows native SHA-256 | `75370a089a1bbc66ac9296fb6e3d654197e3fe3e521d4b1f1a843c551fa33b14` |
| Linux native SHA-256 | `911644a787cb5c0f90989cb0859ca99d56cd11d8da3ad04712eea562c00c8a98` |
| Original complete Windows source report SHA-256 | `406b78238e292c8d63a1dd0cc9d82232ba5bc70fd6e9843ac504ffe3a020df7c` |
| Original extracted report SHA-256 | `bc140198d593732aa407642e464ec0203f81c70e29cfbb7ab2e2c9ec989ace9d` |
| Original extracted evidence | Artifact `15453736248`; ZIP SHA-256 `6a5088e7f2a9390788f545e1bbde419316de4ce686fec47c2412bffcdf369696` |
| Independently verified delivered files | 1,643 sealed payload files; 219,971,870 uncompressed bytes excluding manifest |

The archive includes the pinned Godot 4.7 runtime, retained Rapier 0.35.2,
source-built Windows native extension, required Visual C++ runtime files,
notices, provenance, the owner guide and the ordinary entry points.
The manifest binds the complete delivered payload. The original package receipt
was created before the independent extracted campaign and therefore retains
its historical `extracted_execution: pending` field; the later extracted receipt
and this release record supply that result without rewriting the sealed archive.

The owner entry verifies the payload, copies it into a fresh writable execution
directory, imports that copy, runs Compatibility/ANGLE and verifies the original
seal again. Saved starts and logs use a commit-specific user directory. A
successful exit retires the temporary execution copy. A failed launch retains
its diagnostic path. There is no manual dependency assembly.

## Implemented product

| Area | Delivered behavior | Qualification boundary |
| --- | --- | --- |
| Canvas selection | 512×512, legacy 512×768, 512×2048, 1024×1024, 1024×2048, 1024×4096 and 1024×8192, expressed height×width; compact starts avoid principal-world initialization. | All seven have native operation and actual body admission/teardown; dedicated integrated graphical cases are a smaller set. |
| General canvas contract | Aligned sides 512–8192, at most 8,388,608 cells; the existing lower-level 256-cell minimum remains where required. | Per-edit, protected-set and authored-record budgets are unchanged. |
| Exploration | Long Coast has ten named reaches, varied bathymetry, reefs, docks, a finite industrial reservoir and constructed passages; a lightweight route strip records nearby visited landmarks. | The actual full runtime journey is headless; ten separate rendered views are not a complete graphical journey. |
| Vessel population | Workboat, Light Skiff, Heavy Barge, Experimental Hydrocraft and Flooding Test Vessel centralize hull, loading, force and equipment properties. | Live parameter editing is delivered; arbitrary hull-topology authoring, large-fleet scaling and live payload refill are not. |
| Propulsion and buoyancy | Body-axis stern force, independent pitch torque, reverse authority, wet propulsion, native distributed buoyancy and flow-relative resistance. | Two-dimensional planar pitch; no independent three-dimensional roll or yaw. |
| Effective weight | Ctrl Pump, Space Unweight and deterministic simultaneous neutral behavior; carried equipment receives the modifier, released equipment does not. | Gravitational force changes; inertial mass, inertia and cellular gravity do not. |
| Loading | Persistent ballast and trim change actual mass, local COM and inertia; absolute compartment loading and cumulative transfer counters feed the same mass model. | Discrete mass-map and inlet-momentum approximations are explicit; exact coupled energy conservation is not claimed. |
| Equipment | Laboratory and physical anchors, Brace, stern Kick, two releasable physical payloads and a water-contact-dependent physical drogue. | Tethers are bounded unilateral spring/damper forces; they are not new Rapier rope-joint primitives. |
| Flooding and bilge | Two 14×6 local cellular compartments conservatively exchange native Water; bilge removes owned quantity only after the world accepts discharge. | 168-cell capacity; hydrostatic redistribution without resolved internal slosh velocity, pressure, trapped air or hull fracture. |
| Workbench and voyages | Normal authoring, pause/step/speed controls, material edits and Wave live-voyage save/open; body poses, loading, equipment, Water, driver phase, camera and visited landmarks persist. | Held actions reopen neutral; Rapier warm-start caches are reconstructed; Current/Inertial live voyages are not implemented. |
| Physics Lab | Actual runtime parameters, eleven physical-tick-driven schedules, mechanical overlays, bounded 900-observation history, two plots and explicit session CSV. | Missing quantities remain unavailable or labelled estimates. Complete execution of all eleven schedules is not established. |
| Camera and feedback | Follow, look-ahead, zoom, compact piloting view, status cues, compartment occupancy presentation and navigation aid. | Hosted images support layout review; target-hardware feel and complete visual acceptance remain with the owner. |

Canonical contracts remain in [Pixelboats](../../systems/pixelboats.md),
[large worlds](../../systems/pixelboats-large-worlds.md) and
[flooding/Lab](../../systems/pixelboats-flooding-lab.md). The
[baseline manifest](../2026-11-30-pixelboats-renaissance-001/baseline-manifest.json)
identifies accepted main, inherited Pixelboats, owner feedback, examined
programmes and rejected wholesale research imports.

## Qualification results

| Gate or witness | Final result | Scope |
| --- | --- | --- |
| Pinned build | PASS | Source-bound Linux and Windows native binaries with pinned engine/dependencies |
| Native regression | PASS: 192 core tests; 122 standalone hydro checks | Original native artifact retained; engine hydro fixture separately has 123 checks |
| Targeted sanitizer campaign | PASS | ASan/UBSan and compartment/boundary witnesses; not a blanket ThreadSanitizer claim |
| Complete Linux application | PASS: 30 processes | Includes all seven inherited Workbench regressions, full coast journey and two fresh-process voyage families |
| Complete Windows application | PASS: 30 processes | Same complete source scope; required before sealing the evaluator |
| Independently extracted application | PASS: 28 processes | Original report binds the identical source, runtime, manifest and upstream full Windows report |
| Workbench and Physics Lab | PASS: 265 checks per campaign | Actual UI, defaults, drafts, selection, scheduler portions, plots/export and ordinary application controls |
| Mechanical runtime | PASS: 435 checks / 7,679 semantic steps across resets | Includes 1,800-step compound stress and separate full flooding/bilge recovery |
| Calm cruise | PASS: 37 checks / 5,040 steps across trials | Controlled compact-basin speed budget |
| Paused checkpoint | PASS: 501 checks | Exact unchanged state plus changed-body, material-contact and continuation counterexamples |
| Seven-canvas native campaign | PASS: 4,074 checks per source platform | Native operation, persistence, dirty-region and hard-surface snapshot locality, and boundary edits |
| Principal physical traversal | PASS on both platforms | 16,997 Linux / 16,964 Windows native and physical journey steps; 122 true internal transitions each |
| Principal graphical operation | PASS on source and extracted campaigns | Ten distinct landmark views and continued native/physical operation; no full graphical-traversal claim |
| Compact and principal fresh-process voyages | PASS on both source platforms and extracted Windows | 30+76 compact and 33+79 principal creator/reopener checks; exact paused native bytes/hash and 120 new physical steps |
| Actual owner entry | PASS twice | Correct source/native binding and pre/post seal checks; four import/game stderr logs empty |
| Actual copied modules | PASS | GUI executable, VC runtime, native extension and retained Rapier DLL verified by observed path and hash |
| Altered-source refusal and restoration | PASS | Modified controller refused; restored original passes verification |
| Physical owner acceptance | PENDING / HOLD | Windows 11, Ryzen 5600X, TITAN RTX, 1920×1080 feel and performance |

Every reported passing gameplay qualification process must have a natural zero
exit, completed source-bound receipt and no qualifying diagnostic failure.
The separate Windows module-inspection gate deliberately stops its own probe
after collecting loaded-module evidence; that controlled cleanup is not counted
as a naturally completed gameplay case. Counts
from a component footer do not override an overall failed source or package
campaign. The final source and original artifact hashes are retained in
[release-qualification.json](release-qualification.json).

The complete source matrix contains 20 focused families and 7 inherited Workbench
regressions, with 30 processes including import and independent voyage creators.
The extracted application matrix contains 18 focused families and the same 7
regressions, with 28 corresponding processes. Only the identical-byte repeated
all-canvas native campaign and full headless coast journey are omitted after
packaging. The principal graphical witness, both fresh-process voyage families,
actual owner entry twice, loaded-module check, altered-source refusal and restored
seal remain mandatory.

The native compartment campaign exercises 78,020 checks, 12,600 redistribution
ticks and 10,000 transfer cycles in both ordinary and sanitized builds. Those are
standalone compartment iterations, not a moving-vessel physical soak. The actual
mechanical suite has 7,679 semantic steps across reset trials, including a
1,800-step / 30-simulated-second compound sequence. Its longest same-vessel lifetime
is 1,984 steps / 33.067 simulated seconds. The coast journey is about 283 simulated
seconds. No multi-hour soak or long-duration total-process memory plateau is claimed.

## Performance interpretation

| Principal 1024H×8192W measurement | Linux hosted runner | Windows hosted runner |
| --- | ---: | ---: |
| Native-only measured steps/s, 128 samples after 64 warmup | 56.157 | 72.510 |
| Native-only p50 / p95 / p99 / max step ms | 17.126 / 19.989 / 20.452 / 23.170 | 13.455 / 14.825 / 14.905 / 15.105 |
| Native initialization seconds | 3.425 | 2.433 |
| Complete headless journey native and physical steps | 16,997 each | 16,964 each |
| Complete headless journey wall seconds | 1,417.841 | 1,150.657 |
| Complete headless journey semantic steps/s | 11.988 | 14.743 |
| Farthest measured vessel x, cells | 7,984.122 | 7,984.417 |
| Actual forward 64-cell transitions | 122 | 122 |
| Separate graphical rendered FPS | 2.950 | 1.924 |
| Graphical timed frames / seconds | 180 / 61.025 | 85 / 44.177 |
| Actual principal live-voyage save / resave seconds | 4.321 / 4.223 | 3.483 / 3.439 |
| Tracked Godot static bytes, journey start → finish | 183,340,667 → 215,853,965 | 186,265,452 → 218,757,196 |

The published journey ticks already subtract the starts captured by the traversal
fixture. Raw crossing-row counters are absolute; the initial crossing sample is
not another transition and is not subtracted a second time.

These rows measure different workloads and clocks. Native-only throughput
excludes the complete application; full headless traversal includes the actual
native and Rapier owners but no graphical presentation; rendered FPS is measured
on hosted software backends. None is a physical Ryzen 5600X / TITAN RTX measurement.

The [performance comparison](performance-comparison.md) retains baseline,
intermediate and final rows, initialization/persistence timings, subsystem
measurements and memory qualifiers. It does not infer optimization causality from
different shared runners.

Existing active/sleeping regions, native dirty tracking and regional publication
are reused. Small terrain edits do not rebuild all world collision. An
exclusively owned prepared-cell vector can be consumed instead of copied, with
an isolated equivalent-state memory witness. Full material/history image planes remain.
An ordinary partial RG8 image update can detach a 16 MiB retained CPU buffer at the
principal size. Regional GPU publication still retains full-extent current and
previous RGBA8 targets; this is not a virtual tiled renderer. An 8192-wide-capable
backend remains necessary. The [rendering audit](rendering-locality-audit.json)
states the source and library-level evidence without assigning all latency to one
operation.

## Defects repaired during adversarial qualification

**Exact paused save/reopen:** unchanged paused body publication used to wake
three retained Wave-state bytes. The repaired path preserves the authoritative
mask only for an exactly unchanged physical state, ignoring publication serial.
Every genuine body change and resumed step retains the normal wake/contact path.
The old-runtime negative control produced exactly 34 intended failures out of 501
checks; the repaired runtime retains strict byte/hash comparison and meaningful
changed-body/material counterexamples. The application voyages use separate
creator and reopener processes, not only a codec round trip.

**Lab draft and status synchronization:** actual screenshots exposed stale
accepted ballast/trim values and a stale Running label. Passive refresh now
updates untouched editors while preserving focused text, changed drafts and open
menus. Explicit Apply remains necessary. Stop accurately clears the active
schedule and held experiment input.

**Lab default precision:** actual image review then exposed two editor increments
that could not represent their own defaults: gravity ramp 10 became 10.1 and
tether stiffness 180 became 181. Candidate 8 changes only those increments and adds
actual UI assertions that opening and applying untouched settings leave the
complete vessel/flood parameter dictionaries unchanged. Runtime defaults and
bounds remain unchanged.

**Actual Windows launcher:** candidates 5 and 6 passed full source qualification
and sealed successfully, but the independently extracted owner entry could not
resolve `Get-FileHash` under its Windows PowerShell environment. Candidate 7,
inherited by candidate 8, uses the existing verifier's .NET streaming SHA-256
pattern. Archive verification alone was never accepted as proof of a working
launch. The failed original receipt remains in
[owner-launch-candidate5-negative.json](owner-launch-candidate5-negative.json).

Other cross-lane checks cover mass receipt admission despite an obsolete force
packet, attached versus released equipment gravity, mature payload collision
grace after reconstruction, local Water ownership and unchanged Workbench
shortcuts. The [mechanical audit](mechanics-final-qualification.md) maps all 20
requested compound cases to their actual proof and remaining gaps.

## Broader repository CI and portable bootstrap correction

The separate Art Workbench workflow failed source admission on both platforms at
candidate 8, and repeated the same rejection after the documentation checkpoint.
Godot imported the two new canvas classes and updated the intentionally tracked
`godot/.godot/global_script_class_cache.cfg`; the strict clean-source guard then
correctly refused that modified checkout. Earlier Art component summaries passed,
but a refused collaborative cohort is not a passing cohort.

The integration correction refreshes that existing portable bootstrap file from
actual pinned-engine import output. It adds only **CyberPixelboatsCanvas** and
**CyberWorkbenchCanvasLimits**: 127 existing entries are unchanged, two entries
are added, and no class is removed. The generated Git diff exactly matches the
SHA-256 retained in the original CI admission-failure artifact. The repository
instructions, three-bootstrap-file policy, ignore rules, required-file checker,
source-identity guard and qualification thresholds remain unchanged.

The actual sealed evaluator contains zero `.godot` cache members. Its launcher
generates imports in the isolated execution copy. This correction therefore
changes no delivered application member and does not replace or relabel the
tested candidate 8 ZIP. The original failure and exact correction are retained in
[bootstrap-cache-refresh.json](bootstrap-cache-refresh.json). The broader Art
campaign must pass its existing clean-import gates on the corrected head; consult
the current PR checks for that separate result. A Pixelboats campaign PASS alone
does not assert that every repository workflow passed.

## Known limitations and acceptance work

- Physical Windows 11 launch/driver behavior, core feel, complete graphical travel,
  camera comfort and sustained target-hardware performance remain unqualified.
  The evidence does not establish responsive 60 FPS principal-world operation.
- Full material and presentation planes remain; universal rendering-backend
  support and complete elimination of world-area-dependent work are not delivered.
- All eleven Lab schedules are implemented through normal runtime APIs. Selected
  portions of schedules have executed through the integrated UI; no complete
  eleven-preset runtime campaign is established. Contract tests do not qualify
  the full eleven-experiment portfolio.
- Grounded Pump, maximum-speed anchor deployment, crest-timed Unweight/Pump
  re-entry, airborne ballast changes and several peak-load/recovery envelopes
  lack dedicated witnesses. Coexistence in a compound test is not an isolated
  behavioral envelope.
- The rough-water compound flooding case is conservative throughflow with zero
  final internal quantity. Full flooding/sinking and bilge-only recovery are
  separately measured in calm Water; rough-water full recovery remains open.
- Exact integer Water quantity does not imply exact inlet momentum, internal
  slosh dynamics or energy conservation. The model has no trapped-air, fracture,
  thermal or solute simulation.
- Wet preserve-world vessel deletion/replacement is refused until bilged.
  Automatic conservative spill on arbitrary wet-vessel destruction is absent.
  Explicit full reset retires both inventories.
- Live voyages currently require Wave Flow and rebuild Rapier solver caches.
  Future trajectories are not promised bit-identical. Material-only authored
  starts and full live voyages retain distinct persistence contracts.
- Finite reservoirs can empty. New general source/sink/gate/variable-level
  apparatus, arbitrary hull editing, a scored mission network, live payload
  refill and large-fleet performance qualification are not delivered.
- Bounded observed body/joint counts and Godot tracked memory do not establish
  an engine-global absence of leaks or a long-duration total-RSS plateau.

These limits are part of the HOLD recommendation, not hidden follow-up acceptance.
The source and package tests demonstrate working integrated fundamentals within
their measured scope. They do not replace the owner's physical evaluation.

## Owner route and evidence index

Extract the complete evaluator ZIP into a new folder and open
**Open Pixelboats.cmd**. A first fresh launch opens the paused 512×768 Wavy
Boats inlet; an existing recovery session may supersede that start. For the compact
introduction, open **World / vessel**, select **512×512**, **Mechanical Basin** and
**Workboat / Inlet Runner**, then click **Create selected world**. Wait for ready
and press **P**. Selecting **1024×8192** automatically selects **Long Coast**;
click **Create selected world** to apply it. **F9** opens Physics Lab.
**Authoring tools** restores the full Workbench controls.

Ctrl+S remains Workbench Save start and neutralizes boat input; **Ctrl+Down** is
reverse thrust while holding Pump. Use **Save voyage** for live Wave state.
The included [owner evaluation guide](../../operations/pixelboats-evaluation.md)
provides the complete controls, expected distinctions, tests A–K and diagnostic
collection procedure.

| Evidence | Record |
| --- | --- |
| Exact source/build/package/application custody | [release-qualification.json](release-qualification.json) |
| Native original-member hashes | [candidate8-native-originals.json](candidate8-native-originals.json) |
| Baseline and inheritance | [baseline-manifest.json](../2026-11-30-pixelboats-renaissance-001/baseline-manifest.json) |
| Performance and large-world qualification | [performance-comparison.md](performance-comparison.md) and final candidate 8 platform records |
| Mechanical laws, compound cases and lifecycle | [mechanics-final-qualification.md](mechanics-final-qualification.md) |
| Flooding, Lab, actual images and fresh-process voyages | [flooding-lab-final-qualification.md](flooding-lab-final-qualification.md) |
| Remaining rendering locality | [rendering-locality-audit.json](rendering-locality-audit.json) |
| Original generated-log custody | [generated-log-custody.json](generated-log-custody.json) |
