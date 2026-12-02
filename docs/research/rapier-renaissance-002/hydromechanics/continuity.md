---
title: Hydromechanics evidence continuity during executor outage
status: Current
document-kind: reference
scope: Recoverable Draft/HOLD record of unavailable local research and independently available continuation
canonical-for: [rapier-renaissance-002-hydromechanics-continuity]
last-reviewed: 2026-11-30
related-documents: [outage-inventory.json]
---

# Hydromechanics research continuity

The shared execution environment became unavailable during this investigation. A fresh attempt at 14:34:48 UTC on 30 November 2026 failed before creating a process. The GitHub connector remained available, so this record was preserved on the isolated `research/rr002-hydromechanics` branch.

**This is an evidence inventory, not a reconstruction of raw measurements.** The initial local checkpoint `48b1ad752`, its integration cherry-pick `7571bb343`, and subsequent uncommitted files could no longer be read from the executor. GitHub did not recognize `48b1ad752` when queried during recovery. Their data must be recovered or the experiments repeated before they are treated as durable downloadable measurements.

## What had completed

The hydromechanics investigator executed a 244-row pure C++ research model and several actual supplementary native-adapter probes, culminating in a 54-case run. The final adapter probe retained its source, runner, source/runtime identities, local Water census and Boolean body-mask hashes alongside its machine-readable results. These files were local when the environment failed.

The adapter probes loaded the source-matched Pixelboats diagnostic native library associated with commit `59913b22bfd2bd653718c95fc203d3cb18967d03`. They did not load or step Rapier. Their controls tested reconstructed Water observations and quadrature independently of the rigid-body solver. All 120 declared native build inputs had been compared with that committed source, with zero mismatches. This proves correspondence with the recorded input manifest, not a reproducible build or production qualification.

Two findings were independently discussed and checked against source by the structural and computational investigators before the outage: an exterior-gauge obstruction changes the reconstructed submerged area and torque; changing a rectangle partition changes volume quadrature even when the physical union, common mass properties and native occupancy mask are controlled. The later continuation will distinguish reproducible source/math evidence from these temporarily unavailable live observations.

## What had not completed

The accepted-main native active-water harness and its runner had been written but never compiled or executed. Therefore no active/reactive mixed-world throughput, worker-scaling or retained-mask speedup is claimed. The planned dynamic Rapier-plus-native floating-block experiment had not run. No owner Windows measurement or physical handling assessment had run.

## Available continuation

The accepted main and Pixelboats donor sources are still available through their exact GitHub commits. New mathematical experiments can be performed in the available JavaScript environment and archived with their complete source and outputs. Such experiments will be labelled reduced research models, independent of Godot, Rapier and the native World.

The [machine-readable inventory](outage-inventory.json) records the unavailable paths and the known boundary between completed and unexecuted work. Original data will be restored without alteration if access returns. New evidence must never be substituted silently for the old run.
