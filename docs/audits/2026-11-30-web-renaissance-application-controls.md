---
title: WEB-RENAISSANCE-001 shared application native controls
status: Current
document-kind: evidence
scope: Modified-source Linux controls for browser scheduling and shared application adapters; not browser or physical-owner acceptance
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [../../WEB-RENAISSANCE-001-HANDOVER.md, ../operations/web-threading.md, ../operations/local-build-and-validation.md]
---

# Shared application controls for WEB-RENAISSANCE-001

## Scope and identities

These controls exercised the actual shared Main, native cellular runtime and
Rapier application on Linux while forcing the browser's synchronous owner and
inline private preparation. They are prerequisites for browser qualification.
They do not establish browser rendering, browser storage durability, Windows
Firefox behavior, final-export identity or owner acceptance.

Earlier controls were run throughout the modified integration worktree. The
final isolated Goblin control used HEAD
`6cc7d542eafd170e792521dabf18e775b3f7dc3e` with local changes and copied-project
digest `6631f2f291d61ce2f7eb95b66badf71c5ddd2eed48f0d6ac29fe3ecd28c3eafa`.
The retained launcher evidence includes the copied source snapshot, source and
runtime manifests, profile marker, terminal log and resource supervision.

| Runtime | Observed identity |
|---|---|
| Godot | `4.7.stable.official.5b4e0cb0f` |
| Godot executable SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Linux native extension SHA-256 | `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d` |
| Linux Rapier extension SHA-256 | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |

The isolated runner independently verified 115 native and four Rapier source
inputs against their provenance manifests. These are Linux runtime identities;
the exported WASM files have their own sealed manifests.

## Executed controls

Every result below had zero failed assertions. Counts are kept per control;
overlapping controls are not combined into an artificial coverage total.

| Control | Assertions | Observed behavior |
|---|---:|---|
| `test_web_owner_paint` | 64 | Actual native brush/shapes, selection, fill, paste, undo/redo, large chunked edit, current material 131, running ticks and authored reset |
| `test_web_owner_actors` | 61 | Actual physical actor input and 48-step movement, configuration, multiple actors and capacity controls |
| `test_web_owner_generation` | 17 | Native GEN-007 Deepworks preview, source-qualified installation, material edits and save |
| `test_web_inline_generation` | 159 | GEN-007 graph, planes, hierarchy, seed comparisons, trace and transactional adoption with inline private preparation |
| Unchanged desktop `test_gen007_workbench` | 166 | Ordinary threaded preparation and responsive transaction controls |
| `test_web_owner_strata` | 431 | Four-plane native authoring, readback, history, cancellation and read-only fences; original Play material identity retained |
| `test_web_owner_strata_input` | 11 | Complete Industrial assembly 1024×768 scene, real sampled W thrust on its existing Midge, unchanged owner, native/Rapier progression and modern consumed/presentation progress; legacy body publication remains initial as designed |
| `test_web_owner_batch` | 272 | 75 native isolated attempts, bounded two active owners and ordinary batch lifecycle |
| `test_web_owner_architecture` | 178 | Six representative construction examples, native plan application, history and saves |
| `test_web_owner_ambient` | 43 | Five actual inhabitant phases, material perception, Oil seeking, Water avoidance, ledge timing and population behavior |
| `test_web_owner_exploration` | 77 | Native 512/1024/2048 generation, 2048 installation, Water scene reset, 1024 Deepworks and actor/edit/save route |
| `test_web_authored_file_transport` | 23 | Exact original ordinary, material-baseline and Strata bytes; corruption/truncation refusal, bounded ZIP members and cleanup |
| `test_material_audition_profile` | 45 | Existing schema and UI-contract checks; no browser or native physical acceptance claimed |
| `test_web_owner_material_audition` | 86 | Same native/Rapier owners while effective Sand/Oil density changes actual exchange; ambient and manual actor coexistence, explicit reset, saved-start defaults and stale identity refusal |
| `test_web_owner_art` | 739 | All nine accepted native Art fixtures on the original 2048 atlas, zero-write prediction, separately approved stages, direct/staged native-plane equality, protected regions and exact save/reopen readback; no model requests |
| Unchanged desktop `test_art_panel_ui` | 307 | Shared Art actions, 520/640 window widths, 1/1.25/1.5 UI scales, collaboration layout, actual native history and cancellation boundaries after the Traffic action move |
| Unchanged graphical `test_workbench_engine_lab` | 112 | Actual GL framebuffer/client bounds, input marker, native controls and render-owner VSync dispatch after the browser capture adaptation; Linux native display, not browser download acceptance |
| Unchanged `test_workbench_pose_trace` | 24 | Existing real Main/Rapier pose capture, projected frame payload and original report export after the browser capture adaptation |
| `test_web_capture_identity` | 14 | Bounded source/runtime declarations, separate native and application identities, dirty/unknown preservation and wrong-profile/malformed refusal; no executing-byte rehash claim |
| `test_web_native_identity` | 11 | Bounded sealed Web manifest identity; wrong schema, profile or digest refused without a desktop binary fallback |
| `test_web_goblin_profile` | 13 | Pure bootstrap identity validation and failure without an isolated browser profile |
| Isolated `goblin_web_owner` | 1,108 | 52 actual adapter actions with synchronous owner and inline private planning |
| Ordinary desktop `goblin_adapter` | 1,108 | Same 52 actions through the desktop asynchronous owner |

