extends SceneTree

# Optional native-only observation, never a framebuffer capture or a CI gate.
# Run with the admitted extension and pinned Godot, from the ordinary project:
# godot --headless --audio-driver Dummy --path godot \
#   --script res://tests/observe_material_gameplay_living.gd
# MIG001_LIVING_OUTPUT selects the receipt directory. MIG001_SOURCE_REVISION
# labels the checked-out source. MIG001_LIVING_CONTROL=1 skips interventions.
# MIG001_LIVING_SCENE restricts the run to one of the two supported scene IDs.
# MIG001_LIVING_PLANES=1 retains optional raw material-ID diagnostic tiles.
# MIG001_LIVING_PROVIDER may select an absolute provider in an isolated source
# worktree; its actual path and digest are recorded, never inferred from HEAD.

const DEFAULT_PROVIDER := "res://scripts/material_gameplay_living_scenes.gd"
const OBSERVER_PATH := "res://tests/observe_material_gameplay_living.gd"
const FOUNDATION := "521cf16d94e16e49811fd4707556b96fcc642c36"
const SCENES := ["mig001_living_ruin", "mig001_fungal_hollow"]
const SAMPLE_TICKS := [0, 256, 1024, 4096, 4352, 5120, 8192]
const SIZE := Vector2i(1024, 512)
const WALL_BUDGET_USEC := 900000000

var provider: Variant
var provider_path := DEFAULT_PROVIDER
var output := ""
var control := false
var save_planes := false
var current_key := ""
var policy := PackedInt32Array()
var trials: Array = []
var receipt: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func save_result() -> void:
	var file := FileAccess.open(output.path_join("results.json"), FileAccess.WRITE)
	if file == null:
		push_error("Cannot write native observation receipt: " + output)
		quit(2)
		return
	receipt.trials = trials
	file.store_string(JSON.stringify(receipt, "\t"))

func sample(world: Variant, label: String) -> Dictionary:
	var counts: Array = []
	counts.resize(198)
	counts.fill(0)
	var water: int = 0
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var status: Dictionary = {}
	for x: int in [0, 512]:
		var snapshot: Dictionary = world.diagnostic_snapshot(Vector2i(x, 0), Vector2i(512, 512))
		if not snapshot.has("cells"):
			return {"error":"missing snapshot", "native_error":world.get_last_tick_error()}
		digest.update(snapshot.cells)
		if save_planes and int(snapshot.completed_ticks) in [0, 4096, 8192]:
			var name := "%s_%d_%s_x%d.bin" % [current_key, int(snapshot.completed_ticks), label, x]
			var plane := FileAccess.open(output.path_join(name), FileAccess.WRITE)
			if plane != null:
				plane.store_buffer(snapshot.cells)
		for id: int in range(198):
			counts[id] = int(counts[id]) + int(snapshot.counts[id])
		water += int(snapshot.water_mass)
		status = snapshot
	var nonzero: Dictionary = {}
	var megaflora: int = 0
	for id: int in range(198):
		if counts[id] != 0:
			nonzero[str(id)] = counts[id]
		if id >= 167:
			megaflora += int(counts[id])
	return {"label":label, "completed_tick":status.completed_ticks,
		"attempted_tick":status.attempted_ticks, "failed":status.failed,
		"counts":nonzero, "megaflora_cells":megaflora,
		"occupied_cells":SIZE.x * SIZE.y - int(counts[0]),
		"water_state_a_sum":water, "material_planes_sha256":digest.finish().hex_encode(),
		"native_state_hash":status.hash, "physical_state_hash":world.get_physical_state_hash(),
		"active_chunks":status.active_chunks, "last_tick_scanned_cells":world.get_scanned_last_tick(),
		"last_tick_active_blocks":world.get_active_blocks_last_tick(),
		"last_tick_native_ms":world.get_simulation_time_ms()}

