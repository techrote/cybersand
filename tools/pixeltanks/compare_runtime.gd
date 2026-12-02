extends SceneTree
## Neutral observer: this file runs unchanged against each project's res:// tree.
## It calls the ordinary runtime and never replaces product physics or counters.
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const STAGES: Array[String] = ["native_ms", "physics_ms", "material_ms", "collider_ms",
	"machinery_ms", "contact_projection_ms", "locomotion_ms", "step_ms"]
var spec: Dictionary = {}
var report: Dictionary = {"schema": "cybersand-pixeltanks-comparison-case-v1",
	"completed": false, "failures": [], "warnings": [], "samples": {}, "cold": {}, "memory": {}}
var runtime: Variant
var phase_file: String = ""

func _initialize() -> void:
	_run.call_deferred()

func _phase(name: String) -> void:
	if phase_file.is_empty(): return
	var file: FileAccess = FileAccess.open(phase_file, FileAccess.WRITE)
	if file != null:
		file.store_string(name)
		file.close()

func _fail(reason: String) -> void:
	report.failures.append(reason)

func _json(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x, value.y]
	if value is Color: return [value.r, value.g, value.b, value.a]
	if value is Rect2 or value is Rect2i: return [_json(value.position), _json(value.size)]
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value: result[str(key)] = _json(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(_json(item))
		return result
	return value

func _counts() -> Dictionary:
	return {"semantic": int(runtime.tick), "native": int(runtime.world.get_tick_index()),
		"rapier": int(runtime.bridge.manual_step_count())}

func _difference(after: Dictionary, before: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in ["semantic", "native", "rapier"]: result[key] = int(after[key]) - int(before[key])
	return result

func _step(input: Dictionary, measured: bool) -> Dictionary:
	var before: Dictionary = _counts()
	var started: int = Time.get_ticks_usec()
	var observation: Dictionary = runtime.step(input, true)
	var elapsed: float = float(Time.get_ticks_usec() - started) / 1000.0
	var delta: Dictionary = _difference(_counts(), before)
	if delta != {"semantic": 1, "native": 1, "rapier": 1}:
		_fail("Step did not complete exactly once in all three owners: " + JSON.stringify(delta))
	if bool(observation.get("failed", false)): _fail("Runtime: " + str(observation.get("last_error", "")))
	var position: Vector2 = observation.get("position", Vector2.ZERO)
	var velocity: Vector2 = observation.get("velocity", Vector2.ZERO)
	if not position.is_finite() or not velocity.is_finite(): _fail("Non-finite chassis state")
	if measured:
		report.samples.full_call_ms.append(elapsed)
		for key: String in STAGES:
			if observation.has(key): report.samples[key].append(float(observation[key]))
		report.samples.position_x.append(position.x)
		report.samples.speed_x.append(velocity.x)
		report.samples.contacts.append(int(observation.get("vehicle", {}).get("contact_count", 0)))
		report.samples.active_native_blocks.append(int(runtime.world.get_active_blocks_last_tick()))
		report.samples.colliders.append(int(observation.get("collider_count", 0)))
		var soil: Dictionary = observation.get("material", {}).get("terramechanics", {})
		if not soil.is_empty():
			report.samples.soil_history_columns.append(int(soil.get("history_count", 0)))
			report.samples.soil_examinations.append(int(soil.get("examined_cells", 0)))
			report.samples.soil_moves.append(int(soil.get("removed_cells", 0)))
			report.samples.soil_metrics_incomplete.append(int(not bool(soil.get("metrics_complete", false))))
			report.samples.soil_work_limited.append(int(bool(soil.get("work_limited", false))))
	return {"observation": observation, "full_call_ms": elapsed}

func _surface_y(x: float, height: int) -> float:
	for y: int in range(0, height, 180):
		var probe: Dictionary = runtime.world.mechanical_terrain_probe(Vector2(x, y), Vector2(x, mini(y + 180, height - 1)))
		if bool(probe.get("hit", false)): return Vector2(probe.position).y
	return -1.0

func _material_fingerprint(extent: Vector2i) -> String:
	var hash: HashingContext = HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK:
		_fail("Material fingerprint could not start")
		return ""
	# One activation-only scan in bounded snapshots; never performed per turn.
	for y: int in range(0, extent.y, 512):
		for x: int in range(0, extent.x, 1024):
			var size_value := Vector2i(mini(1024, extent.x - x), mini(512, extent.y - y))
			var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i(x, y), size_value)
			var cells: PackedByteArray = snapshot.get("cells", PackedByteArray())
			if not bool(snapshot.get("ok", false)) or cells.size() != size_value.x * size_value.y:
				_fail("Activation material fingerprint snapshot refused")
				return ""
			if hash.update(cells) != OK:
				_fail("Material fingerprint update refused")
				return ""
	return hash.finish().hex_encode()

func _population() -> Dictionary:
	var members: Array = []
	var bodies: int = 0
	var sleeping: int = 0
	for member: Dictionary in runtime.fleet:
		var parts: Array = member.vehicle.bodies()
		parts.append_array(member.equipment.bodies())
		var total_mass: float = 0.0
		for body: RigidBody2D in parts:
			bodies += 1
			total_mass += body.mass
			if bool(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)): sleeping += 1
		var chassis: RigidBody2D = member.vehicle.chassis_body()
		var pose: Transform2D = PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		members.append({"id": member.id, "body_count": parts.size(), "total_mass": total_mass,
			"chassis_mass": chassis.mass, "chassis_inertia": chassis.inertia,
			"ballast_mass": float(member.vehicle.ballast_mass), "position": _json(pose.origin), "pitch": pose.get_rotation()})
	return {"members": members, "body_count": bodies, "sleeping_bodies": sleeping, "active_bodies": bodies - sleeping}

