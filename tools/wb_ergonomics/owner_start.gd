extends SceneTree
## One bounded startup observer. Disconnects when ready; ordinary play retains
## its existing Main, worker, actor, editing and publication owners.
const Setup = preload("res://scripts/workbench_setup.gd")
var host: Control
var scene: String = "ordinary"
var receipt: String = ""
var deadline: int = 0
var admitted: bool = false
var generation: int = -1
var ready_frames: int = 0

func _initialize() -> void:
	scene = OS.get_environment("CYBERSAND_WB_SCENE")
	if scene not in ["ordinary", "water512", "workshop", "diagnostics", "blueprint"]:
		push_error("Unknown ergonomics owner scene")
		quit(2)
		return
	receipt = OS.get_environment("CYBERSAND_WB_READY_RECEIPT")
	set_meta("cybersand_feature", "shared_workbench")
	_start.call_deferred()

func _start() -> void:
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	deadline = Time.get_ticks_msec() + 240000
	process_frame.connect(_poll)

func _ready_now() -> bool:
	if not is_instance_valid(host) or host.latest_snapshot == null or host.shared_workbench == null:
		return false
	return not host.shared_workbench.applied.is_empty() and host.pending_microscenario_apply.is_empty() \
		and host._pending_physical_candidate == null and host.worker_start_error == OK \
		and host.rapier_start_error == OK and host.last_uploaded_revision >= 0 \
		and host.last_uploaded_world_generation == host.latest_snapshot.physics_world_generation \
		and host.rapier_bridge.pending_hard_surface_chunks() == 0 \
		and (host.physical_actor_session == null or host._physical_terrain_ready)

func _poll() -> void:
	if Time.get_ticks_msec() > deadline:
		push_error("Workbench startup exceeded its 240-second observer bound")
		quit(3)
		return
	if is_instance_valid(host) and host.latest_snapshot != null and host.latest_snapshot.simulation_failed:
		push_error("Workbench native startup failed")
		quit(4)
		return
	if not _ready_now():
		ready_frames = 0
		return
	var ui: Control = host.shared_workbench
	if scene in ["water512", "workshop"] and not admitted:
		admitted = true
		generation = host.latest_snapshot.physics_world_generation
		var policy := PackedInt32Array(ui.applied.liquid_policy)
		var setup := Setup.water_evaluation(policy) if scene == "water512" else Setup.builtin(Setup.MIXED_ACTOR_LABEL, policy)
		if not ui.apply(setup, false, 0, false, false, {}, {}, false):
			push_error("Owner workload was refused: " + str(ui.message))
			quit(5)
		return
	if admitted and host.latest_snapshot.physics_world_generation <= generation:
		return
	ready_frames += 1
	if ready_frames < 3:
		return
	process_frame.disconnect(_poll)
	if scene in ["water512", "workshop"]:
		ui.set_camera(2)
	if scene in ["diagnostics", "blueprint"]:
		if not ui.workspace_layout.apply_preset("Diagnostics" if scene == "diagnostics" else "Architecture"):
			push_error("Owner workspace preset was refused")
			quit(7)
			return
	var data := {"schema":"wb-ergonomics-owner-ready-v1", "ready":true, "scene":scene,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"engine":Engine.get_version_info().string, "engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/" +
			("libcybersand_native.linux.x86_64.so" if OS.get_name() == "Linux" else "cybersand_native.windows.x86_64.dll")),
		"platform":OS.get_name(), "display":DisplayServer.get_name(),
		"adapter":RenderingServer.get_video_adapter_name(), "extent":[host.world_extent.x, host.world_extent.y],
		"actors":ui.applied.get("actors", []).size(), "world_generation":host.last_uploaded_world_generation,
		"native_tick":host.latest_snapshot.tick_index, "native_owner_healthy":not host.simulation_worker.has_failed(),
		"workspace_preset":ui.workspace_layout.preset,
		"netgraph_mode":ui.netgraph.presentation_mode(), "blueprint_enabled":ui.workspace_layout.blueprint.enabled,
		"netgraph_available":ui.get("netgraph") != null, "scope":"Ordinary integrated startup; physical owner evaluation pending"}
	if not receipt.is_empty():
		DirAccess.make_dir_recursive_absolute(receipt.get_base_dir())
		var file := FileAccess.open(receipt, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write startup receipt")
			quit(6)
			return
		file.store_string(JSON.stringify(data, "  ") + "\n")
		file.close()
	print("WB_ERGONOMICS_READY ", JSON.stringify(data))
	if OS.get_environment("CYBERSAND_WB_SMOKE") == "1":
		_finish.call_deferred()

func _finish() -> void:
	for index: int in range(12):
		await process_frame
	host.queue_free()
	await process_frame
	await process_frame
	quit(0)
