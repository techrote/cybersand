---
title: Pixelboats maritime 004 Reef force and loading diagnosis
status: Historical
document-kind: audit
scope: Actual five-body force closure and retained full-world Reef authoring failures
canonical-for: []
last-reviewed: 2026-12-06
related-documents: [../../../systems/pixelboats.md, ../../../systems/pixelboats-flooding-lab.md]
---

# Reef force and loading diagnosis

**Disposition: experimental / Draft / HOLD.** This record establishes actual
contact loading from the authored casualty. It does not select the prospective
loading correction or replace any original expedition qualification. The two-value
loading candidate remains unsuccessful as a navigation remedy. Its successful
readback and Water-accounting checks do not establish successful gameplay.

The [manifest](manifest.json) records exact source/tree identities, commands,
timeouts, native and Rapier hashes, script hashes, original exit codes, raw-data
hashes and deterministic gzip payloads. The native library is the selected CP08
local diagnostic build. Its source/build inputs are unchanged between CP08 and
the two-value candidate. This is Linux headless functional evidence, with explicit
local compiler drift; it is neither owner Windows performance nor portable
Windows acceptance.

## Five real bodies close the local force budget

A matched 2,048×256 basin uses the actual Survey hull, two payloads, anchor and
drogue, its ordinary maritime profile, shaft rating, Wave Water, ballistic owner,
full-throttle/Brace/heading/Kick pilot and the ordinary spray settings. Each fresh
World runs 2,400 coupled steps. Means below cover the final 1,200 steps. Values are
game mechanical units; there is no claim of SI calibration.

| Quantity | Spray disabled | Ordinary spray enabled |
|---|---:|---:|
| Mean horizontal speed, cells/s | 24.0803 | 20.7316 |
| Mean propulsive force | 162.2654 | 123.1202 |
| Mean Kick impulse divided by timestep | 14.6508 | 14.5023 |
| Total applied native force | −174.8249 | −135.3206 |
| Remaining force, including Rapier damping | −1.5436 | −1.3291 |
| Measured assembly momentum rate | 0.5477 | 0.9728 |
| Actual propeller wet fraction | 0.77484 | 0.59272 |

For example, the enabled case satisfies
`123.1202 + 14.5023 − 135.3206 − 1.3291 = 0.9728` to the displayed precision.
The four equipment bodies contribute −75.8895 mean resistance; hull resistance
is −59.9032. All five bodies retain `displaced-volume/maritime-v2`, have zero
sample age, and have no positional correction, refusal or contact in the sampled
late frames. Hull-only force readback therefore omits a substantial real load.

Ordinary boating explicitly sets `reaction_gain = 0`. There is no spray launch
recoil to explain the missing propulsion. The enabled diagnostic's booked parcel
feedback contributes approximately **+0.4722** horizontal force. Evolving spray
changes real occupancy and blade wetness, and the matched speed changes with it.
This local comparison does not explain the complete full-world Reef trajectory.
The population completes **4,813 checks, zero failures**, clean exit 0.

## The full Reef vessel pushes a real convoy

The unmodified CP08 scene retains three actors, eleven bodies and sixteen joints.
The damaged Skiff and barrel rise into the sailing band before the Survey reaches
them. At tick 1,931 the Survey is at x=886.83, the Skiff at x=933.33 and the barrel at
x=960.66. The Survey hull and anchor report contact with the actual Skiff hull RID
20409 and equipment RID 20423. Its horizontal force remainder changes from roughly
−1.4 before the encounter to **−124.60**. At tick 2,291 the remainder is **−128.10**,
and the barrel has been pushed above the casualty, to y=580.54.

All 41 retained late sample frames contain actual contacts. Over the final
observed window, speed is 14.4946 cells/s; propulsion 132.3851 plus Kick 12.4804
balances own native force −54.2704, a contact/damping remainder −90.8606 and momentum
rate −0.2655. The convoy reaches only x=1,316.42 after 3,600 physical steps.

The original diagnostic observed from rendered frames and missed one completed
physics transaction. Its **3,610 checks, one failure and exit 1** are preserved.
That timing limitation prevents an exact every-step claim for this first ledger;
it does not erase the directly observed contact identities or persistent convoy.
No source, acceptance threshold or deadline was changed to conceal that result.

## Why the two physical loading changes were insufficient

The candidate `45f7b91278fd5c17d88c920fef58ca43be01e483` changes only authored Reef
Skiff solid ballast 1.5→3.0, original barrel mass 1.5→2.6 and explanatory comments.
It preserves every physical object and the original pilot. The new readback wraps
Main's unchanged completion transaction, avoiding the prior observation gap.

The capacity calculation supports investigating the changes. Skiff dry assembly
mass is 4.07. Its full hull displacement is 6.732 and four gear bodies add 1.2, giving
7.932 total. One full 84-cell compartment owns 1.68 Water mass. Old loading can reach
only `4.07 + 1.5 + 1.68 = 7.25`, so that casualty cannot remain fully submerged from
one flooded compartment. Ballast 3.0 permits 8.75 saturated mass while a pumped
assembly remains 7.07. The barrel displaces 2.24 when fully submerged; mass 2.6 is
negatively buoyant.

The actual candidate confirms that the heavier original barrel grounds: its late
centre is approximately (927,629), with two terrain contacts. The Skiff does not
retain enough ingress. At tick 1,200 its Water mass is only 0.00110. At tick 3,600,
its cumulative ingress is 25,952 quantity units, discharge 23,870 and retained mass
0.1633. It is still being pushed by the player.

The candidate completes **3,600 actual Main transactions and 14,887 readback
checks, zero failures**. All 5,636 matched native Water snapshots retain exactly
124,925,010 quantity units across exterior cells, ballistic parcels and both
vessel reservoirs. The roster remains 3 actors / 11 bodies / 16 joints. Nevertheless,
progress worsens to **x=1,200.10**; late speed is 12.1769 cells/s, mean contact count
4.652 and contact/damping remainder −68.4108. Those accounting successes do not
qualify the intended grounded casualty or passage.

A separate source review identifies a candidate boundary defect: an exact breach
cell obstructed by a transient body yields zero external head, while the native
routine can still discharge through adjacent unmasked cells. An occluded opening
should not be interpreted as an air outlet. The ordinary fore opening is only
0.2 cell from the Skiff anchor's geometric edge before rasterisation and rotation.
Specialist B owns investigation and any bounded correction. This audit contains
no native correction and makes no claim that an untested fix resolves the scene.
Water ownership is exact in the measured candidate; the adverse behavior is not
attributed to a quantity leak.

## Reproduction and preserved scope

Restore the matching source listed in the manifest, use the pinned Godot/Rapier
runtime and matching native input build, and copy the archived wrapper to its
original `godot/tests/test_…gd` filename from the manifest before invoking its
recorded command. The wrappers are read-only diagnostics around production paths;
they do not replace forces, move bodies or disable collisions. The ordinary full
expedition's original population, destination, 24,000-step cap and wall deadline
remain unchanged in source. These shorter diagnostic runs do not claim to meet
that full expedition gate.

Compressed files are created at gzip level 9 with mtime 0, and every decompression
was checked byte-for-byte against its source before this checkpoint. The compact
[causality receipt](reef-force-causality-receipt.json) preserves both failures and
[local spray receipt](survey-five-body-spray-cp08-receipt.json) retains per-part
force means and the exact conservative Water totals.
