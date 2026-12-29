extends SceneTree
## Native-only timing pockets. The stimuli are painted materials. No cell state
## injection, renderer sampling, hidden clock or gameplay controller.
var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
var failures: Array[String] = []


func require(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func fill(x: int, y: int, id: int, w := 1, h := 1) -> void:
	require(world.diagnostic_fill_rect(Vector2i(x,y), Vector2i(w,h), id),
		"paint %d at %d,%d" % [id,x,y])


func socket(x: int, y: int) -> void:
	# One enclosed cell immediately above Brine Probe 287.
	fill(x-1,y-2,1,3,3)
	fill(x,y-1,0)
	fill(x,y,287)


func wet(x: int, y: int, active: bool) -> void:
	world.emit_disc(x,y-1,0,24 if active else 0)


func cell(x: int, y: int) -> Dictionary:
	return bridge.inspect_material_lab_cell(world,Vector2i(x,y))


func a(x: int, y: int) -> int:
	return cell(x,y).state_a


func advance(n: int) -> void:
	for i in n:
		if not world.simulation_tick():
			require(false,"native tick failed")
			return


func edge_times(x: int, y: int, ticks: int, level: bool) -> Array[int]:
	var times: Array[int] = []
	var old := false
	for i in ticks:
		advance(1)
		var value := a(x,y)
		var live := value>=240 if level else value>=1 and value<=4
		if live!=old:
			times.append(i+1)
		old=live
	return times


func cadence() -> void:
	socket(12,10)
	fill(13,10,299)
	fill(14,10,294)
	advance(130)
	require(a(13,10)==0 and a(14,10)==0,"Tick and receiver idle")
	for trial in 2:
		wet(12,10,true)
		var times := edge_times(13,10,286,true)
		print("Tick Relay edges ",times)
		require(times.size()==10,"five full Tick pulses")
		for i in range(1,times.size()):
			require(times[i]-times[i-1]==(8 if i%2 else 50),"Tick pulse width or rest")
		wet(12,10,false)
		advance(12)
		require(a(13,10)==0 and a(14,10)==0,"Tick release clears countdown and output")
	wet(12,10,true)
	advance(4)
	require(a(13,10)>=240 and a(14,10)==255,"Tick drives a downstream diode")
	wet(12,10,false)
	advance(4)
	require(a(13,10)==0 and a(14,10)==0,"disabling cuts a live Tick pulse")
	socket(12,90)
	fill(13,90,222)
	wet(12,90,true)
	var times := edge_times(13,90,310,false)
	print("Delay Cell edges ",times)
	require(times.size()==6,"three complete delayed pulses")
	for i in range(1,times.size()):
		require(times[i]-times[i-1]==(8 if i%2 else 110),"Delay pulse width or rest")


func latch() -> void:
	socket(24,30)
	socket(30,22)
	fill(25,30,294,5)
	fill(30,23,297,1,7)
	fill(30,30,298)
	wet(24,30,true)
	advance(20)
	require(a(30,30)==255,"west sets")
	wet(24,30,false)
	advance(360)
	require(a(29,30)==0 and a(30,30)==255,"hold after full set release")
	wet(24,30,true)
	wet(30,22,true)
	advance(24)
	require(a(29,30)==255 and a(30,29)==255 and a(30,30)==0,"north reset dominates set")
	wet(24,30,false)
	advance(12)
	wet(30,22,false)
	advance(12)
	require(a(30,30)==0,"cleared bit retained")
	print("Seal set, hold 360, simultaneous reset, release ",a(30,30))


func lamps() -> void:
	socket(12,47)
	fill(13,48,231)
	fill(14,49,231)
	fill(16,51,231)
	wet(12,47,true)
	advance(80)
	print("lamp one diagonal, two diagonals, gap ",[a(13,48),a(14,49),a(16,51)])
	require(a(13,48)>=48 and a(14,49)>=48 and a(16,51)==0,"diagonal spread and gap")
	wet(12,47,false)
	var fade := -1
	for i in 360:
		advance(1)
		if i==15:
			require(a(12,47)==0 and a(14,49)>=48,"afterglow outlives the source")
		if fade<0 and a(13,48)<48 and a(14,49)<48:
			fade=i+1
	print("lamp pair below 48 after release ",fade," ticks")
	require(fade>16 and a(13,48)==0 and a(14,49)==0,"pair fades completely")


func history() -> void:
	socket(12,68)
	fill(13,68,165)
	fill(14,68,294)
	fill(14,69,231)
	wet(12,68,true)
	var first := edge_times(14,68,40,true)
	wet(12,68,false)
	advance(240)
	print("Mesh diode edges ",first," retained A/B ",[a(13,68),cell(13,68).state_b]," lamp ",a(14,69))
	require(first.size()==2 and a(13,68)==0 and int(cell(13,68).state_b)==128,"Mesh records once")
	require(a(14,68)==0 and a(14,69)>=48,"recorded Mesh holds lamp, not diode")
	wet(12,68,true)
	require(edge_times(14,68,50,true).is_empty(),"spent Mesh refuses second arrival")
	wet(12,68,false)
	fill(13,67,148)
	advance(240)
	require(int(cell(13,68).state_b)==0 and a(14,69)==0,"Inhibitor clears history")
	fill(13,67,0)
	wet(12,68,true)
	require(edge_times(14,68,40,true).size()==2,"Mesh rearmed after erase")


func pair() -> void:
	for x in [32,48]:
		socket(x-1,90)
		socket(x+1,90)
		fill(x,90,223)
		wet(x-1,90,true)
	advance(16)
	for x in [32,48]:
		require(a(x,90)==0,"one-sided input")
		wet(x-1,90,false)
	advance(30)
	wet(33,90,true)
	var near_edges := edge_times(32,90,40,false)
	require(near_edges.size()==2,"Pair accepts separated arrivals")
	advance(100)
	wet(49,90,true)
	var late_edges := edge_times(48,90,40,false)
	require(late_edges.is_empty(),"Pair forgets old arrivals")
	print("Pair 30-tick gap ",near_edges," 170-tick gap ",late_edges)


func _initialize() -> void:
	var extent := Vector2i(128,128)
	if not world.diagnostic_reset({"workers":1,"extent":extent,"wave_flow":true,
			"liquid_policy":bridge.default_liquid_policy()}):
		push_error("native reset")
		quit(1)
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,extent,0,0)
	cadence()
	latch()
	lamps()
	history()
	pair()
	print("FOUNDRY CELLS ",world.tick_index," ticks, failures ",failures)
	quit(0 if failures.is_empty() else 1)
