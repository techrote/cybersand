extends SceneTree

# Exercise a live shared Workbench. Switching appearance must retain the exact
# native World, immutable material image and catalogue/program bytes. Actual
# WebGL rendering and throughput are measured by the separate browser fixture.
const Controls = preload("res://tests/support/web_owner_controls.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error("MATERIAL_PRESENTATION_QUALITY: " + message)

func _run() -> void:
	Controls.configure(self)
	Selector.set_quality("efficient")
	set_meta("cybersand_feature", "shared_workbench")
	var host: Control = load("res://main.tscn").instantiate()
	host.glow_enabled = false
	host.vapour_trail_enabled = false
	var original_budget: int = Engine.max_physics_steps_per_frame
	var original_tick_rate: int = Engine.physics_ticks_per_second
	root.add_child(host)
	var deadline := Time.get_ticks_msec() + 30000
	while (host.shared_workbench == null or host.shared_workbench.applied.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(host.shared_workbench != null and not host.shared_workbench.applied.is_empty(), "ordinary native Workbench ready")
	check(host.worker_start_error == OK and host.simulation_worker.is_synchronous_owner(), "real synchronous native owner")
	check(host.material_presentation_quality == "efficient" and not host.glow_enabled and not host.vapour_trail_enabled,
		"initial Efficient mode has explicit effect state")
	check(host.set_material_presentation_quality("detailed") and not host.glow_enabled and not host.vapour_trail_enabled,
		"first Detailed selection preserves pre-ready effect preferences")
	host.set_vapour_trail_enabled(true)
	host.set_process(false)
	host.set_physics_process(false)
	var worker: RefCounted = host.simulation_worker
	var authority: String = worker._world.get_physical_state_hash()
	var image: Texture2D = host.texture
	var revision: int = host.last_uploaded_revision
	var catalogue: PackedByteArray = host.material_appearance_lut.get_image().get_data()
	var program: PackedByteArray = host.material_appearance_program.get_image().get_data()
	host.set_glow_enabled(false)
	check(host.set_material_presentation_quality("efficient"), "explicit efficient appearance admitted")
	check(host.material_presentation_quality == "efficient", "visible mode reflects selection")
	check(Selector.provenance(host.world_shader.shader).quality == "efficient", "actual shared palette uses efficient variant")
	check(Selector.provenance(host.world_shader.shader).source_bound, "variant remains bound to shared palette source")
	check(not host.glow_enabled and not host.vapour_trail_enabled, "optional glow and afterimage disabled")
	check(host.texture == image and host.last_uploaded_revision == revision, "appearance does not replace or republish material authority")
	check(host.simulation_worker == worker and worker._world.get_physical_state_hash() == authority, "exact native physical authority unchanged")
	check(host.material_appearance_lut.get_image().get_data() == catalogue, "all current catalogue colours retained")
	check(host.material_appearance_program.get_image().get_data() == program, "material condition/program response retained")
	check(not host.set_material_presentation_quality("unknown") and host.material_presentation_quality == "efficient", "unknown mode refuses without mutation")
	check(host.set_material_presentation_quality("detailed"), "detailed appearance can be restored")
	check(not host.glow_enabled and host.vapour_trail_enabled, "previous detailed effect choices restored")
	check(Selector.provenance(host.world_shader.shader).quality == "detailed", "restoration resolves original source variant")
	check(host.texture == image and worker._world.get_physical_state_hash() == authority, "restoration preserves exact material/native identity")
	check(host.find_child("MaterialPresentationQuality", true, false) is OptionButton, "ordinary shared toolbar exposes appearance choice")
	check(host.set_browser_catchup_budget(2) and Engine.max_physics_steps_per_frame == 2, "synchronous owner exposes bounded responsive catch-up")
	check(not host.set_browser_catchup_budget(3) and Engine.max_physics_steps_per_frame == 2, "unknown catch-up budget refuses")
	check(Engine.physics_ticks_per_second == original_tick_rate and worker._world.get_physical_state_hash() == authority,
		"catch-up policy changes no fixed tick quantum or native authority")
	host.free()
	await process_frame
	check(not worker.execution_owner_status().running, "normal Main retirement closes owner")
	check(Engine.max_physics_steps_per_frame == original_budget, "Main retirement restores predecessor pacing budget")
	print("MATERIAL_PRESENTATION_QUALITY ", JSON.stringify({"checks":checks,"failures":failures,
		"scope":"real native shared Workbench authority and appearance switching; no graphical throughput claim"}))
	quit(0 if failures.is_empty() else 1)
