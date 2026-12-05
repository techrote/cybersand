extends SceneTree

# Salva settled handoff (2026-12-05). Particle Water resting in a basin hands
# itself back to native Water ((2r)^2 cells per particle) and leaves the
# Salva population; a later fast splash wakes the tiles and pulls native
# Water back into particles by contact absorption.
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
		push_error("SALVA_SETTLE: " + reason)
	return ok

func _until(predicate: Callable, reason: String, seconds: int = 150) -> bool:
	var deadline: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), seconds * 1000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(host.microscenario_error))

func _installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()

func _native_water() -> int:
	var count := 0
	for y: int in range(160, 300):
		for x: int in range(108, 392):
			if roundi(host.image.get_pixel(x, y).r * 255.0) == Setup.WATER: count += 1
	return count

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
	var setup: Dictionary = bench.applied.duplicate(true)
	setup.edits = [[100, 300, 300, 8, 1], [100, 160, 8, 140, 1], [392, 160, 8, 140, 1], [112, 250, 276, 46, Setup.WATER]]
	if not _require(bench.apply(setup), "setup refused") or not await _until(_installed, "install"):
		quit(1)
		return
	_require(bool(host.salva_set_particle_radius(5.0).get("accepted", false)), "particle size 5 refused")
	_require(bench.salva.load_start_as_particles(), "load as particles refused")
	if not await _until(func() -> bool: return str(bench.salva.last_environment.get("id", "")) == "start_particles", "particles seeded"):
		quit(1)
		return
	var seeded: int = int(host.workbench_salva.snapshot().count)
	if host.paused: bench.toggle_pause()
	await _until(func() -> bool: return int(host.workbench_salva.snapshot().count) == 0, "every particle settled", 150)
	await _until(func() -> bool: return int(host.salva_diagnostics().settle.deposited_cells) > 0, "deposit applied")
	var after_settle: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= after_settle + 30, "deposit published")
	var settle: Dictionary = host.salva_diagnostics().settle
	var native: int = _native_water()
	print("SALVA_SETTLE seeded=%d settled=%s native_cells=%d" % [seeded, settle, native])
	_require(int(settle.settled_particles) == seeded, "not every particle was handed back")
	var expected: int = seeded * 100
	_require(native > expected * 8 / 10 and native <= expected, "native Water %d not close to %d cells" % [native, expected])
	# A fast splash from above wakes the pool and absorbs native Water back.
	if not host.paused: bench.toggle_pause()
	await _until(func() -> bool: return bool(host.workbench_salva.telemetry().get("mutation_ready", false)), "mutation ready")
	bench.salva.jet_y.value = 300.0
	_require(bench.salva.author_job({"tool": "Rectangle", "anchor": Vector2i(220, 170), "cursor": Vector2i(280, 200),
		"material": Setup.WATER, "radius": 0}), "splash refused: " + str(bench.message))
	bench.salva.jet_y.value = 0.0
	var splash: int = int(host.workbench_salva.snapshot().count)
	bench.toggle_pause()
	var start: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + 90, "90 ticks")
	settle = host.salva_diagnostics().settle
	var coupling: Dictionary = host.salva_diagnostics().coupling
	print("SALVA_SETTLE after splash: particles %d -> %d, woken %d, absorbed %d" % [splash, host.workbench_salva.snapshot().count,
		int(settle.woken_tiles), int(coupling.absorbed_particles)])
	_require(int(settle.woken_tiles) > 0, "the splash woke no settled tile")
	_require(int(coupling.absorbed_particles) > 0, "woken native Water was not absorbed back")
	_require(str(host.microscenario_error).is_empty(), "workbench error: " + str(host.microscenario_error))
	host.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("SALVA_SETTLE: 0 failures")
	else:
		print("SALVA_SETTLE_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
