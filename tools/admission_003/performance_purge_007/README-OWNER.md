# CyberSand 007 portable comparison

Extract the complete ZIP into a new folder, then double-click **000PLAY.bat**.
The engine, native simulation, Rapier runtime and authoring generator are included.
The first launch prepares the project; subsequent launches reuse its local imports.
Water Lab, solver choices, Water parameters and ordinary Workbench controls remain
available. Each package keeps its saves and settings in its own `user-data` folder.
Imports, logs and results also remain inside that arm's extraction folder. Profiles
within one arm share its saves and settings; use a separate extraction when an
independent settings experiment is needed.

This is an **experimental comparison package, Draft/HOLD**. Its source and binary
identities are recorded in `PACKAGE.json`. The original runtime manifests identify
the sources that actually compiled the shipped libraries. No binary is relabelled
as having been compiled from a newer application commit. Windows launch execution
and owner GPU acceptance are separate evidence; inspect the delivery report for
the actual completed checks. No launcher promotes a default or authorizes a merge.

## Launchers

| Launcher | Action |
|---|---|
| `000PLAY.bat` | Ordinary Workbench using this package's declared default profile, 1920×1080 Compatibility with ANGLE. |
| `001CONFIGURE.bat` | Select from the explicitly shipped comparison profiles, then play. |
| `002BENCHMARK.bat` | Run the supplemental gameplay campaign and retain every measured draw interval. |
| `003VERIFY.bat` | Verify every immutable shipped input without starting the game. |

Close other CyberSand instances before comparing. Use the same power settings,
display resolution, window placement and machine for every arm. Keep the game in
the foreground and avoid unrelated work during a run. The target is the owner's
Windows 11 / Ryzen 5 5600X / TITAN RTX machine. Hosted software rendering does not
predict that GPU's throughput.

## Gameplay comparison

Run accepted main, published B and the selected 007 package separately. Keep all
three results folders. The default supplemental campaign uses the same finite
common-material recipes, native workers, Water solver, camera and requested work
in every source that supports them. Source-specific botanical and mechanical
workloads are labelled separately; no missing older feature is silently replaced.
The primary view is the untouched ordinary freshly applied view. A separate
`-View overview` run covers the full world. The observer records actual logical
view, screen scaling and cache eligibility, so a different zoom cannot silently
make an optimization appear faster.

Every timed case starts after preparation and warm-up. Compilation, import and
world installation are excluded from sustained statistics. Draw callback intervals
provide application presentation pacing; they are not measured display scanout,
GPU execution time or physical input latency. Raw populations, actual native tick
progress, observed native work, actual adapter and selected settings are retained.
An editing response measurement is an injected ordinary editor action to a drawn
published response; human-device and display scanout latency remain unmeasured.
Active scenes are warmed, then the identical recipe is freshly reinstalled before
timing. Every timed active arm begins at native tick zero; a slow renderer cannot
quietly choose a later, more settled Water state during warm-up. The campaign
measures work completed over wall time and does not assert equal final tick counts.
One-second host samples retain process CPU, private/working memory and, when the
installed NVIDIA driver provides `nvidia-smi`, whole-adapter utilization and memory.
They do not measure GPU execution time for individual frames.

The campaign is additional engineering evidence. It does not replace original
Main60, cold90, Mature, numerical, physical or lifecycle qualification gates.
Do not judge the candidate only against B: compare it with accepted main as well.

For a short manual session, paint Sand and Water, open Water Lab, change the solver,
Pause, Step, Play, move the camera, save, close and reopen. Record any missing
controls, visible differences, severe spikes or stalled steps with the selected
profile and the exact actions. Keep failure logs instead of repeatedly relaunching
until one attempt appears successful.

Water Lab remains available from its permanent Workbench toolbar entry. Its
**Solvers & scenes** tab provides the Water-law selector and pool-worker controls;
**Wave tuning**, **Transport & spray**, **Equipment** and **Advanced policy** retain
the other parameter groups. Press **Apply solver / tuning** and inspect native
applied values after a change. Use six workers as the principal owner comparison,
with one and four as controls. Save/reopen preserves an authored start, not an
exact snapshot of every ongoing physical state.

## Results and configuration

`results/<timestamp>-<profile>-<view>-w<workers>/` contains the host record and per-case data.
`logs/first-import.log` records initial import. `profiles.json` lists every shipped
environment setting. The **literal** profile restores original reference paths and
clears inherited experimental variables. Accepted main and B launch that profile.
The latest selected application's **candidate** profile enables native vapour-source
classification and bounded padded-row bulk copying. Its optional graphical
mechanisms are all off: the original presentation, material histories and effects
remain. The **literal** profile restores both literal CPU paths as well.

| Latest selected-007 profile | Effective behavior |
|---|---|
| `literal` | Literal vapour scan and padded copy; optional graphics and publication observer off. |
| `candidate` | Native vapour scan and bounded bulk copy; optional graphics and publication observer off. |
| `seed-only` | Native vapour scan with literal padded copy. |
| `padded-only` | Bounded bulk copy with literal vapour scan. |
| `rgba-only` | CPU candidate plus compact RGBA cache. |
| `water-only` | CPU candidate plus 006A Water-neighbour sample reuse. |
| `upload-only` | CPU candidate plus 006C exact material-upload reuse. |
| `emission-only` | CPU candidate plus 006C exact HDR emission reuse. |
| `render-union` | CPU candidate plus all four optional graphical mechanisms. |
| `publication-profile` | CPU candidate plus the explicit publication observer, which adds measurement overhead. |

The delivered `profiles.json` is authoritative for that exact package. Accepted
main and B retain their own profile populations. The separately sealed predecessor
comparison kit retains selected source `dea8c13b...` and its earlier scan/RGBA
profiles; it must not be reported as this latest CPU candidate.

Selection applies only to that launch. A subsequent `000PLAY.bat` returns to the
declared default. Start with literal versus candidate, then compare one optional
graphical profile at a time. Keep publication-profile measurements separate.
No system-wide environment, registry or installed Godot files are modified.

The optional command-line parameters are for convenience; ordinary use needs no
terminal. For example, `002BENCHMARK.bat -Fixture water -Seconds 60 -Repetitions 3`
runs only Water. The full result report distinguishes source correctness, package
integrity, hosted execution, visual tradeoffs and physical owner acceptance.

Use `-Workers 1`, `-Workers 4` or `-Workers 6` for a matched native width. Recovery
standalone and comparison launchers default to six; hosted validation explicitly
requests one. Earlier packages retain their original launcher defaults. Requested
and actually reported native capacity are retained. Ordinary
play keeps its established Workbench worker controls. `SUMMARY.csv` is a convenience
reduction; preserve every original `gameplay.json`, PNG, process log and host sample.
