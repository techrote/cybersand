extends SceneTree

# Salva wet Sand (2026-12-05). A Sand block dropped into a particle Water pool
# is soaked (state 255), sinks through the liquid more slowly than the same
# drop through air, and dries (damp 160, then 0) once the liquid is cleared.
# Read from the presented material image (R = material, G = state).
const Setup = preload("res://scripts/workbench_setup.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var host: Control
var bench: Control
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _require(ok: bool, reason: String) -> bool:
	if not ok:
		failures.append(reason)
		push_error("SALVA_WET_SAND: " + reason)
	return ok

func _until(predicate: Callable, reason: String, seconds: int = 180) -> bool:
	var deadline: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), seconds * 1000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(host.microscenario_error))

func _installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()

# Sand cells in the drop column: [count, top y, soaked count, wet count].
func _sand() -> Array:
	var image: Image = host.image
	var count := 0
	var top := 10000
	var soaked := 0
	var wet := 0
	for y: int in range(100, 300):
		for x: int in range(200, 300):
			var pixel := image.get_pixel(x, y)
			if roundi(pixel.r * 255.0) != Setup.SAND: continue
			count += 1
			top = mini(top, y)
			var state := roundi(pixel.g * 255.0)
			if state >= 250: soaked += 1
			if state > 0: wet += 1
	return [count, top, soaked, wet]

func _scene(with_water: bool) -> int:
	var setup: Dictionary = bench.applied.duplicate(true)
	setup.edits = [[100, 300, 300, 8, 1], [100, 160, 8, 140, 1], [392, 160, 8, 140, 1], [230, 110, 40, 10, Setup.SAND]]
	if not _require(bench.apply(setup), "setup refused") or not await _until(_installed, "install"): return -1
	if not host.paused: bench.toggle_pause()
	bench.salva.set_enabled(true)
	if not await _until(func() -> bool: return bench.salva.is_enabled() \
			and bool(host.workbench_salva.telemetry().get("mutation_ready", false)) \
			and bool(host.salva_diagnostics().boundary.get("ready", false)), "Salva ready"): return -1
	if with_water:
		_require(bench.salva.author_job({"tool": "Rectangle", "anchor": Vector2i(112, 180), "cursor": Vector2i(386, 296),
			"material": Setup.WATER, "radius": 0}), "Water authoring refused: " + str(bench.message))
	bench.toggle_pause()
	var start: int = int(host.latest_snapshot.tick_index)
	# Ticks until every grain is below y 270 (the whole drop has sunk).
	var soaked_seen := 0
	var deadline: int = Time.get_ticks_msec() + 120000
	while int(host.latest_snapshot.tick_index) < start + 900 and Time.get_ticks_msec() < deadline:
		await process_frame
		if not str(host.microscenario_error).is_empty(): break
		var sand: Array = _sand()
		soaked_seen = maxi(soaked_seen, int(sand[2]))
		if int(sand[0]) > 300 and int(sand[1]) >= 270:
			print("SALVA_WET_SAND water=%s settled_after=%d soaked_peak=%d" % [with_water, int(host.latest_snapshot.tick_index) - start, soaked_seen])
			if with_water: _require(soaked_seen > 50, "Sand sinking through particle Water was not soaked")
			return int(host.latest_snapshot.tick_index) - start
	_require(false, "Sand never settled (water=%s): %s" % [with_water, host.microscenario_error])
	return -1

func _run() -> void:
	root.size = Vector2i(1280, 720)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	if not await _until(func() -> bool: return host.shared_workbench != null, "workbench"):
		quit(1)
		return
	bench = host.shared_workbench
	if not await _until(_installed, "initial install"):
		quit(1)
		return
	_require(bool(host.salva_set_particle_radius(5.0).get("accepted", false)), "particle size 5 refused")
	host._workbench_salva_host.coupling_params["soaked_ticks"] = 60
	host._workbench_salva_host.coupling_params["damp_ticks"] = 60
	var dry_drop: int = await _scene(false)
	var wet_drop: int = await _scene(true)
	_require(dry_drop > 0 and wet_drop > dry_drop + 20, "Sand did not sink more slowly through particle Water: air %d ticks, water %d ticks" % [dry_drop, wet_drop])
	# Clear the liquid; the soaked Sand turns damp, then dry.
	_require(bench.salva.clear_liquid(), "clear refused")
	await _until(func() -> bool: return int(host.workbench_salva.snapshot().count) == 0, "particles retired")
	var start: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + 30, "30 ticks")
	var before: Array = _sand()
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + 260, "260 ticks")
	var after: Array = _sand()
	print("SALVA_WET_SAND wet cells after clear: %d -> %d; dried %d" % [int(before[3]), int(after[3]), int(host.salva_diagnostics().coupling.get("dried", 0))])
	_require(int(before[3]) > 0, "no wet Sand to dry")
	_require(int(after[3]) < int(before[3]) / 4, "wet Sand did not dry")
	_require(str(host.microscenario_error).is_empty(), "workbench error: " + str(host.microscenario_error))
	host.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("SALVA_WET_SAND: 0 failures")
	else:
		print("SALVA_WET_SAND_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
