extends SceneTree

# Real ordinary Workbench and native/Rapier owners. The --wb-before route uses
# only accepted public controls, so this same apparatus captures unchanged main.
# No native or presentation values are substituted by this fixture.
const Setup = preload("res://scripts/workbench_setup.gd")
var host: Control
var bench: Control
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
var before := false
var screenshots: Array[String] = []
var metrics: Dictionary = {}
var initial_scale_size: Vector2i
var initial_scale_mode: int
var initial_scale_factor: float


func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads", 2)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="): output = argument.trim_prefix("--wb-evidence=")
		if argument == "--wb-before": before = true
	run.call_deferred()


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WB_WORKSPACE: " + label)
	return value


func until(predicate: Callable, label: String, limit_ms: int = 120000) -> bool:
	var deadline: int = Time.get_ticks_msec() + limit_ms
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return check(true, label)
		await process_frame
	return check(false, label + " / " + str(bench.message if is_instance_valid(bench) else "opening"))


func installed() -> bool:
	return is_instance_valid(host) and is_instance_valid(bench) and not bench.applied.is_empty() \
		and not bench.busy() and host.pending_microscenario_apply.is_empty() \
		and host.latest_snapshot != null and host.latest_snapshot.render_world_generation > 0 \
		and host.tower_context.get("liquid_construction_receipt", {}).get("kind", "") == "applied_run"


func settled() -> bool:
	if not installed() or not host.paused: return false
	var state: Dictionary = host.simulation_worker.paint_state()
	return bool(state.get("paused", false)) and not bool(state.get("busy", false)) \
		and not bool(state.get("legacy_busy", false)) and not bool(state.get("transition_busy", false))


func frames(count: int = 8) -> void:
	for index: int in count: await process_frame


func capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(output)
	await RenderingServer.frame_post_draw
	var filename: String = "workspace-" + label + ".png"
	if check(root.get_texture().get_image().save_png(output.path_join(filename)) == OK,
			"actual graphical framebuffer captured: " + filename): screenshots.append(filename)


func pointer(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	if control.get_window() != root: point += Vector2(control.get_window().position)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = true
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
	await process_frame
	event.pressed = false
	event.button_mask = 0
	root.push_input(event, true)
	await frames(3)


func key(code: Key, control: bool = false, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = control
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event.pressed = false
	root.push_input(event, true)
	await frames(3)


func install_fixture() -> bool:
	var data: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy), Vector2i(512, 512))
	Setup._box(data.edits, Vector2i(0, 420), Vector2i(512, 432), Setup.WALL)
	Setup._box(data.edits, Vector2i(44, 342), Vector2i(132, 349), Setup.WALL)
	Setup._box(data.edits, Vector2i(54, 349), Vector2i(60, 420), Setup.WALL)
	Setup._box(data.edits, Vector2i(116, 349), Vector2i(122, 420), Setup.WALL)
	Setup._box(data.edits, Vector2i(286, 370), Vector2i(294, 420), Setup.WALL)
	Setup._box(data.edits, Vector2i(438, 370), Vector2i(446, 420), Setup.WALL)
	Setup._box(data.edits, Vector2i(294, 389), Vector2i(438, 420), Setup.WATER)
	Setup._box(data.edits, Vector2i(178, 366), Vector2i(228, 420), Setup.SAND)
	# Thin material and empty one-cell slots exercise grid/detail readability.
	for index: int in 12:
		Setup._box(data.edits, Vector2i(170 + index * 4, 278), Vector2i(172 + index * 4, 306), Setup.WALL)
	data.actors = [Setup.instance(Setup.Fleet.stable_id(0), 1, Vector2(88, 270)),
		Setup.instance("runner", 2, Vector2(242, 370)),
		Setup.instance(Setup.BARREL, 3, Vector2(364, 350))]
	data.selected = 1
	data.next_id = 4
	if not check(bench.apply(data), "representative native materials and three physical actors admitted"): return false
	if not await until(settled, "512-cell fixture installed and paused"): return false
	bench._name.text = "workspace-evaluation"
	bench._camera.select(0)
	bench._zoom = 1
	bench._set_view(Vector2(16, 160), Vector2i(480, 270))
	await frames(30)
	return true


