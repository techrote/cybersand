extends "../../destruction/capture.gd"
## The Busy Worlds capture, unchanged, plus one observation after the last
## measured turn: the native physical state hash and the World's own Wave
## counters. summarize() runs once the final turn has settled and play has
## stopped, so nothing here enters a timing.
## UNCAPPED=1 takes away the display and clock limits (Engine Lab's own two
## settings), so turns follow each other as fast as this machine can go. A turn
## still advances the World by 1/60 s; only the wall clock differs.
var state := {}

func prepare() -> bool:
	if not await super.prepare(): return false
	if OS.get_environment("UNCAPPED") == "1":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		host.engine_lab_set_rapier_hz(1000)
	return true

func summarize(lo: int = -1, hi: int = -1) -> Dictionary:
	if state.is_empty():
		var world: Object = ctl.material._world
		state = {"hash":world.get_physical_state_hash(),"version":world.get_physical_state_hash_version(),
			"tick":world.get_tick_index(),"wave":world.get_wave_flow_status()}
		print("STATE ",state.hash," tick ",state.tick)
	var row := super.summarize(lo,hi)
	if lo < 0: row["state"] = state
	return row