func _finish() -> void:
	_phase("teardown")
	if runtime != null and is_instance_valid(runtime):
		var ids: Array[int] = []
		if runtime.active():
			for member: Dictionary in runtime.fleet:
				for body: RigidBody2D in member.vehicle.bodies(): ids.append(body.get_instance_id())
				for body: RigidBody2D in member.equipment.bodies(): ids.append(body.get_instance_id())
		var started: int = Time.get_ticks_usec()
		runtime.close()
		runtime.free()
		runtime = null
		report.cold.teardown_ms = float(Time.get_ticks_usec() - started) / 1000.0
		for identity: int in ids:
			if is_instance_id_valid(identity): _fail("An owned physical body survived runtime retirement")
		report.retired_body_count = ids.size()
	report.memory.after_close_godot_static_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	report.completed = true
	report.status = "passed" if report.failures.is_empty() else "failed"
	var output: String = str(spec.get("output", OS.get_environment("CYBERSAND_COMPARISON_REPORT")))
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		if file == null:
			_fail("Case report could not be written")
			report.status = "failed"
		else:
			file.store_string(JSON.stringify(_json(report), "\t") + "\n")
			file.close()
	print("PIXELTANKS_COMPARISON_RESULT " + JSON.stringify({"completed": report.completed,
		"status": report.status, "case_id": spec.get("case_id", ""), "failures": report.failures,
		"counts": report.get("measured_counts", {})}))
	quit(0 if report.failures.is_empty() else 1)

