extends "res://tests/test_workbench_maintenance_layout.gd"

# Two separate OS processes share only an isolated user profile. The seed uses
# the production Workspace menu's explicit Save action; reopen observes the
# real Main/Workbench mount before making any preference setter call. The
# external qualification driver retains the closed seed file and binds reopen
# to its PID and SHA-256. This test never removes or overwrites an existing
# preference file in its seed phase.
const Preferences = preload("res://scripts/workbench_workspace_preferences.gd")
var phase := ""
var writer_process_id := 0
var expected_settings_file_sha256 := ""
var settings_file_sha256 := ""
var settings_file_sha256_before := ""
var expected: Dictionary = {}
var observed: Dictionary = {}
var startup_observed: Dictionary = {}
var native_invariants: Dictionary = {}
var explicit_save_via_menu := false
var preference_setter_calls := 0
var startup_restored := false
var start_ms := 0


func _initialize() -> void:
	start_ms = Time.get_ticks_msec()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-preferences-phase="):
			phase = argument.trim_prefix("--wb-preferences-phase=")
		if argument.begins_with("--wb-preferences-writer-pid="):
			writer_process_id = int(argument.trim_prefix("--wb-preferences-writer-pid="))
		if argument.begins_with("--wb-preferences-sha256="):
			expected_settings_file_sha256 = argument.trim_prefix("--wb-preferences-sha256=")
	expected = Preferences.defaults()
	expected.merge({"preset": "Architecture", "density": "compact", "text_scale": 130,
		"collapsed": true, "tab": 1, "blueprint": true, "grid_spacing": 16,
		"grid_coordinates": true, "grid_boundaries": true, "netgraph_mode": "micro",
		"navigation": {"pan_sensitivity": 2.0, "fine_zoom": true, "zoom_step": 1.5}}, true)
	super._initialize()


func run() -> void:
	check(phase in ["seed", "reopen"], "restart phase is explicit and supported")
	check(not output.is_empty(), "restart has an explicit evidence destination")
	check(Preferences.validate(expected).is_empty(), "prospective full-schema preferences are valid")
	var existing: bool = FileAccess.file_exists(Preferences.PATH)
	if existing: settings_file_sha256_before = FileAccess.get_sha256(Preferences.PATH)
	if phase == "seed":
		writer_process_id = OS.get_process_id()
		check(not existing, "seed requires a fresh isolated profile with no saved interface preferences")
	else:
		check(writer_process_id > 0 and writer_process_id != OS.get_process_id(),
			"reopen is a distinct OS process from the completed preference writer")
		check(expected_settings_file_sha256.length() == 64 and expected_settings_file_sha256.is_valid_hex_number(),
			"reopen requires the writer's externally captured closed-file SHA-256")
		check(existing and settings_file_sha256_before == expected_settings_file_sha256,
			"the reused profile contains the exact closed seed preference bytes before startup")
		var saved: Dictionary = Preferences.read()
		check(saved.get("ok", false) and saved.get("found", false) and saved.get("value", {}) == expected,
			"the externally bound saved input contains every expected preference")
	if not failures.is_empty():
		await finish()
		return

	initial_scale_size = root.content_scale_size
	initial_scale_mode = root.content_scale_mode
	initial_scale_factor = root.content_scale_factor
	root.size = Vector2i(1280, 720)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool: return is_instance_valid(host.shared_workbench),
			"ordinary production Workbench mounted in " + phase):
		await finish()
		return
	bench = host.shared_workbench
	var layout: Node = bench.workspace_layout
	if not check(is_instance_valid(layout) and is_instance_valid(bench.camera_navigation) \
		and observer_controls_absent(), "workspace/navigation consumers mounted without diagnostics"):
		await finish()
		return
	# This read precedes the seed setter and every reopen wait or UI action.
	# Reopen never calls apply_preferences/reload_preferences/configure itself.
	startup_observed = layout.preferences().duplicate(true)
	if phase == "reopen":
		observed = startup_observed.duplicate(true)
		startup_restored = observed == expected
		check(startup_restored, "production mount restores the complete saved schema before any test setter")
		check(preference_setter_calls == 0, "reopen does not manually apply or reload preferences")
	else:
		check(startup_observed == Preferences.defaults(), "fresh production startup retains the conservative defaults")
	if not await until(settled, "ordinary initial native owner acknowledged and paused in " + phase):
		await finish()
		return
	var authored: Dictionary = bench.applied.duplicate(true)
	var native: Dictionary = host.simulation_worker.paint_state()
	var origin: Vector2 = host.camera_origin
	var view: Vector2i = host.current_view_size
	if phase == "seed":
		preference_setter_calls += 1
		check(layout.apply_preferences(expected), "production settings API applies the prospectively chosen arrangement")
		await frames(8)
		check(not FileAccess.file_exists(Preferences.PATH), "session presentation changes do not implicitly save settings")
		await pointer(layout.workspace_menu)
		var popup: PopupMenu = layout.workspace_menu.get_popup()
		if check(popup.visible, "actual Workspace pointer action opens the production menu"):
			# Select the visible command itself. Historical parent submenu IDs
			# can overlap legacy action IDs, so the first matching ID is not an
			# adequate witness of which UI item the user actually activates.
			var index := -1
			for item: int in popup.item_count:
				if popup.get_item_text(item) == "Save interface preferences": index = item
			if check(index >= 0 and not popup.is_item_disabled(index), "explicit Save interface preferences command is available"):
				check(popup.get_item_id(index) == layout.MENU_SAVE_PREFERENCES,
					"the visible Save command owns the expected production action identity")
				popup.set_focused_item(index)
				await key(KEY_ENTER)
				explicit_save_via_menu = FileAccess.file_exists(Preferences.PATH) and not popup.visible
		check(explicit_save_via_menu, "keyboard activation of the real Save menu installs and closes the settings file")
		observed = layout.preferences().duplicate(true)
		if FileAccess.file_exists(Preferences.PATH):
			settings_file_sha256 = FileAccess.get_sha256(Preferences.PATH)
			expected_settings_file_sha256 = settings_file_sha256
	else:
		settings_file_sha256 = settings_file_sha256_before
	_verify_controls(layout)
	var saved: Dictionary = Preferences.read()
	check(saved.get("ok", false) and saved.get("found", false) and saved.get("value", {}) == expected,
		"closed saved settings read back as the complete expected schema in " + phase)
	check(settings_file_sha256.length() == 64 and settings_file_sha256 == FileAccess.get_sha256(Preferences.PATH),
		"settings bytes retain the acknowledged closed-file digest in " + phase)
	await frames(12)
	var after: Dictionary = host.simulation_worker.paint_state()
	native_invariants["authored_world"] = bench.applied == authored
	native_invariants["camera_origin"] = host.camera_origin == origin
	native_invariants["camera_view"] = host.current_view_size == view
	for field: String in ["generation", "revision", "tick"]:
		native_invariants[field] = native.get(field) == after.get(field)
	for field: String in native_invariants:
		check(native_invariants[field], "interface persistence preserves paused authority and camera: " + field)
	check(layout.preferences() == observed, "restored or explicitly saved presentation remains stable after initial frames")
	await capture("preferences-" + phase)
	await finish()


