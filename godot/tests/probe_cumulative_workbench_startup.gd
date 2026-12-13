extends SceneTree

# Causal startup diagnostics only. Control arms intentionally suppress specified
# presentation passes; they are never cumulative gameplay admission evidence.
const Main = preload("res://scripts/main.gd")
const Scenarios = preload("res://scripts/workbench_mechanical_scenarios.gd")
var host: Control
var arm := "full"
var frames: Array[Dictionary] = []
var pending_frame: Dictionary = {}
var closing := false
var phases: Dictionary = {}

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	arm = OS.get_environment("CYBERSAND_STARTUP_DIAGNOSTIC_ARM")
	if arm.is_empty(): arm = "full"
	run.call_deferred()

func before_draw() -> void:
	if closing or not is_instance_valid(host) or frames.size() >= 3: return
	pending_frame = {"begin_usec":Time.get_ticks_usec(),"frame":Engine.get_process_frames(),
		"workbench_requested":host.shared_workbench != null,
		"installed":host.shared_workbench != null and not host.shared_workbench.applied.is_empty(),
		"pending_apply":not host.pending_microscenario_apply.is_empty(),
		"uploaded_world":host.last_uploaded_world_generation,
		"ambient_absent":host._ambient_sources_absent,
		"vapour_history_possible":host._vapour_history_possible,
		"glow_viewport_mode":host.glow_viewport.render_target_update_mode if is_instance_valid(host.glow_viewport) else -1,
		"vapour_modes":[],"world_visibility_layer":host.world_view.visibility_layer,
		"palette":CyberPaletteShader.provenance(host.world_shader.shader)}
	for viewport: SubViewport in host.vapour_trail_viewports:
		pending_frame.vapour_modes.append(viewport.render_target_update_mode)

func after_draw() -> void:
	if closing or pending_frame.is_empty(): return
	pending_frame["end_usec"] = Time.get_ticks_usec()
	pending_frame["submission_to_return_usec"] = int(pending_frame.end_usec)-int(pending_frame.begin_usec)
	frames.append(pending_frame)
	print("CUMULATIVE_STARTUP_DRAW ",JSON.stringify(pending_frame))
	pending_frame = {}

func run() -> void:
	if DisplayServer.get_name() == "headless" or arm not in ["full","no-effects","no-palette","no-presentation"]:
		print("CUMULATIVE_STARTUP_DIAGNOSTIC ",JSON.stringify({"ok":false,"reason":"actual graphical registered arm required","arm":arm}))
		quit(1);return
	root.size = Vector2i(1920,1080)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":Scenarios.create("authoring",bridge.default_liquid_policy()),
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false}})
	phases["begin_usec"] = Time.get_ticks_usec()
	var scene: PackedScene = load("res://main.tscn")
	phases["scene_loaded_usec"] = Time.get_ticks_usec()
	host = scene.instantiate()
	phases["instantiated_usec"] = Time.get_ticks_usec()
	if arm in ["no-effects","no-presentation"]:
		host.glow_enabled = false
		host.vapour_trail_enabled = false
	if arm in ["no-palette","no-presentation"]:
		# A zero canvas visibility layer suppresses this draw without changing
		# layout, camera extents, native settings or the material shader bytes.
		host.get_node("Layout/World").visibility_layer = 0
	RenderingServer.frame_pre_draw.connect(before_draw)
	RenderingServer.frame_post_draw.connect(after_draw)
	root.add_child(host)
	current_scene = host
	phases["main_ready_complete_usec"] = Time.get_ticks_usec()
	var deadline: int = int(phases.begin_usec)+60000000
	while Time.get_ticks_usec() < deadline:
		if frames.size() >= 3 and host.shared_workbench != null and not host.shared_workbench.applied.is_empty() \
			and host.pending_microscenario_apply.is_empty() and not host.shared_workbench.busy(): break
		await process_frame
	phases["observed_usec"] = Time.get_ticks_usec()
	var result := {"ok":frames.size() >= 3 and host.shared_workbench != null \
		and not host.shared_workbench.applied.is_empty() and host.pending_microscenario_apply.is_empty(),
		"arm":arm,"phases":phases,"frames":frames,"original_main_bound_msec":60000,
		"main_ready_within_bound":int(phases.main_ready_complete_usec)<=deadline,
		"first_three_draws_within_bound":not frames.is_empty() and int(frames.back().end_usec)<=deadline,
		"native_worker_failed":host.simulation_worker.has_failed(),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"probe_sha256":FileAccess.get_sha256(get_script().resource_path),
		"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),
		"renderer":RenderingServer.get_current_rendering_driver_name(),
		"production_owned_requested":OS.get_cmdline_user_args().has("--rapier-production-owned"),
		"gameplay_qualified":false,
		"scope":"matched actual Main startup diagnostic; controls alter presentation only, no gameplay or scientific admission"}
	closing = true
	RenderingServer.frame_pre_draw.disconnect(before_draw)
	RenderingServer.frame_post_draw.disconnect(after_draw)
	host.queue_free()
	host = null
	await process_frame
	await process_frame
	print("CUMULATIVE_STARTUP_DIAGNOSTIC ",JSON.stringify(result))
	quit(0 if result.ok and result.main_ready_within_bound and result.first_three_draws_within_bound else 1)
