# CyberSand 007 — Windows play and comparison guide

**For a GitHub artifact download, first unzip the outer wrapper to obtain the named standalone ZIP. Extract that complete standalone ZIP into its own folder, then double-click
`000PLAY.bat`.** The engine, native simulation, Rapier and authoring dependencies
are included. No Git checkout, compiler or separately installed Godot is needed.
Keep the package's files together. First launch prepares local imports; later
launches reuse them.

This evaluator remains **Experimental / Draft / HOLD**. The delivery report
distinguishes package verification, actual Windows launch and physical performance.
PR #966 remains held; merging is not authorized. The [delivery report](CYBERSAND-007-WINDOWS-DELIVERY-RECOVERY-REPORT.md) contains the three separate downloads and exact qualification outcomes. This online guide clarifies the existing Water Lab navigation; previously sealed ZIP bytes remain unchanged.

## Choose the application

| Package | Purpose | Default profile |
|---|---|---|
| Accepted main | Accepted reference `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`. | `literal` |
| Published B | Cumulative application `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`. | `literal` |
| Selected 007 | Recovered CPU candidate; its exact application commit and tree are recorded in `PACKAGE.json` and the delivery manifest. | `candidate` |

Extract each application into a separate folder. Saves and settings remain under
that arm's `user-data`, generated imports under `godot/.godot`, and logs and
measurements under its own `logs` and `results` directories. Profiles within one
arm share its saves and settings; use another fresh extraction for an independent
settings experiment.

Application source and runtime compiled-source identities are separate. The
original native and Rapier provenance remains in the package. A newer application
can use an older genuine binary when its compiled inputs are proven equivalent.

## Launchers

| Double-click | Action |
|---|---|
| `000PLAY.bat` | Ordinary Workbench using the declared default, 1920×1080, Compatibility renderer and ANGLE. |
| `001CONFIGURE.bat` | Choose a profile number, then play with that profile. |
| `002BENCHMARK.bat` | Supplemental gameplay measurements with raw results. Ordinary play does not depend on this succeeding. |
| `003VERIFY.bat` | Verify immutable package inputs without starting the game. |

Profile selection applies to that invocation only. A later `000PLAY.bat` returns
to the declared default. The launcher clears inherited CyberSand experiment
variables, applies the selected profile, and leaves the system environment and
installed Godot copies unchanged.

## Latest selected-007 profiles

| Profile | Vapour scan / padded copy | Graphical alternatives |
|---|---|---|
| `literal` | Literal / literal | All off. |
| `candidate` | Native / bounded bulk | All off; original presentation and effects retained. |
| `seed-only` | Native / literal | All off. |
| `padded-only` | Literal / bounded bulk | All off. |
| `rgba-only` | Native / bounded bulk | Compact RGBA palette cache. |
| `water-only` | Native / bounded bulk | 006A Water-neighbour sample reuse. |
| `upload-only` | Native / bounded bulk | 006C exact material-upload reuse. |
| `emission-only` | Native / bounded bulk | 006C exact HDR emission reuse. |
| `render-union` | Native / bounded bulk | All four graphical alternatives. |
| `publication-profile` | Native / bounded bulk | All off; publication observer enabled, with additional measurement overhead. |

Exact environment values come from the resolved request and remain in
`profiles.json`. Existing guards may decline an optimized path when its
conditions are not met. Accepted main and B retain their own source-specific
profile populations. The preserved seven-arm Kit 001 contains an earlier
selected source `dea8c13b…`, which must not be labelled as the latest CPU candidate.

Start with literal versus candidate. Then compare each graphical profile against
candidate individually. Treat render-union as a separate combined comparison.
Keep publication-profile results separate from ordinary gameplay.

## First useful play session

Close other CyberSand instances, keep the game in the foreground, and preserve
the same resolution, window placement, camera position, zoom and power settings.
Six native workers are the principal Ryzen 5 5600X comparison; one and four are
matched controls. In ordinary play, use the Workbench's existing pool-worker
controls and record the actual applied capacity.

1. Paint, erase and edit Sand and Water; exercise Pause, Step and Play.
2. On the cumulative Workbench, expand **Controls** if hidden, then choose **Tools & settings → Labs → Water Lab…**. Fresh settings open **Paint & save**, so select the tools tab first. Older source arms retain their own layout. Check **Solvers & scenes**, **Wave
   tuning**, **Transport & spray**, **Equipment** and **Advanced policy**.
   Select the solver and parameters, press **Apply solver / tuning**, then
   inspect native applied values.
3. Compare large active Water and an ocean-scale scene. Water choices remain
   freely adjustable; restore the same starting recipe and applied settings
   between timed comparisons.
4. Compare dense mixed materials, active botanical environments and mechanical
   bodies. Record unavailable older features explicitly.
5. Move the camera during activity; record visible stepping, frame spikes, stalled
   input and visual differences.
6. Save an authored start, close normally, reopen and load it. Confirm editing and
   Water controls work. An authored start is not an exact snapshot of all ongoing
   physical state.

Run this in selected 007, accepted main and B. Initial useful feedback does not
require the original formal acceptance campaign.

## Supplemental measurement

The recovery launchers use six workers by default for owner benchmarking; hosted
validation requests one explicitly. Earlier sealed packages retain their original
defaults. These optional commands run focused comparisons from the package folder:

```bat
002BENCHMARK.bat -Fixture water -Seconds 30 -Repetitions 2 -Workers 6
002BENCHMARK.bat -Profile literal -Fixture water -Seconds 30 -Repetitions 2 -Workers 6
002BENCHMARK.bat -Profile candidate -Fixture ocean -Seconds 30 -Repetitions 2 -Workers 6
```

The complete campaign contains empty, settled, water, sandwater, ocean, botanical,
catalogue, mechanical, camera, editing and reopen fixtures, retaining source-specific
unavailability. The ordinary fresh camera is primary; `-View overview` is a
different labelled condition. Actual content rectangle and camera are recorded,
because toolbar differences can change the raster at the same 1920×1080 window.

First import and warm-up are excluded from sustained statistics. Active recipes
are reinstalled after warm-up so each timed active arm begins at its own tick zero.
Completed native work can differ over equal elapsed time; retain that difference.

## Return results and failures

Keep the entire `results/<timestamp>-<profile>-<view>-w<workers>/` folder: host
record, original `gameplay.json` files, PNGs, process logs, host samples and
`SUMMARY.csv`. These identify exact source/profile, engine/runtime, requested and
effective workers, native ticks, renderer/adapter, viewport/camera and raw frame
intervals. The summary reports mean FPS and p50/p95/p99/worst application intervals.

Post-draw callbacks measure application pacing, not display scanout or individual
GPU execution time. CPU and memory samples describe observed processes. NVIDIA
utilization/video memory are available only when the driver supplies `nvidia-smi`;
missing telemetry remains explicit. Hosted WARP or Linux llvmpipe results do not
establish TITAN RTX performance.

For ordinary launch failure, keep the displayed error and complete `logs` folder,
including `first-import.log` when present. Record ZIP, launcher, profile and actions.
Package integrity, Windows launch, Workbench readiness, Water controls, optional
profiles, supplemental benchmarking and physical performance have separate status.
The original scientific, numerical, lifecycle and admission obligations remain held.