func run() -> void:
	# Observe the real ordinary startup policy. Older captures forced an
	# unscaled fixture and therefore did not qualify the shipped window reflow.
	initial_scale_size = root.content_scale_size
	initial_scale_mode = root.content_scale_mode
	initial_scale_factor = root.content_scale_factor
	root.size = Vector2i(1440, 900)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool: return is_instance_valid(host.shared_workbench), "ordinary Workbench mounted"):
		finish(); return
	bench = host.shared_workbench
	if not before:
		check(root.content_scale_size == Vector2i.ZERO,
			"ordinary production Workbench owns window-sized reflow without a fixture override")
		check(root.content_scale_mode == initial_scale_mode and root.content_scale_factor == initial_scale_factor,
			"ordinary reflow preserves the existing scale mode and DPI factor")
	if not await until(settled, "ordinary initial native owner acknowledged") or not await install_fixture():
		finish(); return
	var prefix: String = "before" if before else "after"
	metrics[prefix + "_normal"] = layout_metrics()
	await capture(prefix + "-normal")
	root.size = Vector2i(1280, 720)
	await frames(20)
	if not before: check(root.get_visible_rect().size == Vector2(root.size), "1280-window controls use native window units")
	metrics[prefix + "_1280"] = layout_metrics()
	await capture(prefix + "-1280")
	root.size = Vector2i(960, 640)
	await frames(20)
	if not before: check(root.get_visible_rect().size == Vector2(root.size), "960-window controls reflow instead of shrinking a 1920 canvas")
	metrics[prefix + "_compact"] = layout_metrics()
	await capture(prefix + "-compact")
	root.size = Vector2i(1440, 900)
	await frames(20)
	if not before:
		await exercise_layout()
		await reflow_ownership_cases()
	finish()


func layout_metrics() -> Dictionary:
	return {"window": [root.size.x, root.size.y], "toolbar_height": bench.size.y,
		"viewport_size":[root.get_visible_rect().size.x, root.get_visible_rect().size.y],
		"content_scale_size":[root.content_scale_size.x, root.content_scale_size.y],
		"canvas_size": [host.world_view.size.x, host.world_view.size.y],
		"camera_origin": [host.camera_origin.x, host.camera_origin.y],
		"camera_size": [host.current_view_size.x, host.current_view_size.y],
		"native_generation": host.latest_snapshot.render_world_generation,
		"native_tick": host.latest_snapshot.tick_index,
		"actors": bench.applied.actors.size()}


