extends SceneTree

# Convergence witness: wet/erode Sand and observe Water/Lava contact without
# debiting or consuming any particle outside a calibrated transfer journal.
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
		push_error("SALVA_CELL_COUPLING: " + reason)
	return ok

func _until(predicate: Callable, reason: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 180000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(host.microscenario_error))

func _installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()

func _ticks(count: int) -> void:
	if host.paused: bench.toggle_pause()
	var start: int = int(host.latest_snapshot.tick_index)
	await _until(func() -> bool: return int(host.latest_snapshot.tick_index) >= start + count, "World advances %d ticks" % count)

# Installs edits, lets native cells settle, then selects Salva Flow.
func _scene(edits: Array, settle: int) -> bool:
	var setup: Dictionary = bench.applied.duplicate(true)
	setup.edits = edits
	if not _require(bench.apply(setup), "setup refused") or not await _until(_installed, "install"): return false
	await _ticks(settle)
	if not host.paused: bench.toggle_pause()
	bench.salva.set_enabled(true)
	return await _until(func() -> bool: return bench.salva.is_enabled() \
		and bool(host.workbench_salva.telemetry().get("mutation_ready", false)) \
		and bool(host.salva_diagnostics().boundary.get("ready", false)), "Salva ready")

func _author(anchor: Vector2i, cursor: Vector2i, material: int, jet: Vector2 = Vector2.ZERO) -> void:
	bench.salva.jet_x.value = jet.x
	bench.salva.jet_y.value = jet.y
	_require(bench.salva.author_job({"tool": "Rectangle", "anchor": anchor, "cursor": cursor, "material": material, "radius": 0}),
		"authoring refused: " + str(bench.message))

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
	var mode := 4
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--boundary="): mode=int(arg.trim_prefix("--boundary="))
	_require(bool(host.salva_set_particle_radius(5.0).get("accepted", false)), "particle size 5 refused")
	_require(bool(host.salva_set_boundary_block(mode).get("accepted",false)), "boundary mode refused")
	# Scene A: Sand bank in the middle, native Water pool on the right.
	if not await _scene([[100, 300, 300, 8, 1], [100, 160, 8, 140, 1], [392, 160, 8, 140, 1], [300, 240, 8, 60, 1],
			[200, 256, 96, 44, Setup.SAND], [308, 262, 84, 38, Setup.WATER]], 240):
		quit(1)
		return
	_author(Vector2i(110, 230), Vector2i(170, 296), Setup.WATER, Vector2(160, 0))
	_author(Vector2i(320, 200), Vector2i(380, 240), Setup.WATER)
	var before_count: int = int(host.workbench_salva.snapshot().count)
	await _ticks(300)
	var stats: Dictionary = host.salva_diagnostics().coupling
	print("SALVA_CELL_COUPLING A ", stats, " particles ", before_count, " -> ", host.workbench_salva.snapshot().count)
	_require(int(stats.wetted) > 0, "no Sand was wetted")
	_require(int(stats.eroded) > 0, "fast Water washed no Sand")
	_require(int(stats.water_contacts) > 0, "native Water contact not witnessed")
	_require(int(stats.absorbed_cells) == 0 and int(stats.absorbed_particles) == 0, "unjournaled absorption must not occur")
	await _until(func() -> bool: return int(host.workbench_salva.telemetry().pending_retire)==0 and int(host.workbench_salva.snapshot().count)==before_count, "external Water count preserved")
	# Scene B: two Lava pools; Water falls on the left one, Oil on the right one.
	if not await _scene([[100, 300, 300, 8, 1], [100, 160, 8, 140, 1], [392, 160, 8, 140, 1], [246, 250, 8, 50, 1],
			[110, 286, 130, 14, Setup.LAVA], [260, 286, 120, 14, Setup.LAVA]], 30):
		quit(1)
		return
	var base: Dictionary = host.salva_diagnostics().coupling.duplicate()
	_author(Vector2i(120, 200), Vector2i(220, 240), Setup.WATER)
	_author(Vector2i(270, 200), Vector2i(370, 230), Setup.OIL)
	var water_before: int = int(host.workbench_salva.snapshot().count)
	var oil_before: int = int(host.salva_oil().snapshot().count)
	await _ticks(240)
	stats = host.salva_diagnostics().coupling
	print("SALVA_CELL_COUPLING B ", stats, " water ", water_before, " -> ", host.workbench_salva.snapshot().count,
		" oil ", oil_before, " -> ", host.salva_oil().snapshot().count)
	_require(int(stats.thermal_contacts)>int(base.thermal_contacts),"no thermal contact observation")
	_require(int(stats.lava_cells)==0 and int(stats.quenched)==0 and int(stats.ignited)==0,"unjournaled thermal mutation")
	await _until(func() -> bool: return int(host.workbench_salva.telemetry().pending_retire)==0 and int(host.workbench_salva.snapshot().count)==water_before, "external Water count preserved after thermal contact")
	await _until(func() -> bool: return int(host.salva_oil().telemetry().pending_retire)==0 and int(host.salva_oil().snapshot().count)==oil_before, "external Oil count preserved after thermal contact")
	_require(str(host.microscenario_error).is_empty(), "workbench error: " + str(host.microscenario_error))
	host.queue_free()
	await process_frame
	await process_frame
	print("SALVA_CONVERGENCE_CONTACT ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,"boundary_mode":mode,"contact_stats":stats}))
	quit(0 if failures.is_empty() else 1)
