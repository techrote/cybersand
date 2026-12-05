extends SceneTree

# Supplemental numeric observation of the unchanged frozen fixture/context.
# No step, force, shape, threshold or selected physics setting is added.
const Context = preload("res://qualification/rapier_adversarial/lab_context.gd")
const Fixture = preload("res://qualification/rapier_adversarial/flight_water.gd")
var options: Dictionary = {}

func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	call_deferred("run")

func raw_rows(lab) -> Array:
	var rows: Array = []
	var ids: Array = lab.body_ids()
	ids.sort()
	for id: String in ids:
		rows.append({"id": id, "state": lab._json_value(lab.state(id))})
	return rows

func run() -> void:
	var requested: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(options.get("request", ""))))
	if not requested is Dictionary or not options.has("output"):
		quit(2)
		return
	var cfg: Dictionary = requested.duplicate(true)
	if cfg.get("case") not in ["thin_wall_ccd_fast", "thin_wall_no_ccd_control", "thin_wall_missing_barrier_control"] or cfg.get("adapter") not in ["direct", "owned"] or int(cfg.get("steps", 0)) != 30 or int(cfg.get("bodies", 0)) != 32:
		quit(2)
		return
	for key: String in ["bodies", "capacity", "seed", "steps", "ordinal", "repetition"]:
		if cfg.has(key):
			cfg[key] = int(cfg[key])
	# Preserve original files; only the destination of observational output changes.
	for key: String in ["receipt", "sample_path", "events_path", "request"]:
		cfg.erase(key)
	cfg["graphical"] = false
	ProjectSettings.set_setting("physics/2d/default_gravity", 156.0)
	ProjectSettings.set_setting("physics/2d/default_linear_damp", 0.0)
	ProjectSettings.set_setting("physics/2d/default_angular_damp", 0.0)
	Engine.physics_ticks_per_second = 60
	var lab := Context.new()
	lab.setup(self, cfg)
	var fixture := Fixture.new()
	fixture.configure(lab, cfg)
	var initial := raw_rows(lab)
	var frames: Array = []
	var completed := true
	for tick: int in range(cfg.steps):
		fixture.before_step(lab, tick)
		var timing: Dictionary = lab.advance()
		if not timing.get("completed", false) or not timing.get("semantic_step_executed", false):
			completed = false
			break
		fixture.after_step(lab, tick)
		var sample: Dictionary = lab.sample(timing)
		frames.append({"step": sample.step, "state_digest": sample.state_digest,
			"trace_digest": sample.trace_digest, "frozen_rows_serialized": lab._last_rows_serialized,
			"raw_bodies": raw_rows(lab)})
	fixture.finish(lab)
	lab.teardown()
	lab.close_files()
	var record: Dictionary = lab.final_record()
	var retired: bool = lab.body_ids().is_empty() and lab._joints.is_empty() and int(lab.counts.created) == int(lab.counts.removed)
	var result := {"schema": "cybersand.rapier-production.frozen-numeric-trace.v1",
		"capture_complete": completed and frames.size() == cfg.steps and retired,
		"physical_failures": record.failures, "check_counts": record.check_counts,
		"configuration": cfg, "initial": initial, "frames": frames,
		"resource_accounting": record.resource_accounting, "retired": retired,
		"metrics": record.metrics, "godot": Engine.get_version_info(),
		"request_sha256": FileAccess.get_sha256(str(options.request)),
		"observer_sha256": FileAccess.get_sha256(get_script().resource_path),
		"scope": "Supplemental raw states; every quantized frame must equal the original frozen campaign"}
	var out := FileAccess.open(str(options.output), FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify(result, "\t", true, true))
	out.close()
	print("FROZEN_TRACE_CAPTURE ", JSON.stringify({"capture_complete": result.capture_complete,
		"frames": frames.size(), "physical_failures": record.failures, "retired": retired}))
	quit(0 if result.capture_complete else 1)
