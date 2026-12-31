extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Exercise the independent Workbench valve control at a settled boundary.
# The mission path uses the same two gates. Only the World can sever the pin.


func exercise() -> void:
	var leaf := "header-gallery"
	if not check(bench.applied.deckwalker.has("pressure"),"Pressure loaded"): return
	if not check(bench.toggle_pause(),"run the authored start"): return
	if not await turns(18): return
	var state: Dictionary = bench.foreground.state(leaf)
	print("HEADER ",state)
	if not check(state.phase=="attached","intact pin before actuation"): return
	if not check(bench.equipment.toggle("valve",0),"open outer bulkhead"): return
	if not await turns(8): return
	check(bench.foreground.state(leaf).phase=="attached","independent gate leaves pin intact")
	if not check(bench.equipment.toggle("valve",1),"open header"): return
	for attempt: int in 8:
		if not await turns(12): return
		if bench.foreground.state(leaf).phase=="physical": break
	state = bench.foreground.state(leaf)
	print("RELEASE ",state)
	check(state.phase=="physical","loss of last pin admits gallery into Play")
	check(bench.foreground.state("cargo-gallery").phase=="attached","unrelated crane still anchored")

