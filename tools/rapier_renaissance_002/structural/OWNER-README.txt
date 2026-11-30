CYBERSAND RAPIER-RENAISSANCE-002 — STRUCTURAL RESEARCH INSTRUMENT
Draft/HOLD. Experimental apparatus, not a production-qualified evaluator.

Purpose
-------
Compare equivalent collision covers, local geometry mutation, support stability,
sleeping, centre-of-mass velocity continuity and installation/deferred-step cost.
The unmodified public ObjectShard bridge is frozen inside this package. No Git,
C++ compiler or CyberSand native extension is required for the physics runner.
Native material authority and the live M4 coordinator are not instantiated.

Prerequisites
-------------
* Python 3.10 or later, standard library only.
* Godot 4.7.stable.official.5b4e0cb0f for your platform.
* Your existing accepted repaired Godot Rapier v0.35.2 library. Do not replace the
  library in an installed CyberSand application. The runner uses a fresh temporary
  research project and verifies the supplied library hash.
* Windows x86-64 accepted DLL SHA-256:
  b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7
* Linux x86-64 accepted SO SHA-256:
  566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a

Windows PowerShell example (replace only the two installed paths)
---------------------------------------------------------------
py -3 .\run_physics.py --godot 'C:\Godot\Godot_v4.7-stable_win64.exe' --rapier-library 'C:\CyberSand\godot\addons\godot-rapier2d\bin\libgodot_rapier.windows.x86_64-pc-windows-msvc.dll' --output '.\results\rest-control.json' --counts 1 64 512 --variants unchanged_control full_replace_wake exact_diff_wake --repetitions 3

Natural high-complexity source-style cover:
py -3 .\run_physics.py --godot 'C:\Godot\Godot_v4.7-stable_win64.exe' --rapier-library 'C:\CyberSand\godot\addons\godot-rapier2d\bin\libgodot_rapier.windows.x86_64-pc-windows-msvc.dll' --output '.\results\natural512.json' --family canonical_perforated --counts 512 --variants full_replace_wake exact_diff_wake staged_full_replace_wake --repetitions 3

For a translating/spinning control add:
--motion free_spin --settle-steps 120 --after-steps 120

For a pinned body with a real static anchor add:
--motion pinned
The trace measures the actual world anchor error after each step. A nominal
joint type alone does not establish a working backend constraint.

For a sliding, unchanged-cover comparison add:
--motion slide --variants unchanged_control
Every body receives the same horizontal COM velocity after settling.

For repeated top-edge erosion of the canonical plate add:
--family canonical_perforated --counts 512 --sequence-edits 32 --between-edit-steps 12 --neighbor-bodies 2
This generates a separate repeated-erosion schema. Two additional source-bridge
bodies load the subject while its local geometry changes. Keep all intermediate
readbacks and the final settling tail; edits within one process are correlated.

Mass-only Cargo control (same 512-shape collision cover, 32 noncolliding mass cells):
--family cargo_shift --counts 512 --variants unchanged_control full_replace_wake exact_diff_filter_hook exact_diff_refresh_transforms
In this family the unmodified bridge retains every shape; its full_replace_wake
label identifies the ordinary control implementation, not an actual shape clear.
Native Registry compatibility is checked in a separate retained source experiment.
The fixture prescribes the mass distribution and does not run live Cargo transport.

Minimal fixed-inertia Cargo control (four rectangles and two Cargo cells):
--family cargo_frame --counts 4 --after-steps 600 --variants unchanged_control full_replace_wake exact_diff_filter_hook exact_diff_refresh_transforms
The 32x16 hollow frame has mass 94 and the same inertia in both states. Only the
mass centre changes. Add --cargo-reverse to exchange the two prescribed states.
This reduction has its own native admitted-state oracle; retain negative results
as well as any support error rather than assuming the high-shape result repeats.

Further causal controls:
* detached_full_replace_repin explicitly recreates the known fixture pin and is
  available only with --motion pinned. It is not generic joint-graph restoration.
