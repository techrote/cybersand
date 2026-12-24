extends "res://tests/test_workbench_session_lifetime.gd"

# Demolition Shift through its own entry points: the site opens in shared
# Structures, a live cut frees a real body, that body carries the Scout, a cut
# through loose rubble keeps every cell accounted for, refusals change nothing,
# and a restart rebuilds the uncut site with new bodies, actors and space.
const Shift = preload("res://scripts/workbench_demolition.gd")
const Charges = preload("res://scripts/workbench_charges.gd")
var shift: Control
var ctl: Node

func adopt(main: Node) -> void:
	host = main
	ui = host.shared_workbench
	shift = ui.demolition
	ctl = host.workbench_mechanics

func turns(count: int) -> bool:
	var goal: int = ctl.completed_intervals+count
	return await until(func() -> bool: return ctl.completed_intervals >= goal or not ctl.active(),"%d turns" % count) and check(ctl.active(),"no hold / "+ctl.fault)

func structural() -> int:
	var total := 0
	for shard: Dictionary in ctl.material._frame.get("shards",[]):
		if shard.get("has_body",false): total += int(shard.structural)
	return total

func rids() -> Array:
	return host.physical_actor_session.bodies().map(func(body: RigidBody2D) -> int: return body.get_rid().get_id())

# The carriers the World reserves for loose pieces: each has one owner.
func carriers_single() -> bool:
	var owners := {}
	for shard: Dictionary in ctl.material._frame.get("shards",[]):
		if owners.has(int(shard.id)): return false
		owners[int(shard.id)] = true
	return owners.size() == ctl.material._owner._material_bodies.size()

func focus(node: Node) -> void:
	if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost)

# A charge is credited for what its cut reported. A support that is already gone
# is cleared, a passing refusal is tried again, and a lasting one gives up.
func fuse() -> bool:
	var book := Charges.new(3)
	var always := func(_i: int) -> bool: return true
	check(book.due(5,always) == 0 and book.settle(0,5,{"accepted":true,"reason":"cut"}) == Charges.FIRED,"a cut that went through is fired")
	check(book.due(5,always) == 1 and book.settle(1,5,{"accepted":false,"reason":"nothing_to_cut"}) == Charges.CLEARED,"nothing left to cut is cleared, not fired")
	check(book.settle(2,5,{"accepted":false,"reason":"cut_boundary"}) == Charges.WAITING and book.due(6,always) == -1 and book.due(5+Charges.RETRY_TURNS,always) == 2,"a passing refusal waits before it is tried again")
	for i: int in Charges.TRIES: book.settle(2,100,{"accepted":false,"reason":"cut_boundary"})
	check(book.rows[2].state == Charges.DUD and book.due(900,always) == -1,"and is given up after a fixed number of tries")
	# The real thing: clear one roof support by hand, then let its charge go off.
	var at: Array = shift.site.blast[0].at
	if not check(ctl.cut(Vector2i(int(at[0]),int(at[1]))).get("accepted",false),"clear a roof support first"): return false
	if not await turns(5): return false
	shift._blast(0)
	check(shift._charges.rows[0].state == Charges.CLEARED and shift._charges.count(Charges.FIRED) == 0 and "cleared" in shift._notice,"its charge reports cleared / "+shift._notice)
	shift._blast(1)
	check(shift._charges.rows[1].state == Charges.FIRED and shift._charges.count(Charges.FIRED) == 1,"the next one fires")
	return await turns(5)

func exercise() -> bool:
	current_scene = host
	node_added.connect(focus)
	adopt(host)
	for row: Dictionary in Shift.read().jobs: check(not Shift.cells(Shift.read(),row).is_empty(),"site sheet matches its hash / "+str(row.id))
	if not check(shift.start("road","pixeltank_scout_virtual",false,true),"start / "+str(ui.message)): return false
	if not await until(func() -> bool: return shift.phase == Shift.Phase.READY,"site ready"): return false
	adopt(host)
	var world: int = host.last_uploaded_world_generation
	var actors := rids()
	var space: int = ctl.material._owner._space.get_id()
	var fixed: int = shift._baseline.plug
	var loose: int = ctl.material._body_count()
	check(shift.survey(shift.site.ways[0]).open == false,"the trench starts open")
	check(not shift.cut(Vector2i(266,60)) and ctl.material._body_count() == loose,"rock is refused and nothing changes")
	check(not shift.cut(Vector2i(92,185)) and shift.phase == Shift.Phase.READY and host.paused and shift.cuts.is_empty(),"a refused cut in empty air does not start the clock")
	check(not shift.cut(Vector2i(int(shift.site.marks.back().at[0]),174)) and shift.cuts.is_empty(),"the cage post cannot be cut from out of reach")
	var start_edits: int = ui.applied.edits.size()
	if not check(shift.cut(Vector2i(266,125)),"cut the plug post / "+shift._notice): return false
	check(shift.phase == Shift.Phase.PLAYING and ctl.material._body_count() == loose+1,"one cut frees one body")
	check(ui.applied.edits.size() == start_edits,"a live cut is not written into the start")
	if not await turns(110): return false
	check(shift._member_cells(shift.site.keep[0].region) < fixed/2,"the plug has left its hanging place")
	var plug: int = shift.cuts.back().new[0]
	key(KEY_D,true)
	if not await until(func() -> bool: return shift._position(1).x > 300.0 or not ctl.active(),"drive over the plug"): return false
	key(KEY_D,false)
	check(ctl.active() and int(shift.ridden.get(plug,0)) > 60,"the loose plug carried the Scout for %d turns" % int(shift.ridden.get(plug,0)))
	if not await turns(90): return false
	if not await fuse(): return false
	var before := structural()
	if not check(shift.cut(Vector2i(int(shift._position(1).x)-70,226)),"cut loose rubble / "+shift._notice): return false
	check(before-structural() == int(shift.cuts.back().cells),"every cut cell is accounted for")
	check(shift.cuts.back().new.size() == 1 and carriers_single(),"two pieces, one owner each")
	if not await turns(20): return false
	check(ui.holds.recoveries == 0 and ctl.fault.is_empty() and host._workbench_frame_error.is_empty(),"no hold, refusal or rebuild")
	var old := host.get_instance_id()
	key(KEY_BACKSPACE,true)
	key(KEY_BACKSPACE,false)
	host = null
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and current_scene.get("shared_workbench") != null \
			and current_scene.shared_workbench.demolition.phase == Shift.Phase.PLAYING,"restart"): return false
	adopt(current_scene)
	check(shift._baseline.plug == fixed and ctl.material._body_count() == loose and shift.cuts.is_empty(),"the uncut site is back")
	check(ctl.material._owner._space.get_id() != space and rids().all(func(id: int) -> bool: return id not in actors),"new space and new actor bodies")
	evidence.append({"plug_turns":true,"world":world})
	return true