func exercise_layout() -> void:
	# Candidate-specific controls are tested after the common before/after
	# capture. This file can still be executed against accepted main.
	var layout: Variant = bench.get("workspace_layout")
	if not check(is_instance_valid(layout), "workspace layout controller exists"): return
	var native_before: Dictionary = host.simulation_worker.paint_state()
	var authored_before: Dictionary = bench.applied.duplicate(true)
	var origin_before: Vector2 = host.camera_origin
	var size_before: Vector2i = host.current_view_size
	var original_lut: Texture2D = host.world_shader.get_shader_parameter("material_lut")
	check(not layout.collapsed and layout.shelf.is_visible_in_tree(), "control shelf starts expanded")
	check(not layout.blueprint.enabled and not layout.blueprint.visible, "blueprint remains opt-in and absent on ordinary startup")
	check(layout.collapse_button.focus_mode == Control.FOCUS_ALL, "persistent restore accepts keyboard focus")
	check(layout.tabs.get_tab_count() == 3, "existing controls have three discoverable groups")
	var old_menu := false
	for button: Node in bench.find_children("*", "Button", true, false):
		if str(button.text) == "Menu [F2]": old_menu = true
	check(not old_menu, "hazardous visible Menu F2 button is removed")
	await pointer(layout.collapse_button)
	check(layout.collapsed and not layout.shelf.visible, "actual mouse click collapses controls")
	check(layout.collapse_button.is_visible_in_tree() and layout.stop_button.is_visible_in_tree() \
		and layout.commands_button.is_visible_in_tree() and bench._status.is_visible_in_tree(),
		"restore, Stop, Commands and status remain visible while collapsed")
	check(host.camera_origin == origin_before and host.current_view_size == size_before, "collapse preserves the requested camera")
	metrics["after_collapsed"] = layout_metrics()
	check(float(metrics.after_collapsed.canvas_size[1]) > float(metrics.after_normal.canvas_size[1]) + 30.0,
		"collapse reclaims a material amount of canvas height")
	await capture("after-collapsed")
	root.size = Vector2i(960, 640)
	await frames(12)
	check(layout.collapse_button.get_global_rect().end.x < root.size.x and host.world_view.size.y >= 180.0,
		"compact collapsed window retains restore and useful canvas")
	check(layout.commands_button.is_visible_in_tree() and layout.commands_button.get_global_rect().end.x < root.size.x,
		"compact collapsed strip retains the visible Commands control")
	await key(KEY_F1, true)
	check(not layout.collapsed and layout.shelf.is_visible_in_tree(), "Ctrl+F1 restores controls through actual key routing")
	root.size = Vector2i(1440, 900)
	await frames(12)
	for index: int in 3:
		layout.tabs.current_tab = index
		await frames(5)
		check(host.world_view.size.y >= 180.0 and bench.size.x <= root.size.x,
			"group %d respects bounded toolbar and canvas dimensions" % index)
	check(layout.blueprint_toggle.is_visible_in_tree(), "optional blueprint is discoverable in Tools and settings")
	await capture("after-tools")
	await pointer(layout.blueprint_toggle)
	await frames(8)
	check(layout.blueprint.enabled and layout.blueprint.visible, "real checkbox activates the presentation-only blueprint")
	check(bench.strata == null, "ordinary blueprint creates no Strata controller or decorative native Worlds")
	check(layout.blueprint.mouse_filter == Control.MOUSE_FILTER_IGNORE \
		and layout.blueprint.show_behind_parent, "blueprint cannot capture input and draws behind Play")
	var transparent: Texture2D = host.world_shader.get_shader_parameter("material_lut")
	var source_image: Image = original_lut.get_image()
	var expected: Image = source_image.duplicate()
	for x: int in expected.get_width():
		var colour: Color = expected.get_pixel(x, 0)
		colour.a = 0.0
		expected.set_pixel(x, 0, colour)
	check(transparent != original_lut and transparent.get_image().get_data() == expected.get_data(),
		"accepted Strata palette seam changes only Empty alpha; every material texel is preserved")
	layout.tabs.current_tab = 0
	await frames(6)
	for zoom: int in 3:
		bench._zoom = zoom
		bench._set_view(Vector2(16, 160), bench.ZOOMS[zoom])
		await frames(8)
		check(layout.blueprint.statistics().line_count > 0 and layout.blueprint.statistics().line_count <= 256,
			"blueprint has bounded visible grid lines at zoom %d" % zoom)
		await capture("after-blueprint-zoom%d" % zoom)
	bench._zoom = 1
	bench._set_view(origin_before, size_before)
	await frames(8)
	metrics["blueprint"] = layout.blueprint.statistics()
	layout.blueprint.set_enabled(false)
	await frames(6)
	check(host.world_shader.get_shader_parameter("material_lut") == original_lut,
		"disabling blueprint restores the exact original palette object")
	check(not layout.blueprint.is_processing() and not layout.blueprint.visible,
		"disabled blueprint has no recurring callback or draw")
	# A later Materials/palette owner wins over an adapter's earlier reference.
	var replacement_image: Image = source_image.duplicate()
	replacement_image.set_pixel(3, Setup.WALL, Color(0.3, 0.5, 0.7, 1.0))
	var replacement: ImageTexture = ImageTexture.create_from_image(replacement_image)
	layout.blueprint.set_enabled(true)
	host.world_shader.set_shader_parameter("material_lut", replacement)
	await frames(4)
	var adapted_replacement: Texture2D = host.world_shader.get_shader_parameter("material_lut")
	check(adapted_replacement != replacement \
		and adapted_replacement.get_image().get_pixel(3, Setup.WALL) == replacement_image.get_pixel(3, Setup.WALL),
		"an external palette replacement retains its material colour while the grid is enabled")
	layout.blueprint.set_enabled(false)
	check(host.world_shader.get_shader_parameter("material_lut") == replacement,
		"grid disable restores the newer external palette, never its stale predecessor")
	host.world_shader.set_shader_parameter("material_lut", original_lut)
	check(bench.applied == authored_before, "layout and backdrop leave all authored fields unchanged")
	var native_after: Dictionary = host.simulation_worker.paint_state()
	for field: String in ["generation", "revision", "tick"]:
		check(native_after.get(field) == native_before.get(field), "layout and blueprint preserve native " + field)
	await strata_coexistence(layout, original_lut)
	await safe_navigation(layout)