* exact_diff_refresh_transforms reissues unchanged local shape transforms after
  mass/COM publication. Its added API work is included in mutation timing.
* exact_diff_filter_hook adds an exception to a distant shapeless sentinel, which
  enables an accepted-wrapper filter hook and prevents contact recycling for the
  subject. No floor/load contact is excluded. All current arms create the same
  sentinel. This is a diagnostic mechanism control, not a production policy.

Retained hosted controls found constraint loss after detached replacement and
support gaps after COM changes with reused contacts. These quality findings are
why timing gains alone do not qualify any experimental arm. Final boundary rays
compare actual backend collision placement with the recorded body/local geometry.

Accepted-main terrain-only probe (same two installed paths):
py -3 .\run_terrain.py --godot 'C:\Godot\Godot_v4.7-stable_win64.exe' --rapier-library 'C:\CyberSand\godot\addons\godot-rapier2d\bin\libgodot_rapier.windows.x86_64-pc-windows-msvc.dll' --output '.\results\terrain.json' --counts 64 512 1024 --repetitions 3
This runs the exact accepted-main chunk publication path in a minimal project.
It supplies a clearly identified constants-only stand-in for the reference
CellWorld class; no native cellular World is instantiated. The existing 4,000 us
Workbench budget is cooperative: it is checked after an indivisible chunk update.

The deliberately negative full_replace_restore_sleep variant may show substantial
support penetration. It exists to test the current wake policy and is not a
recommended integration policy. Reverse and detached rebuild variants are also
research alternatives with separate lifetime/contact implications.

Limits and output
-----------------
Defaults are 600 pre-edit steps and 240 post-edit steps at 1/60 second. Repetition,
step and process-timeout bounds are enforced. Each trial starts a fresh Godot
process. Existing output files are refused; choose a new experiment name.

Keep the output JSON, its sibling *-traces directory and the apparatus ZIP named
in the JSON. The runner records tool/runtime/source identities, actual geometry,
mass/inertia, body samples, stage timings and failures. Every result is written
atomically after its trial. Share the complete directory for interpretation.

The partitioned-solid family intentionally uses noncanonical covers of one fixed
solid; native packing would use one rectangle. The canonical-perforated family
has an exact connected pixel-derived 512-shape cover. Compare these purposes
separately. Retained shape handles do not prove retained contact manifolds, and
an install-only timing gain may move work into subsequent physics steps.

Owner observation and replay
----------------------------
Open trace_viewer.html in a browser and choose one or two individual JSON.gz
trace files from a physics runner's *-traces folder. Gzip replay needs browser
DecompressionStream support; uncompressed trace JSON can also be opened.
The viewer shows recorded body samples on common axes. It does not generate
new physics states, animate unrecorded load-body motion, or measure input latency.

Start with unchanged versus original replacement, then compare experimental
arms with the same fixture and motion. Inspect support, angular disturbance,
constraint endpoint error and the first eight steps after the edit. Single-step
the replay when the visual impression and numerical diagnostics disagree.
Use Save observation JSON to retain your ratings, notes, trace hash and fixture
identity. Variant-name hiding is a presentation aid, not a blinded-study claim.
Live Workbench manipulation and whole-application quality need their separate
owner evaluation procedure; a convincing isolated replay is not qualification.

Later backend candidates
------------------------
The accepted artifact remains the default. An explicit
--experimental-runtime-manifest candidate.json can identify a future candidate
without editing accepted provenance. Required JSON fields are:
classification="experimental_runtime", artifact, sha256, build_commit,
source_ref, backend_api="RapierPhysicsServer2D".
The frozen bridge interface and Godot version still apply. Such runs are labeled
experimental; this option has no effect on an installed CyberSand application.

These are hosted-research-derived fixtures. No owner-hardware capacity or
mechanical-quality acceptance threshold has been declared in advance.
