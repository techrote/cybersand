---
title: Machinery recovery and stabilisation laboratory
status: Current
document-kind: reference
scope: MACHINERY-LAB-001 opt-in endpoint recovery, cable comparisons and inherited support qualification
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../systems/pixeltanks-equipment.md, ../../operations/pixeltanks-programme.md]
---

# Machinery recovery and stabilisation

[Recovery](../../../godot/scripts/machinery_lab/recovery.gd) derives from the
existing PixelTanks equipment owner. It reuses actual machinery bodies, powered
articulation and deployable feet. The selected Rapier bridge remains the only
physics step owner; native terrain remains the only material owner.
Ordinary PixelTanks definitions and production defaults are unchanged.

**Draft/HOLD.** Cloud execution cannot establish physical Windows handling.
These models use cellular length, model mass and seconds, not calibrated
metres, kilograms, newtons or soil strength.

## Endpoint recovery contract

The host configures equipment normally, sets its positive World generation,
and supplies an explicit replacement list of at most 32 independent dynamic
targets. An empty list admits none. Weakly referenced targets receive the equal
and opposite impulse at their actual moving local attachment. Withdrawal,
destruction, departure from the physics space, stale World commands and World
replacement release the attachment before further force.

A static anchor requires a real surface ray within 192 cells and at least eight
cells from its mount. Every operating step revalidates support with a three-cell
ray. The same World may replace a collider with an equivalent surface within
0.75 cell, retaining GENESIS rechunking semantics. World replacement cancels
attachment even if geometry matches. The prototype recognizes static support,
not material-specific ground strength or arbitrary empty-space anchor points.

The controller is tension-only: moving into slack produces no force.
Retraction changes rest length, never a body transform or velocity.
An implicit axial spring-damper includes both endpoint masses and their
attachment offsets' angular inertia. One impulse is limited for both endpoints
before equal/opposite application.

| Parameter | Default | Accepted bounds / meaning |
| --- | ---: | --- |
| Mass-normalized axial stiffness | 45 s^-2 | 1–240 |
| Mass-normalized axial damping | 8 s^-1 | 0–80 |
| Applied force rating | 12,000 | 1–50,000 model force units |
| Overload demand threshold | 18,000 | At least the force rating; at most 100,000 |
| Consecutive overload steps | 3 | Integral 1–30 |
| Reel speed | 16 cells/s | 0.1–32 |
| Positive motor power | 60,000 | 0.1–1,000,000 model mass*cells^2/s^3 |
| Accepted step | 1/60 s in apparatus | Positive and at most 1/30 s |
| Linear impulse guard | 32 per endpoint mass | Same final impulse on both endpoints |
| Angular impulse guard | 8 per endpoint inertia | Includes attachment lever arm |
| Retained span | At most 307.2 cells | Release on exceeded envelope |

The positive-power cap uses this step's request, reduces retraction, then
recomputes tension. Payout is passive controlled braking; no brake-temperature
or hydraulic-fluid simulation is supplied. Overload means consecutive excess
controller demand, not unavailable backend joint reaction.

Explicit release wins over simultaneous attach/reel. Invalid controls and
invalid step durations fail closed. Neutral input retains finite compliance.
Release preserves pose and momentum. A slack tether applies no wake impulse.

## Cable comparison

| Representation | Added bodies | Added joints | Disposition |
| --- | ---: | ---: | --- |
| Direct endpoint tension | 0 | 0 | Bounded force/reel production candidate |
| Simplified line | 0 | 0 | Nine presentation points; identical physics |
| Segmented reference | 2–12 | Links + 1 | REFERENCE; no rated winch or retraction |

The simplified line has approximate visual sag, without collision or wrapping.
Its inherited straight chord remains an endpoint diagnostic.
Direct and line endpoint trajectories are compared under identical input.

[SegmentedCable](../../../godot/scripts/machinery_lab/segmented_cable.gd)
starts from a validated attachment. The host registers its complete body roster
before stepping. It replaces the endpoint spring rather than applying both.
Links collide with terrain, not themselves or their attached endpoints.
Static-support removal/movement, endpoint retirement/space change and World
replacement retire the chain. The host must retire/readmit its bridge roster
before stepping after chain teardown. Anonymous native collider handles are
outside this Node-based reference.

