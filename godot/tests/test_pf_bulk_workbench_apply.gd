extends SceneTree

# PF renaissance: the owner's path for the experimental PressureFlow switches.
# Production Main -> shared workbench Apply liquids (the Water panel's apply)
# with PressureFlow Water and only the PF bulk / Fast PF gas options staged
# (no C2048 key), then the actual native World must run with them.
const Setup = preload("res://scripts/workbench_setup.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")

var main: Control
var panel
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _require(ok: bool, reason: String) -> bool:
	if not ok:
		failures.append(reason)
		push_error("PF_BULK_WORKBENCH: " + reason)
	return ok


func _until(predicate: Callable, reason: String) -> bool:
	var deadline_ms: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 120000)
	while not predicate.call() and Time.get_ticks_msec() < deadline_ms:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(main.microscenario_error))


func _installed() -> bool:
	return panel != null and not panel.applied.is_empty() and not panel.busy() \
		and main.pending_microscenario_apply.is_empty()


func _construction() -> Dictionary:
	return main.tower_context.get("wave_flow", {}).get("construction_options", {})


func _pressure_gas_policy() -> PackedInt32Array:
	var bridge: Variant = panel._liquids.bridge
	var base: PackedInt32Array = bridge.default_liquid_policy()
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(base, Setup.WATER):
		if str(choice.get("family", "")) == "pressure_flow_v1" and str(choice.get("variant", "")) == "cached_dormant" \
				and bool(choice.get("accepted", false)):
			var gas: Dictionary = bridge.liquid_policy_with_pressure_gas(PackedInt32Array(choice.request), true)
			if bool(gas.get("accepted", false)): return PackedInt32Array(gas.request)
	return PackedInt32Array()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	print("PF_BULK_WORKBENCH stage: launched")
	if not await _until(_installed, "initial workbench"):
		quit(1)
		return
	var policy := _pressure_gas_policy()
	if not _require(not policy.is_empty(), "PressureFlow cached_dormant with gas unavailable"):
		quit(1)
		return
	# Exactly the panel's staging: no pressure_gas_compartment_capacity key.
	main.workbench_water_options.erase("pressure_gas_compartment_capacity")
	main.workbench_water_options["workbench_wave_flow"] = false  # choosing PressureFlow leaves Wave
	main.workbench_water_options["pressure_bulk_transport"] = true
	main.workbench_water_options["pressure_bulk_ballistic_pour"] = 8
	main.workbench_water_options["pressure_bulk_inertia"] = true
	main.workbench_water_options["pressure_gas_cadence"] = 4
	main.workbench_water_options["pressure_gas_atmosphere_recheck"] = 8
	panel._liquids.requested_policy = policy
	print("PF_BULK_WORKBENCH stage: applying")
	if _require(panel.apply_liquids(), "Apply liquids refused: " + str(panel.message) + " " + str(main.microscenario_error)):
		await _until(func() -> bool:
			var c := _construction()
			return _installed() and bool(c.get("pressure_bulk_transport", false)) \
				and int(c.get("pressure_bulk_ballistic_pour", 0)) == 8 and bool(c.get("pressure_bulk_inertia", false)) \
				and int(c.get("pressure_gas_cadence", 0)) == 4 and int(c.get("pressure_gas_atmosphere_recheck", -1)) == 8,
			"native World reads back PF bulk + Fast PF gas")
		print("PF_BULK_WORKBENCH stage: construction ", JSON.stringify(_construction()))
		main.paused = false  # as the Workbench's run toggle does
		var start: int = int(main.latest_snapshot.tick_index) if main.latest_snapshot != null else 0
		await _until(func() -> bool:
			return main.latest_snapshot != null and int(main.latest_snapshot.tick_index) >= start + 120,
			"PF bulk World advances 120 native ticks")
		_require(str(main.microscenario_error).is_empty(), "workbench error: " + str(main.microscenario_error))
		print("PF_BULK_WORKBENCH stage: advanced to tick ", int(main.latest_snapshot.tick_index))
		# Turning PF bulk off again applies the exact default.
		main.workbench_water_options["pressure_bulk_transport"] = false
		main.workbench_water_options["pressure_bulk_ballistic_pour"] = 0
		main.workbench_water_options["pressure_bulk_inertia"] = false
		main.workbench_water_options["pressure_gas_cadence"] = 1
		main.workbench_water_options["pressure_gas_atmosphere_recheck"] = 0
		if _require(panel.apply_liquids(), "second Apply liquids refused: " + str(panel.message)):
			await _until(func() -> bool:
				var c := _construction()
				return _installed() and c.has("pressure_bulk_transport") and not bool(c.pressure_bulk_transport) \
					and int(c.get("pressure_gas_cadence", 0)) == 1,
				"native World returns to exact PressureFlow")
	main.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("PF_BULK_WORKBENCH: 0 failures")
	else:
		print("PF_BULK_WORKBENCH_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