The final synchronous Goblin run completed in 17.036 seconds. That elapsed time
is a supervised Linux test duration, not browser performance. Its terminal log
SHA-256 is
`84267d4e3e7d1cc96859d2f70c38539fce4a5545438d5f92c0acb53e4b037fa0`.
The ordinary desktop run completed in 14.438 seconds with log SHA-256
`31bb3e42a99dc4eb5761153ff7f6f83f30b2a520117a3118ea06647346ca279a`.

## Corrections exposed by execution

Inline paint planning originally admitted its native operation inside the user
call. A real Goblin Stop-on-admission control showed that this changed the
desktop pre-native cancellation boundary. The corrected browser path prepares
privately, retains the result, and admits it only through the next ordinary
`_consume_plan()` turn. Busy, cancellation, replacement, source fences and
close-time cleanup include that pending inline result. Both 1,108-assertion
Goblin controls and the 64-assertion ordinary paint control passed afterward.

The browser tools r9 actor assertion used the legacy
`snapshot.current_rigid_body_states` array, which remains at its initial value
when the modern Workbench publishes through `set_workbench_sample`. It also
held D while expecting translation, although the accepted Midge controls use
A/D for yaw and W/Space for body-axis thrust. The full Industrial scene control
then sampled actual W keyboard input: its same Midge moved from
`(534, 624.535)` to `(534, 579.463)`, native ticks advanced 5→66, Rapier steps
10→66, completed modern samples 6→67 and presentation steps 5→66. The legacy
body array and publication counter stayed unchanged. These observations support
correcting the browser harness to read live admitted Workbench body identities,
independent consumed native poses and submitted presentation poses, and to
exercise the existing thrust input. They do not warrant changing owner semantics.

That 11-assertion control is retained as
`godot/tests/test_web_owner_strata_input.gd`. Its first recorded terminal log
SHA-256 is `925f1c5d800e268666e398818c1c0e73fc2c8fa8b6f0ad54a56a654c4b7d220d`;
the executed script SHA-256 is
`f08105f9c830b164b4da5f41c53c1ae1422e5a6a3a02b6745ef15b91539c30dc`.
The failed r9 browser record remains failed. The later, separately recorded
[modern tools r10 browser qualification](2026-11-30-web-renaissance/browser-modern-tools.md)
passed all 34 checks on clean source `028f378c4bad681da10eee1bc22a1b1c4dfaa200`,
including real W input and independent live, consumed and presented movement.