The comparison uses identical static endpoints and source impulse for
direct/line and 4/8/12-link chains. The chain adds 0.16 mass units and pin
geometry; the endpoint model has spring compliance and no cable mass.
Those differences are reported. Backend reaction force is unavailable for
the chain. Body/joint counts, pin gaps, contacts, sleep state and timing
distributions are measured. Shared-host timing tails are advisory.

## Recovery scenarios

The [scenario apparatus](../../../godot/tests/machinery_lab/test_recovery_scenarios.gd)
pairs powered winching with an unpowered control from the same settled pose:
a raised bank above a ditch, a 0.65-radian slope and catch floor, a flat stuck
proxy, an asymmetric cab rolled over, and a heavier mud-like resistance proxy.

Every anchor is a physical fixed structure. Operation does not teleport, write
velocity, freeze the chassis or alter gravity. Both resistance proxies use
declared bounded forces and make no deformable-soil claim.
Terrain-specific yield, strength and compaction remain with Terramechanics.

Objectives are fixed in source and written into every result.
Unsuccessful recovery remains EXPERIMENTAL_UNSUCCESSFUL even when finite.
The retained partial-rollover attempt moved and lifted the chassis but left it
hanging near 90 degrees; it failed the upright objective. This is not universal
automatic self-righting.

## Stabilisation and Brace

The inherited [loaded support apparatus](../../../godot/tests/pixeltanks/equipment_outriggers.gd)
uses physical outriggers. Two guided feet enlarge the actual support footprint
and transfer load through opposite actuator impulses. Deployment does not
freeze the chassis or apply an arbitrary stability statistic.

The same six-mass-unit crane payload is compared with retracted and deployed
feet after an actuator-prepared loading pose. The witness measures tilt,
actual foot contact, positive support load and wheel support. A third arm
removes the front plate under load, requiring contact loss and increased tilt.
The inherited paired-groove guides remain compliant; these tests do not claim
ideal zero-angle sliders or calibrated support on yielding soil.

## Reconstruction and lifecycle

Recovery extends equipment saves with versioned limits and cable representation.
Added fields validate before existing body/target restoration. Live tethers
and hooks release, pending controls clear, and dynamic target admission must
be renewed. Solver caches, RIDs and weak references are never serialized.
The segmented reference intentionally has no continuation format.

The [core apparatus](../../../godot/tests/machinery_lab/test_recovery.gd)
covers malformed/nonfinite settings, atomic refusal, JSON reconstruction,
target withdrawal/destruction, stale commands, World replacement, release,
slack/sleep, power saturation, three-step overload and repeated actual
create/operate/destroy cycles.

A loaded endurance attempt exited 137 when the executor became unavailable.
It is a failed/interrupted process, not a passed soak or proof of a diagnosed
physics defect. The subsequent completed run retains 36,000 fixed steps and
yields every 120 steps to flush frame resources. The bridge leaves its space
inactive, so those yields do not add simulation steps.
A later narrow handoff-guard rerun also ended with SIGKILL while its sampled
RSS remained below 139 MiB; neither monitor limit requested termination. Its
raw failed-process receipt is retained and its cause is undiagnosed. A retry
on the same guarded source completed naturally. The runner now removes any
prior output JSON before launch to prevent stale success artifacts.

## Measured cloud results

The retained [run receipt](evidence/recovery/receipt.json) binds the source files,
Godot executable, installed libraries, raw results, commands and sampled process
memory. These are independent lane measurements, not final integrated or owner
acceptance. All three processes completed naturally with no failed checks.

| Apparatus | Checks | Actual work | Sampled peak RSS |
| --- | ---: | --- | ---: |
| Recovery core | 273 | Bounded control, reconstruction, cable comparison, 24 lifetimes and 36,000 loaded endurance ticks | 139,928 KiB |
| Recovery scenarios | 52 | Five matched powered/unpowered pairs, each 90 settle + 900 operation ticks | 136,260 KiB |
| Inherited supports | 47 | Three configurations, each 300 settle + 720 loaded ticks | 139,696 KiB |

The monitor sampled every 0.2 seconds with a 1,228,800 KiB process RSS limit and
240-second wall limit. These bounded processes are not a long-term allocator
leak proof. Engine and solver timing tails vary on this shared host.

