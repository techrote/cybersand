extends SceneTree

const Context = preload("res://qualification/rapier_adversarial/lab_context.gd")
const LANES := ["pathological", "destruction", "machinery", "flight_water", "lifecycle_diagnostics", "command_diagnostics", "mixed_load_diagnostics", "owned_sleep_diagnostics", "sleep_ratio_diagnostics", "owner_wrench_closure", "owner_explicit_wake_closure", "input_delivery_closure"]
const ORACLE_CONTRACTS := "res://qualification/rapier_adversarial/oracle_contracts.json"
const EXECUTION_KEYS := ["bodies", "capacity", "seed", "steps", "adapter", "receipt", "sample_path", "events_path", "graphical", "request", "ordinal", "label", "repetition", "sample_retention_limit", "success_check_retention_limit", "lifecycle_drain_world_boundaries"]
const MATRIX_KEYS := ["colliders", "static_ratio", "sleep_ratio", "shape_scale", "mass_ratio", "velocity", "ccd"]
const INTEGER_KEYS := ["bodies", "capacity", "seed", "steps", "colliders", "ordinal", "repetition", "sample_retention_limit", "success_check_retention_limit"]
var _options: Dictionary = {}
var _view: Node2D

func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--") and argument.contains("="):
			var split := argument.trim_prefix("--").split("=", true, 1)
			_options[split[0]] = split[1]
	call_deferred("_run")

func _catalog() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var overlay: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORACLE_CONTRACTS))
	if not overlay is Dictionary or overlay.get("schema", "") != "cybersand.rapier-adversarial.oracles.v1" or not overlay.get("cases") is Dictionary:
		push_error("Missing or invalid physical oracle contracts")
		return rows
	for lane: String in LANES:
		var path := "res://qualification/rapier_adversarial/%s.gd" % lane
		if not ResourceLoader.exists(path):
			continue
		var script: Script = load(path)
		if script == null:
			continue
		for row: Dictionary in script.cases():
			if not overlay.cases.has(str(row.id)):
				push_error("Unregistered physical oracle coverage: " + str(row.id))
				return []
			row["module"] = path
			row["minimum_steps"] = int(row.get("minimum_steps", row.steps))
			row["warmup"] = int(row.get("warmup", 0))
			row["oracle_contract"] = overlay.cases[str(row.id)]
			row["oracle_contract_sha256"] = FileAccess.get_sha256(ORACLE_CONTRACTS)
			rows.append(row)
	return rows

func _equivalent_registration(a: Variant, b: Variant) -> bool:
	# JSON numbers arrive as floats in Godot; booleans never stand for numbers.
	if typeof(a) == TYPE_BOOL or typeof(b) == TYPE_BOOL:
		return typeof(a) == TYPE_BOOL and typeof(b) == TYPE_BOOL and a == b
	if (a is int or a is float) and (b is int or b is float):
		return is_finite(float(a)) and is_finite(float(b)) and float(a) == float(b)
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for key: Variant in a:
			if not b.has(key) or not _equivalent_registration(a[key], b[key]):
				return false
		return true
	if a is Array:
		if a.size() != b.size():
			return false
		for index: int in range(a.size()):
			if not _equivalent_registration(a[index], b[index]):
				return false
		return true
	return a == b

