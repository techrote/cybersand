# Adversarial fixture authoring contract

Research fixtures only. Production adapters remain unchanged.

Each lane (`destruction.gd`, `machinery.gd`, `flight_water.gd`) extends `RefCounted`.
It exposes static `cases() -> Array[Dictionary]` and instance functions
`configure(lab, config: Dictionary)`, `before_step(lab, tick: int)`,
`after_step(lab, tick: int)`, and `finish(lab)`. All are synchronous and main-thread
owned. One fresh module instance is used per case/process.

An additive diagnostic may expose synchronous `drain_after_step(lab, tick) ->
bool`. Only a case declaring `allow_frame_drains: true` may request it. A true
result makes the harness await one process frame after the sample, record its
time/opportunities and require unchanged physical state. It does not authorize
another integration or change ordinary cases.

Case rows contain `id`, `lane`, `steps`, `warmup` (default 0), `description`,
`expected` (`pass` or `fail`), `tags`, optional `control_for` and `minimum_steps`.
Declare a minimum duration that makes the oracles non-vacuous. Expected failure
controls must additionally name `expected_failure_codes`; an unrelated failure
does not establish control sensitivity. Identifiers are unique plain strings.

The root harness supplies these methods:

* `add_body(id: String, spec: Dictionary) -> bool`
* `remove_body(id: String) -> bool`
* `add_joint(id: String, spec: Dictionary) -> bool`, `remove_joint(id) -> bool`
* `state(id: String) -> Dictionary`, `body_ids() -> Array`
* `check(condition: bool, code: String, details: Dictionary = {})`
* `metric(name: String, value: Variant)`
* `apply_impulse(id, impulse: Vector2, torque: float = 0.0)`
* `apply_force(id, force: Vector2, position: Vector2 = Vector2.ZERO)`
* `set_velocity(id, velocity: Vector2, angular: float = 0.0)`
* `set_sleeping(id, sleeping: bool)`, `set_mass(id, mass: float)`
* `set_inertia(id, inertia: float)`, `set_mode(id, mode: String)`
* `set_center_of_mass(id, center: Vector2)`
* `replace_shapes(id, shapes: Array)`
* `reconstruct_projection()` copies poses, velocities, specifications and joints
  into a fresh world; it does not serialize opaque solver caches.
* `reset_world()` tears down all bodies/joints and creates a fresh World2D while
  retaining receipt metrics/checks. It does not rerun fixture configuration.

Body specifications: `position: Vector2`, `angle: float`, `velocity: Vector2`,
`angular_velocity: float`, `mass: float` (default 1), `inertia: float` (optional),
`center_of_mass: Vector2` (optional explicit local center),
`mode: String` (`dynamic` default or `static`), `gravity_scale: float` (default 1),
`friction: float` (default 0.78), `bounce: float` (default 0), `ccd: bool` (default
true), `can_sleep: bool` (default true), `sleeping: bool` (default false),
`collision_layer: int`, `collision_mask: int` (defaults 1), and `shapes: Array`.
Each shape is `{kind: 'box', size: Vector2}` or `{kind: 'circle', radius: float}`
with optional local `position: Vector2` and `angle: float`.

Joint specs: `{kind: 'pin', a: body_id, b: body_id, anchor: Vector2}`;
`{kind: 'spring', a, b, anchor_a: Vector2, anchor_b: Vector2, rest_length: float,
stiffness: float, damping: float}`; or `{kind: 'groove', a, b,
groove_a: Vector2, groove_b: Vector2, anchor_b: Vector2}`. Anchors are world-space.
Optional `disable_collision: bool` defaults true.

State is read from the actual physics server and contains `position`, `angle`,
`velocity`, `angular_velocity`, `sleeping`, `mass`, `mode`, `contacts`, `inertia`,
`center_of_mass`, `shape_count`, `ccd_mode`, `inverse_mass` and `inverse_inertia`.
The inverse values can be null when a direct body state is unavailable.
Absent body returns `{}`. `lab.config` includes the full case metadata plus
requested `bodies`, `seed`, `capacity`, `steps`, and `adapter`.
`lab.step_index` is the completed step number. Before-step tick starts at zero;
after-step receives the same tick, after exactly one completed integration.
`lab.dt` is 1/60, explicit gravity is 156 pixels/second squared.
Deliberate no-step controls are an explicit exception: completed requested turns
continue while `semantic_step` records false. A turn count, callback count or
stale contact count must never stand in for completed physical integrations.

The principal runner owns per-step samples, checksums, quantiles, resource counts,
memory observations, process deadlines, receipts, and the matrix. Lane files own
physical oracles, deliberate paired controls, and source-grounded explanations.
Capacity refusal is a neutral laboratory admission policy; never call it
ObjectShard production acceptance. All fixed oracle bounds are registered before
runtime execution; retain failures rather than relaxing them.

Memory diagnostics may declare `streaming_observer: true` and bounded sample or
successful-check retention. Complete streams, every failed check, per-code
counts and retention accounting remain mandatory. Empty retained successes or a
zero-count dummy key cannot replace registered oracle coverage.

Case ID, module, minimum duration/population, warmup, expected outcome, control
signature and required oracle coverage are registered metadata. Requests cannot
select one receipt case and another fixture branch through `id`. Add essential
physical check codes/counts to the oracle contract for new cases. Population-only
measurements must state their limited physical-witness scope.
