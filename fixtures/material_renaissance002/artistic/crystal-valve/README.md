# Crystal valve authored starts

**GALLERY — source-reviewed authored presets. Actual Workbench loading of these
five exported files has not yet been observed.** These use CyberSand's existing
Setup-v2 save format. They add no loader, native law, material ID or emitter.

The native composition experiment used unchanged native source
`76d8433f4cb49c8ea0702c97638c51df51d185d1` on the isolated experiment
commit `a88ea0241b38f6455b565b4010c6cba8244579b8`. Its five arms each
ran twice for 1,024 native ticks. Every exported 512×512 material-ID plane was
compared byte for byte with both observed tick-zero planes. This proves the
authored geometry, not an observed Workbench launch or an identical application
timing trace.

## Export correction and policy custody

The first source-reviewed export at experimental commit
`6431b7f165994615fcb373fdc2b9cb861f497c0d` used the schema-only policy
placeholder `[1]`. Native admission requires a complete source-bound envelope,
so those five files would be refused on Load. This was caught by source review
before owner use; their original objects remain recorded in the validation
receipt. No loader or native validation rule was relaxed.

The corrected files copy the complete 70-word default policy verbatim from an
actual ordinary authored Save/reopen at source
`76d8433f4cb49c8ea0702c97638c51df51d185d1`. Both headless and graphical saved
files have SHA256
`f3f20ac715c991325b558e853cb3ff315e2d34a539cd444f7860a422e12ca427`
in [Linux artifact 15443153742](https://github.com/techrote/cybersand/actions/runs/46552888724/artifacts/15443153742).
Only the policy field changed; every exported starting material plane remains
identical to its observed native control. The complete five presets still need
an actual Workbench load observation.

## Load in the Windows evaluator

Use a Material Renaissance 002 evaluator containing Crystal Solution (ID 161).
The six registered gallery entries are separate from these optional authored
files; this export does not add a seventh built-in demonstration.

1. Run **Open Workbench.cmd** once, then pause. Save any current authored work
   you want to keep before replacing the canvas.
2. In File Explorer, open
   `%APPDATA%\Godot\app_userdata\Cyber Sand Reference Sandbox\workbench`.
   Create the final `workbench` directory if it does not yet exist.
3. Copy the five `setup-*.json` files from this directory's
   `setups/` folder into that user-data directory.
4. In the Workbench's Paint controls, replace the starting-map name (initially
   `my-canvas`) with `mr002-valve-wide-seeded`.
   Enter only that label, without `setup-` or `.json`.
5. Click **Load start**. Once the paused native canvas is ready, click **Play**
   and zoom into the narrow neck. Quartz grows from one seed beside the channel.
6. Pause, enter `mr002-valve-wide-unseeded`, click **Load start**, and
   compare the continuing stream. Reload either file to restart its finite
   authored supply.

The project name comes from
[project.godot at the frozen source](https://github.com/techrote/cybersand/blob/76d8433f4cb49c8ea0702c97638c51df51d185d1/godot/project.godot).
The packaged launcher leaves APPDATA at its ordinary owner value. A custom
launch that overrides APPDATA or Godot's user directory must use that redirected
location instead. The engine's
[user-data path rules](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)
describe this mapping. On a default Linux desktop, the corresponding directory
is `~/.local/share/godot/app_userdata/Cyber Sand Reference Sandbox/workbench`.

The files belong in user data, not in the extracted evaluator's source tree.
The ordinary Load action is implemented by
[shared_workbench.gd](https://github.com/techrote/cybersand/blob/76d8433f4cb49c8ea0702c97638c51df51d185d1/godot/scripts/shared_workbench.gd)
and reads `user://workbench/setup-<label>.json` through
[workbench_setup.gd](https://github.com/techrote/cybersand/blob/76d8433f4cb49c8ea0702c97638c51df51d185d1/godot/scripts/workbench_setup.gd).
It replaces the authored start rather than resuming an evolved native snapshot.

## Available starts

| Name entered beside Load start | Throat | Seed/control | Expected contrast from the native experiment |
|---|---:|---|---|
| `mr002-valve-narrow-unseeded` | 3 cells | No Quartz | Liquid continues through the open throat. |
| `mr002-valve-narrow-seeded` | 3 cells | One Quartz cell beside the throat | Growth obstructs the throat; downstream supply then stops. |
| `mr002-valve-wide-unseeded` | 9 cells | No Quartz | A wider continuing stream. |
| `mr002-valve-wide-seeded` | 9 cells | One Quartz cell beside the throat | The wider throat closes later; the upstream crystal front stays legible. |
| `mr002-valve-narrow-presealed` | 3 cells | A prepainted Quartz bar across the throat | Obstruction control: only the liquid initially below the bar drains. |

All starts use a closed 512×512 vessel, finite solution, no actors and no powder
source. The selected legacy brush remains Sand with radius eight because
Setup-v2 requires a legacy selected-brush identity; the authored rectangles
contain Wall, Quartz and Crystal Solution. Choose the desired material in the
ordinary palette before painting.

## What has been checked

[setup-validation.json](setup-validation.json) binds the exact files, source
review and initial material planes. There are 11 or 12 authored rectangles per
file, producing at most 2,135 nonempty row runs, below the existing native
minimum rectangle capacity of 4,096. The 14 required Setup-v2 fields, extents,
labels, rectangle bounds and selected-brush restrictions were reviewed against
the unchanged loader.

The native experiment provides actual evolution, resource accounting, two
independent repeat processes per arm, raw material planes and native descriptor
frames. Its [retained run](https://github.com/techrote/cybersand/actions/runs/46554635112)
and [artifact](https://github.com/techrote/cybersand/actions/runs/46554635112/artifacts/15442397657)
remain the runtime evidence. The export itself remains source-reviewed until
an actual Workbench load is recorded. No production promotion or owner physical
Windows acceptance follows from this file conversion.
