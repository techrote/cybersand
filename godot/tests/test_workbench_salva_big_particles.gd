extends SceneTree

# Salva core phase 1 (2026-12-05): a start's native Water reloads as big
# particle Water. Particle size 8 must reach the Salva space with one solver
# segment, every Water cell's lattice point must be admitted, the
# interpolated surface must present them, and the World must keep running.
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
		push_error("SALVA_BIG_PARTICLES: " + reason)
	return ok

func _until(predicate: Callable, reason: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 120000)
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
	# A walled basin holding a 64 x 32 block of native Water.
	var setup: Dictionary = bench.applied.duplicate(true)
	setup.edits = [[100, 300, 200, 8, 1], [100, 200, 8, 100, 1], [292, 200, 8, 100, 1], [160, 240, 64, 32, Setup.WATER]]
	if not _require(bench.apply(setup), "basin setup refused") or not await _until(_installed, "basin install"):
		quit(1)
		return
	_require(bool(host.salva_set_particle_radius(8.0).get("accepted", false)), "particle size 8 refused")
	var controls = bench.salva
	_require(controls.load_start_as_particles(), "load start as particles refused: " + str(bench.message))
	if not await _until(func() -> bool: return str(controls.last_environment.get("id", "")) == "start_particles", "particles seeded"):
		quit(1)
		return
	var telemetry: Dictionary = host.workbench_salva.telemetry()
	_require(is_equal_approx(float(telemetry.get("radius", 0.0)), 8.0), "space radius is not 8: " + str(telemetry.get("radius")))
	_require(int(host.workbench_salva.mechanical_segments) == 1, "radius 8 should use one solver segment")
	_require(bool(host.salva_set_steps(2).get("accepted", false)) and int(host.workbench_salva.mechanical_segments) == 2, "steps override not applied")
	# 64 x 32 cells on a 16-cell lattice: 4 x 2 particles.
	_require(int(controls.last_environment.get("seeded_count", 0)) == 8, "expected 8 particles, got " + str(controls.last_environment.get("seeded_count")))
	if host.paused: bench.toggle_pause()
	var start: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + 60, "World advances 60 ticks")
	var presentation = controls.presentation
	_require(presentation._field_viewport.size.x > 2 and presentation.presented_count == 8, "interpolated surface did not present the particles")
	_require(int(host.workbench_salva.snapshot().get("count", 0)) == 8, "particles were lost")
	_require(str(host.microscenario_error).is_empty(), "workbench error: " + str(host.microscenario_error))
	host.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("SALVA_BIG_PARTICLES: 0 failures")
	else:
		print("SALVA_BIG_PARTICLES_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
