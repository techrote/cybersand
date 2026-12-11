# CyberSand 007 — physical comparison kit

Extract the whole ZIP into a new folder. Double-click **000PLAY.bat** for the
selected performance candidate. **001COMPARE.bat** offers every exact source arm,
then its explicitly available profiles. All engines and native dependencies are
included; each arm retains separate saves, imports, settings, logs and results.
Keep the `engine` and `arms` folders together. Standalone accepted-main and selected
candidate ZIPs are also delivered separately, together with published B.

The sealed `CYBERSAND-007-Physical-Comparison-Kit-001.zip` is preserved unchanged.
Its selected arm is the earlier `dea8c13b...` scan/RGBA source. A successor kit, when
delivered, identifies each exact application in `COMPARISON.json`; inspect that
identity before comparing results. The latest standalone CPU candidate is a
separate product and must not be labelled as the earlier kit's selected source.
Kit 001 remains packaging-verified and Windows-launch-unqualified. Its launch
helpers predate the recovery repair; use the recovered standalone packages for
current Windows play. A successor kit must qualify its own updated helpers.

This kit remains **Experimental / Draft / HOLD**. Main and PR #966 have not been
merged or marked Ready. Hosted software observations do not establish physical
TITAN RTX performance. The purpose of this delivery is to make that actual
same-machine comparison straightforward.

## What to compare

| Source arm | Meaning and selectable mechanisms |
|---|---|
| Accepted main | Exact accepted-main source and its genuine compiled native/Rapier runtimes. Principal reference. |
| Published B | Exact cumulative published B, original literal paths. |
| Selected 007 | In predecessor Kit 001, `dea8c13b...` with its earlier RGBA/seed profiles. In a successor, use the exact source and profile population declared in `COMPARISON.json` and that arm's `profiles.json`. |
| Exact 006A | Exact delivered donor with Water-neighbour gather reuse already present in its shader source. Its literal profile means that donor's own source defaults; compare against B to remove the mechanism. |
| Exact 006B | Exact delivered donor with genuine native binary compiled from `02ee99eb...`; normal versus scoped owner-plus-one priority, both with published polling. |
| Exact 006C | Exact delivered donor; literal, exact upload reuse, emission reuse and both mechanisms. |
| Selective union | Source-guard-renewed 006A/006C plus optional compact palette payload. Each included switch is explicit in `profiles.json`. |

The 006B source committed an older B runtime pointer. Its package therefore uses
an explicit authenticated original-producer runtime overlay. The stale committed
pointer and provenance are retained under `provenance/source-original`; the
unaltered original `02ee99eb...` producer candidate manifest identifies the actual
DLL. Full compiled native/build input equivalence is checked. This is not a new
runtime-publication acceptance. It does not relabel the binary as compiled from
the final donor delivery or the selected application source.

Optional 006B Step quiescence is not enabled by these profiles. Previous increased
CPU, adverse frame tails, ten participation-counter differences across seven widths
and eleven unticketed Step observations remain unresolved as documented. Optional
006C active botanical/mechanical regressions also remain adverse evidence. No
profile's availability recommends it as a production default.

## Latest standalone CPU candidate

The latest selected-007 standalone defaults to native vapour classification and
bounded padded-row copying while keeping all optional graphical mechanisms off.
Its ten explicit profiles are `literal`, `candidate`, `seed-only`, `padded-only`,
`rgba-only`, `water-only`, `upload-only`, `emission-only`, `render-union` and
`publication-profile`. Exact environment values are sealed in its `profiles.json`.
The publication observer adds overhead and is kept separate from normal play.
The standalone `README-OWNER.md` describes those profiles and the four standalone
launchers. Kit-root launchers have different roles, as described below.

## Physical campaign

The intended target is Windows 11, Ryzen 5 5600X, TITAN RTX, 1920×1080, Godot 4.7
Compatibility with ANGLE/D3D11. All arms use the same pinned engine. Close other
CyberSand instances and keep the active game window in the foreground. Use the
same machine, power settings and display configuration throughout.

For initial feedback, ordinary play is sufficient: paint and edit, inspect large
active and ocean-scale Water, dense mixed materials, active botanical starts,
mechanical bodies and camera motion, then save and reopen. Open **Water Lab…** to
choose and apply Water solvers and parameters freely. Match the applied settings
and starting recipe for timed comparisons, and retain source-specific differences.

**002BENCHMARK.bat** runs the declared source/profile comparison sequence on the
same host. It defaults to a 30-second Water measurement, six native workers and
two repetitions, reversing arm order on the second repetition. Expect several
minutes of genuine application setup and gameplay. **003SINGLE-BENCHMARK.bat**
lets you choose one source/profile for the complete or individual workload.

Examples, if a terminal is convenient:

```
002BENCHMARK.bat -Seconds 10 -Repetitions 1 -Workers 6
002BENCHMARK.bat -Fixture editing -Workers 4
003SINGLE-BENCHMARK.bat -Fixture all -Workers 6
003SINGLE-BENCHMARK.bat -Fixture water -View overview -Workers 1
```

The primary camera is the untouched fresh ordinary Workbench view. Overview is a
separate labelled comparison, not a hidden smaller raster selected to make a cache
fit. Actual logical view, content rectangle, screen scaling, Water presentation
mode, shader identity and cache eligibility are recorded. Main and cumulative
versions have different toolbar geometry; their content raster sizes can differ
at the same 1920×1080 window and are reported rather than assumed equal.

The common campaign includes empty/settled worlds, a large Water basin, ocean-size
Water, Sand/Water, a material catalogue, moving camera, editing and save/reopen.
Additional botanical and mechanical scenes are source-specific when unavailable
in older versions. Original Mature still requires its original 32,768 physical
growth ticks; this supplemental interactive campaign does not shorten or replace it.

## Reading and returning results

Each arm writes `results/<timestamp>-<profile>-<view>-w<workers>/`. `SUMMARY.csv`
shows convenience FPS and frame-time reductions. Keep the complete `gameplay.json`
files, PNGs, process logs and one-second host samples; summary numbers alone are
insufficient. Exact source, engine, compiled native identity, requested/effective
worker counts, actual settings and completed native ticks are retained.

Timing starts after warm-up. Active recipes are freshly installed again before
measurement so every timed arm starts at native tick zero. Native work completed
can differ at the end of a wall-time run; this is recorded and is not silently
normalized. Rendering callbacks measure application pacing, not display scanout
or individual GPU execution time. Editing latency is an in-view ordinary paint
command to a drawn published image that contains the requested material, not a
physical mouse-device or scanout measurement. NVIDIA utilization/video memory is
sampled only if the installed driver provides `nvidia-smi`; missing data is explicit.

For ordinary play, try the same saved world and controls in each compatible arm:
paint, Pause/Step/Play, change an accepted Water solver and parameters, move the
camera, open Water Lab, save and reopen. Record the selected arm/profile, any visible
tradeoff, severe frame spike, stalled input or missing control. Send the complete
results and observations before any recommendation to admit a new default.
