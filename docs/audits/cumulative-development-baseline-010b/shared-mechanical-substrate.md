# 010B shared mechanical substrate — 12 December 2026

**Focused implementation and Linux qualification; Draft/HOLD.** This record
belongs to the required shared foundation, independently of further M5 scientific
corrections. The implementation predecessor is
`b9c2bce5da53e061b402cc9865c7cfef3d58e0b7`. The
[source-delta and execution receipt](shared-mechanical-substrate.json) records the
exact changed-file SHA-256 identities and runtime identities. It does not relabel
the existing selected native or Rapier binaries.

## Corrected defect and physical adverse control

The dynamic mechanical owner permits a shape revision or support-body retirement
and logical-ID reuse without advancing a mechanical step. Its command envelopes
already require the current roster revision. However,
`mechanical_environmental_forces.virtual_contacts` previously checked a contact's
generation and completed step only. A consumer could rebind to the successor
roster, supply an old support observation, and produce a new, otherwise valid
command envelope. That envelope applied the obsolete support impulse to the new
geometry or successor body.

The new actual-engine fixture uses a real ray contact at x=118 on a 64-cell-wide
support. It shrinks the support to two cells, or physically retires it and creates
a two-cell-wide successor with the same logical ID. Both transitions retain
mechanical step zero. With the original implementation, an old contact is accepted
in both cases and physically changes chassis velocity by approximately
(0.0800000, -0.1666667) and successor support velocity by
(-0.0400000, 0.0833333). The original-source run exits 1 and retains eight failed
expectations in the receipt. This is an actual stale-contact physical effect, not
only a forged dictionary test or a successful engine exit.

The correction requires `roster_revision` on every contact supplied to a dynamic
owner and checks it against the captured status before returning any translated
intents. Static owners retain the original exact schema and force law. A missing
revision refuses as `contact_schema`; a stale or non-integer revision refuses as
`stale_contact_roster`. The caller must collect the contact at that frontier;
copying a fresh revision onto old contact data is outside the contract.

The same fixture now passes 40 checks over both cases. Refusal leaves the actual
body states unchanged. Fresh contacts against the admitted narrow support still
advance the sole owner, with independently computed chassis/support impulse
response and equal/opposite linear momentum. Both actual space leases retire.

The existing `test_environmental_vehicle_mixed_segmented.gd` contact producer gains
only the current `sample.status.roster_revision` field. Its physical predicates,
original controller laws, environmental inputs, independent impulse ledger and
full case population are unchanged. The subsequent
[native coupling qualification](shared-mechanical-native-coupling.md) executes
this fixture with the recovered support-wake source and actual native World.
The original focused no-native run below remains separately scoped.

## Actual qualification

All listed executions use pinned Godot 4.7
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` and the selected Linux Rapier library
SHA-256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
The isolated test project copies the actual source files and selected addon;
it loads no native extension. It changes neither source implementation nor
physics settings to obtain a pass.

| Actual engine fixture | Result | Scope |
| --- | --- | --- |
| New contact roster frontier | 40 checks PASS | Same-step shape change, retired support ID reuse, fresh reciprocal impulses, retirement |
| Original mechanical member roster | 592 checks PASS | Actual membership, geometry, queued-command fences and populations through 256 |
| Original mechanical consumer binding | 210 checks PASS | Actual capture, queueing, stale/provider and ownership boundaries |
| Original mechanical vehicle consumers | 3,915 checks / 842 mechanical steps PASS | Five donor hulls, distributed flight law, fixed and dynamic reciprocal track support |
| Original mechanical consumer delivery | 6,792 checks PASS | Existing synchronous/deferred delivery populations and physical equality |

The four original fixture files are byte-identical to the predecessor. The total
is 11,549 checks across these five successful executions. Timing data from the
delivery fixture is retained in the raw evidence and does not establish a new
performance claim on this shared host.

The reproducible command for each fixture is:

```sh
Godot_v4.7-stable_linux.x86_64 --headless --audio-driver Dummy \
  --path <source-staged-project> --script res://tests/<fixture>.gd
