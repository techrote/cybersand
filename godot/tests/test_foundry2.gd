extends "res://tests/test_foundry.gd"
## Install the actual Play plane, including initial material state. Inspect only.
const ROM = preload("res://tests/foundry2_display.gd")

func receipt() -> int:
	var prefix := 0
	for i in 8:
		if level(136+53*i,788)>=240: prefix |= 1<<i
	return prefix

func rack(x: int) -> Array:
	var words := []
	for i in 4:
		var n := 0
		for bit in 8:
			if level(x+160+28*i+58*bit,1377+70*i)>=240: n |= 1<<bit
		words.append(n)
	return words

func frame(dy: int, threshold: int) -> Array:
	var words := []
	for r in 5:
		var n := 0
		for c in 8:
			if level(602+26*c,952+dy+40*r)>=threshold: n |= 128>>c
		words.append(n)
	return words

func observe(t: int) -> void:
	print("t ",t," Q ",word(214,390)," wait ",level(1120,1194),"/",level(1456,1194),
		" addr ",receipt()," RUN ",level(586,836)," next ",level(580,901),
		" price ",rack(40)," heat ",rack(770)," panel ",frame(90,48))

func trial(kind: String) -> void:
	if not install(2,false,"foundry2"):
		require(false,"Load Foundry II")
		return
	if kind=="bath":
		world.emit_disc(170,878,2,16)
		world.emit_disc(163,815,2,16)
	if kind=="cut":
		world.emit_disc(1072,1082,0,0)
		world.emit_disc(113,686,2,0)
	if kind=="loop":
		world.emit_disc(155,686,2,0)
		world.emit_disc(68,727,2,16)
		world.emit_disc(516,686,2,16)
	require(kind in ["default","bath","cut","loop"],"Unknown program "+kind)
	var taps := [Vector2i(920,937),Vector2i(1256,937),Vector2i(1117,1082),Vector2i(1453,1082),Vector2i(94,715),Vector2i(39,1316),Vector2i(769,1316)]
	var edges := [[],[],[],[],[],[],[]]
	var prev := [false,false,false,false,false,false,false]
	var limit := 13200 if kind in ["default","loop"] else (6650 if kind=="cut" else 4500)
	for t in range(1,limit+1):
		if kind=="loop":
			if t==450: world.emit_disc(128,586,2,16)
			if t==870: world.emit_disc(128,586,2,0)
			if t==1150:
				require(level(398,639)>=240 and level(580,901)>=240 and edges[0].is_empty() and edges[1].is_empty(),"Stored diversion, no start without STEP")
				world.emit_disc(155,686,2,16)
			if t==10000: world.emit_disc(113,686,2,0)
			if level(91,744)>=240 and t%20==0: print("rewind ",t)
		if kind=="cut" and t==1500:
			world.emit_disc(155,686,2,0)
		if kind=="cut" and t==3050:
			require(receipt()==0 and edges[0].size()==1 and edges[2].is_empty(),"No credit for the cut")
			require(count_at(883,1124,221,42,16)>0 and level(1120,1194)>=240,"Fluid present with WAIT high")
			world.emit_disc(1072,1082,0,294)
			world.emit_disc(155,686,2,16)
		advance(1)
		for k in taps.size():
			var on := level(taps[k].x,taps[k].y)>=240
			if on and not prev[k]:
				edges[k].append(t)
				print(kind," ",t," edge ",k)
			prev[k]=on
		if t%500==0: observe(t)
	print(kind," edges ",edges)
	if kind=="loop":
		require(edges[2].size()==2 and edges[3].size()==2 and edges[4].size()==4,"Four returned reads")
		require(edges[3].size()==2 and edges[2].size()==2 and edges[3][0]<edges[2][0] and edges[2][0]<edges[3][1] and edges[3][1]<edges[2][1],"Brine Oil twice")
		require(receipt()==0 and frame(90,48)==ROM.FRAMES[0],"Loop cleared the order")
		require(rack(40)==[46,105,163,230] and rack(770)==[16,37,0,0],"Running totals survive loop")
		return
	var expected := 4 if kind=="default" else (1 if kind in ["bath","cut"] else 0)
	require((level(611,863)>=48)==(level(586,836)<240),"LIMIT follows inverted permit")
	require(receipt()==(1<<expected)-1,"Delivery count")
	require(frame(77,240)==ROM.FRAMES[expected] and frame(90,48)==ROM.FRAMES[expected],"Matrix")
	require(edges[4].size()==expected,"Returned receipts")
	if kind=="default":
		require(edges[0].size()==2 and edges[1].size()==2 and edges[2].size()==2 and edges[3].size()==2,"Two deliveries of each fluid")
		require(edges[2].size()==2 and edges[3].size()==2 and edges[2][0]<edges[3][0] and edges[3][1]<edges[2][1] and level(586,836)==0,"Oil Bath Bath Oil then HALT")
	if kind=="bath":
		require(edges[0].is_empty() and edges[1].size()==1 and level(586,836)==0,"One Brine and halt")
	if kind=="cut":
		require(edges[0].size()==2 and edges[2].size()==1 and level(1120,1194)==0,"Repair and one manual retry")
	require(rack(40)==([46,105,163,230] if kind=="default" else ([46,0,0,0] if kind in ["bath","cut"] else [0,0,0,0])),"PRICE")
	require(rack(770)==([16,37,0,0] if kind=="default" else ([16,0,0,0] if kind=="bath" else [0,0,0,0])),"HEAT")

	if kind=="cut":
		world.emit_disc(80,732,2,16)
		advance(1000)
		observe(limit+1000)
		require(receipt()==0 and frame(90,48)==ROM.FRAMES[0],"ZERO rewinds the program")
		require(rack(40)==[46,0,0,0],"Ledger survives order reset")
		world.emit_disc(60,1306,2,16)
		advance(700)
		require(rack(40)==[0,0,0,0],"Dedicated ledger reset")


func _initialize() -> void:
	var cases := OS.get_cmdline_user_args()
	if cases.is_empty(): cases = PackedStringArray(["default","bath","cut","loop"])
	for name in cases: trial(name)
	print("FOUNDRY II errors ",errors)
	quit(1 if errors else 0)
