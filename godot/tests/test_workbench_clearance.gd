extends SceneTree
# The clearance wash against rooms whose answer is known.
const Clearance = preload("res://scripts/workbench_clearance.gd")
var faults := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		faults += 1
		push_error(what)
func room(rows: Array) -> Array:
	var bytes := PackedByteArray()
	for row: String in rows: for c: String in row: bytes.append(int(c == "#"))
	return [bytes,Vector2i(rows[0].length(),rows.size())]
func _initialize() -> void:
	# A corridor four high that narrows to two: a 3 x 3 body stops at the throat, a 3 x 2 body goes through.
	var hall := room(["############","#....##....#","#....##....#","#..........#","#..........#","############"])
	var tall := Clearance.measure(hall[0],hall[1],Vector2i(3,3))
	var low := Clearance.measure(hall[0],hall[1],Vector2i(3,2))
	var at := func(map: PackedByteArray, x: int, y: int) -> int: return map[y*12+x]
	check(at.call(tall,2,2) == 2 and at.call(tall,9,2) == 2,"a tall body fits either side")
	check(at.call(tall,5,3) == 1 and at.call(tall,6,4) == 1,"the throat is open but too tight for it")
	check(at.call(low,5,3) == 2 and at.call(low,6,4) == 2,"a low body goes through")
	check(at.call(low,0,0) == 0 and at.call(low,5,1) == 0,"solid cells are never room")
	var none := Clearance.measure(hall[0],hall[1],Vector2i(20,3))
	check(not none.has(2),"a body larger than the room fits nowhere")
	var brute_ok := true
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for round_: int in 20:
		var size := Vector2i(23,17)
		var solid := PackedByteArray()
		for i: int in size.x*size.y: solid.append(int(random.randf() < 0.12))
		var need := Vector2i(random.randi_range(1,5),random.randi_range(1,5))
		var got := Clearance.measure(solid,size,need)
		var want := PackedByteArray()
		for i: int in solid.size(): want.append(0 if solid[i] else 1)
		for y: int in size.y-need.y+1: for x: int in size.x-need.x+1:
			var free := true
			for j: int in need.y: for i: int in need.x: free = free and solid[(y+j)*size.x+x+i] == 0
			if free: for j: int in need.y: for i: int in need.x: want[(y+j)*size.x+x+i] = 2
		brute_ok = brute_ok and got == want
	check(brute_ok,"the fast count agrees with trying every placement")
	check(Clearance.size_for("pixeltank_scout_virtual").y >= 18 and Clearance.size_for("gyrocrate").x >= 8,"machines report their real size, tracks included")
	print("CLEARANCE ","PASS" if faults == 0 else "FAIL %d" % faults)
	quit(mini(faults,1))
