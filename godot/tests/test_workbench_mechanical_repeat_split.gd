extends SceneTree

# FRAGMENT-CONTINUITY-005 regression: repeated Split on one body.
#
# Before: Split always erased the CARRIER frame's centre column (width / 2).
# A child keeps its parent's carrier, so after the first cut that column was
# empty and every further request returned accepted with committed_cells 0
# (owner witness #983: 8, 0, 0). Now every accepted Split commits actual cells
# along a line chosen from the body's occupied structural cells, reports
# whether the body separated, and refuses honestly when nothing is left to cut.

const Component = preload("res://scripts/workbench_mechanical_material.gd")
const WOOD: int = 7
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func fixture(gravity: float) -> Dictionary:
	var extent := Vector2i(128,128)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":extent,"workbench":true,"workers":1}),"native World creation")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,extent.y - 20),Vector2i(extent.x,4),1),"authored native floor")
	check(world.simulation_tick(),"native completed boundary before lease")
	var host := Node.new()
	root.add_child(host)
	var component: RefCounted = Component.new()
	var admitted: Dictionary = component.initialize(host,world,Rect2i(Vector2i.ZERO,extent),gravity)
	check(admitted.get("accepted",false),"component admission")
	return {"world":world,"host":host,"component":component,"admitted":admitted}


func close(value: Dictionary) -> void:
	check(value.component.stop().get("accepted",false),"natural component retirement")
	value.host.free()


func wood_count(frame: Dictionary) -> int:
	var result: int = int(frame.world_material_counts[WOOD])
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for entry: int in shard.materials:
				if entry == WOOD:
					result += 1
	return result


func slab(component: RefCounted, origin: Vector2i, size: Vector2i) -> int:
	for y: int in range(size.y):
		for x: int in range(size.x):
			check(component.edit_cell(origin + Vector2i(x,y),WOOD,71,0,200).get("accepted",false),"slab authoring")
	check(component.synchronize().get("accepted",false),"slab becomes coherent")
	var frame: Dictionary = component.frame()
	return int(frame.shards[0].id) if frame.shards.size() == 1 else 0


func roles(width: int, height: int, cells: Array) -> PackedByteArray:
	var value := PackedByteArray()
	value.resize(width * height)
	for cell: Vector2i in cells:
		value[cell.y * width + cell.x] = 1
	return value


func filled(width: int, height: int, origin: Vector2i, size: Vector2i) -> Array:
	var cells: Array = []
	for y: int in range(size.y):
		for x: int in range(size.x):
			cells.append(origin + Vector2i(x,y))
	return cells


# Pure cut-choice geometry. No World needed.
func plan_geometry() -> void:
	# The original 34-wide carrier after the owner's first cut: occupied x 1..16.
	var half: Dictionary = Component._split_plan({"width":34,"height":10,"roles":roles(34,10,filled(34,10,Vector2i(1,1),Vector2i(16,8)))})
	check(not half.is_empty() and half.cut.axis == "column" and int(half.cut.index) == 9 and int(half.cut.cells) == 8,
		"halved carrier cuts its occupied centre, not the empty carrier centre")
	# An untouched full body keeps the historical carrier-centre column.
	var full: Dictionary = Component._split_plan({"width":34,"height":10,"roles":roles(34,10,filled(34,10,Vector2i(1,1),Vector2i(32,8)))})
	check(int(full.cut.index) == 17 and int(full.cut.cells) == 8,"full body keeps the familiar centre column")
	var five: Dictionary = Component._split_plan({"width":5,"height":1,"roles":roles(5,1,filled(5,1,Vector2i.ZERO,Vector2i(5,1)))})
	check(int(five.cut.index) == 2 and int(five.cut.cells) == 1,"five-cell beam keeps the witnessed central cell")
	# A tall post is cut across a row.
	var post: Dictionary = Component._split_plan({"width":3,"height":12,"roles":roles(3,12,filled(3,12,Vector2i(1,0),Vector2i(1,12)))})
	check(post.cut.axis == "row" and int(post.cut.cells) == 1,"tall post is cut across, never along its length")
	# An L shape balances its mass, not its bounding box.
	var l_cells: Array = filled(12,6,Vector2i(0,0),Vector2i(3,6)) + filled(12,6,Vector2i(3,4),Vector2i(9,2))
	var l_plan: Dictionary = Component._split_plan({"width":12,"height":6,"roles":roles(12,6,l_cells)})
	check(l_plan.cut.axis == "column" and int(l_plan.cut.balance) <= 4,"L shape cut balances structural mass")
	# Too small in both directions: honest empty plan.
	check(Component._split_plan({"width":4,"height":4,"roles":roles(4,4,filled(4,4,Vector2i(1,1),Vector2i(2,2)))}).is_empty(),
		"two-by-two remnant has no cut")
	check(Component._split_plan({"width":4,"height":4,"roles":PackedByteArray([0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0])}).is_empty(),
		"empty carrier has no cut")
	# The edge lines are never chosen: a cut always leaves cells on both sides.
	var bar: Dictionary = Component._split_plan({"width":3,"height":1,"roles":roles(3,1,filled(3,1,Vector2i.ZERO,Vector2i(3,1)))})
	check(int(bar.cut.index) == 1,"three-cell bar is cut in its middle")


