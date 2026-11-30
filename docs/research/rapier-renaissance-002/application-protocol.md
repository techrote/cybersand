---
title: RR002 ordinary Workbench experiment protocol
status: Current
document-kind: reference
scope: Application-level fixtures, observation boundaries, lifecycle controls and reproduction
canonical-for: [rr002-application-protocol]
last-reviewed: 2026-11-30
related-documents: [README.md, methodology.md, execution-continuity.md, ../../architecture/rigid-body-and-cellular-coupling.md]
---

# Ordinary Workbench experiments

The observer in [application_probe.gd](../../../tools/rapier_renaissance_002/application_probe.gd) instantiates the accepted main scene and derives an observation class from its actual main script. It calls the ordinary Workbench Apply, Play, Pause and Step methods. It does not substitute a simulation loop, inject per-frame body transforms, or infer completed physics work from display frames.

The primary application source is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. ObjectShard and Pixelboats experiments are separate supplementary sources; neither is silently inserted into these accepted-main fixtures.

## Bounded fixture recipes

| Fixture | Purpose | Actual counts to inspect |
| --- | --- | --- |
| app-empty-512 | Native/application fixed overhead without a hidden physical actor | Zero dynamic bodies; native completion clock |
| app-rest-1-512 | Settled one-body reference and public Pause/Step | One logical actor and body, actual terrain shapes |
| app-rest-16-512 | More bodies with the same floor and no authored joints | Sixteen admitted bodies; explicit expanded sandbox capacity |
| app-actor-runner-512 | Articulated actor lifecycle and contact response | The runner's actual bodies, joints and shapes |
| app-water-4-512 | Active Water plus moving/resting rigid boundaries | Four bodies, material activity and native coupling counters |
| app-reactive-4-512 | Same Water family with lava, sodium, gunpowder and fire enabled | Actual native activity, displacement and refusal counters |
| app-mixed-workshop-1024 | Accepted authored mixed workshop | Inventory is read after actual adoption; recipe counts are not substituted |
| app-water-reference-512 | Existing authored Water evaluation recipe | Its actual bodies, liquid policy and fixed time step |
| app-terrain-edit-512 | Public support removal followed by authored Save/Load | Native/installed terrain revisions, exact paused work, falling body and new owner epoch |

The default observation has 180 warm-up physical steps and 300 measured steps. The empty world has no physical actor owner, so its clock is explicitly native ticks. Comparing those clocks as if they were identical would be invalid.

The sixteen-body recipe asks for a 64-logical/128-body/128-proxy sandbox, because the default eight-logical-actor admission limit is distinct from native storage capacity. This is an authored application configuration, not a backend capacity claim.

## What is measured

Each completed physical step can retain native tick and worker durations, the bridge's inclusive `space_step` and flush timers, terrain-build observations, active-body counts, native material contact/displacement counters, sample IDs and actual accepted impulse ages. Native contacts are not Rapier contact-pair counts.

The publication timer is attached only after the corresponding ordinary body-publication method returns. An earlier observer attached the previous callback's duration; those early results are not used as exact publication timing evidence.

Body state reads use authoritative PhysicsServer values after the real completed step. The number of observed bodies is configurable and recorded. Declared node inertia of zero means automatic inertia was requested; it is not a measured physical inertia of zero.

A physics-callback duration includes the main script's callback and observer work. `space_step` is an inclusive wrapper/engine timer. Neither is a pure solver timer. Frame callback duration is not GPU render time.

The refined observer records native snapshot serial/epoch and checks their association with the bridge's actual application receipt before summarising sample ages. It keeps the first publication timer belonging to the completed step rather than allowing a later same-tick administrative publication to overwrite it. Reported sleeping state is separate from wrapper active-batch membership. Callback counts are retained even if detailed timing samples reach their bounded capacity.

On supported Unix hosts, the Python runner records child user/system CPU using a `RUSAGE_CHILDREN` delta around only the Godot subprocess. Its scope includes startup, warm-up, measurement and teardown. Average occupied cores from this quantity is not a measurement-window-only utilisation estimate, a physical-core topology claim or GPU time. Cgroup limits and reported affinity accompany newer runs. Windows reports unavailable Python resource accounting explicitly.

## Public lifecycle controls

The observer defers its Pause request until the completed callback finishes, then calls the same Workbench Pause path used by the UI. It waits for a native paused publication before checking stable manual-step count and requesting one Step.

During initial apparatus development, writing only the host's `paused` flag omitted the session's suspension transaction and caused a later `cancelled_generation` refusal for articulated/mixed workloads. Calling the actual public Pause method made those same lifecycle checks pass. This was an observer defect, not established evidence of a public-UI defect.

The lifecycle record distinguishes display snapshot ticks from worker-direct snapshot ticks and retains the Workbench step serial. A displayed tick difference around Pause is not by itself proof that one manual Step advanced multiple semantic ticks.

The refined lifecycle predicate requires the exact newly requested Workbench Step serial in a paused native publication, then checks one native tick as well as one physical/manual step. A [post-hoc audit of the eight original hosted runs](evidence/application-hosted-01-audit.json) also verifies their recorded native/manual increments and original result hashes; it does not pretend the earlier instrument already contained the newer guard.

The terrain procedure erases support with ordinary `paint`, waits for a newer native geometry revision to match the fully installed revision, checks that paused editing performed no manual physics step, and observes the subsequent public Play interval. It then saves after live motion and reloads the authored start. Revision latency is a frame-polled completion upper bound, not subsystem CPU time. The saved recipe and its digest are retained before the private profile is removed.

## Reproduction

From a clean research checkout with materialized accepted runtime libraries and stock Godot 4.7:

```sh
python tools/rapier_renaissance_002/run_application.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --config tools/rapier_renaissance_002/fixtures/application/app-water-4-512.json \
  --out /absolute/new/results/app-water-4-512 --compact
```

Import the project once using the same Godot executable before the campaign. The runner requires a new output directory, creates a separate private user profile, preserves the exact probe and runner bytes, records source and binary hashes, and removes only its own temporary profile. It never writes an owner's profile or changes the accepted installation.

Accepted-control mode checks the selected Godot/native/Rapier hashes and rejects tracked production-source changes. An explicitly named experimental-candidate mode records different runtimes rather than relabelling them as accepted. Such a candidate still needs its own build provenance and mechanical qualification.

The `--compact` option losslessly gzips original result and process output after hashing. Metadata, configuration, summary and exact apparatus snapshots remain readable. Decode gzip before interpreting original measurements; summary quantiles use the documented floor-index sample quantile.

## Required comparisons

Use repeated, alternating runs when comparing worker count, observation level, pacing or rendering. Keep recipe, warm-up, step count and physical checks fixed. Report both admitted work and actual completed work.

Headless hosted throughput does not establish responsiveness on the owner's Windows 11 / Ryzen 5 5600X / TITAN RTX machine. A 60 Hz request is a pacing setting, not proof of 60 completed semantic steps each second. Admission cost, settled throughput and reactive transients are separate questions.