Engine Lab now shows one read-only native worker in the compatibility browser
profile, with a visible explanation directing adjustable worker requests to the
threaded export. Its disabled Save action also refuses at the callback boundary,
before creating a preference file. Advanced frequency controls retain their
existing range; they cannot unlock unsupported compatibility workers. The
threaded and desktop worker controls retain their existing behavior.
The Water Lab's separate Pool workers field follows the same compatibility
capability: it visibly stages one worker, remains read-only and leaves actual
native adoption to the existing Apply transaction. Its threaded and desktop
controls remain adjustable.

Browser Engine Lab captures now offer an explicit **Download latest capture**
button after the existing real clock report or pose trace finishes. The original
JSON/JSONL bytes go through the shared bounded browser download helper. Missing
files and the 64 MiB transport bound produce visible failure; a browser-local
path is not presented as an owner-download success. Before measurement starts,
the report settings record bounded packaged native and application provenance
declarations, including the native manifest's actual WASM SHA-256 and separate
application input digest/commit/dirty state. The envelope explicitly does not
claim to rehash executing WASM bytes. Desktop capture controls and report
settings remain unchanged. The native controls above are prerequisites; the
optional `engine-capture` browser scenario separately checks the actual download,
completed counters, retained identities and focused-window F2 navigation.
Those three native controls used checkpoint `028f378c4bad681da10eee1bc22a1b1c4dfaa200`
with the explicit capture changes above. Their retained terminal-log SHA-256
values are `b1a28102af3f7afe029596ccbaf549c7583dd55abe1dad2383101fd5c5c1149d`
(graphical layout), `2ff2aa799deb24d469c5864ddf05363fb80b006c5758098f5ffa1b1afcb8de69`
(pose trace) and `90ed9bba9ff767e6fe02e298a380dfc4c27a9b9e923f3709f58bf585166799b5`
(declaration validation). The graphical control used Xvfb and the pinned native
GL renderer; its original log retains the host's missing-ALSA-device startup
failure and dummy-audio fallback. All 112 application assertions passed.

The Material Audition controller previously attempted to identify every
non-Windows native library through the Linux `.so` path. A Web export has no
such library, leaving named profiles without their required runtime identity.
Web now reads its bounded sealed `runtime-provenance.web.json`, requires the
actual compatibility/threaded profile and SHA-256 shape, and uses that declared
WASM identity in the original profile envelope. It does not claim to rehash
mapped browser bytes. Missing or inconsistent provenance still refuses profile
admission. The 86-assertion control retains the original Sand/Oil physical
fixture and actual native effect checks; its Linux result is not browser
qualification.

The shared Art **Traffic…** action now remains visible in Direct JSON and
Collaborate as well as provider modes. Previously it lived inside provider-only
rows, which made native audit/export unreachable in the browser's admitted local
authoring modes. It opens the existing complete redacted traffic window and
export path. The Art wrapper preserves the established nine-fixture 2048 atlas;
only its owner and private-preparation policy change. It does not shrink those
fixtures to the ordinary browser's 512 starting canvas.
The first action-row relocation exceeded the existing 520px window inset by
eight pixels. The unchanged mounted UI control exposed that regression; removing
only extra action-row gaps retained the buttons' theme padding and passed all
307 checks. The failed preliminary layout result is retained separately.
Later actual browser advanced-tool execution completed all 36 positive feature
checks but failed its final F2 return while Traffic owned the focused embedded
viewport. Art now explicitly forwards browser input from its own window and
shown child windows to the existing FeatureNavigation owner, retaining the
ordinary persistent-session exit rules. The original failed browser records
remain failed until a separate fresh-source run qualifies that correction.

Goblin shape gestures reconstructed requested camera coordinates, while ordinary
input uses the last submitted PUBPRES mapping. They now invert that exact
submitted mapping. Before emitting any event, the adapter verifies that both
requested endpoint cells are individually addressable by physical pixels. A
smaller-than-pixel target refuses with a zoom/enlarge explanation. The pointer
and observation overlays use the same submitted mapping.