func repeated(gravity: float, pulse: bool, label: String) -> Dictionary:
	var value: Dictionary = fixture(gravity)
	var record: Dictionary = {"label":label,"committed":[],"outcomes":[],"usec":[]}
	if not value.admitted.get("accepted",false):
		value.host.free()
		return record
	var component: RefCounted = value.component
	var id: int = slab(component,Vector2i(40,60),Vector2i(16,4))
	if not check(id > 0,label + ": one 64-cell slab"): close(value); return record
	for warm: int in range(int(gravity > 0.0) * 72 + 4):
		check(component.advance(4).get("accepted",false),label + ": settle")
	var destroyed_before: int = int(component.frame().accounting.authored_destroyed[WOOD])
	var removed_total: int = 0
	var refused: Dictionary = {}
	for attempt: int in range(16):
		if pulse:
			check(component.action("pulse",id,-1,4).get("accepted",false),label + ": ordinary pulse")
			check(component.advance(4).get("accepted",false),label + ": moving interval")
		var before: Dictionary = component.frame()
		var bodies_before: int = component.status().body_count
		var started: int = Time.get_ticks_usec()
		var reply: Dictionary = component.action("split",id)
		record.usec.append(Time.get_ticks_usec() - started)
		if not reply.get("accepted",false):
			refused = reply
			break
		var cells: int = int(reply.get("committed_cells",0))
		record.committed.append(cells)
		record.outcomes.append(str(reply.get("split_outcome","")))
		check(cells > 0,label + ": accepted split commits actual cells")
		check(wood_count(component.frame()) == wood_count(before) - cells,label + ": Wood debited by exactly the committed cells")
		check(component.status().body_count > bodies_before or reply.split_outcome != "separated",
			label + ": separated outcome adds a body")
		check(not reply.get("cut",{}).is_empty(),label + ": accepted split names its cut")
		removed_total += cells
	check(not refused.is_empty(),label + ": repeated split ends in an explicit refusal")
	check(str(refused.get("reason","")) == "material_split_too_small",label + ": refusal says the remnant is too small")
	check(not str(refused.get("message","")).is_empty(),label + ": refusal carries player-facing text")
	check(not refused.get("requires_world_replacement",true),label + ": refusal is not a fault")
	check(record.committed.size() >= 4,label + ": repeated split keeps working beyond the first cut")
	check(int(component.frame().accounting.authored_destroyed[WOOD]) == destroyed_before + removed_total,
		label + ": cuts recorded as authored destruction, not chemistry")
	var hash_before: String = value.world.get_physical_state_hash()
	var tick_before: int = value.world.get_tick_index()
	check(not component.action("split",id).get("accepted",false),label + ": refusal repeats honestly")
	check(hash_before == value.world.get_physical_state_hash() and tick_before == value.world.get_tick_index(),
		label + ": refused split changes nothing")
	for k: int in range(30):
		if not check(component.advance(4).get("accepted",false),label + ": fragments continue after repeated cuts"): break
	check(component.status().get("fault","") == "" if component.status().has("fault") else true,label + ": no fault after continuation")
	record["refusal"] = refused.get("reason","")
	record["bodies"] = component.status().body_count
	close(value)
	return record


func run() -> void:
	plan_geometry()
	var results: Array = []
	results.append(repeated(0.0,false,"floating"))
	results.append(repeated(98.0,false,"resting on floor"))
	results.append(repeated(98.0,true,"moving after pulse"))
	print("WORKBENCH_REPEAT_SPLIT ",JSON.stringify({"checks":checks,"failures":failures,"runs":results}))
	quit(1 if not failures.is_empty() else 0)
