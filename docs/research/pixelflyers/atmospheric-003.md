# Atmospheric Renaissance 003 — checkpoint 01

Experimental / Draft / HOLD. Parent e78ee70b03696f8a9e49b1afb11f7ac25b20463a, tree b0cc7f638a6586d1f6d864ebadaba68ed43a2fd0. No recovery of unpublished local source was possible in the available workspace; these are new changes.

## Implemented
- Wind Lab full sample now computes turbulence once rather than twice, retaining the original prevailing-plus-turbulence-plus-primitives summation order and semantic clock. Scalar-only work skips sources with both scalar deltas zero. No approximate spatial cache or quantization.
- Optional manual_aero_control_speed (zero default) makes direct manual torque scale by min(1, density * (relative airspeed / reference speed)^2), with existing structural authority and torque caps. No propulsion, state or force ownership changes. Explicit assistance retains its previous behavior. Existing catalogue remains unchanged.
- Existing flight-model suite extended with old-profile compatibility, density, relative speed, damage, saturation, vacuum and wind-sample consistency checks. No old checks removed.
- The avoided duplicate turbulence calculation is a source-level reduction, not a measured throughput gain.

## Resource intake
2026-12-05T15:29:24Z: overlay 32 GiB total, 30 GiB available; /dev/shm 3 GiB free; 2,097,005 free inodes; visible RAM 5.8 GiB, cgroup limit 4 GiB; 5 visible CPUs, cgroup quota 4 CPUs; no swap. Git, GCC and Clang found; Godot absent from PATH and no project checkout, worktree or retained Godot distributions found in bounded searches of /mnt/data, /tmp, /home/oai and /opt. Direct git ls-remote failed DNS resolution. Authenticated GitHub API comparison confirmed identical branch. No other mission files deleted.

## Gates
All new Godot/native, actual application, graphics, performance and packaging gates NOT_RUN at checkpoint. Predecessor campaign 46811760618 remains historical only. No new evaluator, no owner acceptance. No changes to native World, Rapier, material IDs, cell size, rectangle limits or production defaults. No physical rotor-wash or 3-D model claim. Remaining scope includes expedition gallery, actual-engine qualification, source-matched packaging, matched performance, structural cohort rebuild investigation.

## Checkpoint 02 — six authored expedition candidates
- Alpine Soaring — alpine_soaring
- Canyon Descent — canyon_descent
- Thermal Archipelago — thermal_archipelago
- Storm Corridor — storm_corridor
- Industrial Airlift — industrial_airlift
- Mountain Wave — mountain_wave
Each retains sparse bounded native terrain and existing World loader. New weather presets use the shared clock. Mountain-wave primitive is an approximate compact alternating vertical field, not a terrain-derived stratified wave. New sailplane starts in Alpine/Mountain Wave opt into manual dynamic pressure authority; old launches unchanged. Lab parameter and field selectors, direct Windows launcher source and gallery recipe/wave-oracle tests extended. No actual graphical, route traversal or cargo-operation result claimed; authored routes unqualified. Original eleven environment identities, eight canvases and ten aircraft retained. No native runtime changes.

## Checkpoint 03 — source-bound hosted qualification apparatus
- Added an isolated same-engine baseline/candidate Wind Lab comparison: 8192 exactly matched full and velocity-only query inputs, exact output comparison, alternating ABBA/BAAB timed blocks, batch-mean p50/p95/p99/max and query rates, source and engine hashes. Pure query timing only; no claim about mixed coupled workload recovery.
- Added six additional actual launch/60-step/render/retire gallery witnesses on extracted Windows, with source/native/capture hashes and exact route population. Original eight-capture and 29-case gates retained. Six new graphical witnesses are not long traversal, loaded operation or landing qualification.
- Existing workflow now admits the Renaissance branch; original pinned build, extracted qualification, native suites and publication exclusion remain. New gates are branch-specific. No new runtime files committed; build remains exact-source and artifact-only.
- 15:38:12Z resource check: 30 GiB workspace free, 3 GiB shared memory free, 2,097,005 free inodes, cgroup memory current 503,566,336 bytes of 4 GiB; 4-core quota. GCC 14.2.0, Clang 17.0.0, Git 2.47.3; no local Godot or Rapier found. Historical run artifact metadata confirms all four predecessor artifacts listed and unexpired; no bytes independently recovered or verified here.
