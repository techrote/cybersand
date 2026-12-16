extends SceneTree

# Lab probe (not a gate): sealed finite reservoir drained through a narrow
# bottom outlet or over a lip. No sources, no recycling. Reports mass custody
# (ledger total, grid, in-flight), reservoir/downstream split, micro-quanta
# cells as the renderer receives them (render snapshot condition bytes), last
# discharge tick, active chunks and native tick time.
# Env: LOWFLOW_SCENE=outlet|lip  LOWFLOW_WAVE=0|1  LOWFLOW_TICKS=N  LOWFLOW_OUT=path

const ROCK := 1
const WATER := 3
const N := 256

var world: Variant
var scene := "outlet"

func _rect(x: int, y: int, w: int, h: int, m: int) -> void:
	if not world.diagnostic_fill_rect(Vector2i(x, y), Vector2i(w, h), m): push_error("fill refused")

func _initialize() -> void:
	scene = OS.get_environment("LOWFLOW_SCENE") if OS.get_environment("LOWFLOW_SCENE") != "" else "outlet"
	var wave := OS.get_environment("LOWFLOW_WAVE") == "1"
	var total_ticks := int(OS.get_environment("LOWFLOW_TICKS")) if OS.get_environment("LOWFLOW_TICKS") != "" else 4000
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if not world.diagnostic_reset({"workers":2, "wave_flow":wave, "wave_substeps":3, "extent":Vector2i(N, N),
			"liquid_policy":bridge.default_liquid_policy(), "workbench":false, "telemetry":false}):
		push_error("reset refused " + str(world.get_last_tick_error())); quit(2); return
	world.set_simulation_window_enabled(false)
	# Outer frame and floor.
	_rect(4, 4, 2, N - 8, ROCK); _rect(N - 6, 4, 2, N - 8, ROCK); _rect(4, N - 6, N - 8, 2, ROCK)
	# Sealed reservoir: interior x 100..155, y 40..119; lid at y 38.
	_rect(98, 38, 60, 2, ROCK)
	_rect(98, 40, 2, 82, ROCK); _rect(156, 40, 2, 82, ROCK); _rect(98, 120, 60, 2, ROCK)
	if scene == "outlet":
		_rect(100, 70, 56, 50, WATER)
		_rect(128, 120, 1, 2, 0) # one-cell bottom outlet
	else:
		# Lip: right wall notch y 60..65 (a 6-cell slot); Water stands above it.
		_rect(100, 52, 56, 68, WATER)
		_rect(156, 60, 2, 6, 0)
	var rows: Array = []
	var initial := _sample(0, 0.0)
	rows.append(initial)
	var last_res_change := 0
	var last_downstream_motion := 0
	var prev_res: int = initial.reservoir
	var prev_cells := PackedByteArray()
	for tick: int in range(1, total_ticks + 1):
		var t0 := Time.get_ticks_usec()
		if not world.simulation_tick(): push_error("tick failed " + str(world.get_last_tick_error())); break
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if tick % 10 == 0 or tick == total_ticks:
			var row := _sample(tick, ms)
			if row.reservoir != prev_res: last_res_change = tick
			prev_res = row.reservoir
			var snap: Dictionary = world.diagnostic_snapshot(Vector2i(6, 122), Vector2i(N - 12, N - 128))
			var cells: PackedByteArray = snap.get("cells", PackedByteArray())
			if prev_cells.size() == cells.size() and cells != prev_cells: last_downstream_motion = tick
			prev_cells = cells
			row["last_res_change"] = last_res_change
			row["last_downstream_motion"] = last_downstream_motion
			rows.append(row)
	var out := {"scene":scene, "wave_flow":wave, "ticks":total_ticks, "rows":rows,
		"last_reservoir_change":last_res_change, "last_downstream_motion":last_downstream_motion}
	# End-state detail: residual reservoir cells and downstream churn per tick.
	var residual: Array = []
	var rc0: PackedByteArray = world.take_render_snapshot(true).get("cells", PackedByteArray())
	for y: int in range(40, 120):
		for x: int in range(100, 156):
			var i := (y * N + x) * 2
			if rc0[i] == WATER: residual.append([x, y, int(rc0[i + 1])])
	var churn: Array = []
	for k: int in range(20):
		var before: PackedByteArray = world.take_render_snapshot(true).get("cells", PackedByteArray())
		world.simulation_tick()
		var after: PackedByteArray = world.take_render_snapshot(true).get("cells", PackedByteArray())
		var changed := 0
		for i: int in range(0, before.size(), 2):
			if before[i] != after[i] or before[i + 1] != after[i + 1]: changed += 1
		churn.append(changed)
	out["residual_cells"] = residual
	out["churn_cells_per_tick"] = churn
	print("LOWFLOW_END " + JSON.stringify({"residual_cells":residual.size(), "residual_sample":residual.slice(0, 16), "churn":churn}))
	var path := OS.get_environment("LOWFLOW_OUT")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	var last: Dictionary = rows[rows.size() - 1]
	print("LOWFLOW " + JSON.stringify({"scene":scene, "wave":wave, "initial_total":initial.total, "final":last,
		"last_reservoir_change":last_res_change, "last_downstream_motion":last_downstream_motion}))
	quit(0)

func _sample(tick: int, ms: float) -> Dictionary:
	var status: Dictionary = world.get_wave_flow_status()
	var res: Dictionary = world.diagnostic_snapshot(Vector2i(100, 40), Vector2i(56, 80))
	var down: Dictionary = world.diagnostic_snapshot(Vector2i(6, 122), Vector2i(N - 12, N - 128))
	var side: Dictionary = world.diagnostic_snapshot(Vector2i(158, 6), Vector2i(N - 164, 116))
	var whole: Dictionary = world.diagnostic_snapshot(Vector2i(0, 0), Vector2i(N, N))
	var total := int(str(status.get("water_quantity", "0")))
	var grid := int(whole.get("water_mass", 0))
	# Renderer-facing condition bytes for every Water cell outside the reservoir.
	var packet: Dictionary = world.take_render_snapshot(true)
	var rc: PackedByteArray = packet.get("cells", PackedByteArray())
	var hist := [0, 0, 0, 0, 0] # condition 1..63 (1 sample), 64..127, 128..191, 192..254, 255
	var tiny := 0 # condition 1..8
	var outside := 0
	if rc.size() >= N * N * 2:
		for y: int in range(N):
			for x: int in range(N):
				if x >= 100 and x < 156 and y >= 40 and y < 120: continue
				var i := (y * N + x) * 2
				if rc[i] != WATER: continue
				var c := int(rc[i + 1])
				outside += 1
				if c <= 8: tiny += 1
				hist[mini(4, c / 64) if c < 255 else 4] += 1
	return {"tick":tick, "ms":snappedf(ms, 0.001), "total":total, "grid":grid, "in_flight":total - grid,
		"reservoir":int(res.get("water_mass", 0)), "downstream":int(down.get("water_mass", 0)) + int(side.get("water_mass", 0)),
		"outside_cells":outside, "tiny_cells":tiny, "cond_hist":hist,
		"active_chunks":int(status.get("active_chunks", 0)), "ballistic":world.inspect_ballistic_parcels(1).size() if tick % 100 == 0 else -1}
