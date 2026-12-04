extends SceneTree

# Production CYSD1/Physics Pit witness. Reconstruction is not exact continuation.
const PREFIX: String = "RAPIER_SYNTHESIS_RECONSTRUCTION "
const MODES: Array[String] = ["control", "capture", "capture_twice", "restore", "repeat", "fresh", "adversarial"]
const CASES: Array[String] = ["moving", "rest", "geometry"]
var config: Dictionary = {}
var host: Node
var failures: Array[String] = []
var checks: Array[Dictionary] = []
var rows: Array[Dictionary] = []
var boundaries: Array[Dictionary] = []
var save_sha: String = ""
var timings: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> bool:
	checks.append({"id": label, "ok": condition})
	if not condition:
		failures.append(label)
		push_error(label)
	return condition


func _configure_host() -> void:
	host.set_process(false)
	host.set_physics_process(false)
	host.focused = true
	host.input_armed = false
	host.paused = false
	host.camera_origin = Vector2.ZERO
	host.camera_follow_enabled = false
	host.ui.close_menu()


func _drain_geometry() -> bool:
	for _attempt: int in range(256):
		host._sync_web_colliders()
		if host.rapier_bridge.pending_hard_surface_chunks() == 0:
			return true
	return _check(false, "bounded terrain install drain")


func _observe(offset: int) -> Dictionary:
	var values: Array = []
	var sleep: Array = []
	for body: RigidBody2D in host.rigid_bodies:
		var rid: RID = body.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var body_values: Array = [pose.x.x, pose.x.y, pose.y.x, pose.y.y,
			pose.origin.x, pose.origin.y, velocity.x, velocity.y, angular]
		for value: float in body_values:
			if not is_finite(value):
				_check(false, "finite direct body observation")
		values.append(body_values)
		sleep.append(bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)))
	var bits := PackedByteArray()
	bits.resize(values.size() * 9 * 8)
	for i: int in values.size():
		for j: int in 9:
			bits.encode_double((i * 9 + j) * 8, float(values[i][j]))
	return {"offset": offset, "native_tick": int(host.native_world.get_tick_index()),
		"physics_step": int(host.rapier_bridge.manual_step_count()), "body_values": values,
		"body_bits": bits.hex_encode(), "sleep": sleep,
		"native_hash": str(host.native_world.get_physical_state_hash()),
		"generation": int(host.native_world.get_liquid_policy_session_generation()),
		"contacts": int(host.native_world.get_rigid_body_contacts_last_tick()),
		"displaced": int(host.native_world.get_rigid_body_displaced_last_tick()),
		"pending_terrain": int(host.rapier_bridge.pending_hard_surface_chunks())}


func _step() -> bool:
	if not _drain_geometry():
		return false
	var native_before: int = int(host.native_world.get_tick_index())
	var physics_before: int = host.rapier_bridge.manual_step_count()
	host._physics_process(1.0 / 60.0)
	if host.native_world.has_failed() \
		or int(host.native_world.get_tick_index()) != native_before + 1 \
		or host.rapier_bridge.manual_step_count() != physics_before + 1:
		return _check(false, "exactly one completed native and Rapier step")
	return true


func _restore(bytes: PackedByteArray) -> bool:
	var decoded: Dictionary = CyberDemoSaveCodec.decode_binary(bytes)
	if not _check(bool(decoded.ok), "valid CYSD1 decoded"):
		return false
	var imported_before: int = host.imported_count
	var generation_before: int = int(host.native_world.get_liquid_policy_session_generation())
	var started: int = Time.get_ticks_usec()
	host._import_decoded(decoded)
	if not _check(host.imported_count == imported_before + 1 \
		and host.rapier_bridge.is_initialized() and host.rigid_bodies.size() == 3,
		"production import acknowledged"):
		return false
	_check(int(host.native_world.get_liquid_policy_session_generation()) != generation_before,
		"reconstruction retires old native generation")
	_check(int(host.native_world.get_tick_index()) == 0, "CYSD1 reconstructs native clock")
	_configure_host()
	if not _drain_geometry():
		return false
	var actual: Array = host._metadata().bodies
	var expected: Array = decoded.metadata.bodies
	var max_error: float = 0.0
	var sleep_equal: bool = true
	for i: int in range(expected.size()):
		for j: int in range(6):
			max_error = maxf(max_error, absf(float(expected[i][j]) - float(actual[i][j])))
		sleep_equal = sleep_equal and expected[i][6] == actual[i][6]
	_check(max_error <= 0.00001 and sleep_equal, "stored body projection reconstructed within 1e-5")
	# Export verifies native tuples and clears masks; _step rebuilds the projection.
	var restored_bytes: PackedByteArray = host.demo_bridge.export_level(host.native_world)
	_check(restored_bytes == decoded.world, "native stored tuples reconstruct exactly")
	timings["last_restore_usec"] = Time.get_ticks_usec() - started
	return failures.is_empty()


