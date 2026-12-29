extends "res://tests/test_foundry_cells.gd"
## Real return line, right to left around two corners, into a vertical lead.
func _initialize() -> void:
	for shift in [0,9]:
		var size := Vector2i(640,256)
		var ok: bool = world.diagnostic_reset({"workers":1+shift%2,"extent":size,"wave_flow":true,"liquid_policy":bridge.default_liquid_policy()})
		require(ok,"Reset return bench")
		world.set_simulation_window_enabled(true)
		world.set_simulation_window(Vector2i.ZERO,size,0,0)
		socket(540+shift,180)
		fill(541+shift,180,299)
		fill(542+shift,180,294,10)
		fill(552+shift,40,146,1,141)
		fill(40+shift,40,146,512)
		fill(40+shift,41,297,1,18)
		fill(43+shift,42,231,9,5)
		wet(540+shift,180,true)
		var edges := edge_times(40+shift,58,380,true)
		wet(540+shift,180,false)
		var rest := edge_times(40+shift,58,1520,true)
		print("Reverse input ",shift," edges ",edges," rest ",rest)
		require(edges.is_empty() and rest.size()==14, "Expected seven returned pulses")
	quit(1 if failures else 0)
