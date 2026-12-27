extends "res://tests/test_workbench_collapse_theatre.gd"
## The breakable worlds: each stands as drawn when nobody touches it, comes down where it is cut without a
## fault, and lies on a canvas the layered path admits whole. -- --world=ID runs one of them.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Setup_ = preload("res://scripts/workbench_setup.gd")
const CasePart = preload("res://tests/support/case_part.gd")
# What is cut out of each: legs, ropes and a floor.
const WORLDS := {
	"greenhouse":[Rect2i(1008,1130,74,40)],"chemworks":[Rect2i(850,718,250,16),Rect2i(190,1040,60,60)],
	"freight":[Rect2i(1950,174,4,8),Rect2i(2020,174,4,8),Rect2i(1040,560,20,20)],"smartlab":[Rect2i(1021,190,7,30),Rect2i(820,600,14,60)],
	"hydrofarm":[Rect2i(920,700,140,14)],"arsenal":[Rect2i(300,692,20,30),Rect2i(850,1040,620,8)],"stress1":[Rect2i(60,800,400,40)],
	"tidemill":[Rect2i(1014,254,20,16)],
}


func take(main: Control) -> void:
	adopt(main)


func spend(turns: int) -> void:
	var from: int = ctl.completed_intervals
	while ctl.active() and ctl.fault.is_empty() and ctl.completed_intervals < from+turns: await process_frame


func loose() -> int:
	return ctl.material._frame.get("shards",[]).filter(func(shard: Dictionary) -> bool: return shard.get("has_body",false)).size()


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	var wanted: Array = CasePart.of(WORLDS.keys())
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--world="): wanted = [argument.trim_prefix("--world=")]
	for id: String in wanted: if not await stands_and_falls(id): return false
	return true


## Opens a world and hands it to the shared settings, running.
func awake_in(id: String) -> bool:
	take(host)
	var row := Maps.read(id)
	if not check(not row.is_empty(),id+" is installed"): return false
	row.actors = []
	row.route = []
	var size := Vector2i(int(row.extent[0]),int(row.extent[1]))
	if not check(ui.ensure_strata().load_document(Maps.make(row,ui._liquids.bridge.default_liquid_policy())),id+" opens / "+str(ui.message)): return false
	if not await until(func() -> bool: return not ui.busy() and not ui.applied.is_empty() and Setup_.extent_of(ui.applied) == size,id+" is on the canvas"): return false
	for i: int in 20: await process_frame
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,id+" can break / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	check(ctl.collapse == ctl.COLLAPSE,id+" runs on the shared collapse settings")
	# Whoever flies through it sees every turn, and the World steps beside the picture.
	check(ctl.uses_worker() == (OS.get_name() == "Windows" and DisplayServer.get_name() != "headless"),id+" steps beside the picture")
	var cost: float = ctl._turn_cost
	ctl._turn_cost = ctl.DEAR_TURN+1.0; var dear: int = ctl._turns_admitted()
	ctl._turn_cost = 0.0; var cheap: int = ctl._turns_admitted()
	ctl._turn_cost = cost
	check(dear == 1 and cheap == (1 if ctl._nobody_drives() and ctl.uses_worker() else 2),"a dear turn has a frame to itself / %d %d" % [dear,cheap])
	if host.paused: ui.toggle_pause()
	return true


func stands_and_falls(id: String) -> bool:
	if not await awake_in(id): return false
	await spend(90)
	check(ctl.fault.is_empty() and ctl.gave == 0 and loose() == 0,"%s stands untouched: %d gave, %d loose %s" % [id,ctl.gave,loose(),ctl.fault])
	ctl.settle_for_pause()
	var cells: Array[Vector2i] = []
	for cut: Rect2i in WORLDS[id]:
		for y: int in range(cut.position.y,cut.end.y): for x: int in range(cut.position.x,cut.end.x): cells.append(Vector2i(x,y))
	check(int(ctl.sever(cells.slice(0,14000),true).get("removed_cells",0)) > 0,id+" is cut")
	await spend(60)
	check(ctl.fault.is_empty() and loose() > 0,"%s comes down: %d gave, %d loose %s" % [id,ctl.gave,loose(),ctl.fault])
	ctl.settle_for_pause()
	if id == "tidemill": await split_header()
	return await lets_go(id)


# Blast the floor and yoke of a moving cistern. A child released by a blast
# has no explicit cut parent. Its pose points below the aluminium and glass.
func split_header() -> void:
	var bodies: Array = ctl.material.presentation_bodies()
	if not check(bodies.size() == 1, "the header comes down in one piece"): return
	var parent: Dictionary = bodies[0]
	var pose := Transform2D(parent.rotation,parent.position)
	for here: Vector2i in [Vector2i(1024,499),Vector2i(1024,290)]:
		var at := Vector2i((pose*Vector2(here-parent.authored_origin)).round())
		check(ui.breakable.blast(at),"break the moving cistern at %s" % at)
	await spend(4)
	ctl.settle_for_pause()
	var split := false
	for row: Dictionary in ctl.material.presentation_bodies():
		if row.id == parent.id or row.width < 100: continue
		split = true
		var native: Dictionary = ctl.material._shard(int(row.id))
		var origin := Vector2i(native.origin_x,native.origin_y)
		check(row.get("authored_origin") == origin and absf(row.position.y-origin.y) > 10,
				"the loose half samples its authored face even after moving away")
	check(split and ctl.fault.is_empty(),"a second large part came free")


func lets_go(id: String) -> bool:
	var size: Vector2i = Setup_.extent_of(ui.applied)
	# Switching it off puts the map back as drawn, in a World and a scene of its own.
	ui.breakable.want(false)
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null \
		and not current_scene.workbench_mechanical_active() and not current_scene.shared_workbench.busy() \
		and not current_scene.shared_workbench.applied.is_empty(),id+" lets go"): return false
	take(current_scene)
	return check(Setup_.extent_of(ui.applied) == size and not ui.breakable.wanted,id+" is back as drawn")
