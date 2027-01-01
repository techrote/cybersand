extends "../../destruction/capture.gd"
## What a live Water law costs in the game: the flood of capture.gd with the law
## ramped while both slabs fall. LIVE=off (nothing asked), ramp (60 ticks to another
## law at turn 90 and 60 back at turn 200) or once (the same two changes, at once).
const Laws = preload("res://scripts/workbench_water_laws.gd")
var live := OS.get_environment("LIVE")
var asked := []
var state := {}

func on_turn() -> void:
	var n: int = ctl.completed_intervals
	if live != "off" and n in [90,200]:
		var law: Dictionary = Laws.gameplay()
		if n == 90: law = Laws.shaped(law,{"life":-40,"flow":40,"spray":40})
		var id: int = host.request_wave_law(law,60 if live == "ramp" else 0)
		asked.append([n,id])
	super.on_turn()

func summarize(lo: int = -1, hi: int = -1) -> Dictionary:
	var row := super.summarize(lo,hi)
	if state.is_empty():
		var wave: Dictionary = ctl.material._world.get_wave_flow_status()
		state = {"hash":ctl.material._world.get_physical_state_hash(),"tick":ctl.material._world.get_tick_index(),"wave":wave}
		print("LIVE ",live," asked ",asked," last answer ",ctl.wave_law_receipt," ramp ",wave.ramp)
	if lo < 0:
		row["state"] = state
		row["ramp_window"] = super.summarize(90,150)
		row["back_window"] = super.summarize(200,260)
	return row
