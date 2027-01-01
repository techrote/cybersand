extends SceneTree
# What blocks a player, checked cell by cell against the solver itself, in the ordinary Workbench: -- --map=depth-lab --desk
# --pilot-by-instance. Lookalikes, material numbers above 255, loose and liquid matter, a one-way deck, a ladder, a slab that
# leaves its place, and what a saved start keeps. No renderer is needed; verify_depth_air_render.gd looks at the pictures.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Lab = preload("res://scripts/depth_laboratory.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
var host: Control
var wb: Control
var field := CyberDepthField.new()
var failures: Array[String] = []
var checks := 0
var _speck := RectangleShape2D.new()

func _initialize() -> void: run.call_deferred()

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok: failures.append(what); push_error(what)
	return ok

func until(condition: Callable, seconds: float = 120.0) -> bool:
	var limit := Time.get_ticks_msec()+int(seconds*1000)
	while not condition.call():
		if Time.get_ticks_msec() > limit: return false
		await process_frame
	return true

# Every named material of the catalogue, by the table the shaders read.
func optics() -> void:
	var image := CyberMaterialOptics.create_image()
	var solids := 0
	var high := 0
	for id: int in CyberMaterialOptics.STATE.size():
		var solid := CyberMaterialOptics.state(id) == CyberMaterialOptics.SOLID
		solids += int(solid)
		high += int(solid and id > 255)
		if solid: check(CyberMaterialOptics.cast(id) >= 0.4,"Solid %d casts" % id)
		else: check(CyberMaterialOptics.cast(id) == 0.0,"%d is no Solid and casts nothing" % id)
		check(absf(image.get_pixel(id,0).r-CyberMaterialOptics.cast(id)) < 0.005,"texel %d" % id)
	check(solids == 276 and high == 73,"all 276 Solids, 73 of them above 255: %d, %d" % [solids,high])
	for pair: Array in [[62,1.0],[324,1.0],[310,0.44],[35,0.44],[316,0.6],[2,0.0],[3,0.0],[10,0.0]]: check(is_equal_approx(CyberMaterialOptics.cast(pair[0]),pair[1]),"exception %d" % pair[0])

# The space the pilot's own body is in.
func space() -> PhysicsDirectSpaceState2D:
	return PhysicsServer2D.space_get_direct_state(PhysicsServer2D.body_get_space(host.physical_actor_session._rigs[0]._parts[0].get_rid()))

# What the solver says of one cell on a walker's own mask, terrain and loose pieces apart.
func solver(cell: Vector2i) -> Dictionary:
	# A small square, because Breakable's terrain shapes do not answer for a bare point.
	var ask := PhysicsShapeQueryParameters2D.new()
	ask.shape = _speck
	ask.transform = Transform2D(0.0,Vector2(cell)+Vector2(0.5,0.5))
	ask.collision_mask = 1
	var out := {"terrain":false,"loose":false}
	for hit: Dictionary in space().intersect_shape(ask,16):
		if PhysicsServer2D.body_get_mode(hit.rid) == PhysicsServer2D.BODY_MODE_STATIC: out.terrain = true
		else: out.loose = true
	return out

func compare(area: Rect2i, step: int, what: String) -> void:
	var wrong := 0
	var blocked := 0
	var first := ""
	for y: int in range(area.position.y,area.end.y,step): for x: int in range(area.position.x,area.end.x,step):
		var cell := Vector2i(x,y)
		var truth: bool = solver(cell).terrain
		blocked += int(truth)
		if field.blocks(cell) != truth:
			wrong += 1
			if first.is_empty(): first = str(cell)
	check(wrong == 0 and blocked > 0,"%s: %d cells differ from the solver, first %s, %d blocked" % [what,wrong,first,blocked])
	print("MATRIX ",what," sampled ",(area.size.x/step)*(area.size.y/step)," blocked ",blocked," wrong ",wrong)

# The solver can be asked about places only after it has taken a step with the colliders in it.
func turns(count: int) -> void:
	var now := func() -> int: return host.workbench_mechanics.completed_intervals if host.workbench_mechanics != null and host.workbench_mechanics.owns_world() else host.physical_actor_session.tick
	if host.paused: wb.toggle_pause()
	var from: int = now.call()
	check(await until(func() -> bool: return now.call() >= from+count,120.0 if DisplayServer.get_name() == "headless" else 400.0),"%d turns" % count)
	if not host.paused: wb.toggle_pause()
	if host.workbench_mechanics != null and host.workbench_mechanics.owns_world(): host.workbench_mechanics.settle_for_pause()
	await physics_frame

func middle(box: Array) -> Vector2i: return Vector2i(box[0]+box[2]/2,box[1]+box[3]/2)