func _run() -> void:
	var config_path: String = OS.get_environment("CYBERSAND_COMPARISON_CONFIG")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(config_path))
	if not parsed is Dictionary:
		_fail("Missing comparison configuration")
		_finish()
		return
	spec = parsed
	phase_file = str(spec.get("phase_file", ""))
	report.spec = spec.duplicate(true)
	report.godot = Engine.get_version_info()
	report.headless = DisplayServer.get_name() == "headless"
	report.scope = "Ordinary PixelTanks runtime with one controlled machine and a bounded unattended fleet; headless CPU work, no renderer FPS or owner GPU claim."
	report.memory.before_godot_static_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var extent := Vector2i(int(spec.extent[0]), int(spec.extent[1]))
	var architecture: String = str(spec.architecture)
	var definition: Dictionary = Definitions.entry("scout", architecture)
	var loaded: bool = str(spec.mode) == "loaded_drive"
	if loaded and architecture == "raycast_virtual": definition["initial_ballast_mass"] = 2.0
	report.definition = _json(definition)
	report.load_semantics = "Two actual authored mass units per machine; finite constructor stock in Mechanogenesis, legacy pre-run ballast setter in Genesis. No cargo-transfer or replenishment claim." if loaded else "Unloaded standard Scout."
	runtime = Runtime.new()
	root.add_child(runtime)
	_phase("activation")
	var started: int = Time.get_ticks_usec()
	var configured: bool = runtime.configure({"vehicle": "scout", "architecture": architecture,
		"environment": str(spec.environment), "extent": extent, "workers": int(spec.workers), "definition": definition})
	report.cold.configure_ms = float(Time.get_ticks_usec() - started) / 1000.0
	if not configured:
		_fail("Configuration refused: " + str(runtime.last_error))
		_finish()
		return
	# Publish constructor-owned scene transforms before authoring a continuation
	# pose. Otherwise the first scene flush can overwrite that initial condition.
	await process_frame
	started = Time.get_ticks_usec()
	if str(spec.scene) == "flat":
		if not bool(runtime.world.diagnostic_fill_rect(Vector2i(4, 0), Vector2i(extent.x - 8, int(extent.y * 0.70)), 0)):
			_fail("Common flat fixture authoring refused")
		if not runtime._sync_terrain(): _fail("Flat fixture collider reconstruction refused")
	report.cold.fixture_authoring_ms = float(Time.get_ticks_usec() - started) / 1000.0
	_phase("fingerprint")
	started = Time.get_ticks_usec()
	report.initial_material_sha256 = _material_fingerprint(extent)
	report.cold.fixture_fingerprint_ms = float(Time.get_ticks_usec() - started) / 1000.0
	_phase("spawn")
	started = Time.get_ticks_usec()
	var spawns: Array = []
	if str(spec.scene) == "traverse":
		# An authored initial condition through the existing semantic vehicle
		# reconstruction API. No poses are assigned during physical progress.
		# Begin in the original Sand beds so even one-machine cases do soil work.
		var x: float = float(extent.x) * 1.4 / 12.0
		var point := Vector2(x, _surface_y(x, extent.y) - 30.0)
		var saved: Dictionary = runtime.vehicle.capture_state()
		var delta: Vector2 = point - Vector2(float(saved.parts[0].state[0]), float(saved.parts[0].state[1]))
		for part: Dictionary in saved.parts:
			part.state[0] = float(part.state[0]) + delta.x
			part.state[1] = float(part.state[1]) + delta.y
		if not runtime.vehicle.restore_state(saved) or not runtime._rebuild_body_map():
			_fail("Common Traverse authored starting pose refused")
		report.authored_primary_spawn = _json(point)
	for index: int in range(1, int(spec.machines)):
		var x: float = 300.0 + 220.0 * (index - 1) if extent.x <= 1024 else float(extent.x) * (float(index) + 2.5) / 12.0
		var surface: float = _surface_y(x, extent.y)
		if surface < 120.0:
			_fail("No safe native bearing column for fleet spawn")
			break
		var point := Vector2(x, surface - 100.0)
		spawns.append(_json(point))
		if not runtime.spawn_vehicle(definition.duplicate(true), point):
			_fail("Fleet spawn refused: " + str(runtime.last_error))
			break
	if not runtime.select_vehicle(0): _fail("Primary machine selection refused")
	if loaded and architecture != "raycast_virtual":
		for member: Dictionary in runtime.fleet:
			if not member.vehicle.set_ballast(2.0): _fail("Legacy authored ballast admission refused")
	report.spawn_positions = spawns
	report.cold.fleet_spawn_ms = float(Time.get_ticks_usec() - started) / 1000.0
	report.initial_population = _population()
	if int(report.initial_population.members.size()) != int(spec.machines): _fail("Requested fleet population was not constructed")
	if loaded:
		for member: Dictionary in report.initial_population.members:
			if not is_equal_approx(float(member.ballast_mass), 2.0): _fail("Requested actual ballast mass is absent")
	runtime.set_view(Rect2i(0, maxi(0, int(extent.y * 0.70) - 220), 512, 288))
	runtime.set_paused(true)
	report.memory.activated_godot_static_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	if not report.failures.is_empty():
		_finish()
		return
	await process_frame
	var initial_counts: Dictionary = _counts()
	_phase("settle")
	for index: int in range(int(spec.settle_steps)):
		var cold: Dictionary = _step({"brake": true}, false)
		if index == 0:
			report.cold.first_semantic_call_ms = cold.full_call_ms
			if report.has("authored_primary_spawn"):
				var authored := Vector2(float(report.authored_primary_spawn[0]), float(report.authored_primary_spawn[1]))
				if Vector2(cold.observation.position).distance_to(authored) > 10.0:
					_fail("Authored initial pose did not survive the first actual semantic step")
		if not report.failures.is_empty(): break
		if (index + 1) % 60 == 0: await process_frame
	var input: Dictionary = {"brake": true} if str(spec.mode) == "idle" else {"drive": float(spec.drive)}
	_phase("warmup")
	for _index: int in range(int(spec.warmup_steps)):
		if not report.failures.is_empty(): break
		_step(input, false)
	if not report.failures.is_empty():
		report.total_counts = _difference(_counts(), initial_counts)
		_finish()
		return
	report.settled_population = _population()
	report.memory.settled_godot_static_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	for key: String in STAGES: report.samples[key] = []
	for key: String in ["full_call_ms", "crop_wall_ms", "position_x", "speed_x", "contacts", "active_native_blocks", "colliders", "soil_history_columns", "soil_examinations", "soil_moves", "soil_metrics_incomplete", "soil_work_limited"]:
		report.samples[key] = []
	var measured_before: Dictionary = _counts()
	var start_position: Vector2 = runtime.observation().position
	var measurement_started: int = Time.get_ticks_usec()
	_phase("measure")
	for index: int in range(int(spec.steps)):
		var observed: Dictionary = _step(input, true)
		if not report.failures.is_empty(): break
		if int(spec.crop_every) > 0 and (index + 1) % int(spec.crop_every) == 0:
			var position: Vector2 = observed.observation.position
			runtime.set_view(Rect2i(Vector2i(position) - Vector2i(180, 144), Vector2i(512, 288)))
			var crop_started: int = Time.get_ticks_usec()
			if not runtime.refresh_render(false): _fail("Ordinary cropped presentation update refused")
			report.samples.crop_wall_ms.append(float(Time.get_ticks_usec() - crop_started) / 1000.0)
		if (index + 1) % 60 == 0: await process_frame
	report.measurement_wall_ms = float(Time.get_ticks_usec() - measurement_started) / 1000.0
	report.measured_counts = _difference(_counts(), measured_before)
	report.total_counts = _difference(_counts(), initial_counts)
	for owner: String in ["semantic", "native", "rapier"]:
		if int(report.measured_counts[owner]) != int(spec.steps): _fail("Incomplete measured " + owner + " progress")
	report.final_population = _population()
	report.final_observation = _json(runtime.observation())
	report.memory.final_godot_static_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var final_position: Vector2 = runtime.observation().position
	report.motion = {"start": _json(start_position), "end": _json(final_position), "net_x": final_position.x - start_position.x,
		"one_controlled_machine": true, "unattended_machines": int(spec.machines) - 1}
	if str(spec.mode) != "idle" and float(report.motion.net_x) < 5.0:
		report.warnings.append("Requested drive completed but selected machine advanced less than five cells; retain traversal limitation.")
	if report.samples.position_x.size() >= 60:
		var tail: float = float(report.samples.position_x[-1]) - float(report.samples.position_x[-60])
		report.motion.last_60_steps_x = tail
		if str(spec.mode) != "idle" and absf(tail) < 1.0: report.warnings.append("Selected machine stalled in final sixty measured steps.")
	_finish()
