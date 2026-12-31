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
