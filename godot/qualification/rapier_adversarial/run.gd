extends SceneTree

const Context = preload("res://qualification/rapier_adversarial/lab_context.gd")
const LANES := ["pathological", "destruction", "machinery", "flight_water"]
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
	for lane: String in LANES:
		var path := "res://qualification/rapier_adversarial/%s.gd" % lane
		if not ResourceLoader.exists(path):
			continue
		var script: Script = load(path)
		if script == null:
			continue
		for row: Dictionary in script.cases():
			row["module"] = path
			row["minimum_steps"] = int(row.get("minimum_steps", row.steps))
			row["warmup"] = int(row.get("warmup", 0))
			rows.append(row)
	return rows

func _run() -> void:
	var catalog := _catalog()
	if _options.has("catalog"):
		_write_json(_options.catalog, {"schema": "cybersand.rapier-adversarial.catalog.v1", "cases": catalog})
		quit(0 if not catalog.is_empty() else 2)
		return
	var requested: Dictionary = {}
	if _options.has("request"):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(_options.request))
		if value is Dictionary:
			requested = value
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
	cfg.merge(requested, true)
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
	var record := lab.final_record()
	record.merge({"schema": "cybersand.rapier-adversarial.receipt.v1", "case": id,
		"configuration": cfg, "completed": completed, "steps_requested": cfg.steps,
		"steps_completed": lab.step_index, "semantic_steps": semantic_steps,
		"physics_outcome": "PASS" if lab._failure_count == 0 else "FAIL",
		"godot_version": Engine.get_version_info(), "backend": ProjectSettings.get_setting("physics/2d/physics_engine"),
		"platform": OS.get_name(), "processor": OS.get_processor_name(),
		"timing": {"configure_usec": configure_usec, "loop_usec": loop_usec, "total_usec": Time.get_ticks_usec() - started},
		"final_live_before_teardown": final_live,
		"measurement_scope": {"full_application": false, "native_cells": false, "observer_in_loop": true,
			"contacts": "per-body reported contact points; may count a pair twice; capped at 64/body",
			"memory": "Godot static allocator; external runner measures process RSS separately",
			"digest": "sorted logical IDs and physical projection quantized 1e-4; same-build diagnostic only",
			"lifecycle_adapter": "bridge/owned sessions explicitly rebuilt after membership changes; not ObjectShard integration"}})
	lab.close_files()
	_write_json(cfg.receipt, record)
	print("RAPIER_LAB_RESULT ", JSON.stringify({"case": id, "completed": completed, "semantic_steps": semantic_steps, "failures": lab._failure_count, "receipt": cfg.receipt}))
	quit(0 if lab._failure_count == 0 else 1)

func _write_json(path: String, data: Variant) -> void:
	var temporary := path + ".tmp"
	var handle := FileAccess.open(temporary, FileAccess.WRITE)
	if handle == null:
		push_error("Cannot open receipt: " + temporary)
		return
	handle.store_string(JSON.stringify(data, "  ") + "\n")
	handle.close()
	var result := DirAccess.rename_absolute(temporary, path)
	if result != OK:
		push_error("Cannot finalize receipt: " + path)
