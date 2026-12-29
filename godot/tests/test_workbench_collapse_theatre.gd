extends "res://tests/test_workbench_session_lifetime.gd"

# Collapse Theatre through its own entry points. The control stands. The first
# failure brings it down without a hold, with nothing left hanging, every solid
# cell accounted for, and the same collapse the second time. The World stays an
# ordinary Workbench World, and the theatre gives back what it borrowed.
const Theatre = preload("res://scripts/workbench_collapse_theatre.gd")
const Model = preload("res://scripts/workbench_structure_model.gd")
const SOLID := [1,7,31,40,43,57,58,62,63,64,66,70,71,72]
var show_: Control
var ctl: Node

func adopt(main: Node) -> void:
	host = main
	ui = host.shared_workbench
	show_ = ui.theatre
	ctl = host.workbench_mechanics

func opened(old: int) -> bool:
	if not await until(func() -> bool: return is_instance_valid(current_scene) and (old == 0 or current_scene.get_instance_id() != old) and current_scene.get("shared_workbench") != null \
			and current_scene.shared_workbench.theatre.phase >= Theatre.Phase.READY,"the tower opens"): return false
	adopt(current_scene)
	return check(ctl != null and ctl.active(),"in shared Structures / "+str(ui.message))

func turns(count: int) -> bool:
	return await until(func() -> bool: return show_.ticks() >= count or not ctl.active(),"%d turns" % count) and check(ctl.active() and ctl.fault.is_empty(),"no hold / "+ctl.fault)

func poses() -> Array:
	return show_._shards().map(func(s: Dictionary) -> Array: return [int(s.id),int(s.structural),snappedf(s.position_x,.001),snappedf(s.position_y,.001),snappedf(s.rotation,.0001)])

# Solid cells wherever they are, World or loose piece, and every one the ledgers
# say has been cut out, eaten, burnt or ground up so far.
func solids() -> Dictionary:
	var native: Dictionary = ctl.material._world.object_shard_snapshot(false,true)
	var cells := 0
	var gone := 0
	for id: int in SOLID:
		cells += int(native.world_material_counts[id])
		for list: Array in [["authored_destroyed",1],["destroyed",1],["authored_created",-1],["created",-1],["world_tick_delta",-1]]: gone += int(native.accounting[list[0]][id])*int(list[1])
	for shard: Dictionary in native.shards: if shard.get("owns_inventory",false): cells += int(shard.structural)
	return {"cells":cells,"gone":gone}

# The load model alone, away from any World.
func model(data: Dictionary) -> void:
	var stands: RefCounted = Model.build(data)
	for i: int in 2000: if not stands.advance().is_empty(): break
	check(stands.turn == 2000 and stands.held() == data.modules.size(),"nothing gives while nothing has failed")
	var falls: RefCounted = Model.build(data)
	for id: String in ["L1.0","L1.1"]: falls.erode(id,0.0)
	for i: int in 400: for row: Dictionary in falls.advance(): falls.release(row)
	check(falls.held() < data.modules.size() and not falls.modules["L1"].held,"two columns gone bring down what stood on them")
	check(falls.modules["A0"].held,"the annex does not care")