func _verify_controls(layout: Node) -> void:
	check(observed == expected, "observed preference schema exactly matches the prospective arrangement")
	check(layout.preset == "Architecture", "saved workspace preset is restored")
	check(layout.density == "compact", "saved compact density is restored")
	check(layout.text_scale == 130 and bench.theme.default_font_size == 17,
		"saved 130-percent interface text scale is applied to the actual theme")
	check(root.content_scale_mode == initial_scale_mode and root.content_scale_factor == initial_scale_factor,
		"interface text scale preserves the operating-system window scaling policy")
	check(layout.collapsed and not layout.shelf.visible and layout.tabs.current_tab == 1,
		"saved collapsed shelf and selected control group are restored")
	check(layout.collapse_button.is_visible_in_tree() and layout.workspace_menu.is_visible_in_tree(),
		"persisted collapsed presentation retains visible recovery controls")
	check(layout.blueprint.enabled and layout.blueprint.grid_spacing == 16 \
		and layout.blueprint.coordinates and layout.blueprint.boundaries,
		"saved blueprint visibility, spacing, coordinates and boundaries are applied")
	check(layout.preferences().netgraph_mode == "micro" and observer_controls_absent(),
		"saved diagnostic mode is retained as dormant data without activating an observer")
	check(bench.camera_navigation.preferences() == expected.navigation,
		"saved pan sensitivity, fine zoom and zoom step are applied to navigation")


func finish() -> void:
	if is_instance_valid(host):
		host.queue_free()
		await frames(3)
	var after_hash := FileAccess.get_sha256(Preferences.PATH) if FileAccess.file_exists(Preferences.PATH) else ""
	if not settings_file_sha256.is_empty():
		check(after_hash == settings_file_sha256, "normal Workbench shutdown preserves the exact saved preference bytes")
	var record := {"schema": "wb-preferences-restart-v1", "phase": phase, "checks": checks,
		"failures": failures.size(), "errors": failures, "graphical": DisplayServer.get_name() != "headless",
		"process_id": OS.get_process_id(), "writer_process_id": writer_process_id,
		"user_data_dir": OS.get_user_data_dir(), "settings_relative_path": "workbench-interface-v1.json",
		"settings_file_sha256": settings_file_sha256, "expected_settings_file_sha256": expected_settings_file_sha256,
		"settings_file_sha256_before": settings_file_sha256_before, "settings_file_sha256_after": after_hash,
		"expected": expected, "observed": observed, "startup_observed": startup_observed,
		"startup_restored": startup_restored, "preference_setter_calls": preference_setter_calls,
		"explicit_save_via_menu": explicit_save_via_menu, "native_invariants": native_invariants,
		"screenshots": screenshots, "display": DisplayServer.get_name(), "godot": Engine.get_version_info(),
		"elapsed_ms": Time.get_ticks_msec() - start_ms}
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("preferences-restart.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record, "  "))
			file.close()
		else:
			check(false, "preference restart receipt can be written")
			record.failures = failures.size()
			record.checks = checks
	print("WB_PREFERENCES_RESTART ", JSON.stringify(record))
	quit(0 if failures.is_empty() else 1)
