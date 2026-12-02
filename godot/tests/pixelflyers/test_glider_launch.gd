extends "res://tests/pixelflyers/test_flight_workbench.gd"

const Catalogue = preload("res://scripts/pixelflyers/catalogue.gd")
var launch_observations: Array = []
var flight_trace: Array = []
var launch_identity_start: Dictionary = {}

func launch_identity() -> Dictionary:
	var sources := {}
	for source: String in [str(get_script().resource_path), "res://tests/pixelflyers/test_flight_workbench.gd",
		"res://scripts/feature_launcher.gd", "res://scripts/main.gd", "res://scripts/pixelflyers/catalogue.gd",
		"res://scripts/pixelflyers/workbench_flight.gd", "res://scripts/pixelflyers/aircraft_rig.gd",
		"res://scripts/pixelflyers/flight_model.gd", "res://scripts/pixelflyers/atmosphere_runtime.gd",
		"res://scripts/pixelflyers/atmosphere.gd", "res://scripts/pixelflyers/environments.gd",
		"res://scripts/pixelflyers/flight_lab_panel.gd", "res://scripts/shared_workbench.gd", "res://scripts/physical_actor_session.gd"]:
		sources[source] = FileAccess.get_sha256(source)
	var rapier_path := "res://addons/godot-rapier2d/bin/libgodot_rapier." + ("windows.x86_64-pc-windows-msvc.dll" if OS.get_name() == "Windows" else "linux.x86_64-unknown-linux-gnu.so")
	return {"source_files_sha256": sources, "native_sha256": FileAccess.get_sha256(native_path()),
		"engine_sha256": FileAccess.get_sha256(OS.get_executable_path()), "rapier_sha256": FileAccess.get_sha256(rapier_path)}

func launch_ready(label: String) -> bool:
	if not await until(ready, label, 120000): return false
	var snapshot: Dictionary = ui.pixelflyers_snapshot()
	var state: Dictionary = snapshot.state
	var body: Dictionary = ui.body_state(ui.pilot_id())
	check(host.world_extent == Vector2i(8192, 1024), label + " opens the full horizontal expedition")
	check(ui.applied.get("pixelflyers_environment", {}).get("id", "") == "thermal_frontier"
		and snapshot.observation.get("model", "") == "pxf_zephyr", label + " routes the requested landscape and glider")
	check(state.flight.model == "surfaces" and float(state.flight.max_thrust) == 0.0
		and state.assistance == "glide", label + " retains unpowered stock sailplane and explicit glide assistance")
	check(Vector2(body.get("linear_velocity", Vector2.ZERO)).distance_to(Vector2(140.0, 0.0)) < 0.001,
		label + " retains the declared one-time air-launch velocity")
	check(host.paused and ui.pixel_flight.weather != null and ui.pixel_flight.weather.seconds == 0.0,
		label + " starts paused with a fresh shared environmental clock")
	launch_observations.append({"label": label, "body": body, "model": snapshot.observation.get("model", ""),
		"assistance": state.assistance, "weather_seconds": ui.pixel_flight.weather.seconds,
		"extent": [host.world_extent.x, host.world_extent.y]})
	return failures.is_empty()

func actual_launcher() -> bool:
	for argument: String in ["--pixelflyers", "--pixelflyers-environment=thermal_frontier", "--pixelflyers-aircraft=pxf_zephyr"]:
		if not check(argument in OS.get_cmdline_user_args(), "ordinary glider launcher argument " + argument): return false
	if not check(change_scene_to_file("res://feature_launcher.tscn") == OK, "actual feature launcher requested"): return false
	if not await until(func() -> bool: return root.get_node_or_null("Main") != null, "production launcher routes to Main", 60000): return false
	host = root.get_node("Main")
	ui = host.shared_workbench
	if not await launch_ready("production glider launch"): return false
	var worker = host.simulation_worker
	var old_id: int = host.get_instance_id()
	host.queue_free()
	await process_frame
	await process_frame
	check(not is_instance_id_valid(old_id) and not worker._thread.is_started(), "production launch teardown joins its native owner")
	# The same established headless qualification seam overrides only OS focus.
	# All subsequent flight and material work use ordinary production owners.
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	ui = host.shared_workbench
	return await launch_ready("focused headless glider launch")