Direct and simplified-line dynamic trials produced identical final positions
and zero measured total linear momentum residual. Their initial endpoint
separation of 80.025 cells fell to 16.054 cells, including subsequent coasting
into body contact. Peak tension was 131.411 model force units. Slack force was
zero. A deliberately weak cable applied at most its 1,000-unit rating and
released on its third consecutive overloaded step; peak requested tension was
17,609.782. Positive motor power stayed below the installed limit.

The ten-minute simulated loaded reel/payout trial completed all 36,000 steps.
Peak tension was 9,430.149 against a 12,000 rating; peak positive motor power
was 59,974.823 against 60,000; maximum span was 118.652 against the 307.2-cell
retention envelope. The endpoints remained finite and attached. Maximum
instantaneous chassis speed was 188.644 cells/s; this scope does not establish
comfortable graphical recovery motion.

| Scenario | Powered displacement (x, y), cells | Unpowered displacement (x, y), cells | Outcome |
| --- | --- | --- | --- |
| Ditch | (123.714, -95.258) | (0, 0) | Declared haul/rise objective demonstrated |
| Steep slope | (103.588, -120.392) | (-71.776, 78.691) | Declared uphill objective demonstrated |
| Stuck force proxy | (115.382, -4.307) | (0, 0) | Declared resistance objective demonstrated |
| Mud-like force proxy | (115.667, -5.659) | (0, 0) | Declared resistance objective demonstrated |
| Partial rollover | (106.951, -81.751) | (-2.370, 0.872) | **Unsuccessful**: final absolute tilt 1.570 rad exceeds the 0.7-rad upright objective |

The slope includes a catch floor and boundary for the unpowered control. An
earlier open-ended control fell out of its apparatus; the bounded fixture is
the retained comparison. The partial-rollover failure remains in the source
with its original objective. Hauling and lifting alone do not qualify upright
recovery. The largest scenario force was 4,039.174 in the heavier resistance
proxy, below the 12,000 rating.

| Support configuration | Mean absolute tilt (rad) | Mean positive foot actuator load | Mean wheel support estimate |
| --- | ---: | ---: | ---: |
| Retracted | 0.368124 | 1,344.152 | 2,201.322 |
| Deployed | 0.034524 | 3,314.397 | 202.431 |
| Deployed, front plate removed | 0.982624 | 0 | 6.509 |

Deployment reduced mean loaded tilt by 90.62% in this apparatus. The remaining
retracted foot contact is reported: retraction does not imply zero contact in
the deliberately loaded tilted pose. After plate removal there were 280
post-removal steps without front contact and no positive foot load in the
steady measurement window. These are actuator/support measurements, not an
invented solver reaction-force reading or an arbitrary Brace multiplier.

The 4/8/12-link references add 4/8/12 bodies and 5/9/13 pin joints; including
the chassis their dynamic rosters contain 5/9/13 bodies. Maximum measured pin
gaps were 0.643/0.665/0.674 cell. All three stayed finite for 600 comparison
steps, then retired their entire owned topology on World replacement, support
removal or support movement. The references demonstrated no force rating,
powered reel, obstacle wrapping or routing advantage. Retain them as
**REFERENCE**; direct tension and its optional simplified line are the useful
bounded recovery candidates.

Fixed-structure attachment, explicit dynamic towing admission, bounded endpoint
tension and physical support deployment are **PRODUCTION CANDIDATE** mechanisms
for integration review. Ground-strength-dependent anchoring and partial-rollover
strategy remain **EXPERIMENTAL**. Treat the single-cable partial-rollover strategy
as **REJECT** for automatic self-righting in this fixture. No owner physical
qualification is implied by any of these dispositions.

## Qualification and limits

Run the two focused scripts with pinned Godot 4.7 and repaired Rapier 0.35.2,
then rerun the inherited support witness. Use an exclusive runtime lock on
the constrained shared executor. Each result needs actual source/runtime
hashes, command, semantic count, outcome and artifact checksum.

Distinguish controller correctness, actual rigid-body recovery, native terrain
evolution, integrated fleet continuation, graphical usability, hosted Windows
execution and physical owner acceptance. A scoped pass does not replace the
remaining categories.

