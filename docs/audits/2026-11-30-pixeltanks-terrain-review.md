# PixelTanks terrain, custody and observer review

This review began with the native/material slice executed at
[797d72b4341bec2b1a8e122191d004664a9aba5e](https://github.com/techrote/cybersand/commit/797d72b4341bec2b1a8e122191d004664a9aba5e).
It supports PIXELTANKS-GENESIS-001, epic #817 and Draft PR #818. It does not
qualify unexecuted later source or replace owner physical Windows evaluation.


## Final executed checkpoint

The final reviewed native/material checkpoint,
[0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8](https://github.com/techrote/cybersand/commit/0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8),
passes its [native](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142324160122),
[Linux](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142324160507)
and [Windows application/sealing](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142336135941)
gates. The earlier source797/source7 failures below remain historical evidence.
The [final record](../../evidence/pixeltanks/genesis-terrain-final-0d33fd5.json)
retains the exact source, test blobs, conservation checkpoints, worker comparisons
and platform-specific results.

Both platforms pass 123 terrain-binding checks, 400 longrun checks over 18,240
actual ticks, 74 loaded-fleet custody checks, 81 loading/rut checks and 29 worker-
continuation checks. The native release and sanitizer suites each pass 4,328
assertions, alongside 192 retained core tests and 117 pure hydro checks.

The longrun retains every grain in its own initial ledger: 7,058 Sand on Linux,
7,051 on Windows. Collection/release events are 196/196 and 200/200; relocation
events are 5,187 and 3,884. All 31 checkpoints, bounded histories, deliberate
15-to-16 body transition, midpoint native/cargo equality and teardown pass.
Separate loaded-fleet trials cover nonempty bucket continuation.

Both worker budgets preserve the full 50,455,172-byte horizontal-world CYPS
payload and cargo on reopen. Matching-phase live hashes and chassis poses are
also equal. This repairs the source7 test's comparison of different transient-
occupancy phases without dropping serialized native authority from the gate.
Both principal world geometries reconstruct complete saves and continue with
a remote machine; their extended ordinary drives still stall before completing
the routes. The Ascent test does not separately assert whole-world byte equality.

No native material-custody, observer, bounded-query or worker-equivalence defect
remains in this executed scope. Tool momentum/cutting energy, calibrated soils,
total fluid/rigid momentum, complete routes and owner physical qualification
remain explicit limitations. Evaluator extraction is tracked separately by the
programme. Draft/HOLD still applies.

## Historical evidence and disposition

[Native job 142265942473](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142265942473)
passes 4,328 focused terrain assertions in both release and ASan/UBSan, 192
retained native core tests and 117 pure hydromechanics checks.
[Linux job 142265941923](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142265941923)
and [Windows job 142273091857](https://github.com/techrote/cybersand/actions/runs/46537128064/job/142273091857)
each pass 117 terrain-binding checks and 74 shared loaded-fleet checks. Both
broader platform jobs fail the same Physics Lab anchor-load experiment; package
sealing is skipped. This is positive subsystem evidence with overall Draft/HOLD.

The numerical results, exact source and original artifact hashes are retained
in [the evidence record](../../evidence/pixeltanks/genesis-terrain-hydro-cargo-797d72b.json).
No owner-hardware, render-FPS or general cross-platform trajectory claim follows
from these hosted tests.

## Material authority

| Challenge | Implemented boundary | Executed witness |
| --- | --- | --- |
| Duplicate or missing material | Push uses existing native relocation; collect/release transfer one Powder tuple between World and one bounded native cargo bank. | Exact grain totals through 3,600 native ticks and 1,477 transfer events. |
| Metadata loss | Parcel retains material, state A, state B and temperature. Liquid/gas/agent/hard material cargo is refused. | All nine admitted Powder species retain all four tuple fields through 27 transfers; liquid fixtures remain unchanged. |
| Crossing walls or bodies | Sources under transient masks are refused. Hard/non-Powder paths, destination masks, world bounds and diagonal hard corners stop displacement. | Native obstacle, corner, bounds and blocked-cargo cases. |
| Same grain moved repeatedly by one scan | Push visits the leading side first; destinations lie ahead of the remaining scan. | Native tuple-transport and repeated-operation cases. |
| Stale equipment command replay | The facade checks each cargo owner's monotonic local ID before assigning the shared native ID. Native IDs are separately monotonic. | The two-machine test replays a real receipt and retains exact parcels and the native sequence. |
| Cross-machine cargo spending | Each machine has a separate bank; receipts are routed by that bank. | Both excavators retain their own cargo through selection, save/reopen and independent unloading. |

World material and native cargo have separate explicit custody. Natural
reactions continue only for material in the World. Powder reactions are paused
while held; release resumes the normal native rules. The cargo tuple does not
promise to serialize transient scheduler or contact-observation history.
Between-tick native writes use the existing scheduler admission semantics.

The command preallocates its bounded touched chunk/temperature region before
transferring material. The tests exercise admission refusal and bounded capacity,
but do not claim recovery from process termination or arbitrary allocator
failure during an external-owner mutation.

## Mechanical tick boundary

The actual runtime sequence is controls and mechanical forces, previewed
occupancy, bounded tool commands and cargo receipts, final physical sampling,
native tick, accepted native response, incremental hard colliders, then Rapier.
The preview changes only current occupancy; it consumes no response serial and
does not perform material reconciliation. The final sample sees the real mass,
inertia and COM after material receipts.

Mechanical owners admit changing mass, inertia, friction and a consistent
COM-relative geometry offset. Proxy sizes, topology and identities remain
fixed within that coupling roster. Ordinary Workbench owners retain their
immutable contract. The exact native/Godot tests exercise both the mechanical
admission and ordinary refusal paths.

Raster/cargo/probe bounds are finite. One material command scans at most 625
candidate cells, modifies at most 64 and searches at most 12 cells per path.
The facade admits eight commands per batch. Support probes span at most 192
cells at half-cell resolution; they do not scan the complete canvas. Rendering
uses a bounded material/RGBA crop without computing the World state hash.
Optional ruts currently run only for the selected runtime machine.

## Persistence and observer reconstruction

CYPS persists physical cellular authority. Cargo, vehicle definitions and
mechanical poses live in the enclosing PixelTanks continuation. Rapier handles,
solver caches, previous contact observations and live recovery tethers are
reconstructed or deliberately released; none is fabricated from saved material.

The live physical-state hash includes transient obstacle indices and body IDs;
CYPS does not serialize those masks. Save/reopen equality therefore compares
complete CYPS bytes plus separately saved cargo and mechanical ownership.
Same-phase worker comparisons retain the full live hash. The source7 worker
witness exposed this distinction by incorrectly comparing a post-step live
hash to a fresh reopened mask; its one/four-worker hashes and poses themselves
match. No native physical law or codec change is needed for that correction.

The optional observer flag enables existing granular-arrival observation on
the unexposed tick-zero restoration candidate before installing saved native
time. Default callers remain opted out. A paired native regression restores
tick 30 with observation disabled/enabled, verifies identical physical hashes
and CYPS bytes, then verifies 24 identical continuation ticks without bodies.
The restored World allocates 262,144 bytes of observer storage in that fixture.

The [explicit protected-source transition](2026-11-30-pixeltanks-observer-restoration-transition.md)
passes the existing [Documentation and provenance job](https://github.com/techrote/cybersand/actions/runs/46537134280/job/142265966019).
The compatibility lock and checker logic are unchanged. This confirms source
provenance and the tested observer-only behavior; it does not assert bitwise
Rapier replay across a save/reopen boundary.

The two-machine runtime witness reconstructs 12 physical bodies once, preserves
both loaded inventories, rejects a corrupted secondary mass transactionally and
retires old/final physical owners. On Linux it carries 52+50 Sand cells and
retains a total of 1,413; on Windows it carries 53+21 and retains 1,415.
The tests paint at the actual tool mouth, so differing physical trajectories
can produce differing authored counts. Each run independently conserves its
own exact ledger.

## Remaining mechanical limits

The support/friction constants, ground-pressure estimate and slip-induced
displacement budget are explicit model approximations. Pressure is force per
two-dimensional contact length, not Pa. Raw Clay currently remains an immobile
native solid. There is no independent compaction, cohesive-soil or pore-pressure
law.

Tool commands move actual cells at the articulated tool pose, but do not compute
a cutting-energy budget or an equal and opposite tool impulse per transferred
grain. Joint dynamics and nearby native contacts remain physical. Force-limited
cutting and a complete exchange of grain/tool momentum remain terramechanics
work.

The hydro component conserves material ownership but computes a modeled body
wrench. Current/FreeMass Water has no continuous fluid velocity field receiving
an equal and opposite propulsor or drag impulse. The tested scope includes
actual Water sampling, bounded displaced-volume buoyancy, wet propulsion,
ballast/topology changes and land–water–land traversal; it excludes closed
total fluid/rigid momentum, flooding and trapped-air mechanics.

No further native custody or observer defect was found in this review's stated
scope. The retained limitations belong in continuation qualification, and the
earlier source797 anchor failure is retained as historical evidence. Source7
passes the native material gates and a 400-assertion, 18,240-tick four-machine
workload with 196 collect events, 196 releases and 5,187 relocations while
preserving 7,058 Sand cells. Its only broader Linux failures are the two
worker-reopen hash-phase comparisons described above. Physical Windows
evaluation remains separate.

The same source7 longrun passes all 400 assertions on hosted Windows: 18,240
ticks, 200 collected/released cells, 3,884 relocation events and exactly 7,051
Sand cells retained. Platform-specific fixture poses explain the differing
ledger baseline. Native/cargo bytes, body ownership and teardown remain exact
within each run. Windows repeats only the worker-reopen hash-phase assertion
failures outside this passing material workload; package sealing is skipped.