func strata_coexistence(layout: Node, original_lut: Texture2D) -> void:
	var before_native: Dictionary = host.simulation_worker.paint_state()
	layout.blueprint.set_enabled(true)
	await frames(4)
	var strata: Node = bench.ensure_strata()
	if not check(strata.set_enabled(true), "existing Strata composition enables with the optional blueprint present"): return
	await frames(10)
	check(layout.blueprint.enabled and layout.blueprint.suspended_for_strata and not layout.blueprint.visible,
		"authored Strata backdrop takes priority without losing the grid preference")
	check(host.world_shader == strata.presenter._private_shader,
		"blueprint leaves the accepted active Strata shader alias untouched")
	check(strata.set_enabled(false), "existing Strata composition disables normally")
	await frames(10)
	check(layout.blueprint.visible and not layout.blueprint.suspended_for_strata,
		"grid preference resumes on the ordinary canvas after Strata disables")
	layout.blueprint.set_enabled(false)
	await frames(6)
	check(host.world_shader.get_shader_parameter("material_lut") == original_lut,
		"ordinary palette remains exact after blueprint and Strata interleaving")
	var after_native: Dictionary = host.simulation_worker.paint_state()
	check(after_native.generation == before_native.generation and after_native.revision == before_native.revision \
		and after_native.tick == before_native.tick, "Strata and blueprint presentation toggles preserve live Play authority")


func safe_navigation(layout: Node) -> void:
	var retained: Dictionary = bench.applied.duplicate(true)
	# Protected disclosure/confirmation owns F2 and layout shortcuts while open.
	bench._flatten_confirmation.popup_centered(Vector2i(550, 190))
	await frames(3)
	await key(KEY_F2)
	check(current_scene == host and not layout.exit_dialog.visible and bench._flatten_confirmation.visible,
		"F2 cannot replace a protected modal with the launcher confirmation")
	var was_collapsed: bool = layout.collapsed
	await key(KEY_F1, true)
	check(layout.collapsed == was_collapsed, "Ctrl+F1 cannot act through a protected modal")
	bench._flatten_confirmation.hide()
	await frames(3)
	await key(KEY_F2)
	check(current_scene == host and layout.exit_dialog.visible, "F2 now opens a deliberate confirmation without navigating")
	check(layout.exit_dialog.get_cancel_button().has_focus(), "Stay receives initial keyboard focus")
	check("not saved automatically" in layout.exit_dialog.dialog_text \
		and "Live simulation" in layout.exit_dialog.dialog_text, "launcher warning describes unsaved and live-state limits")
	# Native OS key events enter at the parent Window and are dispatched to the
	# embedded dialog. Calling dialog.push_input directly bypasses that route.
	await key(KEY_ESCAPE)
	check(current_scene == host and not layout.exit_dialog.visible and bench.applied == retained,
		"Escape stays in the same Workbench with authored data intact")
	check(bench.step_once(), "single-step owner transaction admitted for navigation race")
	var event := InputEventKey.new()
	event.keycode = KEY_F2
	event.pressed = true
	root.push_input(event, true)
	check(current_scene == host and not layout.exit_dialog.visible,
		"F2 refuses while a native single-step transaction is pending")
	if not await until(settled, "single-step finishes before explicit exit"): return
	await key(KEY_F2)
	check(layout.exit_dialog.visible, "settled source can request launcher confirmation again")
	# A source transaction arriving after confirmation must retire permission.
	check(bench.step_once(), "second real step starts after the dialog was shown")
	layout.exit_dialog.get_ok_button().pressed.emit()
	await frames(4)
	check(current_scene == host, "confirmation cannot bypass a newly pending native transaction")
	if not await until(settled, "second step finishes without scene replacement"): return
	await key(KEY_F2)
	check(layout.exit_dialog.visible, "final intentional exit is reviewable")
	await pointer(layout.exit_dialog.get_ok_button())
	await until(func() -> bool: return is_instance_valid(current_scene) \
		and current_scene.scene_file_path == "res://feature_launcher.tscn", "explicit confirmed exit reaches the feature launcher", 15000)
	check(root.content_scale_size == initial_scale_size,
		"normal confirmed scene exit restores the feature launcher's previous canvas size")
	check(root.content_scale_mode == initial_scale_mode and root.content_scale_factor == initial_scale_factor,
		"scene exit leaves unrelated scale mode and DPI settings unchanged")