func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	adopt(host)
	var data: Dictionary = Theatre.read()
	if not check(not data.is_empty() and data.modules.size() == 22,"the file reads"): return false
	model(data)
	var sheet: Dictionary = Theatre.cells(data)
	check(not sheet.is_empty(),"its cells match their hash")
	var west: Dictionary = Theatre.dress(data,sheet,"west","show")
	var control: Dictionary = Theatre.dress(data,sheet,"control","show")
	var differ := 0
	for at: int in range(0,sheet.cells.size(),2):
		if west.cells[at] != control.cells[at]:
			differ += 1
			if west.cells[at] != 12 or control.cells[at] != 3: differ = -1000000
	check(differ > 100,"the control is the same drawing with water for acid, %d cells" % differ)
	# The command asks before it replaces anything.
	var mine: Dictionary = ui.applied.duplicate(true)
	check(show_.open() and show_._card.visible and ui.applied == mine and not show_.running(),"the command shows a card and changes nothing")
	show_._put_card_away()
	check(not show_.visible and ui.applied == mine,"keeping the map keeps it")
	var hz := Engine.physics_ticks_per_second
	if not check(show_.start("control","show",true),"open the control / "+str(ui.message)): return false
	if not await opened(0) or not await turns(420): return false
	check(show_.model.held() == 22 and show_._shards().is_empty() and show_.model.broken.is_empty(),"the control stands: %d of 22" % show_.model.held())
	# The first failure. A running World is replaced only through its own restart.
	var runs: Array = []
	for go: int in 2:
		var old := host.get_instance_id()
		if not check(show_.start("west","show",true) if go == 0 else show_.restart(true),"start the first failure / "+str(ui.message)): return false
		host = null
		if not await opened(old): return false
		# The owner can have another interval in flight when the wait
		# resumes. Never read cell or candidate ledgers while it owns them.
		if not check(ctl.settle_for_pause(),"settle before initial count"): return false
		var before: Dictionary = solids()
		# Several turns may share a frame, so the picture is taken at the turn itself, not when the wait notices it.
		var at_turn: Array = []
		ctl.turn_finished.connect(func() -> void: if show_.ticks() == 330: at_turn.assign(poses()))
		if not await turns(330): return false
		runs.append(at_turn)
		if go == 1: break
		if not check(ctl.settle_for_pause(),"settle before checking release"): return false
		var native: Dictionary = ctl.material._world.object_shard_snapshot(false,true)
		check(show_.model.held() < 12 and show_.peak.loose >= 12,"it comes down: %d standing, %d loose at once" % [show_.model.held(),show_.peak.loose])
		check(show_.events.any(func(e: Dictionary) -> bool: return e.kind == "crushed"),"floors are crushed under what lies on them")
		# A floor that has given way keeps its place until a body is free for it. Any
		# other large part that nothing holds has been forgotten in the air.
		var queued: Array = []
		for row: Dictionary in show_.waiting: for id: String in row.loose: queued.append(show_.model.modules[id].box)
		var hanging: Array = native.admission.candidates.filter(func(c: Dictionary) -> bool: return c.reason not in ["UnknownBoundary","Anchored"] and c.cells >= 200 \
			and not queued.any(func(box: Rect2) -> bool: return box.grow(2).has_point(Vector2(c.x+1,c.y+1))))
		check(hanging.is_empty(),"no floor is cut free and left hanging / "+str(hanging))
		# Solid cells become rubble, or leave through the ledgers of acid and fire. None are simply gone.
		var after: Dictionary = solids()
		var rubble := 0
		for id: int in [13,29,213,134]: rubble += int(native.world_material_counts[id])
		# The ledgers name every solid cell that was cut out, eaten or burnt, wherever it was.
		check(before.cells-after.cells == after.gone-before.gone,"%d solid cells at the start, %d now: the ledgers name %d of the %d that went, %d of them rubble" % [before.cells,after.cells,after.gone-before.gone,before.cells-after.cells,rubble])
		check(show_.wb.host.workbench_mechanical_active() and ctl.overlap_alone,"one shared World, stepped by the same owner")
	check(runs[0] == runs[1] and runs[0].size() > 8,"the same collapse the second time, %d pieces to a thousandth of a cell" % runs[0].size())
	# Nothing solid may hang in the air by itself: the solver would rest a floor on it.
	ctl.drop_specks()
	check(ctl.material._world.object_shard_loose_specks(24).is_empty(),"no crumb is left hanging in the air")
	# Another fall is another collapse of the same building, and it is a numbered one.
	var next: int = host.get_instance_id()
	if not check(show_.start("west","show",true,1),"start another fall / "+str(ui.message)): return false
	host = null
	if not await opened(next): return false
	if not await turns(330): return false
	check(show_.report().fall == 1 and poses() != runs[0],"another fall comes down differently")
	# Winding is the same run, faster; and it hands the pace back.
	show_.wind(360)
	if not await until(func() -> bool: return show_.ticks() >= 360 and show_._wind_to < 0,"wind forward"): return false
	check(host.paused and ctl.turns_a_frame == 1,"it stops there, paused")
	show_.leave()
	check(Engine.physics_ticks_per_second == hz and not ctl.overlap_alone and not show_.visible,"closing gives the clock and the controls back")
	check(ctl.active(),"and leaves the World as it is")
	evidence.append({"standing":show_.model.held(),"poses":runs[0]})
	return true