func _validated_configuration(registration: Dictionary, requested: Dictionary) -> Dictionary:
	var cfg := registration.duplicate(true)
	var errors: Array[String] = []
	for key: String in requested:
		var value: Variant = requested[key]
		if key == "case":
			if not value is String or value != registration.id:
				errors.append("case_identity")
			cfg[key] = registration.id
			continue
		var can_override: bool = key in EXECUTION_KEYS or (key in MATRIX_KEYS and not registration.has(key))
		if registration.has(key) and not can_override:
			if not _equivalent_registration(registration[key], value):
				errors.append("immutable_registration:" + key)
			continue # Keep the authoritative registered value and its type.
		if not can_override:
			errors.append("unknown_configuration:" + key)
			continue
		if key in INTEGER_KEYS:
			if value is bool or not (value is int or value is float) or not is_finite(float(value)) or floorf(float(value)) != float(value):
				errors.append("integer_configuration:" + key)
				continue
			value = int(value)
		elif key in ["ccd", "graphical", "lifecycle_drain_world_boundaries"]:
			if not value is bool:
				errors.append("boolean_configuration:" + key)
				continue
		elif key in MATRIX_KEYS:
			if value is bool or not (value is int or value is float) or not is_finite(float(value)):
				errors.append("numeric_configuration:" + key)
				continue
		elif key in ["adapter", "receipt", "sample_path", "events_path", "request", "label"] and not value is String:
			errors.append("string_configuration:" + key)
			continue
		cfg[key] = value
	for key: String in ["sample_retention_limit", "success_check_retention_limit"]:
		if int(cfg.get(key, -1)) < -1:
			errors.append("retention_limit_bounds:" + key)
		if int(cfg.get(key, -1)) >= 0 and registration.get("streaming_observer", false) != true:
			errors.append("undeclared_bounded_observer:" + key)
	if cfg.get("lifecycle_drain_world_boundaries", false) == true and registration.get("allow_frame_drains", false) != true:
		errors.append("undeclared_frame_drains")
	if str(cfg.get("adapter", "direct")) not in ["direct", "bridge", "owned"]:
		errors.append("unknown_adapter")
	if registration.has("adapters") and str(cfg.get("adapter", "direct")) not in registration.adapters:
		errors.append("unregistered_adapter")
	if int(cfg.get("bodies", 32)) < int(registration.get("minimum_bodies", 0)) or int(cfg.get("bodies", 32)) > 4096:
		errors.append("population_bounds")
	if int(cfg.get("capacity", 4096)) < 0 or int(cfg.get("capacity", 4096)) > 32768:
		errors.append("capacity_bounds")
	if int(cfg.get("steps", 0)) < int(registration.minimum_steps) or int(cfg.get("steps", 0)) > 3600000:
		errors.append("duration_bounds")
	for key: String in ["static_ratio", "sleep_ratio"]:
		if float(cfg.get(key, 0.0)) < 0.0 or float(cfg.get(key, 0.0)) > 1.0:
			errors.append("ratio_bounds:" + key)
	for key: String in ["colliders", "shape_scale", "mass_ratio"]:
		if float(cfg.get(key, 1.0)) <= 0.0:
			errors.append("positive_dimension:" + key)
	return {"configuration": cfg, "errors": errors}

