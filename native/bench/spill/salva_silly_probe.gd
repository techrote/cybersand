extends SceneTree
# Controlled Salva-only water-silly run (ADAPTIVE-SPILL-HYDRODYNAMICS-001).
# The owner's water-silly setup with its native Water edits turned into erases;
# the same Water cells (from the exported canvas) become a spacing-8 particle
# lattice. Writes particle positions at fixed native ticks for analysis.
const Setup = preload("res://scripts/workbench_setup.gd")
var host: Control
var bench: Control
func _initialize() -> void: run.call_deferred()
func arg(name: String, fallback: String) -> String:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with(name + "="): return value.substr(name.length() + 1)
	return fallback
func wait_for(predicate: Callable, label: String, seconds: float = 120.0) -> bool:
	var deadline := Time.get_ticks_usec() + int(seconds * 1000000)
	while not predicate.call() and Time.get_ticks_usec() < deadline: await process_frame
	if not predicate.call(): print("SALVA_PROBE_FAIL ", label)
	return predicate.call()
func installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()
func run() -> void:
	var out_dir := arg("--out", "C:/Users/_/AppData/Local/Temp/claude/s/486998819895/scratchpad/pf/salva")
	var canvas_path := arg("--canvas", "C:/Users/_/AppData/Local/Temp/claude/s/486998819895/scratchpad/pf/silly2/silly-canvas.txt")
	var spacing := int(arg("--spacing", "8"))
	var ticks := int(arg("--ticks", "1200"))
	var every := int(arg("--every", "60"))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var file := FileAccess.open("user://workbench/setup-water-silly.json", FileAccess.READ)
	var setup: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	# Native Water edits become erases: the canvas keeps its terrain, no native Water.
	var edits: Array = []
	for edit: Array in setup.edits:
		var copy := edit.duplicate()
		if int(copy[-1]) == Setup.WATER: copy[-1] = 0
		edits.append(copy)
	setup.edits = edits
	# Water cells of the exported canvas.
	var canvas := FileAccess.open(canvas_path, FileAccess.READ)
	var header := canvas.get_line().split(" ")
	var width := int(header[0])
	var water := {}
	while not canvas.eof_reached():
		var parts := canvas.get_line().split(" ")
		if parts.size() < 5 or int(parts[4]) != Setup.WATER: continue
		var x0 := int(parts[0]); var y0 := int(parts[1]); var w := int(parts[2]); var h := int(parts[3])
		for y in range(y0, y0 + h):
			for x in range(x0, x0 + w): water[y * width + x] = true
	canvas.close()
	var points := PackedVector2Array()
	for key: int in water:
		var x := key % width; var y := key / width
		if x % spacing == 0 and y % spacing == 0: points.append(Vector2(x + 0.5 * spacing, y + 0.5 * spacing))
	print("SALVA_PROBE water_cells=", water.size(), " particles=", points.size(), " spacing=", spacing)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	if not await wait_for(func() -> bool: return host.shared_workbench != null, "workbench"): quit(1); return
	bench = host.shared_workbench
	if not await wait_for(installed, "initial install"): quit(1); return
	if not bench.apply(setup) or not await wait_for(installed, "water-silly install"): quit(1); return
	host.salva_set_enabled(true)
	if not await wait_for(func() -> bool: return host.workbench_salva.is_enabled() and host.rapier_bridge.pending_hard_surface_chunks() == 0, "salva owner"):
		quit(1); return
	host.workbench_salva.particle_limit = 8192
	# One lone free-fall tracer far from the tank measures Salva gravity.
	var tracer := PackedVector2Array([Vector2(40, 40)])
	for start in range(0, points.size(), 2048):
		var receipt: Dictionary = host.workbench_salva.admit(points.slice(start, mini(start + 2048, points.size())))
		print("SALVA_PROBE admit ", receipt.get("accepted"), " ", receipt.get("admitted"))
	var t_receipt: Dictionary = host.workbench_salva.admit(tracer)
	print("SALVA_PROBE tracer ", t_receipt.get("admitted"))
	var start_tick: int = host.latest_snapshot.tick_index
	var start_step: int = host.rapier_bridge.manual_step_count()
	if host.paused: bench.toggle_pause()
	var next := 0
	while next <= ticks:
		await process_frame
		var steps: int = host.rapier_bridge.manual_step_count() - start_step
		if steps >= next:
			var snap: Dictionary = host.workbench_salva.snapshot()
			var pos: PackedVector2Array = snap.get("positions", PackedVector2Array())
			var f := FileAccess.open(out_dir.path_join("salva_%04d.txt" % steps), FileAccess.WRITE)
			f.store_line("%d %d %d %f" % [steps, host.latest_snapshot.tick_index - start_tick, pos.size(), float(snap.get("advanced_seconds", 0.0))])
			for p: Vector2 in pos: f.store_line("%.2f %.2f" % [p.x, p.y])
			f.close()
			next = steps + every if steps > next else next + every
	print("SALVA_PROBE done steps=", host.rapier_bridge.manual_step_count() - start_step, " native=", host.latest_snapshot.tick_index - start_tick,
		" gravity_setting=", ProjectSettings.get_setting("physics/2d/default_gravity", -1), " telemetry=", JSON.stringify(host.workbench_salva.telemetry()).substr(0, 400))
	quit(0)
