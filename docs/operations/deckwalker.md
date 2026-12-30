---
title: Deckwalker in Shared Workbench
status: Current
document-kind: guide
scope: Windows evaluation of authored traversal and equipment in the shared pixel World
canonical-for: [deckwalker]
last-reviewed: 2026-12-30
related-documents: [breakable-worlds.md, cableworks.md, ../systems/actor-usables.md, ../architecture/workbench-interoperability.md]
---

# Deckwalker

## Starting point and implementation plan

The independent draft starts at `e976957db08a2406361effc1b52fdfd7e3496caf`.
The original Greenglass Annex has four layers, two independently supported galleries and lamps, an empty cast and no Course. It remains a separate map.

| Owner at kickoff | What already works | Integration target |
| --- | --- | --- |
| Player catalogue and Acrobat | Impulse motor, articulated legs, jump buffer, roll and glide | Named tunings on that rig, rebound input and camera lead |
| Structures and Cableworks | Breakaway foreground, shared contact space, rope and salvage | Choose climb or one-way contact separately and hand off nearby pilots |
| Physical usables | 32 definitions, one physical mount, worker effects and installed recipes | A bounded belt and local interaction. Structures currently rejects equipment mail. |
| Playbook, Scene and Course | Saved starts, actor spawns, work receipts and disposable tests | Optional injury and recovery, device evidence and authored retry |

The sampled usable session is a compatibility route. All new play uses physical actor commands. No NPC training or work from #1092 is included.