func _run() -> void:
	var catalog := _catalog()
	if _options.has("catalog"):
		var catalog_written := _write_json(_options.catalog, {"schema": "cybersand.rapier-adversarial.catalog.v1", "cases": catalog})
		quit(0 if not catalog.is_empty() and catalog_written else 2)
		return
	var requested: Dictionary = {}
	var request_read_error := false
	if _options.has("request"):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(_options.request))
		if value is Dictionary:
			requested = value
		else:
			request_read_error = true
	# Direct CLI numeric options have string representations; structured JSON
	# requests are never coerced from Boolean/string substitutes.
	for key: String in _options:
		if key in INTEGER_KEYS and str(_options[key]).is_valid_int():
			_options[key] = int(_options[key])
		elif key == "graphical" and str(_options[key]) in ["true", "false"]:
			_options[key] = str(_options[key]) == "true"
	requested.merge(_options, false)
	var id := str(requested.get("case", "freefall"))
	var cfg: Dictionary = {}
	for row: Dictionary in catalog:
		if str(row.id) == id:
			cfg = row.duplicate(true)
	if cfg.is_empty():
		push_error("Unknown adversarial case: " + id)
		quit(2)
		return
	var validation := _validated_configuration(cfg, requested)
	if request_read_error:
		validation.errors.append("request_json_schema")
	if not validation.errors.is_empty():
		var refused_path: String = requested.get("receipt", "user://rapier-adversarial-refusal.json") if requested.get("receipt", "") is String else "user://rapier-adversarial-refusal.json"
		_write_json(refused_path, {"schema": "cybersand.rapier-adversarial.refusal.v1", "case": id,
			"request_refusal": validation.errors, "measurement_performed": false, "semantic_steps": 0})
		push_error("Rejected request before physics: " + JSON.stringify(validation.errors))
		quit(2)
		return
	cfg = validation.configuration
	cfg["bodies"] = int(cfg.get("bodies", 32))
	cfg["capacity"] = int(cfg.get("capacity", 4096))
	cfg["seed"] = int(cfg.get("seed", 1701))
	cfg["steps"] = int(cfg.steps)
	cfg["adapter"] = str(cfg.get("adapter", "direct"))
	cfg["receipt"] = str(cfg.get("receipt", "user://rapier-adversarial-receipt.json"))
	ProjectSettings.set_setting("physics/2d/default_gravity", 156.0)
	ProjectSettings.set_setting("physics/2d/default_linear_damp", 0.0)
	ProjectSettings.set_setting("physics/2d/default_angular_damp", 0.0)
	Engine.physics_ticks_per_second = 60
	var lab := Context.new()
	lab.setup(self, cfg)
	lab.check(ClassDB.class_exists("RapierPhysicsServer2D"), "rapier_registered")
	lab.check(str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) == "Rapier2D", "rapier_selected")
	lab.check(cfg.steps >= int(cfg.minimum_steps), "minimum_duration", {"requested": cfg.steps, "minimum": cfg.minimum_steps})
	lab.check(cfg.bodies >= int(cfg.get("minimum_bodies", 0)), "minimum_population", {"requested": cfg.bodies, "minimum": cfg.get("minimum_bodies", 0)})
	lab.check(cfg.steps <= 3600000 and cfg.bodies <= 4096 and cfg.capacity <= 32768 and cfg.capacity >= 0, "apparatus_bounds")
	var fixture: RefCounted = load(str(cfg.module)).new()
	var started := Time.get_ticks_usec()
	var completed := false
	var semantic_steps := 0
	var configure_usec := 0
	var loop_usec := 0
	var process_frame_drains := 0
	var process_frame_drain_usec := 0
	var drain_physics_frame_opportunities := 0
	if lab._failure_count == 0:
		var start := Time.get_ticks_usec()
		fixture.configure(lab, cfg)
		configure_usec = Time.get_ticks_usec() - start
		if bool(cfg.get("graphical", false)):
			_view = load("res://qualification/rapier_adversarial/specimen_view.gd").new()
			_view.set("lab", lab)
			root.add_child(_view)
			root.size = Vector2i(1280, 800)
		var loop_start := Time.get_ticks_usec()
		for tick: int in range(cfg.steps):
			var turn_start := Time.get_ticks_usec()
			fixture.before_step(lab, tick)
			var before_usec := Time.get_ticks_usec() - turn_start
			var timing: Dictionary = lab.advance()
			if not bool(timing.get("completed", false)):
				break
			if bool(timing.get("semantic_step_executed", false)):
				semantic_steps += 1
			var after_start := Time.get_ticks_usec()
			fixture.after_step(lab, tick)
			timing["fixture_usec"] = before_usec + Time.get_ticks_usec() - after_start
			timing["turn_before_observer_usec"] = Time.get_ticks_usec() - turn_start
			lab.sample(timing)
			# Diagnostic-only frame drainage is explicit. Inactive laboratory
			# spaces must not integrate merely because the SceneTree gets a turn.
			if fixture.has_method("drain_after_step") and bool(fixture.call("drain_after_step", lab, tick)):
				var prior_projection := _drain_projection(lab)
				var prior_frames := Engine.get_physics_frames()
				var drain_start := Time.get_ticks_usec()
				lab._event("process_frame_drain_started", {"tick": tick})
				await process_frame
				var drain_usec := Time.get_ticks_usec() - drain_start
				var frame_delta := Engine.get_physics_frames() - prior_frames
				process_frame_drains += 1
				process_frame_drain_usec += drain_usec
				drain_physics_frame_opportunities += frame_delta
				lab.check(_drain_projection(lab) == prior_projection, "drain_preserves_physical_state")
				lab._event("process_frame_drain_completed", {"tick": tick, "elapsed_usec": drain_usec, "physics_frame_opportunities": frame_delta})
			if tick % 120 == 0:
				print("RAPIER_LAB_PROGRESS ", JSON.stringify({"case": id, "step": lab.step_index, "generation": lab.generation}))
			if _view != null:
				_view.queue_redraw()
				await process_frame
		loop_usec = Time.get_ticks_usec() - loop_start
		completed = lab.step_index == cfg.steps
		fixture.finish(lab)
	lab.check(completed, "all_requested_steps_completed", {"requested": cfg.steps, "completed": lab.step_index})
	var final_live := lab.body_ids().size()
	lab.teardown()
	lab.check(lab.body_ids().is_empty() and lab._joints.is_empty(), "teardown_empty")
	lab.check(int(lab.counts.created) == int(lab.counts.removed), "body_lifetime_balanced")
	lab.close_files()
	var record := lab.final_record()
	record.merge({"schema": "cybersand.rapier-adversarial.receipt.v1", "case": id,
		"configuration": cfg, "completed": completed, "steps_requested": cfg.steps,
		"steps_completed": lab.step_index, "semantic_steps": semantic_steps,
		"physics_outcome": "PASS" if lab._failure_count == 0 else "FAIL",
		"godot_version": Engine.get_version_info(), "backend": ProjectSettings.get_setting("physics/2d/physics_engine"),
		"platform": OS.get_name(), "processor": OS.get_processor_name(),
		"timing": {"configure_usec": configure_usec, "loop_usec": loop_usec, "total_usec": Time.get_ticks_usec() - started,
			"process_frame_drains": process_frame_drains, "process_frame_drain_usec": process_frame_drain_usec,
			"drain_physics_frame_opportunities": drain_physics_frame_opportunities},
		"final_live_before_teardown": final_live,
		"measurement_scope": {"full_application": false, "native_cells": false, "observer_in_loop": true,
			"contacts": "per-body reported contact points; may count a pair twice; capped at 64/body",
			"memory": "Godot static allocator; external runner measures process RSS separately",
			"digest": "sorted logical IDs and physical projection quantized 1e-4; same-build diagnostic only",
			"lifecycle_adapter": "bridge/owned sessions explicitly rebuilt after membership changes; not ObjectShard integration"}})
	var receipt_written := _write_json(cfg.receipt, record)
	print("RAPIER_LAB_RESULT ", JSON.stringify({"case": id, "completed": completed, "semantic_steps": semantic_steps, "failures": lab._failure_count, "receipt": cfg.receipt, "receipt_written": receipt_written}))
	quit(2 if not receipt_written else (0 if lab._failure_count == 0 else 1))

func _drain_projection(lab) -> Dictionary:
	var projection: Dictionary = {}
	for body_id: String in lab.body_ids():
		var current: Dictionary = lab.state(body_id)
		projection[body_id] = [current.position, current.angle, current.velocity, current.angular_velocity, current.sleeping]
	return projection

func _write_json(path: String, data: Variant) -> bool:
	var temporary := path + ".tmp"
	var handle := FileAccess.open(temporary, FileAccess.WRITE)
	if handle == null:
		push_error("Cannot open receipt: " + temporary)
		return false
	var encoded := JSON.stringify(data, "  ") + "\n"
	handle.store_string(encoded)
	handle.flush()
	var write_error := handle.get_error()
	var written_bytes := handle.get_length()
	handle.close()
	if write_error != OK or written_bytes != encoded.to_utf8_buffer().size():
		push_error("Incomplete receipt write: %s error=%s bytes=%d expected=%d" % [temporary, error_string(write_error), written_bytes, encoded.to_utf8_buffer().size()])
		return false
	var result := DirAccess.rename_absolute(temporary, path)
	if result != OK:
		push_error("Cannot finalize receipt: " + path)
		return false
	return true
