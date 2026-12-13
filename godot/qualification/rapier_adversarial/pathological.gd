extends RefCounted

var cfg: Dictionary
var initial: Dictionary = {}
var rebuilt := 0
var world_motion_witnesses := 0
var before_reconstruction: Dictionary = {}

static func cases() -> Array[Dictionary]:
	return [
		{"id": "empty_world", "lane": "pathological", "steps": 240, "minimum_steps": 60, "minimum_bodies": 0, "description": "Zero-body manual-step and teardown overhead", "expected": "pass", "tags": ["empty", "lifetime"]},
		{"id": "freefall", "lane": "pathological", "steps": 120, "minimum_steps": 60, "minimum_bodies": 1, "description": "Analytic freefall witness that rejects no-op physics", "expected": "pass", "tags": ["oracle", "scale"]},
		{"id": "control_no_step", "lane": "pathological", "steps": 120, "minimum_steps": 60, "minimum_bodies": 1, "fault": "skip_step", "description": "Deliberately skip integration; analytic fall must reject", "expected": "fail", "control_for": "freefall", "expected_failure_codes": ["freefall_displacement", "freefall_velocity"], "tags": ["hostile_control"]},
		{"id": "shape_population", "lane": "pathological", "steps": 360, "minimum_steps": 120, "warmup": 30, "minimum_bodies": 1, "description": "Body/collider/static/sleep ratio and size matrix", "expected": "pass", "tags": ["matrix", "colliders", "sleep"]},
		{"id": "contact_crush", "lane": "pathological", "steps": 600, "minimum_steps": 300, "warmup": 30, "minimum_bodies": 2, "description": "Dense falling grid with static boundaries and deliberate overlaps", "expected": "pass", "tags": ["contacts", "mass_ratio", "stress"]},
		{"id": "world_replacement", "lane": "pathological", "steps": 600, "minimum_steps": 180, "minimum_bodies": 1, "description": "Repeated complete World2D retirement and reconstruction", "expected": "pass", "tags": ["lifecycle", "replacement"]},
		{"id": "projection_reconstruction", "lane": "pathological", "steps": 240, "minimum_steps": 180, "minimum_bodies": 1, "description": "Copy physical projection into fresh world; no solver-cache equivalence claim", "expected": "pass", "tags": ["reconstruction"]},
		{"id": "long_soak", "lane": "pathological", "steps": 36000, "minimum_steps": 3600, "minimum_bodies": 1, "warmup": 120, "description": "Ten simulated minutes of repeated world replacement and mixed shape population", "expected": "pass", "tags": ["soak", "lifecycle"]},
		{"id": "owned_command_lifecycle", "lane": "pathological", "steps": 180, "minimum_steps": 120, "minimum_bodies": 1, "adapters": ["owned"], "description": "Real synthesis command admission, detached observations and generation replacement", "expected": "pass", "tags": ["candidate", "commands", "lifecycle"]}
	]

func configure(lab, config: Dictionary) -> void:
	cfg = config
	_populate(lab)
	lab.metric("requested_matrix", {"bodies": cfg.bodies, "colliders_per_body": cfg.get("colliders", 1), "static_ratio": cfg.get("static_ratio", 0), "sleep_ratio": cfg.get("sleep_ratio", 0), "shape_scale": cfg.get("shape_scale", 1), "mass_ratio": cfg.get("mass_ratio", 1), "velocity": cfg.get("velocity", 0)})

func _populate(lab) -> void:
	initial.clear()
	if cfg.id == "empty_world":
		return
	var n := int(cfg.bodies)
	var shape_scale := float(cfg.get("shape_scale", 1.0))
	var colliders := int(cfg.get("colliders", 1))
	var crush: bool = cfg.id == "contact_crush"
	var columns := maxi(1, ceili(sqrt(float(n))))
	if crush:
		lab.check(lab.add_body("floor", {"mode": "static", "position": Vector2(0, 400), "shapes": [{"kind": "box", "size": Vector2(maxf(256, columns * 12), 8)}]}), "floor_created")
	for i: int in range(n):
		var id := "p%04d" % i
		var position := Vector2((i % columns) * 32.0, floori(float(i) / columns) * -32.0)
		if crush:
			position = Vector2((i % columns - columns / 2.0) * 7.5, 384 - floori(float(i) / columns) * 7.5)
		var shapes: Array = []
		for j: int in range(colliders):
			shapes.append({"kind": "box", "size": Vector2(8, 8) * shape_scale, "position": Vector2(j * 9.0 * shape_scale, 0)})
		var static_body: bool = float(i) < n * float(cfg.get("static_ratio", 0.0))
		var sleeping: bool = not static_body and float(i) >= n * (1.0 - float(cfg.get("sleep_ratio", 0.0)))
		var no_gravity: bool = cfg.id in ["shape_population", "owned_command_lifecycle"] or sleeping
		var spec := {"position": position, "shapes": shapes, "mode": "static" if static_body else "dynamic", "sleeping": sleeping, "can_sleep": true, "gravity_scale": 0.0 if no_gravity else 1.0, "mass": float(cfg.get("mass_ratio", 1.0)) if i % 2 == 0 else 1.0, "velocity": Vector2(float(cfg.get("velocity", 0.0)), 0), "ccd": bool(cfg.get("ccd", true))}
		lab.check(lab.add_body(id, spec), "matrix_body_created", {"id": id})
		initial[id] = position

