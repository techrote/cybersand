# Flight diagnostics: initial input, changing mass and CCD target scope

**Disposition: research / Draft-HOLD.** These additive probes reduce failures in
the frozen [flight/water corpus](flight_water.md). They do not modify that corpus,
production physics, vehicle features, the selected owner architecture or any
production gate. Their direct-server results identify backend behavior; they do
not certify an owned-session adapter.

The pinned Linux runtime loses the first input when both inertia and center of
mass are authored before body attachment. Once a body has stepped, changing those
properties can leave the next immediate input using their old effective values.
The static-wall disabled-CCD control is insensitive for this exact Rapier version
because fast dynamic bodies automatically sweep fixed colliders. New kinematic
and dynamic controls expose the actual flag-dependent behavior. These findings
are supported by independent server-RID and scene-node probes, an addon-only
minimal reproduction, and the pinned source paths below.

## Files and execution

- [flight_diagnostics.gd](flight_diagnostics.gd) contains 118 deterministic probes
  over raw RIDs and `RigidBody2D` nodes, recording API order and server states.
- [flight_diagnostics.py](flight_diagnostics.py) runs an existing project without
  copying it, verifies the target commit's Linux or Windows LFS runtimes, binds
  engine and source hashes, and independently recomputes motion assertions.
- [flight_diagnostics_test.py](flight_diagnostics_test.py) tests the evidence
  reader against missing, contradictory, non-finite and falsely green evidence.
- [flight_diagnostics_minimal.gd](flight_diagnostics_minimal.gd) and
  [flight_diagnostics_minimal.project.godot](flight_diagnostics_minimal.project.godot)
  form the upstream-style reproduction. The small project requires only the
  pinned Rapier addon; no CyberSand native extension, autoload or adapter is used.
- [Source bindings](flight_diagnostics_sources.json) identify the exact addon
  files, published crate bytes and the scoped comparison of synthesis revisions.
- [Prospective admission predicates](flight_diagnostics_admission.json) state
  observable workload requirements for synthesis to apply at its declared API
  boundary. They do not select an implementation or introduce production gates.

Run the reader regressions and a diagnostic campaign from the repository root:

```sh
python3 -B godot/qualification/rapier_adversarial/flight_diagnostics_test.py
python3 -B godot/qualification/rapier_adversarial/flight_diagnostics.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --project-root /absolute/path/to/candidate-checkout \
  --output /absolute/path/to/new-evidence-directory --repeat 2
```

The output directory must be new. A complete campaign preserves known failures
and exits **1**; an invalid receipt, wrong runtime or apparatus error exits **2**.
Do not mask these exits. `--family initial|mutation|timing|ccd` narrows the run;
`--probes` accepts comma-separated exact IDs. The default timeout is 60 seconds
per engine process. The complete corpus uses 534 manual physics steps and no
simulation-frame waits.

Hosted Windows can use the existing `prepare_godot()` helper's official
`Godot_v4.7-stable_win64_console.exe` path. The driver separately binds the console
launcher and its adjacent engine `.exe`, and compares the in-engine receipt hash
with the latter. It verifies and uses the candidate's tracked
`godot/.godot/extension_list.cfg` and `global_script_class_cache.cfg`; these are
the portable extension/class bootstrap at both inspected synthesis revisions.
CRLF is normalized only for the bootstrap's source comparison, while its actual
byte hash is also retained. No editor import, project copy or bootstrap rewrite
is performed. The probe executes the source snapshot copied into its evidence
directory. Windows execution itself remains to be qualified by hosted CI.

For a minimal reproduction, save the small project file as `project.godot` and
install the single 2D Rapier addon under `addons/godot-rapier2d/`. Import the
project with the pinned Godot editor once so its GDExtension is registered. Then:

```sh
/absolute/path/to/Godot4.7 --headless --path /absolute/path/to/minimal-project \
  --script /absolute/path/to/flight_diagnostics_minimal.gd -- \
  --case=initial --receipt=/absolute/path/to/initial.json
```

