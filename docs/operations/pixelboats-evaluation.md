---
title: Pixelboats owner evaluation
status: Current
document-kind: guide
scope: Draft Pixelboats candidate controls, physical evaluation route and acceptance boundaries
canonical-for: [pixelboats-owner-evaluation]
last-reviewed: 2026-11-30
related-documents: [../systems/pixelboats.md, workbench-water-lab.md, workbench-actor-composition.md]
---

# Pixelboats — Inlet Runner

**Draft/HOLD pending owner physical evaluation.** This guide describes the
PIXELBOATS-001 candidate. Source-matched automated runs and a portable package
do not establish Windows 11 / TITAN RTX playfeel acceptance.

## Start and pilot

Extract the complete Windows ZIP to a new folder and open **Open Pixelboats.cmd**.
The launcher verifies the sealed files, prepares a separate short-path runnable
copy for Godot's mutable imports, and opens the ordinary shared Workbench at the
authored inlet. The sealed payload stays unchanged for repeat launches. No compilation, Python installation or other evaluator
package is needed. Let the scenario finish installing, then press **P** to play.

| Control | Action |
|---|---|
| W / Up / Space | Forward body-axis thrust |
| S / Down | Reverse thrust |
| A/D or Left/Right | Anticlockwise / clockwise torque |
| Release movement | Neutral and coasting |
| Shift with throttle | 1.5× thrust boost |
| Q / E | Optional propulsor trim |
| P | Pause or resume |
| Boating panel reset | Restore the selected boat or complete authored start |
| Existing Workbench painting tools | Edit the Water, ground and obstacles during play |

The **Boating** panel selects the inlet, still-water harbour, wave tank,
water-entry chamber, opposing-current channel and bow-stuffing basin. It offers
Harbour, Coastal, Rough Inlet, Opposing Current and Mayhem as provisional authored
wave settings, plus grouped hull/loading/drag/thrust controls. An applied receipt
acknowledges live wave changes; a queued setting is not yet the native setting.

Use **Open Shared Workbench.cmd** for the ordinary route. Select **Inlet Runner**
in the existing actor placement controls, place it above suitable Water, and
select **Pilot inspected**. The native Water driver is optional; the boat can
float in compatible ordinary Workbench worlds without the prepared inlet.

## Suggested physical pass

Begin in the still-water harbour. Let the hull settle, gently accelerate, then
release the controls and observe coasting. Repeat with aggressive throttle and
the Loaded profile. Check that the change in inertia, draft and response is
readable, and that a stationary boat does not acquire unexplained energy.

Return to the inlet and approach the breakwater. Compare Coastal and Rough Inlet;
time the throttle against approaching crests. Try A/D pitch control under power
and in air, a hard
landing, bow stuffing, grounding and capsize recovery. The propulsor requires
water contact, so airtime does not grant engine thrust. Independent bounded
steering torque is a gameplay assist available in air. Reset quickly
after failure and verify that controls return immediately.

Use the current channel to compare neutral drift, powered advance and reverse.
Use the impact chamber for entry and pitch response, then paint or erase a bank
or obstacle while the simulation runs. Check that both the Water and boat keep
advancing. Save an authored start, close the app and reopen it; saved starts
contain recipes and settings, not evolved Water momentum or a full replay.

## Physical model and limits

The hull is one Rapier body with a stepped compound silhouette. Native sampled
displaced-volume buoyancy and wet-surface resistance supply forces and torque.
The shape, mass, inertia and stern thrust mount are explicit. There is no upright
servo or ordinary direct-velocity propulsion.

Wave forcing and current modify the retained native Wave Flow flux without
creating or deleting Water. Existing displaced bulk Water and ballistic parcels
remain distinct authoritative owners. Wake coupling is a bounded approximation;
exact two-way momentum conservation and SI ocean calibration are not claimed.

The first hull is a solid displacement hull. Cockpit markings do not imply a
flooding compartment. Genuine interior water, trapped-air pressure, slosh loading,
passengers, structural destruction and weapons are deferred. Wave forcing is
available for Wave Flow; the Current and Inertial comparisons expose their actual
capabilities and do not substitute a decorative sea.

## Evidence and acceptance

The package records its application commit, source tree, native DLL digest,
retained Rapier identity and Godot version. Hosted tests distinguish completed
semantic simulation steps from presented frames. Software-rendered hosted
performance is not the owner's Windows 11 / Ryzen 5 5600X / TITAN RTX result.

Report the selected scene, Water law, wave/feel profile and any changed tuning,
then describe the physical event and whether reset recovers. A short recording
of poor handling is particularly useful. Keep the candidate Draft/HOLD until
the owner has actually evaluated and accepted it.