func before_step(lab, tick: int) -> void:
	if cfg.id in ["world_replacement", "long_soak"] and tick > 0 and tick % 60 == 0:
		var old_generation: int = lab.generation
		lab.reset_world()
		lab.check(lab.body_ids().is_empty(), "replacement_empty")
		lab.check(lab.generation == old_generation + 1, "replacement_generation")
		_populate(lab)
		rebuilt += 1
	if cfg.id == "projection_reconstruction" and tick == 120:
		for id: String in lab.body_ids():
			before_reconstruction[id] = lab.state(id)
		lab.reconstruct_projection()
		for id: String in before_reconstruction:
			var prior: Dictionary = before_reconstruction[id]
			var now: Dictionary = lab.state(id)
			lab.check(not now.is_empty() and Vector2(now.position).distance_to(prior.position) < 0.0001 and Vector2(now.velocity).distance_to(prior.velocity) < 0.0001, "projection_reconstruction_values", {"id": id})
		rebuilt += 1
	if cfg.id == "owned_command_lifecycle":
		lab.check(lab.prepare_adapter(), "owned_fixture_prepared")
		if tick == 0 or tick == 61:
			var admission: Dictionary = lab.submit_owned([{"kind": "velocity", "body_id": 1, "linear": Vector2(60, 0), "angular": 0.0}])
			lab.check(bool(admission.get("accepted", false)), "owned_command_admitted", admission)
		if tick == 60:
			var old: Dictionary = lab.owned_observation()
			var old_generation: int = int(old.get("generation", 0))
			lab.reset_world()
			_populate(lab)
			lab.check(lab.prepare_adapter(), "owned_replacement_prepared")
			var current: Dictionary = lab.owned_observation()
			lab.check(int(current.get("generation", 0)) > old_generation, "owned_generation_fenced")
			rebuilt += 1

func after_step(lab, tick: int) -> void:
	if cfg.id in ["world_replacement", "long_soak"] and tick % 60 == 59:
		# Each replacement must resume real integration. A global counter alone
		# cannot prove that a newly reconstructed generation actually advanced.
		var s: Dictionary = lab.state("p0000")
		var elapsed: float = 60 * lab.dt
		lab.check(absf(Vector2(s.velocity).y - 156.0 * elapsed) <= 0.02, "replacement_velocity_witness", {"generation": lab.generation, "velocity": s.velocity})
		lab.check(absf(Vector2(s.position).y - Vector2(initial["p0000"]).y - 0.5 * 156.0 * elapsed * elapsed) <= 156.0 * elapsed * lab.dt + 0.01, "replacement_motion_witness", {"generation": lab.generation, "position": s.position})
		world_motion_witnesses += 1
	if cfg.id == "owned_command_lifecycle" and tick in [1, 62]:
		var s: Dictionary = lab.state("p0000")
		lab.check(absf(Vector2(s.velocity).x - 60.0) < 0.001, "owned_command_applied", {"velocity": s.velocity})
		var observation: Dictionary = lab.owned_observation()
		lab.check(not observation.is_empty(), "owned_observation_exists")
		observation["generation"] = -1
		lab.check(int(lab.owned_observation().get("generation", 0)) > 0, "owned_observation_detached")

func finish(lab) -> void:
	if cfg.id in ["freefall", "control_no_step", "projection_reconstruction"]:
		var t: float = lab.step_index * lab.dt
		var expected_velocity := 156.0 * t
		# Integration ordering may differ by one half-step; fixed finite band.
		var expected_distance := 0.5 * 156.0 * t * t
		var tolerance: float = 156.0 * t * lab.dt + 0.01
		for id: String in initial:
			var s: Dictionary = lab.state(id)
			lab.check(absf(Vector2(s.position).y - Vector2(initial[id]).y - expected_distance) <= tolerance, "freefall_displacement", {"id": id, "actual": Vector2(s.position).y - Vector2(initial[id]).y, "expected": expected_distance, "tolerance": tolerance})
			lab.check(absf(Vector2(s.velocity).y - expected_velocity) <= 0.02, "freefall_velocity", {"id": id, "actual": Vector2(s.velocity).y, "expected": expected_velocity})
	if cfg.id in ["world_replacement", "long_soak", "projection_reconstruction", "owned_command_lifecycle"]:
		lab.check(rebuilt > 0, "reconstruction_exercised")
	lab.metric("world_reconstructions", rebuilt)
	lab.metric("world_motion_witnesses", world_motion_witnesses)
	if cfg.id == "empty_world":
		lab.check(lab.body_ids().is_empty(), "empty_world_stays_empty")
	if cfg.id == "contact_crush":
		var contacts := 0
		for row: Dictionary in lab.samples:
			contacts = maxi(contacts, int(row.reported_contact_points))
		lab.check(contacts > 0, "crush_contact_witness", {"peak": contacts})