`--case=initial` submits an impulse immediately after attachment and fails on the
tested runtime. Adding `--force` uses an off-center force instead and also fails.
Adding `--warmup` explicitly performs one empty manual step first; it passes.
`--case=mutation` first establishes a body with one explicit step, changes mass,
inertia and COM, and applies an immediate impulse; it fails. `--pending-pulse`
performs a visibly recorded diagnostic intervention discussed below. For CCD,
`--case=ccd` uses a stationary kinematic barrier and disabled projectile CCD;
adding `--ccd` enables the projectile flag. `--target=static|kinematic|dynamic`
changes only the barrier type. `--target-ccd` enables the barrier's flag too.

## Evidence boundary

The retained follow-up campaign used synthesis commit
`2266f547aa4e299e34c94ff17c723428b4b3c691`, Godot
`4.7.stable.official.5b4e0cb0f`, and Linux Rapier library SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The engine executable SHA-256 is
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
Both library and native-extension bytes matched the candidate commit's LFS
pointers. Materialized LFS files appeared as working-tree modifications in this
checkout; their exact pointer/hash equality is retained in `campaign.json`.

Two runs of the 118-probe campaign each produced **54 passing treatments,
54 failing treatments, 10 detected hostile controls and zero invalid controls**.
Both processes exited 1, with no runtime errors or independent-reader errors.
Their complete probe records had identical SHA-256
`68e729814127fe922f031b3222e181596924b60268809cd7a673709595bd256f`.
This is same-build reproducibility evidence, not a promise about other platforms.
The final campaign also verifies actual body type, shape dimensions and delivered
CCD mode, and retains registered solver settings.

The completed receipts are under the mission's `evidence/flight-followup/`
retention bundle. `candidate2266-final-identity-rerun/` is the final complete campaign;
earlier `first-six`, `all-first` and `candidate2266-direct-repeat` results are
preserved with their original source snapshots/readers. Do not silently substitute
the latest source for an earlier receipt's bound source hash. The separate
`minimal-independent/` set contains eleven fresh engine processes using an
addon-only project. These are cloud Linux diagnostics; no hosted Windows or
owner-machine physical acceptance is claimed here.

## Initial input: authored properties prevent immediate recomputation

The isolated body has mass 2, authored inertia 200 and COM `(0,0)`. A known
impulse `(0,2)` at world-axis offset `(3,0)` must produce `delta_v_y = 1` and
`delta_omega = 0.03`. A force `(0,120)` over `1/60` has the same expected response.
Gravity, damping, sleep and collisions with other bodies are absent.

| Setup or explicit intervention | Observed response | Result |
|---|---|---|
| Custom inertia and COM before attachment, first input | `delta_v_y = 0`, `delta_omega = 0` | FAIL |
| Same body, one empty manual step before input | `1`, approximately `0.03` | PASS |
| Either inertia or COM remains automatic | Correct response for the independently calculated properties | PASS |
| Readback only, query flush only, or zero impulse only | Both responses remain zero | FAIL |
| Custom properties assigned after initial automatic attachment | `1`, approximately `0.03` | PASS |
| Explicit pending-inertia diagnostic transition before input | `1`, approximately `0.03` | PASS |

Raw-RID and scene-node construction agree. The addon-only reproduction excludes
the shared laboratory context, the CyberSand native extension and synthesis
adapters as necessary causes. The first raw-body probe runs before any other
manual step in its process; later fresh bodies reproduce the same loss. This is
body initialization behavior, not evidence that a global timestep starts at zero.