```

Original control processes have a 180-second deadline. The fixture and log hashes,
actual commands, return codes and per-process durations are in the JSON receipt.
The initial isolated editor import completed its class scan but returned 134;
the direct actual-engine executions above subsequently exited naturally. Early
fixture-development refusals are not counted as qualified results.

## Vehicle dependency decisions

Keep the selected #886 ownership/interval/coherent-material architecture. Vehicle
consumers do not require M5 compact destruction. The applicable interfaces are:

| Consumer requirement | Existing interface and obligation |
| --- | --- |
| Sole mechanical authority | `CyberRapierOwnedSession.initialize_cohort`; main-thread live objects and one leased Rapier space |
| Membership and geometry | `reconcile_members(generation, roster_revision, members)` with per-member geometry revisions; retire/rebind adapter tickets after roster changes |
| Native time and completed occupancy | `mechanical_interval_session.bind_native_world`, then begin/prepare/advance/complete; actual native World commits one 1/60-second semantic interval across 1–16 segments |
| Detached force planning | `mechanical_consumer_adapter.sample` and atomic `deliver`, or deferred `prepare` / `submit`; force coordinates and COM remain unchanged |
| Vessel controls | `mechanical_environmental_forces.boat`; the actual native host still supplies wetness, hydrodynamics, material displacement and reactions |
| Track support | `virtual_contacts`; generation/step and dynamic roster revision fence the copied hits; native bearing and terrain mutation remain host-owned |
| Stable material bodies | `object_shard_owned_session`; native inventory, completed poses, acknowledgement, supported return and actual physical retirement remain authoritative |
| Ordinary Workbench handoff | `workbench_mechanical_acquire` requires a paused actor-free, single-plane World; this is not admission to combine a second live vehicle owner with that World |
| Persistence | Mechanical capture does not save a native material World; retain existing authored-start and explicit unsupported reconstruction boundaries |

The raw shared coupling guard is 4,096 bodies. Dynamic member reconciliation also
has a 1,024-shape aggregate limit. Standard semantic reconstruction/capture admits
256 bodies and 1,024 shapes. The coherent material adapter separately admits
16 material bodies. Those limits are distinct from the 32,768 terrain/render
rectangle cap. No capacity was increased by this correction, and low-level capacity
does not confer qualification of a larger vehicle population.

Native workers remain native-only; Rapier workers and main-thread live scene
ownership retain their current separation. Cell layout, the 198-slot material
catalogue, botanical state, save formats and default-off M5 are untouched by this
increment. Their integrated qualification belongs to the shared donor campaign.

## Rapier donor authentication and containment

Live #886 remains at `d52688eb2e49079019db66ac81abf7cedc80ed3e`. #916 at
`73f4f44ea282f8e3a26b1757e5156f83d0ce0be2` is Windows engine identity/replay
apparatus, not a physical correction. #933 at
`20e3e73aa62dea1a72c2e8ddaaf8c772b09be93f` implements the bounded fixed-ball/wall
experiment. #937 at `ce16c6ae0e93997f1b22e0aa2e53eef04267d9a9` adds the restricted
relative-motion pair experiment.

Both jobs in [CCD004 run 47475755270](https://github.com/techrote/cybersand/actions/runs/47475755270)
and [CCD005 run 47509351908](https://github.com/techrote/cybersand/actions/runs/47509351908)
have terminal success. Workflow success alone is not the physical finding.
The two CCD005 archives were independently downloaded and their SHA-256 values
matched the GitHub artifact API and original upload logs. Their
[refreshed campaign receipts](rapier-donor-refresh.json) record the same exact
source/tree on Linux and Windows:

| Original 50-row physical corpus | Linux | Windows |
| --- | --- | --- |
| Retained / fresh selected / diagnostic | 38 PASS, 12 FAIL | 38 PASS, 12 FAIL |
| Fixed ball / cuboid experiment | 48 PASS, 2 FAIL | 48 PASS, 2 FAIL |
| Restricted relative translated pair experiment | 50 PASS, 0 FAIL | 50 PASS, 0 FAIL |

The PR's earlier statement that two original crossing misses remain is therefore
stale for this terminal experimental corpus. Each arm's original repeat agrees;
the relative candidate's differential reports no original pass regressions or
changes outside its dynamic family. The 42 supplemental witnesses per arm are
observations, explicitly not independent M5 qualification or general physical
acceptance. `production_selected` remains false in both campaign receipts.

No CCD patch or runtime is adopted in 010B. General impulse correctness, competing
contacts, angular motion and coupled complete vehicle acceptance are not supplied
by the original-corpus displacement predicates. Neither this narrow contact-data
correction nor the existing required vehicle interfaces needs a backend change.

## Remaining limits

This increment does not qualify full M5, native contact counters, native terrain
reciprocity, full tank/boat application migration, Windows execution of the new
contact guard, graphical performance or physical owner acceptance. It preserves
all original negative evidence and leaves those obligations independently scoped.
The parent donor owns final joined-source native, material, persistence and
documentation gates. No mainline merge, runtime promotion or independent
cumulative evaluator is part of this increment.
