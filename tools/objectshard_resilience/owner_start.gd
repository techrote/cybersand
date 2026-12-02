extends SceneTree

# Observe the actual ordinary Main route selected by the shipped explicit M4
# shortcut. No test fixture, physics replacement or synthetic native receipt is
# used here. Initial authored state stays paused for the owner.
var app: Control
var scene_name: String = ""
var receipt_path: String = ""
var deadline_msec: int = 0
var ready_frames: int = 0
var ordinary: bool = false

func _initialize() -> void:
	scene_name = OS.get_environment("CYBERSAND_FINAL_SCENE").trim_prefix("m4-")
	ordinary = scene_name == "ordinary"
	receipt_path = OS.get_environment("CYBERSAND_PLAYABILITY_OWNER_RECEIPT")
	if scene_name not in ["ordinary","tower","owner_tower","resilience_lava","resilience_water","mixed","editing_yard", \
		"structural_cut","fragment_garden","granular_release","repeated_destruction","population_12"] \
		or receipt_path.is_empty() \
		or (not ordinary and "--objectshard-m4-workbench" not in OS.get_cmdline_user_args()) \
		or (ordinary and ("--workbench" not in OS.get_cmdline_user_args() or "--objectshard-m4-workbench" in OS.get_cmdline_user_args())):
		push_error("OBJECTSHARD_RESILIENCE invalid explicit startup request")
		quit(2)
		return
	if ordinary:
		if OS.get_environment("CYBERSAND_PLAYABILITY_TASK_COMPLETION_BARRIER") != "0":
			push_error("OBJECTSHARD_RESILIENCE ordinary package has no selected task-completion treatment")
			quit(2)
			return
		ProjectSettings.set_setting("cybersand/pubpres_task_completion_barrier",false)
	set_meta("cybersand_feature","shared_workbench")
	_start.call_deferred()

func _start() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	deadline_msec = Time.get_ticks_msec()+240000
	process_frame.connect(_poll)

func _poll() -> void:
	if Time.get_ticks_msec() > deadline_msec:
		push_error("OBJECTSHARD_RESILIENCE ordinary structural startup timed out")
		quit(3)
		return
	if app == null or app.latest_snapshot == null or app.shared_workbench == null: return
	if app.latest_snapshot.simulation_failed or app.simulation_worker.has_failed():
		push_error("OBJECTSHARD_RESILIENCE native owner failed during startup")
		quit(4)
		return
	var bench: Control = app.shared_workbench
	var runtime: RefCounted = app.object_shard_m4_runtime
	if runtime == null: return
	if ordinary and (runtime.enabled or bench.object_shard_m4_port.enabled):
		push_error("OBJECTSHARD_RESILIENCE ordinary startup unexpectedly enabled Structures")
		quit(6)
		return
	if bench.applied.is_empty() or bench.busy() or (not ordinary and bench._object_shard_scene != scene_name) \
		or not app.pending_microscenario_apply.is_empty() or app._pending_physical_candidate != null \
		or (not ordinary and (not runtime.enabled or not bench.object_shard_m4_port.enabled)) \
		or app.worker_start_error != OK or app.rapier_start_error != OK \
		or app.last_uploaded_revision < 0 or app.last_uploaded_world_generation < 0 \
		or app.rapier_bridge.pending_hard_surface_chunks() != 0:
		ready_frames = 0
		return
	ready_frames += 1
	if ready_frames < 2: return
	var receipt := {"schema":"objectshard-resilience-owner-start-v1","ready":true,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"scene":scene_name,"process_id":OS.get_process_id(),"platform":OS.get_name(),
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
			if OS.get_name()=="Linux" else "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"rapier_sha256":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
			if OS.get_name()=="Linux" else "res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"),
		"main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"project_sha256":FileAccess.get_sha256("res://project.godot"),
		"authored_setup_sha256":JSON.stringify(bench.applied).sha256_text(),
		"world_generation":app.last_uploaded_world_generation,"material_revision":app.last_uploaded_revision,
		"render_serial":app.last_uploaded_render_snapshot_serial,"paused":app.paused,
		"structural_enabled":runtime.enabled,"structural_attached":runtime.diagnostics().get("attached",false),
		"structural_recording":app.object_shard_m4_probe.enabled,"gameplay_recording":app._owner_gameplay != null,
		"material_publication":app.material_publication_status(),
		"actor_authority":app.workbench_actor_authority(),
		"renderer":RenderingServer.get_current_rendering_driver_name(),
		"display_server":DisplayServer.get_name(),"render_thread_inline":RenderingServer.is_on_render_thread(),
		"physical_acceptance":"HOLD",
		"scope":"Actual authored structural Workbench admission; body motion and physical acceptance are separate."}
	var writer := FileAccess.open(receipt_path,FileAccess.WRITE)
	if writer == null:
		push_error("OBJECTSHARD_RESILIENCE could not write startup receipt")
		quit(5)
		return
	writer.store_string(JSON.stringify(receipt,"  ")+"\n")
	writer.close()
	process_frame.disconnect(_poll)
	print("OBJECTSHARD_RESILIENCE_OWNER_READY ",JSON.stringify(receipt))
	if OS.get_environment("CYBERSAND_PLAYABILITY_OWNER_QUIT_AFTER_READY") == "1": quit()