func _write_new(path: String, bytes: PackedByteArray) -> bool:
	if not _check(path.is_absolute_path() and not FileAccess.file_exists(path), "unique absolute output path"):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "open new output"):
		return false
	file.store_buffer(bytes)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return _check(error == OK, "flush output")


func _expect_rejected_import(bytes: PackedByteArray, label: String) -> void:
	var before: Dictionary = _observe(0)
	var metadata: Dictionary = host._metadata()
	var pending: Dictionary = host._cysd1_response.duplicate(true)
	var imports: int = host.imported_count
	host._import_decoded(CyberDemoSaveCodec.decode_binary(bytes))
	_check(host.imported_count == imports and not host.last_save_error.is_empty(), label + " refused")
	_check(_observe(0) == before and host._metadata() == metadata, label + " preserves live state")
	_check(host._cysd1_response == pending, label + " preserves retained response")


func _adversarial(encoded: Dictionary) -> void:
	var original: PackedByteArray = encoded.binary
	_check(host._cysd1_response_matches(), "capture retains completed response at matching owner boundary")
	var retained: Dictionary = host._cysd1_response.duplicate(true)
	var before_repeat: Dictionary = _observe(0)
	_check(host._encode_current().ok and host._cysd1_response == retained,
		"repeated capture preserves first response")
	_check(_observe(0) == before_repeat, "capture does not apply response early")
	var raw: PackedFloat32Array = host.native_world.rigid_body_results()
	for field: String in ["world_id", "generation", "bridge_id", "physics_step", "tick"]:
		host._cysd1_response = retained.duplicate(true)
		host._cysd1_response[field] = int(host._cysd1_response[field]) + 1
		_check(host._take_cysd1_cellular_response() == raw and host._cysd1_response.is_empty(),
			"stale retained response refused for " + field)
	host._cysd1_response = retained.duplicate(true)
	_check(host._take_cysd1_cellular_response() == retained.results and host._cysd1_response.is_empty(),
		"matching response consumed once")
	_check(host._take_cysd1_cellular_response() == raw, "consumed response cannot replay")
	host._cysd1_response = retained.duplicate(true)
	var wrong_version: PackedByteArray = original.duplicate()
	wrong_version[5] = 99
	_expect_rejected_import(wrong_version, "unknown format version")
	_expect_rejected_import(original.slice(0, original.size() - 1), "interrupted/truncated file")
	var corrupt: PackedByteArray = original.duplicate()
	corrupt[-1] ^= 1
	_expect_rejected_import(corrupt, "checksum mismatch")
	var trailing: PackedByteArray = original.duplicate()
	trailing.append(0)
	_expect_rejected_import(trailing, "trailing data")
	var decoded: Dictionary = CyberDemoSaveCodec.decode_binary(original)
	var bad_material: PackedByteArray = decoded.world.duplicate()
	bad_material[0] = 10
	var invalid_native: Dictionary = CyberDemoSaveCodec.encode(bad_material, decoded.metadata)
	_check(bool(invalid_native.ok), "native validation negative control has valid checksum")
	_expect_rejected_import(invalid_native.binary, "reserved material identity")
	var invalid_records: Array[Dictionary] = []
	var too_many: Dictionary = decoded.metadata.duplicate(true)
	too_many.bodies.append(too_many.bodies[0].duplicate())
	invalid_records.append({"id": "unsupported body count", "metadata": too_many})
	var nonfinite: Dictionary = decoded.metadata.duplicate(true)
	nonfinite.bodies[0][0] = NAN
	invalid_records.append({"id": "nonfinite body state", "metadata": nonfinite})
	var wrong_sleep: Dictionary = decoded.metadata.duplicate(true)
	wrong_sleep.bodies[0][6] = 1
	invalid_records.append({"id": "invalid sleep type", "metadata": wrong_sleep})
	var wrong_scene: Dictionary = decoded.metadata.duplicate(true)
	wrong_scene.demo = "neon_works"
	invalid_records.append({"id": "body graph outside supported scene", "metadata": wrong_scene})
	var out_of_bounds: Dictionary = decoded.metadata.duplicate(true)
	out_of_bounds.bodies[0][1] = 9000.0
	invalid_records.append({"id": "body outside supported bounds", "metadata": out_of_bounds})
	for invalid: Dictionary in invalid_records:
		var before: Dictionary = _observe(0)
		_check(not CyberDemoSaveCodec.encode(decoded.world, invalid.metadata).ok, str(invalid.id) + " refused")
		_check(_observe(0) == before, str(invalid.id) + " preserves live state")
	host.rapier_available = false
	_expect_rejected_import(original, "required backend unavailable")
	host.rapier_available = true
	host.ui.next_water.select(0)
	host.ui.next_water.item_selected.emit(0)
	host.select_demo("physics_pit")
	_configure_host()
	_check(host._cysd1_response.is_empty(), "replacement retires retained response")
	_check(bool(host.native_world.get_wave_flow_status().enabled), "Wave refusal control is enabled")
	var before_wave: Dictionary = _observe(0)
	_check(not host._encode_current().ok, "unsupported Wave continuation refused")
	_check(_observe(0) == before_wave, "Wave refusal preserves live state")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			config[pair[0]] = pair[1]
	var mode: String = str(config.get("mode", "adversarial"))
	var scene_case: String = str(config.get("case", "moving"))
	var checkpoint: int = int(config.get("checkpoint", "20"))
	var horizon: int = int(config.get("after", "60"))
	var fallback_output: String = ProjectSettings.globalize_path("user://rapier-synthesis-reconstruction-%s-%s.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	var output: String = str(config.get("out", fallback_output))
	var save_path: String = str(config.get("save", ""))
	var workers: int = int(config.get("workers", "1"))
	if not _check(mode in MODES and scene_case in CASES and checkpoint >= 1 and checkpoint <= 3600 \
		and horizon >= 1 and horizon <= 3600 and workers >= 1 and workers <= 16 \
		and output.is_absolute_path() and not FileAccess.file_exists(output), "bounded fixture arguments"):
		quit(2)
		return
	ProjectSettings.set_setting("cybersand/native_worker_threads", workers)
	host = load("res://web_main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	_configure_host()
	if not _check(host.ready_to_play and host.rapier_available, "real CyberSand native/Rapier host available"):
		await _finish(mode, scene_case, output)
		return
	host.ui.next_water.select(1)
	host.ui.next_water.item_selected.emit(1)
	host.select_demo("physics_pit")
	_configure_host()
	if not _check(host.rapier_bridge.is_initialized() and host.rigid_bodies.size() == 3 \
		and not host.native_world.get_wave_flow_status().enabled, "save-compatible live Physics Pit") \
		or not _drain_geometry():
		await _finish(mode, scene_case, output)
		return
	if mode == "fresh":
		if _check(save_path.is_absolute_path() and FileAccess.file_exists(save_path), "fresh checkpoint exists"):
			save_sha = FileAccess.get_sha256(save_path)
			if _check(save_sha == str(config.get("save-sha", "")), "fresh checkpoint identity matches"):
				_restore(FileAccess.get_file_as_bytes(save_path))
	else:
		for _tick: int in checkpoint:
			if not _step():
				break
		if failures.is_empty() and scene_case == "geometry":
			host.native_world.paint_disc(124, 166, 3, 0, 0)
			_drain_geometry()
		if failures.is_empty():
			boundaries.append({"kind": "before_capture", "state": _observe(0)})
		if failures.is_empty() and mode != "control":
			var started: int = Time.get_ticks_usec()
			var encoded: Dictionary = host._encode_current()
			timings["capture_usec"] = Time.get_ticks_usec() - started
			if _check(bool(encoded.ok), "production CYSD1 export"):
				boundaries.append({"kind": "after_capture", "state": _observe(0)})
				if mode == "capture_twice":
					var first_response: Dictionary = host._cysd1_response.duplicate(true)
					var second: Dictionary = host._encode_current()
					_check(second.ok and second.binary == encoded.binary, "repeated captures preserve level bytes")
					_check(host._cysd1_response == first_response, "repeated captures retain original contact response")
				if mode == "adversarial":
					_adversarial(encoded)
				elif _write_new(save_path, encoded.binary):
					save_sha = FileAccess.get_sha256(save_path)
					if mode in ["restore", "repeat"]:
						host.select_demo("neon_works", false)
						_check(not host.rapier_bridge.is_initialized() and host.rigid_bodies.is_empty(),
							"scene replacement retires rigid bridge")
						if _restore(encoded.binary) and mode == "repeat":
							_restore(encoded.binary)
	if failures.is_empty() and mode != "adversarial":
		rows.append(_observe(0))
		for tick: int in horizon:
			if not _step():
				break
			rows.append(_observe(tick + 1))
		_check(rows.size() == horizon + 1, "bounded post-checkpoint continuation completed")
	await _finish(mode, scene_case, output)


func _finish(mode: String, scene_case: String, output: String) -> void:
	var workers: int = -1
	if host != null and host.native_world != null:
		workers = int(host.native_world.get_worker_threads())
	var teardown_started: int = Time.get_ticks_usec()
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	_check(not is_instance_valid(host), "scene teardown completed")
	timings["teardown_usec"] = Time.get_ticks_usec() - teardown_started
	var report: Dictionary = {"schema": "rapier-synthesis-reconstruction-v1", "mode": mode,
		"case": scene_case, "platform": OS.get_name(), "engine": Engine.get_version_info().get("string", ""),
		"native_workers": workers, "save_sha256": save_sha, "contract": "CYSD1 mechanical reconstruction",
		"exact_solver_continuation_claimed": false, "checks": checks, "failures": failures,
		"rows": rows, "boundaries": boundaries, "timings": timings, "ok": failures.is_empty()}
	var written: bool = _write_new(output, JSON.stringify(report, "", true, true).to_utf8_buffer())
	print(PREFIX, JSON.stringify({"ok": report.ok and written, "mode": mode, "case": scene_case,
		"checks": checks.size(), "rows": rows.size(), "failures": failures, "output": output}))
	quit(0 if report.ok and written else 1)