func run() -> void:
	_speck.size = Vector2(0.4,0.4)
	optics()
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not check(await until(func() -> bool:
		wb = host.shared_workbench
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting and wb.breakable.awake),"the laboratory opens with Breakable awake"): finish(); return
	await turns(6)
	field.sync(host)
	check(field.source == "structures","colliders come from the structure owner, not %s" % field.source)
	compare(Rect2i(0,160,512,280),3,"twins and catalogue")
	compare(Rect2i(500,20,524,420),3,"gallery, machines and shaft")
	# The pillars look the same. One is there.
	check(field.blocks(middle(Lab.TWIN[0])) and not field.blocks(middle(Lab.TWIN[1])) and not field.blocks(middle(Lab.TWIN[2])),"only the pillar in Play blocks")
	for step: Array in Lab.STEPS:
		var at := Vector2i(step[0]+step[1]/2,Lab.FLOOR-4)
		check(field.blocks(at) == (CyberMaterialOptics.state(step[3]) == CyberMaterialOptics.SOLID),"material %d" % step[3])
	# A one-way deck holds a walker from above. It is on its own layer, so it never reads as a wall.
	var deck := Vector2i(Lab.DECK[0]+20,Lab.DECK[1])
	check(field.passage_at(deck) == CyberDepthField.ONE_WAY and field.passage_at(deck+Vector2i(0,2)) == 0 and not field.blocks(deck),"the deck's lip alone holds, and is not solid")
	check(field.passage_at(middle(Lab.LADDER)) == CyberDepthField.LADDER and not field.blocks(middle(Lab.LADDER)),"the ladder can be climbed and blocks nobody")
	# Unchanged colliders cost nothing.
	var serial := field.serial
	var drawn := field.tiles_drawn
	for i: int in 5: field.sync(host)
	check(field.serial == serial and field.tiles_drawn == drawn and field.full_draws == 1,"nothing is drawn again while nothing changes")
	# The slab leaves the terrain the moment it lets go, and is a loose body from then on.
	var slab := middle(Lab.SLAB)
	check(field.blocks(slab) and solver(slab).terrain,"the slab is part of the building")
	wb.breakable.radius = 8
	check(wb.breakable.blast(middle(Lab.PIN)),"blast the hanger")
	var ctl: Node = host.workbench_mechanics
	await turns(30)
	var areas := field.sync(host)
	check(not areas.is_empty() and field.full_draws == 1,"only the changed tiles were drawn")
	check(field.tiles_drawn-drawn < 24,"%d of %d tiles" % [field.tiles_drawn-drawn,Lab.EXTENT.x*Lab.EXTENT.y/4096])
	check(not field.blocks(slab),"its old place is free")
	var fallen: Array = ctl.material.presentation_bodies().filter(func(row: Dictionary) -> bool: return row.width >= 100)
	if check(fallen.size() == 1,"the slab is one loose piece: %s" % str(ctl.material.presentation_bodies().map(func(row: Dictionary) -> Array: return [row.width,row.height]))):
		var at := Vector2i(Transform2D(fallen[0].rotation,Vector2(fallen[0].position_x,fallen[0].position_y))*Vector2(20,fallen[0].height-8))
		check(at.y > slab.y and solver(at).loose and not solver(at).terrain and not field.blocks(at),"a falling piece is solid as a body, at %s, and never as terrain" % at)
	compare(Rect2i(500,20,230,420),2,"gallery after the break")
	document()
	# Back to fixed supports: another owner publishes, and nothing of the last one is left.
	wb.breakable.want(false)
	if check(await until(func() -> bool:
		host = current_scene
		wb = host.shared_workbench if is_instance_valid(host) else null
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and (host.workbench_mechanics == null or not host.workbench_mechanics.owns_world()) and host.physical_actor_session != null and host.rapier_bridge.pending_hard_surface_chunks() == 0,60.0),"fixed supports again"):
		await turns(8)
		field.sync(host)
		check(field.source == "bridge" and field.blocks(slab),"the ordinary bridge owns the colliders and the slab is back: %s" % field.source)
		compare(Rect2i(0,160,1024,280),5,"fixed supports")
	finish()

func document() -> void:
	var saved: Dictionary = wb.strata.document()
	check(CyberAirPresets.valid(saved.presentation.air,Lab.EXTENT) and saved.presentation.air.zones.size() == 3,"the map keeps its air and zones")
	check(Document.validate(saved).is_empty() and Document.canonical(saved).presentation.air == saved.presentation.air,"and saves and reopens as it was")
	var old := saved.duplicate(true)
	old.presentation.erase("air")
	check(Document.validate(old).is_empty(),"a map from before has none and is sound")
	for bad: Array in [["preset","fog"],["version",2],["values",{"air":9.0}],["values",{"gravity":1.0}],["zones",[{"box":[0,0,4000,10],"edge":4,"preset":"steam","values":{}}]]]:
		var wrong := saved.duplicate(true)
		wrong.presentation.air[bad[0]] = bad[1]
		check(not Document.validate(wrong).is_empty(),"refused: %s %s" % bad)
	check(wb.strata.set_scenery({"air":CyberAirPresets.fresh("steam")}) and wb.strata.air().preset == "steam","air can be changed in play")
	check(wb.strata.set_scenery({"air":{}}) and wb.strata.air().is_empty() and not wb.strata.document().presentation.has("air"),"and taken out")
	# Zones meet without a step.
	var two := {"version":1,"preset":"clear","values":{},"zones":[{"box":[100,0,100,100],"edge":40.0,"preset":"steam","values":{}}]}
	var last := -1.0
	for x: int in range(50,110,2):
		var now: float = CyberAirPresets.at(two,Vector2(x,50)).air
		if last >= 0.0: check(now >= last and now-last < 0.12,"air rises evenly at %d" % x)
		last = now
	check(is_equal_approx(last,CyberAirPresets.values("steam").air),"and is the zone's own inside it")

func finish() -> void:
	print("DEPTH_FIELD checks=%d failures=%d" % [checks,failures.size()])
	quit(1 if not failures.is_empty() else 0)