The pinned addon provides the causal path. `mass_properties_changed()` queues an
update when either inertia or COM is automatic. With both authored, it instead
calls `apply_mass_properties(false)`. The wrapper's
`body_set_mass_properties()` updates additional mass properties but calls Rapier's
immediate recomputation only when `force_update` is true. Force and impulse entry
points call `force_mass_update()`, which runs only if the pending-update flag is
set. The underlying Rapier setter explicitly defers effective-property updates
until the next physics step or an explicit recomputation.
See the pinned [addon body methods](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs),
[wrapper](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/body.rs),
[server entry points](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs)
and the [published Rapier body source](https://docs.rs/crate/rapier2d/0.35.1/source/src/dynamics/rigid_body.rs).

The named `pending_inertia_pulse` intervention sets inertia to zero, restores the
authored inertia and submits a zero central impulse. It tests the source's
pending-update branch without advancing time. It is never part of ordinary body
creation or hidden inside readback. The private flag itself is inferred from the
pinned source; these probes do not instrument Rust memory. This intervention is
causal evidence, not a recommendation to add a production workaround.

## Property mutation: getters can disagree with effective physics

After one explicit initializing step, the combined mutation sets mass 10,
inertia 1000 and COM `(2,0)`. The same offset impulse now requires
`delta_v_y = 0.2`, `delta_omega = 0.002`. The measured immediate response remains
`1` and approximately `0.03`, exactly the old properties' response. A subsequent
step does not retroactively correct that already-applied impulse.

| Mutation after initialization | Required response | Observed response |
|---|---|---|
| Mass only, 2 to 10 | `delta_v_y = 0.2` | `1` |
| Inertia only, 200 to 1000 | `delta_omega = 0.006` | approximately `0.03` |
| COM only, `(0,0)` to `(2,0)` | `delta_omega = 0.01` | approximately `0.03` |
| All three, either setter order | `0.2`, `0.002` | `1`, approximately `0.03` |
| All three, then an explicit empty step or pending transition | `0.2`, `0.002` | Correct |

Reading state, flushing queries or applying only a zero impulse does not change
the stale response. Leaving either relevant property automatic does. The
separate mutations isolate mass, inertia and COM rather than attributing the
whole error to one denominator.

The addon reports the newly requested mass and inverse mass before the solver
uses them. For an authored-inertia body, reported inverse inertia can remain zero
even after an empty step establishes a correct physical torque response. The
pinned [direct-state getters](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_direct_body_state_impl.rs)
read the addon's cached inverse properties. Therefore matching setter/getter
values alone cannot certify an immediate physical transition. Receipts keep those
values, but the acceptance oracle uses actual linear and angular velocity.

## CCD: target type and both flags are part of the workload

The verified `rapier2d-0.35.1.crate` SHA-256 is
`74bfd393193e08a812ba0c83c7c844dff29979fd30f96de2854cdea507350065`,
matching the repository build lock. Its source says that all fast dynamic bodies
sweep **fixed** colliders. Enabling a body's CCD flag upgrades the target set to
kinematic and dynamic bodies, with an explicit exclusion for another dynamic
body whose CCD flag is also enabled. See
[CCD activation](https://docs.rs/crate/rapier2d/0.35.1/source/src/dynamics/ccd/ccd_solver.rs)
and [target selection](https://docs.rs/crate/rapier2d/0.35.1/source/src/dynamics/ccd/sweeps.rs).
The published archive declares a dirty VCS source tree; the retained archive hash
and per-file hashes are the byte authority, rather than its Git commit alone.

The addon maps either enabled Godot CCD enum to a Boolean and returns
`CAST_RAY` for that Boolean. Thus requesting `CAST_SHAPE` and reading mode 1 is
the implemented representation, not proof that the request was lost. Every new
CCD probe checks actual enabled/disabled state, actual body type and actual shape
dimensions. No CCD or solver parameter is changed to make these controls pass.

All launches start at x=16, aim at x=128 and use velocity 12000 with `dt=1/60`:
200 units of nominal travel per step. The original geometry has radius 1 and
wall width 1. The already-registered tiny geometry has radius 0.125 and width
0.25. The allowed observed penetration remains **0.25** for both.

| Geometry and target | Projectile / target CCD | Observed outcome |
|---|---|---|
| Original, static target | Disabled or enabled / disabled | Identical motion; maximum penetration 1.523056; stops with contact; no full traversal |
| Tiny, static target | Disabled or enabled / disabled | Both pass, maximum penetration 0 |
| Tiny, kinematic target | Disabled / disabled | Full traversal, no contacts, final velocity 12000 |
| Tiny, kinematic target | Enabled / disabled | Stops with contact, no traversal, penetration 0 |
| Tiny, dynamic target | Disabled / disabled | Full traversal, no contacts, final velocity 12000 |
| Tiny, dynamic target | Enabled / disabled | Stops with contact; final velocity about 0.01172, penetration 0 |
| Tiny, dynamic target | Enabled / enabled | Full traversal, no contacts, final velocity 12000 |
| Original, kinematic or dynamic target | Enabled / disabled | Full traversal is observed before eventual arrest; maximum penetration about 3.0211 |

Dynamic targets have mass 1,000,000 and no commanded motion; their actual movement
is retained and the traversal oracle uses their sampled position. Kinematic
targets are stationary. A projectile's full traversal requires its trailing
edge to pass the barrier's far face; it is distinct from the tighter penetration
assertion. A later contact or near-zero velocity cannot erase an earlier
traversal. These are post-step samples, not a bound on unobserved substep motion.

The new `ccd_{raw|node}_{kinematic|dynamic}_disabled_control` cases require all
four failures: penetration, full traversal, missing contact and failure to
arrest velocity. Their matched enabled tiny treatments pass. The original frozen
`thin_wall_no_ccd_control` remains **CONTROL_INVALID**; its static geometry cannot
test the flag-dependent target upgrade. The both-enabled dynamic case is retained
as a failing treatment, not excused as a successful control. The larger geometry's
enabled failures also remain failures. This prevents a small passing specimen
from being promoted into a general CCD guarantee.

The registered defaults in the tested runtime include length unit 100,
`max_ccd_substeps=2`, normalized allowed linear error approximately 0.005,
prediction distance approximately 0.02 and four solver iterations. The precise
receipt values, including the contact-report allowance, are retained. This
diagnostic does not change them or claim a complete causal account of the larger
geometry's penetration/late-arrest behavior.

## Force interval and candidate boundary

One additional source-backed distinction concerns manual step size. The addon's
`apply_force()` converts the force to an impulse using
`RapierSpace::get_last_step()`, whose implementation reads the configured physics
FPS; it does not read the argument of the next `space_step()` call. See the pinned
[space implementation](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space.rs).
At configured 60 Hz, a warm body receives `delta_v_y=1` from force 120 and mass 2
even when the manual step is `1/30` or `1/120`, whose respective force-time oracles
require 2 and 0.5. These two probes remain FAIL. The original corpus and current
bridge use `1/60`; these alternate-delta results do not claim a failure of that
fixed-step contract.

Read-only comparison of synthesis commits `2266f547...` and `98e8bd06...` found
byte-identical owner-session and bridge sources, project physics settings,
Rapier descriptor, selected Linux/Windows LFS pointers, dependency lock and runtime
provenance in the scoped files. The newer head changes the evaluation workshop
and related evidence/docs. These direct diagnostics therefore retain the same
source interpretation; no exact-head runtime execution of `98e8bd06...` is
claimed by this comparison.

The current owner command parser offers impulse, velocity and sleep operations;
it does not define a mass/COM mutation or force command. Its bridge enables CCD
for member bodies and its owner applies queued impulses before the bridge's
manual step. Those are source observations, not a proposal to alter the API.
Synthesis must identify the declared acceptance boundary for any additional
operation before this laboratory can score that operation through the candidate.
An unsupported or unadapted workload is **NOT_MEASURED**, never PASS.

The prospective predicates require first-input response, new-property response
at the admitted transition boundary, a declared force time basis, consistent
published properties, explicit CCD target coverage, sensitive controls and
recoverable receipts. They preserve physical failures as FAIL. Performance
classification remains with the existing laboratory policy; it cannot downgrade
a physical violation into a merely degraded result.