func run_trial(id: String, repeat: int) -> bool:
	current_key = id + ("_control" if control else "_intervention") + "_repeat" + str(repeat)
	var setup: Dictionary = provider.create(id, policy)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var trial := {"scenario_id":id, "repeat":repeat, "control_without_intervention":control,
		"scenario_metadata":provider.metadata(id), "workers":1, "wave_flow":true,
		"liquid_policy":Array(policy), "full_simulation_window":[0, 0, SIZE.x, SIZE.y],
		"native_seed":"No separately configurable World seed in diagnostic_reset; native coordinate/tick streams use admitted source defaults.",
		"samples":[], "native_step_ms":[], "interventions":[], "status":"running"}
	trials.append(trial)
	if not world.diagnostic_reset({"workers":1, "extent":SIZE, "liquid_policy":policy, "wave_flow":true}):
		trial.status = "construction_failed"
		trial.error = world.get_last_tick_error()
		save_result()
		return false
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO, SIZE, 0, 0)
	for edit: Array in setup.edits:
		if not world.diagnostic_fill_rect(Vector2i(edit[0], edit[1]), Vector2i(edit[2], edit[3]), edit[4]):
			trial.status = "installation_failed"
			trial.error = world.get_last_tick_error()
			save_result()
			return false
	trial.wave_status = world.get_wave_flow_status()
	trial.primitive_status = world.get_material_primitives_configuration()
	var start_wall: int = Time.get_ticks_usec()
	var native_sum_ms: float = 0.0
	var samples: Array = trial.samples
	var definitions: Array = [] if control else provider.interventions(id)
	var targets: Array = SAMPLE_TICKS.duplicate()
	for definition: Dictionary in definitions:
		if not targets.has(int(definition.at_tick)):
			targets.append(int(definition.at_tick))
	targets.sort()
	samples.append(sample(world, "initial"))
	print("MIG001_NATIVE ", current_key, " tick=0 living=", samples.back().get("megaflora_cells", -1))
	save_result()
	for target: int in targets:
		if target == 0:
			continue
		var timings: Array[float] = []
		var previous_tick: int = world.get_tick_index()
		while int(world.get_tick_index()) < target:
			var begin: int = Time.get_ticks_usec()
			var okay: bool = world.simulation_tick()
			var elapsed: float = float(Time.get_ticks_usec() - begin) / 1000.0
			native_sum_ms += elapsed
			timings.append(elapsed)
			if not okay or Time.get_ticks_usec() - start_wall > WALL_BUDGET_USEC:
				trial.status = "native_failure" if not okay else "wall_budget_incomplete"
				trial.error = world.get_last_tick_error()
				samples.append(sample(world, trial.status))
				save_result()
				return false
		timings.sort()
		trial.native_step_ms.append({"from_tick":previous_tick, "to_tick":target,
			"samples":timings.size(), "p50":timings[timings.size() / 2],
			"p95":timings[mini(timings.size() - 1, int(timings.size() * 0.95))], "max":timings.back()})
		var due: Array = []
		for definition: Dictionary in definitions:
			if int(definition.at_tick) == target:
				due.append(definition)
		var snapshot: Dictionary = sample(world, "before_intervention" if not due.is_empty() else "evolved")
		samples.append(snapshot)
		if snapshot.has("error"):
			trial.status = "snapshot_failed"
			save_result()
			return false
		print("MIG001_NATIVE ", current_key, " tick=", target,
			" living=", snapshot.megaflora_cells, " water=", snapshot.water_state_a_sum)
		for definition: Dictionary in due:
			var applied := true
			for edit: Array in definition.edits:
				applied = bool(world.diagnostic_fill_rect(Vector2i(edit[0], edit[1]), Vector2i(edit[2], edit[3]), edit[4])) and applied
			trial.interventions.append({"definition":definition, "actual_tick":world.get_tick_index(), "applied":applied})
			if not applied:
				trial.status = "intervention_failed"
				trial.error = world.get_last_tick_error()
				save_result()
				return false
		if not due.is_empty():
			samples.append(sample(world, "immediate_after_intervention"))
		trial.total_native_call_ms = native_sum_ms
		trial.wall_seconds = float(Time.get_ticks_usec() - start_wall) / 1000000.0
		save_result()
	trial.status = "completed"
	save_result()
	return true

func run() -> void:
	output = OS.get_environment("MIG001_LIVING_OUTPUT")
	if output.is_empty():
		output = ProjectSettings.globalize_path("user://material-gameplay-living-native")
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Cannot create native observation output directory: " + output)
		quit(2)
		return
	var requested_provider := OS.get_environment("MIG001_LIVING_PROVIDER")
	if not requested_provider.is_empty():
		provider_path = requested_provider
	provider = load(provider_path)
	if provider == null or not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"CyberDemoBridge"):
		push_error("Observation requires the admitted native runtime and scenario provider; no fallback is used.")
		quit(2)
		return
	control = OS.get_environment("MIG001_LIVING_CONTROL") == "1"
	save_planes = OS.get_environment("MIG001_LIVING_PLANES") == "1"
	var native_path := "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	var native_sha := FileAccess.get_sha256(native_path) if FileAccess.file_exists(native_path) else "unrecorded: pass this platform's runtime identity with the receipt"
	var observer_path: String = get_script().resource_path
	receipt = {"scope":"Native diagnostic replay; no framebuffer, render FPS or owner-GPU evidence.",
		"foundation":FOUNDATION, "source_revision_label":OS.get_environment("MIG001_SOURCE_REVISION"),
		"provider_path":provider_path, "provider_sha256":FileAccess.get_sha256(provider_path),
		"observer_path":observer_path, "observer_sha256":FileAccess.get_sha256(observer_path),
		"native_library_path":native_path, "native_sha256":native_sha,
		"godot":Engine.get_version_info(), "platform":OS.get_name(),
		"performance_scope":"One native adapter call per completed tick; timing includes that call and excludes census, receipt I/O and initial installation. Reported wall time additionally includes census and receipt I/O.",
		"actual_framebuffer_evidence":false, "control_without_intervention":control, "trials":trials}
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	policy = bridge.default_liquid_policy()
	var selected := OS.get_environment("MIG001_LIVING_SCENE")
	if not selected.is_empty() and not SCENES.has(selected):
		push_error("Unknown living observation scene: " + selected)
		quit(2)
		return
	var okay := true
	for id: String in SCENES:
		if not selected.is_empty() and id != selected:
			continue
		for repeat: int in [1, 2]:
			okay = run_trial(id, repeat) and okay
	print("MIG001_NATIVE_DONE ", output.path_join("results.json"))
	quit(0 if okay else 1)
