---
title: Pressure District engineering journal
status: Current
document-kind: guide
scope: Deckwalker III integration and qualification
canonical-for: [deckwalker-pressure-journal]
last-reviewed: 2026-12-31
related-documents: [deckwalker.md, industry.md, ../systems/actor-usables.md]
---

# Pressure District

## 31 December 2026 · Baseline

The live starting point at 04:23 UTC was main `e976957db08a2406361effc1b52fdfd7e3496caf`. Both earlier PRs were open. This separate worktree stacks directly on [#1095](https://github.com/techrote/cybersand/pull/1095) `94de86014a12943eb65d4f433d7b6a993c47e079`, including [#1094](https://github.com/techrote/cybersand/pull/1094) `cca90f792582099047a5809de7c142fdd81883b1`. No NPC branch or changed World library.

* Linux shard 1 failed the Physical held drop in [Deckwalker](https://github.com/techrote/cybersand/actions/runs/52883063189/job/163717895809) and [Industry](https://github.com/techrote/cybersand/actions/runs/52898617579/job/163769221051) under both simulation schedules. Aggregate failures follow the shard. The Deckwalker Vulkan craft job reports loss of communication with its runner. Its missing log prevents a more specific diagnosis. [Industry craft](https://github.com/techrote/cybersand/actions/runs/52898617401/job/163767669718) passed separately.
* Reproduced with the repository Linux LFS libraries and official Godot 4.7 stable on Ubuntu 24.04 under WSL. Feet were on the lower lip at y 220.018, but the centre was at 215.168. The controller suppressed a second jump while still folding the legs. Blocking just the slide failed. Consuming the down chord for both slide and stance until jump release fixed the landing. Explicit crouch still works. One-way departures opt in, preserving climb and ordinary jump behaviour.
* Standalone correction `e735e4a2d6` keeps the original height assertion and adds a held-stance check. Windows and Linux Godot 4.7 headless, pinned Rapier 0.35.2, `--path godot -s res://tests/test_deckwalker_traversal.gd`, 30 s allowance, both 89/89. No base PR edits or broad reruns.

## Integration direction

The shared session already owns physical bodies, accepted steps and a single pilot. Add a bounded order producer there. A parked flyer must retain its actual rig and location. Detached observations from the existing equipment worker let a mission inspect small material regions without granting the UI access to the World. Use the shop's genuine stock, processor and liquid controls for the three independent jobs. Preserve the authored start for Again and keep transient combat and orders out of save data.

## Joined play · 04:31–04:55 UTC

1. \`ec75a53074\` adds accepted contact identity for the craft that have no physical equipment mount. A target proxy can receive an impact without receiving permission to fire the runner's rack. The worker copies sixteen basin materials and six readings around the actual runner origin. Sampling the handheld position would have made a dropped rack a remote hazard detector.
2. \`ca06d33aed\` enrols four persistent physical pads. Physical idle, autonomous and direct leases all refer to the same instances. Commands use local clearance and ordinary forces. The first integration wired the desktop physics callback, but Structures has its own turn dispatch before keyboard sampling. Guidance also belongs there. Focus loss enters cancellation through the host's stroke cancellation path.
3. \`1186bea1b7\` ties the three jobs to saved Setup, accepted stock, Course production and water coverage. A failed inspection at x 474 was real. The runner stood on the glass lip too far from the store. The intact store at x 486 returned a successful unload when approached from x 493. Two further starts operated the mill and drain switches. Changing the basin observation to a dry scene must never earn drainage.
4. On the arrival screen the Structures strip covered the briefing and ladder pixels obscured its text. Moving the overlay above foregrounds and keeping the destructive editor bar for paused editing restored legibility. A live mission routes pointer buttons to the current runner's ordinary use packet. Pausing returns the pointer to editing.
5. For a short finale check, arm the two existing switches at start and use the optional paired relay bypass for the component. A parked craft in the zone earned nothing. Two active Midge hulls, processor work and loss of Water opened 58 bulkhead cells and 24 header cells. The lost pin released the gallery. Walking straight into the flooded sill left the runner against it. A jump crossed it and reaching transit completed the mission. The same variant passed Windows and WSL Linux. The shipping district still starts with the switches off.
6. \`7867ec4809\` is the first integrated hosted checkpoint. An ordinary 1440 × 900 Windows Vulkan session on TITAN RTX exercised P, moving jump input, a click that took Water from 108 to 100, Midge lift and direct handoff, return by backtick and switching to Physical. These were computer-use actions in the normal application. Other checks use Godot fixtures with focus supplied to the input adapter. No timed human playthrough or gamepad trial is claimed.

## Refinement

* With short run-outs near the lifts, the district now authors a shorter camera lead and stronger braking for both banks. Physical still has substantially less thrust and air control. Original has no bank. One tight west wall needed two more cells of ladder margin on each side. Focused controls checked two drops, a lift exit, running across the service floor and a real mill switch.
* A fresh mount can select a specific rack entry through its existing equipment command and epoch. Keep the legacy cycle edge. No direct charge edit is needed. The briefing now shows the actual key choices and a schematic. Nearest or a selected bearing uses the same zone rectangles as the job. An unknown basin reading was initially printed as zero, now omitted until the first publication.
* Structures previously refused the original flyer dispensers. Only enrolled, directly piloted craft can pass the new validation. The sampled nozzle, pose, mask range, direct lease, generation, owner and cadence must still match at publication. The ordinary World emitter handles insertion and source refusal.
* A two-health inspection start in the flooded basin reached failure during direct Midge flight. Again restored the runner, original terrain and undeployed roster. In the first panel test, lowering flight capacity from three to one already bounded the visible autopilot value to one. The corrected check verifies this clamp plus a separate malformed saved configuration and a refused missing gate.
* In a paired 1440 × 900 Vulkan working-tree probe with 83 active turns per arm, the passive pads measured 15.16/20.29 ms median/p95 public turn and 22.52/30.40 ms rendered frame intervals. Two autopilots plus direct Kestrel and coast measured 13.65/18.43 ms public turn and 20.04/28.15 ms frame intervals. Both arms stored four Concrete, drained 348282 native Water units and released the gallery on turn 37. A single pair cannot establish a speedup. Frame outliers exceeded 140 ms during this workload. The private signoff covers the packaged head.
