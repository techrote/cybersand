extends SceneTree
# Salva timing probe (2026-12-05), the tool behind the workbench-salva.md
# measurements. Loads a Workbench canvas, converts its native Water/Oil to
# Salva particles (Load start as particles), runs N ticks and prints one
# TIMING line: mean physics step (ms, ticks 30..N), escaped particles, shape
# counts, coupling and settle stats. Run WINDOWED (headless is ~2.5x slower):
#   Godot --path godot --rendering-method gl_compatibility #     --script res://tests/probe_workbench_salva_timing.gd -- --workbench #     --rapier-production-owned --salva-flow --salva-radius=5 #     --setup=res://tests/fixtures/salva_canvases/water-silly-adv2.json
# Options: --ticks=N --late=T (second mean from tick T) --shot=a,b --out=DIR
# --tag=NAME --cx/--cy (camera) --block=B (Salva boundary block, -1 auto)
# --barrel=x,y (move the first actor) plus any --salva-* host argument.
var host: Control
var bench: Control
func _initialize() -> void: run.call_deferred()
func arg(name: String, fallback: String) -> String:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with(name + "="): return value.substr(name.length() + 1)
	return fallback
func wait_for(p: Callable, seconds: float = 120.0) -> bool:
	var deadline := Time.get_ticks_usec() + int(seconds * 1000000)
	while not p.call() and Time.get_ticks_usec() < deadline: await process_frame
	return p.call()
func installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()
func run() -> void:
	var file := FileAccess.open(arg("--setup", "res://tests/fixtures/salva_canvases/water-silly-adv2.json"), FileAccess.READ)
	var setup: Dictionary = JSON.parse_string(file.get_as_text())
	root.size = Vector2i(1600, 1000)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	await wait_for(func() -> bool: return host.shared_workbench != null)
	bench = host.shared_workbench
	await wait_for(installed)
	host.salva_set_boundary_block(int(arg("--block", "-1")))
	if arg("--barrel", "") != "" and not setup.get("actors", []).is_empty():
		var at: PackedStringArray = arg("--barrel", "").split(",")
		setup.actors[0].spawn = [float(at[0]), float(at[1])]
	bench.apply(setup)
	await wait_for(installed)
	if arg("--settle", "0") != "0":
		if host.paused: bench.toggle_pause()
		var st: int = int(host.latest_snapshot.tick_index)
		await wait_for(func() -> bool: return int(host.latest_snapshot.tick_index) >= st + int(arg("--settle", "0")))
		if not host.paused: bench.toggle_pause()
		bench.applied = bench.applied.duplicate(true)
	bench.salva.load_start_as_particles()
	await wait_for(func() -> bool: return str(bench.salva.last_environment.get("id", "")) == "start_particles")
	for i in 6:
		if host.current_view_size.x >= 960: break
		host.cycle_view_size()
	host.camera_origin = Vector2(float(arg("--cx", "150")), float(arg("--cy", "0")))
	if host.paused: bench.toggle_pause()
	var s1: int = host.rapier_bridge.manual_step_count()
	var last := s1
	var total := 0.0
	var n := 0
	var shots: Array = Array(arg("--shot", "-1").split(",")).map(func(v: String) -> int: return int(v))
	var late_total := 0.0
	var late_n := 0
	var late_from := int(arg("--late", "100000"))
	while host.rapier_bridge.manual_step_count() - s1 < int(arg("--ticks", "330")):
		await process_frame
		var now: int = host.rapier_bridge.manual_step_count()
		if now != last:
			if now - s1 > 30: total += host.rapier_bridge.last_step_time_ms(); n += 1
			if now - s1 > late_from: late_total += host.rapier_bridge.last_step_time_ms(); late_n += 1
			last = now
		if not shots.is_empty() and shots[0] >= 0 and now - s1 >= shots[0] and arg("--out", "") != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg("--out", "") + "/" + arg("--tag", "t") + "_%04d.png" % shots[0])
			shots.pop_front()
	var d: Dictionary = host.salva_diagnostics()
	var escaped := 0
	for q: Vector2 in host.workbench_salva.snapshot().positions:
		if q.y > 900.0 or q.x < 0.0 or q.x > 1200.0: escaped += 1
	print("TIMING r=", arg("--salva-radius", "?"), " segs=", host.workbench_salva.mechanical_segments, " escaped=", escaped, " block=", arg("--block", "-1"), " particles=", host.workbench_salva.snapshot().count, " step_ms=%.2f" % (total / maxf(1, n)),
		" exact_shapes=", host.rapier_bridge.get("_hard_surface_shape_count"), " boundary_shapes=", d.boundary.get("shapes"), " native_ms=", d.boundary.get("native_ms"), " coupling_avg_us=", d.coupling.get("native_usec_total", 0) / maxi(1, d.coupling.get("applied", 0)), " applied=", d.coupling.get("applied"), " settled=", d.get("settle", {}), " late_ms=%.2f" % (late_total / maxf(1, late_n)), " calm=", host._workbench_salva_host.calm_active, " calm_entries=", d.coupling.get("calm_entries", 0), " err=", host.microscenario_error)
	quit(0)
