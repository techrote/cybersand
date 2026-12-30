extends "res://tests/test_foundry3.gd"
## A dry first press must keep PC zero parked. Refill the four fluid areas
## only. Neither the stroke, its receipt nor the next instruction is injected.
const HEADER := [Rect2i(50,55,69,67),Rect2i(119,64,4,22),Rect2i(123,55,45,67),Rect2i(168,116,66,6)]
const BATH := Vector2i(1376,1216)
const TAPS := [Vector2i(767,1036),Vector2i(1478,1215),Vector2i(1735,1384),
		Vector2i(898,1546),Vector2i(1094,1215),Vector2i(1351,1384)]


func charge(stock: int) -> void:
	for box: Rect2i in HEADER:
		for y in range(box.position.y,box.end.y):
			for x in range(box.position.x,box.end.x):
				world.emit_disc(BATH.x+x,BATH.y+y,0,stock)


func trays() -> Array:
	var amounts := []
	for x in [1473,1089]:
		var cells: Dictionary = world.diagnostic_snapshot(Vector2i(x,1426),Vector2i(244,54),false)
		amounts.append(cells.counts[24 if x==1473 else 16])
	return amounts


func _initialize() -> void:
	if not install(3,false,"foundry3"):
		quit(1)
		return
	charge(0)
	var seen := [[],[],[],[],[],[]]
	var writes := []
	var old := 0
	var opened := 0
	var shut := true
	var done := false
	for tick in range(1,15001):
		if not world.simulation_tick():
			require(false,world.get_last_tick_error())
			break
		var live := 0
		for i in TAPS.size():
			var at: Vector2i = TAPS[i]
			if level(at.x,at.y)<240: continue
			live |= 1<<i
			if old & (1<<i): continue
			seen[i].append(tick)
			if i==0: writes.append(issue())
			print("REFILL tick ",tick," port ",at," PC ",pc()," RAM ",mem())
		old=live
		var closed: bool = world.stored_material_at(1610,1337)==229
		if shut and not closed: opened+=1
		shut=closed
		if tick==6500:
			print("REFILL dry ",tick," ports ",seen," PC ",pc()," RAM ",mem()," trays ",trays())
			require(pc()==0 and mem()==[1,0,0,0] and writes==[ADD],"First ADD retained while waiting")
			require(seen[1].size()==1 and seen[2].is_empty() and seen[3].is_empty(),"One bath order, no receipt or return")
			require(level(1544,1324)==0 and level(1558,1323)>=240 and opened==0 and trays()==[0,0],"Dry header held order without a stroke")
			charge(24)
		if not seen[5].is_empty() and tick%40==0 and mem()==[1,6,0,0]:
			print("REFILL resumed ",tick," ports ",seen," PC ",pc()," RAM ",mem()," trays ",trays())
			done=true
			break
	require(done and writes==[ADD,LOAD] and pc()==1,"Exactly one LOAD after parked ADD")
	require(opened==1 and level(1558,1323)==0 and level(1544,1324)>=240,"Recharge released one pending stroke")
	require(seen[1].size()==1 and seen[2].size()==1 and seen[3].size()==1 and seen[4].size()==1 and seen[5].size()==1,"One order and receipt per press, one return before LOAD")
	if done and errors==0:
		require(seen[2][0]>6500 and seen[3][0]>seen[2][0] and seen[0][1]>seen[3][0] and seen[4][0]>seen[0][1] and seen[5][0]>seen[4][0],"Bath receipt precedes return, LOAD and Oil receipt")
		var amounts := trays()
		require(amounts[0]>0 and amounts[1]>0,"Both trays contain delivered stock")
	print("REFILL errors ",errors)
	quit(1 if errors else 0)