func fly(steps: int, expected_mode: String, expected_strength: float, label: String) -> bool:
	var session = host.physical_actor_session
	var first_tick: int = session.tick
	var first_native: int = host.latest_snapshot.tick_index
	var first_weather: float = ui.pixel_flight.weather.seconds
	var epoch: int = host._physical_epoch
	var initial: Dictionary = ui.pixelflyers_snapshot()
	var initial_cells: int = initial.observation.pixelflyers.structure.occupied_cells
	var began: int = Time.get_ticks_usec()
	var deadline: int = Time.get_ticks_msec() + 90000
	var last_tick: int = first_tick
	var strongest_updraft: float = 0.0
	var valid_samples: int = 0
	if host.paused and not check(ui.toggle_pause(), "start " + label): return false
	while session.tick < first_tick + steps and Time.get_ticks_msec() < deadline:
		if host._physical_epoch != epoch or host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
		if session.tick != last_tick:
			last_tick = session.tick
			var snapshot: Dictionary = ui.pixelflyers_snapshot()
			var observed: Dictionary = snapshot.observation.pixelflyers
			var force: Dictionary = observed.forces
			check(bool(force.get("valid", false)) and bool(observed.atmosphere.get("shared_weather", false)),
				label + " ordinary force step consumes shared atmospheric state")
			check(Vector2(force.get("thrust", Vector2.INF)).length() < 0.00001
				and Vector2(force.get("assistance_force", Vector2.INF)).length() < 0.00001,
				label + " glider receives no propulsion or translation assistance")
			if session.tick > first_tick + 3:
				check(force.get("assistance", "") == expected_mode
					and is_equal_approx(float(force.get("assistance_scale", -1.0)), expected_strength),
					label + " applied controller matches ordinary owner settings")
			if expected_mode == "manual":
				check(float(force.get("stabilisation_torque", INF)) == 0.0, "manual setting removes optional stabilisation")
			strongest_updraft = minf(strongest_updraft, Vector2(observed.atmosphere.wind).y)
			valid_samples += 1
			if (session.tick - first_tick) % 60 == 0:
				flight_trace.append({"label": label, "tick": session.tick, "body": ui.body_state(ui.pilot_id()),
					"wind": observed.atmosphere.wind, "lift": force.get("lift"), "assistance": force.get("assistance")})
		await process_frame
	check(session.tick >= first_tick + steps and host._physical_epoch == epoch,
		label + " completes actual flight without unexpected reconstruction or timeout")
	if not await pause(): return false
	var final: Dictionary = ui.pixelflyers_snapshot()
	var completed: int = session.tick - first_tick
	check(int(final.observation.pixelflyers.structure.occupied_cells) == initial_cells,
		label + " remains clear of unintended launch impacts")
	check(absf(ui.pixel_flight.weather.seconds - first_weather - completed * session.bridge.fixed_delta()) < 0.000001,
		label + " shared weather follows only actual completed physics")
	check(host.latest_snapshot.tick_index > first_native and valid_samples > 0,
		label + " advances actual native and rigid-body owners")
	if label == "stock launch glide":
		check(strongest_updraft < -5.0, "ordinary launch path encounters its first coherent thermal")
		check(Vector2(final.observation.position).x > Vector2(initial.observation.position).x + 400.0,
			"ordinary launch provides substantial unpowered forward travel")
	stages.append({"stage": label, "physical_steps": completed, "native_steps": host.latest_snapshot.tick_index - first_native,
		"initial": initial.observation.position, "final": final.observation.position, "strongest_updraft": strongest_updraft,
		"valid_samples": valid_samples, "weather_seconds": ui.pixel_flight.weather.seconds,
		"wall_seconds": float(Time.get_ticks_usec() - began) / 1000000.0,
		"assistance": expected_mode, "assistance_scale": expected_strength})
	return failures.is_empty()

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	launch_identity_start = launch_identity()
	root.size = Vector2i(1920, 1080)
	root.gui_embed_subwindows = true
	if await actual_launcher():
		var expected: Array[String] = ["WISP", "ALBATROSS", "KESTREL", "STRATUS", "HELIX", "ATLAS-AIR", "NIMBUS", "PELICAN", "ICARUS", "ZEPHYR"]
		var actual: Array[String] = []
		for id: String in Catalogue.ids(): actual.append(str(Catalogue.record(id).name))
		expected.sort()
		actual.sort()
		check(actual == expected, "ordinary catalogue retains all ten established aircraft identities")
		ui.pixel_flight.open()
		await process_frame
		var panel = ui.pixel_flight.panel
		check(panel._selected("assistance") == "glide", "Flight Lab discovers the active glide assistance")
		var fields: OptionButton = panel.widgets.flight_field
		for index: int in fields.item_count:
			if fields.get_item_metadata(index) == "assistance_scale": fields.select(index)
		panel._stage_flight_parameter()
		check(panel._selected("flight_field") == "assistance_scale" and panel.widgets.flight_value.step == 0.05,
			"owner can adjust assistance strength in useful fractional steps")
		panel._close()
		if await fly(360, "glide", 1.0, "stock launch glide"):
			if await edit("flight", {"field": "assistance_scale", "value": 0.5}) and await fly(120, "glide", 0.5, "half-strength glide"):
				if await edit("assistance", {"value": "manual"}): await fly(60, "manual", 0.5, "manual glide")
	await finish()

func finish() -> void:
	release_keys()
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var old_id: int = host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(old_id) and not worker._thread.is_started(), "ordinary glider launch completely retires")
	var identity_end := launch_identity()
	check(launch_identity_start == identity_end, "ordinary launch source and runtime bytes remain unchanged throughout execution")
	for digest: String in identity_end.source_files_sha256.values():
		check(digest.length() == 64, "ordinary launch source identity is available")
	check(identity_end.native_sha256.length() == 64 and identity_end.engine_sha256.length() == 64
		and identity_end.rapier_sha256.length() == 64, "ordinary launch native, engine and Rapier identities are available")
	var result := {"suite": "pixelflyers_ordinary_glider_launch", "passed": failures.is_empty(), "checks": checks, "failures": failures,
		"launches": launch_observations, "stages": stages, "trace": flight_trace, "diagnostics": diagnostics,
		"native_sha256_start": native_sha256_start, "native_sha256": FileAccess.get_sha256(native_path()),
		"identity_start": launch_identity_start, "identity_end": identity_end, "engine": Engine.get_version_info().string,
		"source_commit_declared": OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"wall_seconds": float(Time.get_ticks_usec() - started_usec) / 1000000.0,
		"scope": "Actual launcher and full 8192x1024 Thermal Frontier, ordinary native World/Rapier, stock ZEPHYR and live assistance controls; only OS focus overridden for headless flight; no rendered or owner physical acceptance claim"}
	print("PIXELFLYERS_GLIDER_LAUNCH_RESULT " + JSON.stringify(result))
	var output := OS.get_environment("PIXELFLYERS_GLIDER_LAUNCH_EVIDENCE")
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result, "\t")); file.close()
	quit(0 if failures.is_empty() else 1)
