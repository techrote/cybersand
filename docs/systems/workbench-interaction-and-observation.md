---
title: Workbench interaction and passive observation
status: Current
document-kind: contract
scope: Guarded command discovery, session camera navigation, interface preferences and passive diagnostic captures in Draft/HOLD PR 796
canonical-for: [workbench-command-discovery, workbench-interface-preferences, workbench-passive-observation]
last-reviewed: 2026-11-29
related-documents: [workbench-netgraph.md, ../operations/workbench-ergonomics-evaluation.md, ../architecture/rendering-and-gameplay-bridges.md]
---

# Workbench interaction and passive observation

WB-ERGONOMICS-NETGRAPH-002 continues #796 on accepted main. The source behavior
below is an implemented Draft/HOLD candidate. Platform, performance, physical
Windows/NVIDIA and human usability claims require their own dated evidence.
The exact421 [engineering disposition](../audits/2026-11-29-wb-ergonomics-002/decision.md)
records the completed graphical cohorts, retained performance failures and
source-matched Windows delivery. The recommendation remains REPAIR / Draft / HOLD.

## One guarded command route

[`workbench_actions.gd`](../../godot/scripts/workbench_actions.gd) owns command
labels, discovery, available reasons and new shortcuts. Ctrl+K or **Commands**
opens a searchable palette. Existing buttons retain their objects and callbacks:
Save, Load, Play, Step, authoring and tool commands continue through existing
transaction and native-source guards. The registry never creates a second edit
or model-request owner. It rechecks modal state, command availability and source
identity after closing the palette and before dispatching the selected callback.
Text fields retain native editing keys, unavailable commands explain their
reason, Escape dismisses the palette, and unregistered modified chords do not
fall through into actor or ordinary tool shortcuts.

## Exact camera navigation

[`workbench_camera_navigation.gd`](../../godot/scripts/workbench_camera_navigation.gd)
retains the existing shared camera/native-cell transform. Home fits the World;
Shift+Home fits the current selection; Alt+Left returns through at most 32 recent
views. Ctrl+Alt+1–5 stores five current-World camera bookmarks, recalled with
Alt+1–5. Replacing the World invalidates those views. Manual navigation enters
Free and cannot be undone by a subsequent Follow update. Middle-pan sensitivity
and optional finer wheel steps are interface preferences; Shift+wheel requests
a fine step without replacing the familiar default discrete navigation.

Camera movement changes presentation, never authoritative material, collision,
occupancy, native transactions or authored history. Integer view extents and
the existing continuous origin preserve the accepted native-cell targeting
contract. No interpolation is introduced in this candidate.

## Reversible interface preferences

The [workspace layout helper](../../godot/scripts/workbench_workspace_layout.gd)
reparents existing control objects into six selectable presentations. Classic
is the fresh-session default; Creative exposes paint controls above a collapsed
shelf; Engineering exposes detailed settings with Compact telemetry; Architecture
opts into precision guides; Play collapses the shelf; Diagnostics selects the
Laboratory overlay. Every presentation retains the restore and Stop controls.
Switching a preset does not switch native algorithms or install a different World.

Density and text scale are separate from World zoom and the operating-system
DPI factor. Explicit **Save interface preferences** writes
`user://workbench-interface-v1.json`. The [preference codec](../../godot/scripts/workbench_workspace_preferences.gd)
validates the complete schema, types, finite bounded values and a maximum 8 KiB
payload. It verifies a closed temporary file before replacement and preserves
a previous-file backup. Corrupt or unsupported future files are not silently
rewritten; defaults and reload remain available. Saving a World does not save
these presentation settings or camera bookmarks.

## Passive performance observations in Engine Lab

The existing [Engine Lab](../../godot/scripts/workbench_engine_lab.gd) now has
an observation section above its existing experimental controls. **Observe
current World · 10 s** starts a bounded passive capture. It does not reset,
pause, change the renderer or timing settings, or inject input. A paused World
can be measured honestly with zero completed progression. Cancel and closing
the Lab retain cancelled status; neither is called a completed measurement.

[`workbench_observation_capture.gd`](../../godot/scripts/workbench_observation_capture.gd)
retains up to 8,192 full callback intervals and 16 event markers. The initial
click-to-callback fragment is excluded. The receipt contains raw intervals,
linearly interpolated p50/p95/p99, maximum, actual elapsed time, available native
tick/Rapier-step/material-upload/process-counter deltas and rates, observed input
events, dropped samples and distinct completion status. Counter rollback,
World/source/configuration drift and buffer overflow cannot produce a valid
complete comparison.

The observer reads copied snapshot values and Main-owned cached values. It does
not query or lock SimulationWorker, scan a native World, request publication,
or perform a GPU readback. Static engine/adapter/runtime-manifest metadata is
captured once before the window. Native target and sample-wake control values
are labelled **UI requests**, not falsely represented as continuously observed
worker state. The native library's manifest digest is identified as a declared
artifact identity; the evaluator performs actual binary integrity verification.

Per-frame checks detect changes in World generation, extent, actor count,
pause state, view size, camera mode, viewport/DPI, workspace/grid presentation,
Netgraph mode/freeze state and observed settings. Actual camera origins are
included at both boundaries, so following actors is not mistaken for a static
scene. Input notifications include root-canvas and Lab-window events with
duplicate event identities suppressed. Input activity is disclosed; it is not
called a deterministic no-input replay.

The capture reports its own CPU-side callback-region elapsed cost separately;
that diagnostic region excludes final reduction, file export and GPU work.
This active capture is a separate observer from the ordinary Netgraph.
Completed/cancelled captures disable processing and input callbacks. Hidden
idle Lab windows skip status reconstruction.

**Compare last two** requires two complete reports with the same recorded
source/World/configuration. It shows both observations and explicitly states
that successive live states differ. It does not claim causality, equivalence
or reproducibility. Identical saved starts and fresh matched processes remain
the performance-acceptance route. Export occurs only on an explicit click,
once per requested file, with closed-file readback; no per-frame disk writes,
network transfer or analytics are introduced.

## Compatibility and deferred features

Native authority, PUBPRES, material publication, RAMCACHE boundaries, accepted
Strata ownership, Art disclosure/approval and Architecture stage execution are
unchanged. Blueprint guides remain opt-in, bounded and separate from actual
snapping. An active Strata backdrop retains priority under the existing seam.
Arbitrary docking, controller remapping, camera interpolation and reproducible
input-tape benchmarks remain separate development work. This is not the
WORKBENCH-UNIFICATION-001 release.
