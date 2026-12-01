---
title: Pixelboats Renaissance flooding and Physics Lab qualification
status: Current
document-kind: audit
scope: Lane C implementation, development measurements, source and runtime custody, integration defects and remaining gates
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../systems/pixelboats.md, ../../systems/pixelboats-flooding-lab.md, ../../operations/pixelboats-evaluation.md]
---

# Flooding, environments and Physics Lab qualification

**Draft/HOLD.** This dated record separates implemented source, completed
development measurements, interrupted processes and required release gates.
It does not authorize merge or replace physical Windows evaluation.

Candidate 2 is `894abf01ebb4202e78f91071690319914884c922`.
[CI run 46538398036](https://github.com/techrote/cybersand/actions/runs/46538398036)
was dispatched for that source; dispatch is not a pass. The selected-vessel Lab
repair below is subsequent work.

## Implemented authority

Two native 14-by-6 compartment grids own 168 integer Water quantities. Ingress
removes actual external Water before accepting the identical quantity internally.
Bilge commits accepted external quantity before draining its internal owner.
Finite capacity, source availability, bounded rate credit and blocked outlets
limit transfer. Conservation measures external plus internal Water.

Owned cells determine absolute mass, center of mass and inertia. Complete
generation/revision receipts reach actual Rapier loading independently of
delayed-wrench acceptance. Bounded conservative redistribution approximates a
free surface. Normal play visualizes the actual occupancy receipt at readable
zoom, without scanning the World. Modern scene recipes supply six environments
and retain historical starts. Lab schedules use ordinary runtime controls; its
900-observation recorder exports explicit per-session CSV files.

## Source and runtime provenance

All Godot observations here used Godot 4.7 stable `5b4e0cb0f`, Rapier2D 0.35.2,
Linux and headless rendering. Local native rebuilds used GCC 14.2, not the
repository's pinned release compiler. None supplies physical Windows or GPU
presentation qualification.

| Source | Immutable Git blob |
| --- | --- |
| Compartment core | `a5ff19340ae0a05c368a137c0de22ec72d13fd03` |
| Pure compartment witness | `be8957c9dc6222bd671ad0691e32b112213673bc` |
| Derived-loading restore validation | `2491c083ff7aca7601384e0f501c32d4b97c3edf` |
| Native flooding witness | `32cacefc6d53281cdb9b212c5a41598a47c0a0c5` |
| Prior complete voyage witness, before grace assertions | `1145a5c596cda39b3bc774f4b6751660b2bca304` |
| Candidate 2 voyage with grace assertions | `a1c8a77881f572388273efced48aff832723a13f` |

Native SHA-256 identities used below:

- Published candidate 1: `e57b76ace9108d153cf3d909cdc8cba6cd642efec638e823819c97fae8c0c27e`.
- Intermediate diagnostic: `932f3e459e686732e6557dfe66e4ef376e00abc3bc6dd869d9ce9f4f65dd3e7b`.
- Capacity-fixed diagnostic: `fcc50512b83120861e0e25388a7ee679a52461f5baf540816b38672055413111`.

## Completed and interrupted witnesses

| Witness | Result | Clock and scope |
| --- | --- | --- |
| Pure compartment core | PASS, 78,020 checks | 12,600 redistribution iterations and 10,000 conservative transfer cycles; these are isolated algorithms, not World/Rapier ticks. |
| AddressSanitizer + UBSan | PASS with `detect_leaks=0`, same 78,020 checks | Default LeakSanitizer failed under executor ptrace. No leak-sanitizer pass is claimed. |
| Prescribed native hull flooding/bilge | PASS, 8,025 checks on `932f3e4…` | 1,141 semantic ticks; full quantity 42,840 quanta, mass 3.36, recovered quantity zero. Not a freely moving Rapier witness. |
| Ordinary Workbench freely moving flooding | PASS, 47 checks on `e57b76a…` with development script delta | 26.401721 seconds; measured phases contain 668 native and 666 physical ticks, plus separately awaited input edges. Final clocks zero follow the deliberately tested dry reset. |
| Prior sequential creator | PASS, 28 checks on `fcc50512…` | Native 333 / physical 332, extent 512×512; 25.850710 seconds. |
| Prior sequential fresh reopener | PASS, 68 checks on `fcc50512…` | Exact paused native 333 and owned cells/loading/poses/equipment; then 119 native ticks to 452 and 120 new-epoch physical ticks. 13.043101 seconds. |
| Frozen 894ab creator with grace assertions | PASS, 29 checks | Startup native `fcc50512…`; native 333 / physical 332,512×512;15.266672 seconds. Mature payload had ordinary hull collision before save. |
| Frozen 894ab reopener with new grace assertions | INTERRUPTED, exit 137, no footer | Initial Workbench opened; no restore-completion receipt. New grace-restoration assertions have not passed in this run. |
| Principal UI attempt A16 | Partial evidence | Native 113-cell brush completed. Fixture incorrectly required rectangle count growth; canonical compaction can reduce it. No completed physical journey. |
| Corrected principal fixture | Implemented and parser checked | Checks consumed native completion, changed recipe and exact 8064,498 Wall readback. A subsequent creation attempt was externally terminated before navigation. |

The full-owner flooding witness covered asymmetric ingress, anchored Pump,
Unweight, Brace, wet-owner deletion/reset refusal, bilge recovery, balanced
transfer ledgers and dry retained reset. It was not a long-duration soak.

The **28+68** voyage pair predates the new collision-grace checks. Its source
label was
`development-13b63bd868f63c13fa109b9868dae105249ae80e-fcc50512`, not a frozen
commit. It cannot qualify the later 29-check creator or new UI changes.
The successful reopener also rejected a well-formed, checksummed inconsistent
Water-mass row while retaining both prior owners.

Shared native compilation/memory probes were reported during the interrupted
frozen reopener. Pressure is plausible; no product assertion failure or definitive
kernel diagnosis was observed. Keep the interrupted log as negative evidence.

### Sequential custody

The successful pair preserved packet SHA-256
`4c985fd2ab82c4ddba5fde6cbb8ab1065cdd3ebf330b5fe62e20762675e80d48`
and witness SHA-256
`d8a7996c6db84c67c6833b22bb3003b87075a7eb39584cd61097880fb5145e1d`.
The packet was 10,075,584 bytes. The actual qualification driver's
`verify_voyage_chain` accepted the retained bytes and both development footers.

The invocations ran sequentially and naturally exited 0. Executor namespaces
reused PID 5; independent 128-bit process-lifetime nonces, parent identity, original
logs, matching source/startup-native hashes and unchanged packet/witness hashes
bind the handoff. PID inequality is not assumed. Native identity is captured at
startup, before any subsequent disk-library replacement.

The frozen creator's packet hash is
`56eaaaf759ba36a7811c430df24e99750dff55ac5dbd828d7778bb034c195e67`;
its witness hash is
`efed45b5e1d8d298e373afa625259fcd8459a61d40f342dc229d0be3774a520e`.
Its interrupted reopener does not complete that second chain.

## Original evidence and integration repairs

Before the second executor outage, evidence was copied to
`pixelboats-renaissance-evidence/c-flooding/`. Original process logs and saved
packets remain separate from this source report.

| Original log | SHA-256 |
| --- | --- |
| `native-flood-rebuilt.log` | `22ef7e8668d536a85bea9c261717a1742c4c7bf6b995c50cd3aa32f47f8325d4` |
| `full-flood.log` | `3c731118d30aec4abc556552b6cf1669f7d18686b0c447c631755521ac54f27d` |
| `voyage-create-fcc50512.log` | `4424d1b3963f40f989212194f70ca34aa0843f1b6d51a42a06237ce2e62e5e5d` |
| `voyage-reopen-fcc50512.log` | `fce8c39726c32e1b6d2fe00546cf024f0df95997e3f460a283011b49ea403bf9` |
| `compartments-address-undefined.log` | `dce3386e9935b6df28b1b351ee87fa26b31dec9acc6f66ecb7ef051b94a84721` |
| `compartments-sanitized.log` (unsupported LSan) | `b5bdd6fcf970498582ea75d05fc3e77f2928ab4c9ecb09e3a52eeeae17844ec6` |

Fresh replay exposed incorrect rigid-origin/COM comparison, a tick-zero
construction-receipt assumption and a host clock initialized at zero after
restoring native tick 333. Repairs retained ordinary native identity and strict
completed-tick-boundary guards. The successful prior pair then resumed both
owners. Earlier resource-terminated nested processes remain failed attempts.

Independent C review also found boost-dependent ballast angular momentum and
owned-Water receipts starved by delayed-wrench refusal. The mechanics lane
repaired those contracts and owns its corresponding qualification. C's restore
validation independently derives loading from exact cells, rejecting public
mass/COM/inertia fields that disagree.

### Subsequent Lab corrections

The selected authoring actor and human pilot can differ. Scheduled input used
the pilot while scheduled parameters fetched the selection. Selecting another
boat could redirect ballast or valves without redirecting propulsion. The repair
stops the schedule before advancing when selection differs from its bound actor.

Open Lab editors also retained the previous vessel's values after selection changed. The panel now tracks the displayed actor and resynchronizes without applying those values. The two-rig witness uses distinct authored ballast, trim and Pump settings, lets both rigs finish initial loading, then checks editor values and target revocation.

Preset help existed in data but was not displayed. The new visible description
follows the selection, including Flooding Test Vessel, 0.5 ballast and reset
conditions. The focused Workbench witness creates two actual rigs, starts
tick-zero ballast scheduling, changes selection while retaining the first pilot,
and requires the schedule to stop with both actual masses and parameter sets
unchanged. No synthetic physics consumer is substituted.

Labels now distinguish loaded hull mass/inertia/COM from the attached assembly
mass. Existing CSV columns remain stable: `mass` means hull plus ballast plus
internal Water; `inertia` is the loaded hull inertia. These are not assembly
inertia or assembly COM measurements.

The Lab repair and focused test were preserved as immutable blobs after the
second executor outage. They require parser and actual-engine execution on the
next candidate; no local pass is claimed.

### Principal-size sequential voyage variant

The same actual-owner fixture accepts `--voyage-principal` with sequential
`--voyage-create PATH` and `--voyage-reopen PATH`. It selects ordinary Long
Coast at 8192 by 1024, confirms a distant native brush edit, saves wet loading and
released equipment, and recaptures the restored distant cell through the ordinary
native copy path. Exact paused native checkpoint hashes, driver settings/phase,
compartment cells and loading are checked before decoded expectations are freed
and both owners continue. The principal variant refuses nested creator/reopener
execution and has explicit principal/paint/restored-edit footer flags.

This closes a source coverage gap but has not executed after the second outage.
It qualifies the large UI persistence path when passed; it is not a substitute
for physical end-to-end journey qualification.

## Known limitations and remaining gates

| Area | Current boundary | Consequence |
| --- | --- | --- |
| Material conservation | Exact integer Water at explicit ports; no heat, solute or trapped-air transfer | This is not a general moving thermofluid domain. |
| Internal free surface | Bounded gravity-potential redistribution, no internal velocity field | COM changes are meaningful; resolved sloshing is absent. |
| Transfer momentum | Cumulative quantities are exact; inlet velocity and missed historical flow are estimates | Exact total momentum or energy conservation is not claimed. |
| Wet owner lifecycle | Preserve-world roster rebuilding refuses owned internal Water | Bilge first or explicitly reset both owners; no silent destructive spill fallback. |
| Solver support | Wave, Current and Inertial compartment operation; Pressure Flow unsupported | Live voyage continuation presently requires Wave Flow. |
| Rapier continuation | Poses, velocities, loading and topology reconstructed; solver caches omitted | Future rigid-body trajectories are not promised bit-identical. |
| Collision-grace replay | Source and assertions exist; final reopener was interrupted | Await completed source-bound replay. |
| Measurement cadence | At most 900 observed samples, not every semantic tick | Missing values stay unavailable; render FPS is distinct from semantic throughput. |
| Lab corrections | Selection guard, visible help and precise loading labels are subsequent work | New two-rig actual-owner witness remains to execute. |
| Principal environment | Ten named reaches mainly express bathymetry/apparatus; finite distant reservoir may spill before arrival | Visual richness, rough-water feel and journey quality require physical evaluation. |
| Static navigability | Minimum bed depth 24 cells, reef tops sea+26, arch clearance 64 cells, destination before terminal dock | Static clearance does not prove propulsion, regional stability or end-to-end traversal. |
| Principal full workflow | Native large checkpoint and compact UI wet-voyage evidence are separate | Actual principal UI save/reopen after a meaningful journey is a distinct required gate. |
| Release and hardware | Linux headless development observations are not an extracted Windows evaluator result | HOLD pending source-bound CI/package checks and target-PC owner evaluation. |
