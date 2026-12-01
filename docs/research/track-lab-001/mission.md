---
title: TRACK-LAB-001 mission and evidence
status: Current
document-kind: research
scope: Dated source, experimental results, selection and delivery of the comparative track lab
canonical-for: [track-lab-001-evidence]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixeltanks-track-lab.md]
---

# TRACK-LAB-001 mission and evidence

**Draft/HOLD. Cloud engineering. Owner physical Windows evaluation unavailable.**

## Intake

Accepted main: 2e8d81dd9510657e537e52a6e9e493e9576bf89c. Branch: research/pixeltanks-track-lab-001. Exactly three concurrent agents cover raycast, physical wheels/bogies, and continuous/articulated models. The principal owns common fixtures, comparison, steering, integration and recommendation.

PixelTanks PR #818 and Rapier synthesis PR #825 were inspected as separate ownership references. Existing PixelTanks tests compare unequal total masses. This lab matches total mass, initial COM and inertia. No donor application branch is imported; the accepted repaired backend and bridge remain unchanged.

The initial checkout exhausted shared disk space. This mission's clone was recovered to separate temporary storage; no other programme checkout was modified. Durable checkpoints use the mission Git branch.

## Runtime identities

Godot 4.7.stable.official.5b4e0cb0f; Linux executable SHA-256 f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75.

Accepted Rapier SHA-256 566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a. Accepted native SHA-256 c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d. Both were materialized from verified matching bytes, without rebuild or runtime changes.

## Checkpoint status

The common chassis, terrain/control catalogue and unattended runner are implemented. Model integration, qualification and ranking are in progress. Early observations are exploratory. Final source-bound evidence will be added before closure.

## Reproduce

```text
godot --headless --path godot --editor --import
godot --headless --path godot --script res://track_lab/run_campaign.gd -- --architecture=raycast --suite=smoke --output=/absolute/path/raycast.json
```

Architectures: raycast, wheels, bogie, continuous, articulated. Use --suite=full for the full matrix or --case=flat to isolate a specimen. Reports contain configuration, exact control changes, sampled traces, costs, body/joint inventories, failures and cleanup. Direct endpoint velocity and pose-derived motion are distinct: focused tests exposed nonzero endpoint velocity during stationary support.

## Remaining gates

No ordinary vehicle is promoted. Native matter, deformable ground, weapons, gameplay and physics architecture are separately owned. Side-profile pitch and planar steering have distinct scopes. Production integration and owner Windows judgement remain pending.
