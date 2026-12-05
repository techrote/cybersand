extends SceneTree

# Salva Oil (2026-12-05): native Oil reloads as a second, lighter Salva
# particle liquid in the same space as particle Water. Start with Oil under
# Water in a walled basin; both populations must be admitted, kept and drawn,
# and the Oil must rise above the Water (buoyancy from the shared solver).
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
		push_error("SALVA_OIL: " + reason)
	return ok

func _until(predicate: Callable, reason: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 180000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(host.microscenario_error))

func _installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()

func _mean_y(points: PackedVector2Array) -> float:
	var total := 0.0
	for point: Vector2 in points: total += point.y
	return total / maxf(1.0, float(points.size()))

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
	# A walled basin: 120 x 40 Oil on the floor with 120 x 40 Water on top.
	var setup: Dictionary = bench.applied.duplicate(true)
	setup.edits = [[100, 300, 200, 8, 1], [100, 160, 8, 140, 1], [292, 160, 8, 140, 1],
		[140, 220, 120, 40, Setup.WATER], [140, 260, 120, 40, Setup.OIL]]
	if not _require(bench.apply(setup), "basin setup refused") or not await _until(_installed, "basin install"):
		quit(1)
		return
	_require(bool(host.salva_set_particle_radius(5.0).get("accepted", false)), "particle size 5 refused")
	var controls = bench.salva
	_require(controls.load_start_as_particles(), "load start as particles refused: " + str(bench.message))
	if not await _until(func() -> bool: return str(controls.last_environment.get("id", "")) == "start_particles", "particles seeded"):
		quit(1)
		return
	# 120 x 40 cells on a 10-cell lattice: 12 x 4 particles of each liquid.
	_require(int(controls.last_environment.get("seeded_count", 0)) == 48, "expected 48 Water particles, got " + str(controls.last_environment.get("seeded_count")))
	_require(int(controls.last_environment.get("oil_seeded_count", 0)) == 48, "expected 48 Oil particles, got " + str(controls.last_environment.get("oil_seeded_count")))
	for edit: Array in bench.applied.edits:
		_require(int(edit[-1]) not in [Setup.WATER, Setup.OIL], "native liquid edit survived conversion: " + str(edit))
	var oil: RefCounted = host.salva_oil()
	_require(oil != null and is_equal_approx(float(oil.telemetry().get("density", 0.0)), 600.0), "Salva Oil is not the lighter population")
	var start_gap: float = _mean_y(host.workbench_salva.snapshot().positions) - _mean_y(oil.snapshot().positions)
	_require(start_gap < -30.0, "Oil should start under Water, gap " + str(start_gap))
	if host.paused: bench.toggle_pause()
	var start: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + 600, "World advances 600 ticks")
	var water_y: float = _mean_y(host.workbench_salva.snapshot().positions)
	var oil_y: float = _mean_y(oil.snapshot().positions)
	print("SALVA_OIL mean y water=%.1f oil=%.1f (start gap %.1f)" % [water_y, oil_y, start_gap])
	_require(water_y - oil_y > 10.0, "Oil did not rise above Water: oil y %.1f, water y %.1f" % [oil_y, water_y])
	_require(int(host.workbench_salva.snapshot().get("count", 0)) == 48 and int(oil.snapshot().get("count", 0)) == 48, "particles were lost")
	_require(controls.oil_presentation.presented_count == 48, "Oil surface did not present the particles")
	_require(controls.save_block_reason() != "", "particle Oil must block authored saves")
	_require(str(host.microscenario_error).is_empty(), "workbench error: " + str(host.microscenario_error))
	host.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("SALVA_OIL: 0 failures")
	else:
		print("SALVA_OIL_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