func reflow_ownership_cases() -> void:
	# Real Window and real layout lifetime; only the second Workbench's
	# presentation-policy participant is isolated from a native simulation.
	var layout_script: Script = load("res://scripts/workbench_workspace_layout.gd")
	for old_exits_first: bool in [true, false]:
		var first: Node = layout_script.new()
		var second: Node = layout_script.new()
		root.add_child(first)
		first._claim_window_reflow(root)
		root.add_child(second)
		second._claim_window_reflow(root)
		var retiring: Node = first if old_exits_first else second
		var remaining: Node = second if old_exits_first else first
		retiring.queue_free()
		await frames(2)
		check(root.content_scale_size == Vector2i.ZERO,
			"overlapping Workbench retains reflow after %s owner exits" % ("old" if old_exits_first else "new"))
		remaining.queue_free()
		await frames(2)
		check(root.content_scale_size == initial_scale_size and not root.has_meta(layout_script.WINDOW_REFLOW_META),
			"last overlapping owner restores original launcher scale and removes its token")
	var first: Node = layout_script.new()
	root.add_child(first)
	first._claim_window_reflow(root)
	var external := Vector2i(1152, 648)
	root.content_scale_size = external
	first.queue_free()
	await frames(2)
	check(root.content_scale_size == external, "newer external window policy survives old Workbench exit")
	root.content_scale_size = initial_scale_size
	first = layout_script.new()
	var replacement: Node = layout_script.new()
	root.add_child(first)
	first._claim_window_reflow(root)
	root.content_scale_size = external
	root.add_child(replacement)
	replacement._claim_window_reflow(root)
	first.queue_free()
	await frames(2)
	check(root.content_scale_size == Vector2i.ZERO, "old owner cannot restore over a newer Workbench reflow token")
	replacement.queue_free()
	await frames(2)
	check(root.content_scale_size == external,
		"replacement Workbench restores the newer external policy instead of a stale original")
	root.content_scale_size = initial_scale_size


func finish() -> void:
	var report := {"schema": 1, "checks": checks, "failures": failures.size(), "errors": failures,
		"graphical": DisplayServer.get_name() != "headless", "before": before,
		"process_id": OS.get_process_id(), "godot": Engine.get_version_info(),
		"display": DisplayServer.get_name(), "screenshots": screenshots, "metrics": metrics}
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("workspace-layout.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "  "))
			file.close()
		else: check(false, "workspace report can be written")
	print("WB_WORKSPACE ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)


func observer_controls_absent() -> bool:
	for property: Dictionary in bench.get_property_list():
		if str(property.name) == "netgraph": return false
	for id: String in bench.actions.entries:
		if id.begins_with("telemetry."): return false
	return not bench.workspace_layout._menus.has("Telemetry")


