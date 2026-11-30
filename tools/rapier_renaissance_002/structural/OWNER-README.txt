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
* Python3.10 or later, standard library only.
* Godot4.7.stable.official.5b4e0cb0f for your platform.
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

The deliberately negative full_replace_restore_sleep variant may show substantial
support penetration. It exists to test the current wake policy and is not a
recommended integration policy. Reverse and detached rebuild variants are also
research alternatives with separate lifetime/contact implications.

Limits and output
-----------------
Defaults are600 pre-edit steps and240 post-edit steps at1/60 second. Repetition,
step and process-timeout bounds are enforced. Each trial starts a fresh Godot
process. Existing output files are refused; choose a new experiment name.

Keep the output JSON, its sibling *-traces directory and the apparatus ZIP named
in the JSON. The runner records tool/runtime/source identities, actual geometry,
mass/inertia, body samples, stage timings and failures. Every result is written
atomically after its trial. Share the complete directory for interpretation.

The partitioned-solid family intentionally uses noncanonical covers of one fixed
solid; native packing would use one rectangle. The canonical-perforated family
has an exact connected pixel-derived512-shape cover. Compare these purposes
separately. Retained shape handles do not prove retained contact manifolds, and
an install-only timing gain may move work into subsequent physics steps.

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
