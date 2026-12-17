---
title: Sleeping ObjectShard rubble keeps its weight (OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001)
status: Current
document-kind: guide
scope: Optional Sleeping weight for M5 Debris sleep — the native omitted-gravity ledger, Wake and Rest delivery to authenticated physical owners, displacement wake hysteresis, Gallery support removal under native rubble, Loaded Levers scene, controls, measured results, adverse cases and limits
canonical-for: [objectshard-sleep-load-001, debris-sleep-load, sleeping-weight, sleep-load-ledger]
last-reviewed: 2026-12-17
related-documents: [m5-tower-continuation-006.md, ../audits/objectshard-sleep-load-2026-12-17/README.md]
---

# Sleeping ObjectShard rubble keeps its weight (OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001)

**Draft, opt-in.** Base: admitted main `08645f629162f1afb1097e2129d95464939d403c`.
[Debris sleep](m5-tower-continuation-006.md#debris-sleep-experimental-off-by-default)
(#1051) and its new **Sleeping weight** setting both default to off/Weightless,
so defaults and the exact awake path are unchanged. Native, debris-lane,
extension and GDScript sources change; no runtime binary is published here.
Evidence: [dated record](../audits/objectshard-sleep-load-2026-12-17/README.md).

## What the owner sees

In Destruction Workshop, beside **Debris sleep**, pick **Sleeping weight**:

| Choice | What sleeping rubble does | Cost |
| --- | --- | --- |
| Weightless | #1051 behaviour: resting rubble stops pressing on what holds it | cheapest |
| Carried (wake) | its weight and turning effect still reach the supporting body every interval, through the same channel awake rubble uses; a loaded body stays awake | per loaded body, not per grain |
| Carried (rest) | the same weight is held as a steady force on the supporting body; a settled body can sleep and still carries it the moment anything disturbs it | per loaded body, only when the load changes |

The choice applies only while Debris sleep is on. Gallery **Loaded Levers**
demonstrates it: cut a brick module, release its arm as moving native rubble,
let it fall asleep, then remove the cap under the loaded arm. Carried rubble
tips the lever; weightless rubble leaves it level. The status line shows
"weight on N bodies" (rest) or "N carried" (wake).

## How it works

**Ledger (native, `tools/objectshard_m5/native_debris/sleep_load.hpp`).** A
sleeper always rests directly on an owner mask or on another sleeper, so each
sleeping column ends on exactly one terminal mask. The existing bottom-up
settle pass memoizes that terminal per carrier (`Piece::terminal_mask`). At
the actual gravity-skip branch (`prepare_ballistic_population`) the lane
stages, per terminal mask, the carrier count and exact doubled first moments
`Σ(2x+1)`, `Σ(2y+1)`. `finish_interval` publishes the stage as that interval's
receipt (session, lane generation, completed tick, segments). A held,
retried or revoked interval publishes nothing and the next interval
overwrites its stage, so a receipt is never charged twice, carried forward or
attributed to the wrong generation. Staging is configuration-time allocated
(256 rows; 128 KiB mask→row table) and does nothing unless recording is on.

**Units.** One skipped `original_60_ballistic` step from rest is exactly
1 cell/s on a unit-mass carrier: 1 impulse unit per sleeper per interval,
i.e. 60 force units at 60 Hz, the same unit-carrier contract as owner
contact receipts. The moment about the owner's actual world COM is
`Σx − n·COM_x` for vertical gravity.

**Delivery (`godot/native_extension/object_shard_m5_sleep_load.inc`).** Each
row's mask is rebound to the owner cohort that
`object_shard_m5_prepare_native_contacts` authenticated for the same interval
(RID, geometry, mass, inertia, COM). A receipt is used only if its session,
lane generation and tick match that boundary. Rows without an authenticated
rigid owner are counted (`unattributed_carriers`, `static_carriers`) and never
charged elsewhere.

- *Wake* adds `Δv = n/m` and `Δω = moment/I` (rounded to the backend's single
  precision) to the owner inside the incumbent validated velocity write and
  owner acknowledgement — exactly the channel an awake carrier's contact
  uses, so it wakes the owner as awake rubble does.
- *Rest* sets the owner's Rapier constant force `n/Δt` and torque
  `moment/Δt`, composing with any other constant force by adding only its
  own delta. It re-sets only when the row's count or moment, the interval
  duration, or the owner COM (by more than 0.25 cell) changes; Rapier wakes a
  body whenever a constant force is set, even to the same value. Records are
  released exactly (subtracting what was added) when a cohort wakes, the mode
  or sleep changes, the M5 state is replaced or the World is retired; a
  record whose body or compact slot is gone is dropped, never applied to a
  reused RID.

**Wake hysteresis (carried modes only).** #1051 wakes a pile as soon as its
support moves faster than 0.5 cell/s or 0.01 rad/s. With load carried, that
first tremor drops the load, the support settles back and the rubble
re-sleeps: in Loaded Levers each grain cycled about four times per 60
intervals and the lever never tipped. Carried modes instead anchor the
support's transform when it starts carrying, and wake the cohort when the
actual displacement at the cohort centroid (translation plus turn × the
support's reach) exceeds 0.5 cell, or the support moves faster than
4 cells/s. Raster-signature changes still wake individual sleepers. A support
without sleepers keeps the #1051 speed rule, so rubble cannot newly fall
asleep on a moving support. Weightless keeps #1051 exactly.

**Lifecycle safeguards (second pass).** A support already moving fast or
falling faster than 1 cell/s in carried modes wakes its cohort at once — also
in the first carrying interval, before any anchor exists — because a payload
on a falling support carries no weight. Anchors are pruned every boundary to
the authenticated owners, so a retired, replaced or reused mask/RID/compact
slot never inherits one. A Rest release restores the exact prior constant
force/torque when nothing else wrote it (single precision otherwise left a
residue), and otherwise removes only its own contribution. A native interval
that does not complete releases every Rest load; switching Debris sleep off
releases immediately. Compact fragments are full receivers: the Gallery
**Loaded Compact** scene drops native rubble onto a live compact.

**Support removal under native rubble.** With any live native rubble,
`mechanical_mutation_fenced()` refused every ordinary edit, so Gallery
support removal reported `world_support_owner_frontier` and the follow-up
wake publication was refused too. Removal and that publication are now
admitted at the lane's managed-edit boundary
(`object_shard_m5_debris_edit_boundary`): only witnessed ambient Wall is
erased, unaffected claims survive the witnessed frontier refresh, and rubble
whose support changes wakes at the completed-frontier recheck. Compact
custody, pending transfers and every open or held interval stay fenced.

## What it restores and what it does not

| Effect | Carried modes |
| --- | --- |
| Static weight on the terminal support | yes, full column weight |
| Moment from asymmetric piles (mirrored) | yes |
| Columns over several supports | each column charges the body under it |
| Translational/rotational inertia of the payload | no — supports that start moving wake the rubble, which then carries its own momentum |
| Friction, granular redistribution, material displacement | unchanged lattice behaviour once awake |
| Loss of support | rubble wakes (displacement); a held force acts for at most the interval in which support vanished |

Awake rubble on an owner delivers its weight in bursts through owner
contacts: 53–88 of 84–98 impulse units per interval in the measured scenes,
so carried sleeping weight is slightly heavier and steadier than awake
rubble.

## Measured (17 December 2026)

Real Godot 4.7 / Rapier2D 0.35.2, Linux headless, Loaded Levers, 49 carriers
per loaded lever. Early tip of the right-loaded lever (rotation after three
intervals) and lever angles after 60 intervals:

| Arm | Early tip, 4 / 8 segments | Final lever 1 / lever 2 (4 seg) |
| --- | --- | --- |
| Debris sleep off (awake) | 0.00084 / 0.00099 | +0.120 / −0.117 rad (then the existing native hold at 52–56) |
| Weightless (legacy) | 0.00012 / 0.00013 | 0.000 / 0.000 |
| Carried (wake) | 0.00083 / 0.00088 | +0.044 / −0.045 |
| Carried (rest) | 0.00072 / 0.00072 | +0.044 / −0.047 |
| Unloaded control | 0.00009 / 0.00010 | 0.000 |

Before the cap removal a Rest-loaded lever sleeps under its held force
(2,940 = 49 × 60, torques +27,930 / −27,930); a Wake-loaded lever stays
awake. Rapier controls: a constant force integrates actual segment time
exactly for 1/4/8 segments, a resting body sleeps under it with no drift,
re-setting it (even unchanged) wakes the body, and it acts immediately when
support is lost.

Native matched timing (exact prediction and chain reuse on, two scripted
static shelves, WSL one worker) is in the evidence record; the ledger costs
only a fraction of the sleep saving.

## Limits and adverse findings

- After a displacement wake the woken rubble restarts from rest and needs a
  few intervals to re-establish lattice contact, so a carried lever settles
  at about 0.045 rad where awake rubble tips it to 0.12 rad.
- Rotating loaded levers with awake rubble held after roughly 50 intervals
  (`native_contact_incompatible_tie`). That hold is attributed and resolved in
  [OBJECTSHARD-LEVER-HOLDS-001](objectshard-lever-holds-001.md). An earlier
  statement here that a lever rocking on a narrow *terrain* pivot is refused
  by raster coupling was a misattribution: on 2026-12-17 a lever on a 2-cell
  terrain pivot rocked 0.23 rad onto its post, unloaded and with rubble,
  without a hold; the refusals came from rubble on the other levers.
- Machinery Lab (excavator, crane) carries granular cargo through its own
  mechanical cargo path, not ObjectShard native rubble; sleeping weight does
  not apply there and no machinery claim is made.
- Rubble and coherent bodies both count one mass unit per cell, but Gallery
  scenes that give bodies gravity 156 still load rubble at the native
  60 cells/s² (as awake rubble does). Loaded Levers uses 60 for both.
- Delivery is one interval behind the skip (the same pipeline as awake
  contact receipts), so a support that loses its footing carries at most one
  extra interval of load.
- Not yet measured: Windows runtime, graphical capture, populations above
  about a hundred carriers in the integrated application, a real failed
  interval while Rest load is held, same-world compact-slot reuse, and a
  split-off child body receiving rubble.

## Integration checks on 17 December 2026

Combined with #1055, application 6a32d69cd1 and Windows artifact 17146640598
passed 114 lifecycle, 11 Rapier, 46 Tower and 75 Loaded Levers checks at
each of four and eight segments. Windows 11, Godot 4.7, Rapier2D 0.35.2.
The graphical control variant also passed at one, two and four steps per
frame. Inserting just one frame wait before cap removal changed Wake's left
tip from −0.0451 to −0.0079 rad at four segments, failing the mirrored tip
check twice. Presentation alone passed. Timing sensitivity remains open.

Linux job 154530941911 identified hypot@GLIBC_2.35 above the required
2.34 floor. The correction uses the largest squared corner distance and
one square root per owner. The sleep toggle now reports the selected
weight mode. These measurements precede both corrections.
