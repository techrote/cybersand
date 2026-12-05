extends SceneTree

# Salva core coarse boundary (2026-12-05): particle liquid sees blocky walls
# and packed Sand. A Sand dam in a walled basin must hold particle Water on
# its side, the coarse boundary must install far fewer shapes than a
# pixel-run terrain would need, and the World must keep running.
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
		push_error("SALVA_SAND_BOUNDARY: " + reason)
	return ok

func _until(predicate: Callable, reason: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 180000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(host.microscenario_error))

func _installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()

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
	# Basin x 108..392 with a wide, low Sand bank. The Sand settles natively
	# first; then shallow particle Water is authored on the left.
	var setup: Dictionary = bench.applied.duplicate(true)
	setup.edits = [[100, 300, 300, 8, 1], [100, 160, 8, 140, 1], [392, 160, 8, 140, 1],
		[200, 256, 96, 44, Setup.SAND]]
	var block := int(OS.get_environment("SALVA_TEST_BOUNDARY")) if not OS.get_environment("SALVA_TEST_BOUNDARY").is_empty() else -1
	host.salva_set_boundary_block(block)
	if not _require(bench.apply(setup), "basin setup refused") or not await _until(_installed, "basin install"):
		quit(1)
		return
	if host.paused: bench.toggle_pause()
	var settle: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= settle + 300, "Sand settles")
	if not host.paused: bench.toggle_pause()
	_require(bool(host.salva_set_particle_radius(5.0).get("accepted", false)), "particle size 5 refused")
	var controls = bench.salva
	controls.set_enabled(true)
	if not await _until(func() -> bool: return controls.is_enabled() and bool(host.workbench_salva.telemetry().get("mutation_ready", false)) 			and (block == 0 or bool(host.salva_diagnostics().boundary.get("ready", false))), "Salva and its boundary ready"):
		quit(1)
		return
	_require(controls.author_job({"tool": "Rectangle", "anchor": Vector2i(110, 274), "cursor": Vector2i(188, 296),
		"material": Setup.WATER, "radius": 0}), "Water authoring refused: " + str(bench.message))
	var boundary: Dictionary = host.salva_diagnostics().boundary
	print("SALVA_SAND_BOUNDARY boundary ", boundary)
	if block != 0:
		_require(int(boundary.get("block", 0)) == (4 if block < 0 else block) and bool(boundary.get("ready", false)), "coarse boundary not installed")
		_require(int(boundary.get("shapes", 0)) > 0, "coarse boundary has no shapes")
		_require(int(host.workbench_salva._fluid.collision_mask) == 4, "particles still sample exact terrain")
	if host.paused: bench.toggle_pause()
	var start: int = int(host.latest_snapshot.tick_index)
	# The settled bank's core (x 220..270, y 272..300) is Sand in every run.
	# Sample the particles every 10 ticks: none may enter it.
	var core := Rect2(220, 272, 50, 28)
	var inside := 0
	var samples := 0
	var lowest := 0.0
	for t in range(10, 310, 10):
		await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + t, "World advances")
		for point: Vector2 in host.workbench_salva.snapshot().positions:
			samples += 1
			if core.has_point(point): inside += 1
			lowest = maxf(lowest, point.y)
	print("SALVA_SAND_BOUNDARY samples=%d inside_sand=%d lowest_y=%.1f displaced=%d" % [samples, inside, lowest, host.workbench_salva.displaced])
	_require(samples > 0, "no particles")
	if block != 0: _require(inside == 0, "particle Water entered the Sand bank: %d of %d samples" % [inside, samples])
	_require(lowest < 300.0, "particles fell through the floor")
	_require(str(host.microscenario_error).is_empty(), "workbench error: " + str(host.microscenario_error))
	host.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("SALVA_SAND_BOUNDARY: 0 failures")
	else:
		print("SALVA_SAND_BOUNDARY_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
