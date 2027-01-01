extends "res://tests/test_physical_usables_runtime.gd"

# EL-002: real native cells and the existing U25/U29 device runtime;
# authored fixed-processor frames, no live actor route or physical solver time.
func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL002 requires source-matched native World")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for reversed: bool in [false, true]:
		for jam: String in ["none", "salt", "dust"]:
			_chain(reversed, jam)
	print("EL002 checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _chain(reversed: bool, jam: String) -> void:
	_reset(Catalog.index_for(&"brine_splitter"))
	frame.actors.append(_actor(Catalog.index_for(&"sludge_scrubber"), 1, Vector2(108.5,98.5), 2))
	frame.devices.clear()
	for actor: Dictionary in frame.actors:
		actor.state = "fixed"
		var device: Dictionary = {}
		for key: String in ["instance_id", "actor_id", "equipment_epoch", "usable_index", "body_id", "position", "rotation", "half_extents", "state"]:
			device[key] = actor[key]
		frame.devices.append(device)
	_masks()
	var upstream_a := Vector2i(97,100)
	var upstream_b := Vector2i(97,102)
	var shared := Vector2i(105,100)
	var salt := Vector2i(105,102)
	var sludge := Vector2i(105,98)
	var water := Vector2i(113,98)
	var dust := Vector2i(113,100)
	_emit(upstream_a,24)
	_emit(upstream_b,24)
	_emit(sludge,32)
	if jam == "salt":
		_emit(salt,13)
	if jam == "dust":
		_emit(dust,13)
	var requests: Array = []
	if reversed:
		requests.append(_request("deploy",1))
		requests.append(_request("deploy",0))
	else:
		requests.append(_request("deploy",0))
		requests.append(_request("deploy",1))
	var result: Dictionary = _step(requests)
	_check(result.receipts.size() == 2 and result.objects.size() == 2, "two native devices admitted: " + str(result.receipts))
	if result.objects.size() != 2:
		return
	for _i: int in range(3):
		result = _step([], 0.40)
	var states := {}
	for obj: Dictionary in result.objects:
		states[int(obj.actor_id)] = [obj.status, obj.cycles, obj.stock]
	var cells: Array = []
	for p: Vector2i in [upstream_a,upstream_b,shared,salt,sludge,water,dust]:
		cells.append(int(world.material_at(p.x,p.y)))
	print(JSON.stringify({"reversed": reversed,"jam": jam,"states":states,"cells":cells}))
	var target: Array = [0,0,0,23,0,3,14]
	if jam == "salt":
		target = [24,24,0,13,32,0,0]
	elif jam == "dust":
		target = [0,0,3,23,32,0,13]
	_check(cells == target, "native cell census for " + jam + ": " + str(cells))
	var cycles_a: int = 0 if jam == "salt" else 1
	var cycles_b: int = 1 if jam == "none" else 0
	_check(int(states[0][1]) == cycles_a and int(states[0][2]) == 16-cycles_a, "splitter finite stock")
	_check(int(states[1][1]) == cycles_b and int(states[1][2]) == 16-cycles_b, "scrubber finite stock")

