---
title: Pixelboats and generic hydromechanics
status: Current
document-kind: reference
scope: Draft Pixelboats implementation, native Water-body coupling and shared Workbench ownership
canonical-for: [pixelboats, workbench-hydromechanics]
last-reviewed: 2026-11-30
related-documents: [../operations/pixelboats-evaluation.md, ../architecture/wave-flow-v1.md, workbench-liquid-equipment.md]
---

# Pixelboats and generic hydromechanics

**PIXELBOATS-001 candidate; Draft/HOLD.** The implementation starts from accepted
main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Unmerged ObjectShard M4,
PERF-ENGINE-001 and Workbench-admission optimization branches are not dependencies.
Qualification results belong to the dated candidate evidence, not this source
contract. The [owner guide](../operations/pixelboats-evaluation.md) covers controls.

## Shared gameplay ownership

`pixelboat_motor` is an additive ordinary physical actor, **Inlet Runner**, in
SetBoats. The existing Main, Shared Workbench, physical actor session, Rapier
owner, native World, publication and environmental editing paths remain in use.
`--pixelboats` selects a prepared authored inlet through this same host.
The compound silhouette is shared by collision, body-mask and presentation.

Propulsion acts at the stern mount through force and torque. Throttle slews,
reverse is weaker, Shift boosts thrust, and optional trim changes thrust angle.
W/Space and S command body-axis thrust and A/D command independent bounded pitch
torque (including airtime as an explicit gameplay assist). A copied native
wetness observation gates the propulsor. Neutral steering adds no torque; there
is no air thrust, direct velocity setter or automatic self-righting servo.

## Generic Water-body response

An explicit per-owner hydromechanical configuration enables distributed
displaced-volume lift, relative-flow wet-surface resistance and entry resistance.
The pure native wrench accumulator returns buoyancy, resistance, torque and
numerical capacity scales separately. The adapter reconstructs a local waterline
from bounded exterior observations around the admitted nonoverlapping shape
union. It is an approximation in cell coordinates, not a pressure or trapped-air
model. Defaults for existing actors remain unchanged.

Continuous hull wake feedback acts on retained Wave Flow faces within explicit
budgets. It accompanies existing displacement and ballistic-water mechanisms.
Readback is immutable and cannot apply wake impulses. A changed wake requires a
real Water turn before another interstitial physical completion. Exact momentum
conservation is not asserted.

## Waves, currents and command lifetime

The bounded native Water actuator changes retained horizontal flux on resident,
wet, unmasked faces. It emits no material. Settings select a bounded region,
period, periodic impulse amplitude and signed current impulse. Work is limited
to 4,096 requested faces; numerical saturation and refused/dry/paused/masked
faces are counted. The phase advances only at semantic simulation boundaries.

Main submits scalar/native-value settings through `queue_water_driver`. The
existing worker owns a queue of at most eight requests. Admission returns a
monotonic request ID; native application later returns an accepted/refused
receipt carrying that ID and World generation. Paused boundaries can apply
settings without advancing waves. World replacement retires queued requests and
native generation changes revoke previous driver state. The immutable publication
exposes current settings and receipts through `lab_context.water_driver`.
An enabled driver pins persistent-area travel because its continuation is not
part of that admitted save format.

## Authored setup and limits

An optional, validated Setup-v2 `pixelboats` block stores scene, Water-law,
named sea/feel selections and bounded wave settings. Live wave settings become
saved authored values only after their matching native receipt is accepted.
The inlet and five comparison starts are ordinary material recipes. They add no
secondary World or decorative ocean surface. Existing actor configuration owns
mass, inertia, buoyancy/drag/entry and propulsion tuning.

The hull is solid and non-fracturing. Interior flooding, drainage, trapped air,
slosh loading and structural destruction are not implemented. The existing
Current and Inertial Water controls are comparison modes; the new periodic flux
actuator requires Wave Flow. Changing those scenario selections does not promote
a new global solver or change accepted production defaults.

## Qualification routes

`test_pixelboats_worker.gd` checks mailbox limits, copied requests, actual
application acknowledgments, pause semantics and stale-generation refusal.
`test_pixelboats_water_driver.gd` exercises the real native actuator.
`test_pixelboats_hydromechanics.gd` checks native forces and the physical boat;
`test_pixelboats_workbench.gd` exercises the ordinary integrated route.
The native Wave suite retains all previous assertions and adds material-neutral
forcing, deterministic worker parity, boundary and capacity coverage. The pure
hydromechanics regression separates dissipative drag from numerical bounds.

`tools/pixelboats/qualify.py` uses existing process watchdogs and diagnostic
rejection, retains failures and binds results to actual candidate bytes. The
Windows packager requires completed graphical source qualification and seals
the complete payload. A separate fresh extraction must execute the delivered
application. Neither automated success nor packaging constitutes owner acceptance.