The headless Goblin fixture also needed the application's real 1920 × 1080
physical window. Godot's default 64px headless surface otherwise compressed the
logical canvas to approximately 0.108 physical pixels per cell, making exact
endpoint picking impossible. The original assertions were retained. Failed
pre-correction logs and the diagnostic mapping were preserved with the mission
evidence; they are not represented as passes.

## Reproduction and maintenance

Use the pinned engine with source-matched native extensions. Ordinary wrappers
remain discoverable in `godot/tests`; each reuses its established application
control and configures `tests/support/web_owner_controls.gd`:

```sh
godot --headless --path godot --script res://tests/test_web_owner_paint.gd
godot --headless --path godot --script res://tests/test_web_owner_generation.gd
godot --headless --path godot --script res://tests/test_web_owner_strata.gd
godot --headless --path godot --script res://tests/test_web_owner_strata_input.gd
godot --headless --path godot --script res://tests/test_web_owner_ambient.gd
godot --headless --path godot --script res://tests/test_web_owner_exploration.gd
godot --headless --path godot --script res://tests/test_web_owner_material_audition.gd
godot --headless --path godot --script res://tests/test_web_owner_art.gd
godot --headless --path godot --script res://tests/test_web_native_identity.gd
```

Goblin must use its dedicated-profile runner. Its wrapper deliberately lives
under `godot/goblin/tests`, outside ordinary test discovery:

```sh
python tools/gip014/run_goblin.py --godot /path/to/pinned/godot \
  --out /new/evidence-directory --case web_owner --timeout-seconds 180
python tools/gip014/run_goblin.py --godot /path/to/pinned/godot \
  --out /another/new/evidence-directory --case adapter --timeout-seconds 180
```

The `web_force_synchronous_owner` and `web_force_inline_jobs` settings are test
controls. Production selects browser ownership from the actual OS feature. Do
not replace native receipt, material-readback or profile-isolation assertions
with scene-load checks.

## Browser evaluation routes and remaining boundaries

The browser initial Workbench, GEN-007 dialog and Architectural Generator
project start at 512. Larger 1024/2048 choices and imported extents remain
available; desktop defaults retain their existing values.

For a generated native map: **New from generator…**, select the
`gen007-deepworks` profile and size, **Generate preview**, wait for the verified
proposal, then **Install into workbench**. Installation uses the same native
receipt and source-fingerprint fence as desktop. For a complete four-plane
scene: **Strata Theatre… → Scenes → Industrial assembly hall → Load selected
example…**, then **Fit loaded scene**. For actors: select **Place model**, set
X/Y, and click **Place at X/Y**; **Play / Pause** advances the ordinary owner.
For an owner-created diagnostic, start Play, open **Engine Lab…**, choose
**Measure while I fly** or an admitted pose trace, and wait for **Download latest
capture**. The download contains the original measurement and its declared Web
source/runtime envelope; benchmark controls remain explicitly experimental.

Browser import/export adapters retain original validated formats for authored
starts, material baselines, Strata scenes, generation profiles, Architecture
documents, batch sessions/results, material audition profiles, experiments and
redacted Art traffic. An asynchronous Art export requires a second explicit
**Download prepared JSONL** click. **Art batches → Traffic…** opens those original
receipts from Direct JSON and offline collaboration without selecting a provider
mode. Source compilation, external reciprocal
executables, native gameplay recording and direct model-service credentials
remain explicitly unavailable in the browser.

Goblin's separate `goblin.html` is an opt-in developer entry with a fresh memory
filesystem, matched source/runtime bootstrap and no durable profile access.
The developer UI labels that boundary and provides transcript/corpus downloads.
Returning to the product reloads `index.html`; it cannot reuse the isolated VM
as a normal persistent session. Actual browser isolation, campaign, downloads,
advanced dialogs and rendering belong to the separately retained browser
qualification records and final handover. This native record does not promote
those operations to browser parity.
