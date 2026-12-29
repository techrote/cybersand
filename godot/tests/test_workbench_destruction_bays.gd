extends "res://tests/test_workbench_worlds.gd"
## A shared slab and two loaded bays or six independently supported rooms (--district). Use the normal editable start and the same
## Breakable ownership, contact, admission and presentation paths as the maps.
const SIZE := Vector2i(768,512)
const DECK := Rect2i(80,152,596,8)
const POSTS := [Rect2i(80,160,16,336),Rect2i(352,160,16,336),Rect2i(660,160,16,336)]
const STOCK := [58,62,58]
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Lamps = preload("res://scripts/light_fixtures.gd")

static func paint(plane: PackedByteArray, area: Rect2i, id: int) -> void:
	var width := int(plane.size()/float(SIZE.y*3))
	for y: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x): plane[(y*width+x)*3] = id


static func fixture(district: bool = false) -> Dictionary:
	var extent := Vector2i(1792,SIZE.y) if district else SIZE
	var plane := PackedByteArray()
	plane.resize(extent.x*extent.y*3)
	paint(plane,Rect2i(0,496,extent.x,16),40)
	paint(plane,DECK,58)
	paint(plane,Rect2i(80,112,112,40),62)
	for i: int in POSTS.size(): paint(plane,POSTS[i],STOCK[i])
	paint(plane,Rect2i(96,464,256,32),3)
	var lights := []
	var centres := [208,520]
	if district:
		# Keep the original loaded end, water and first two bays. Extend
		# their deck past four more cross-chunk rooms and supporting walls.
		paint(plane,Rect2i(DECK.end.x,152,1024,8),58)
		for i: int in 4:
			var wall := DECK.end.x+240+256*i
			paint(plane,Rect2i(wall,160,16,336),62 if i%2==0 else 58)
			paint(plane,Rect2i(wall-16,112,48,40),62)
			centres.append(wall-120)
	for x: int in centres:
		var lamp := Lamps.fresh("spot",Vector2(x,161))
		lamp.merge({"reach":250.0,"spread":60.0,"mounted":true},true)
		lights.append(lamp)
	return {"extent":[extent.x,extent.y],"actors":[],"route":[],"parallax":0.0,"fog":0.0,"atmosphere":[],
		"planes":{"scripted":[],"effects":[],"background":[]},"lights":lights,
		"baseline":{"schema":2,"extent":extent,"cells":plane,"sha256":Generated.digest(plane)}}

var folder := ""
var prefix := ""

func save_bay() -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var file := folder.path_join("%s-%04d.png" % [prefix,ctl.completed_intervals])
	check(root.get_texture().get_image().save_png(file) == OK,"save "+file)


func exercise() -> bool:
	seed(1082)
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	var span := "--span" in OS.get_cmdline_user_args()
	var district := "--district" in OS.get_cmdline_user_args()
	if not check(not (span and district),"choose either --district or --span"): return false
	var document := fixture(district)
	var extent: Vector2i = document.baseline.extent
	prefix = "district" if district else ("span" if span else "bay")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): folder = arg.trim_prefix("--capture=")
	if not folder.is_empty():
		if not check(RenderingServer.get_current_rendering_driver_name() == "vulkan","Vulkan for capture"): return false
		DirAccess.make_dir_recursive_absolute(folder)
	current_scene = host
	take(host)
	if not check(ui.ensure_strata().load_document(Maps.make(document,ui._liquids.bridge.default_liquid_policy())),"bays load"): return false
	if not await until(func() -> bool: return not ui.busy() and not ui.applied.is_empty() and Setup_.extent_of(ui.applied) == extent,"bays ready"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable live"): return false
	ctl = host.workbench_mechanics
	if not folder.is_empty():
		ui.workspace_layout.set_collapsed(true)
		ui.lighting.change("on",true)
		ui.set_camera(0)
		ui._set_view(Vector2.ZERO,extent)
		for i: int in 25: await process_frame
		check(host.material_relief.visible and host.material_relief._placed_lights().size()==document.lights.size(),"all lamps in the lit view")
	# The controller can collect another turn before process_frame. Stop at
	# the same completed turn on both worker-backed and synchronous builds.
	var stop_at_cut := func() -> void:
		if ctl.completed_intervals == 61: host.paused = true
	ctl.turn_finished.connect(stop_at_cut)
	if host.paused: ui.toggle_pause()
	if not await until(func() -> bool: return ctl.completed_intervals >= 61 or not ctl.active(),"reach the cut"): return false
	ctl.turn_finished.disconnect(stop_at_cut)
	if not check(ctl.settle_for_pause() and ctl.completed_intervals == 61,"exact intervention"): return false
	if host.paused: ui.toggle_pause()
	check(ctl.gave == 0 and loose() == 0,"standing before cut")
	var cuts: Array[Vector2i] = []
	for post: Rect2i in POSTS:
		for y: int in range(196,206):
			for x: int in range(post.position.x,post.end.x): cuts.append(Vector2i(x,y))
		if not span: break
	var world: Object = ctl.material._world
	var before: Dictionary = world.object_shard_snapshot(false,true)
	check(before.admission.census_complete and before.admission.unknown_boundary == 1,"one grounded structure")
	var start: int = ctl.completed_intervals
	var turn := {"first_failure":-1,"first_body":-1,"first_motion":-1,"largest":0,"east_body":-1,"peak":0,"activations":0,"wakes":0}
	turn.start = start
	turn.pending_peak = 0
	turn.eligible_peak = 0
	var seen := {}
	var last := {"gave":0}
	var observe := func() -> void:
		var age: int = ctl.completed_intervals-start
		if district and age == 90: host.paused = true
		if ctl.gave > last.gave:
			last.gave = ctl.gave
			print("GAVE ",age," ",ctl.gave)
			if turn.first_failure < 0: turn.first_failure = age
		turn.peak = maxi(turn.peak,loose())
		var status: Dictionary = ctl.material._frame.admission
		turn.pending_peak = maxi(turn.pending_peak,status.pending_seeds+status.pending_mutations)
		turn.eligible_peak = maxi(turn.eligible_peak,status.eligible)
		for row: Dictionary in ctl.material._frame.get("shards",[]):
			if not row.get("has_body",false): continue
			if turn.first_body < 0: turn.first_body = age
			if not seen.has(row.id):
				print("BODY ",age," x ",row.origin_x," y ",row.origin_y," width ",row.width," mass ",row.mass)
				turn.activations += 1
			elif seen[row.id] and not row.sleeping: turn.wakes += 1
			seen[row.id] = row.sleeping
			turn.largest = maxi(turn.largest,int(row.mass))
			if row.origin_x+row.width > 369 and turn.east_body < 0: turn.east_body = age
			if absf(row.position_y-row.origin_y) > 0.5 and turn.first_motion < 0: turn.first_motion = age
	ctl.turn_finished.connect(observe)
	check(int(ctl.sever(cuts,true).get("removed_cells",0)) == cuts.size(),"all named supports cut")
	if not folder.is_empty():
		for age: int in [0,10,14,18,24,30,45,60,75,90]:
			while ctl.active() and ctl.completed_intervals < start+age: await process_frame
			await save_bay()
	elif district:
		while ctl.active() and ctl.fault.is_empty() and ctl.completed_intervals < start+90: await process_frame
	else: await spend(90)
	if not host.paused: ui.toggle_pause()
	ctl.settle_for_pause()
	ctl.turn_finished.disconnect(observe)
	var after: Dictionary = world.object_shard_snapshot(false,true)
	turn.visited = after.metrics.discovered_cells-before.metrics.discovered_cells
	if before.metrics.has("frontier_finalized"):
		turn.finalized = after.metrics.frontier_finalized-before.metrics.frontier_finalized
		turn.frontier_work = after.metrics.frontier_work-before.metrics.frontier_work
	turn.intervention = cuts.size()
	turn.elapsed = ctl.completed_intervals-start
	turn.invalidations = after.admission.invalidations-before.admission.invalidations
	turn.fractures = ctl.gave
	turn.span = span
	turn.east_lost = 0
	turn.rightmost = -1
	for y: int in range(DECK.position.y,DECK.end.y):
		for x: int in range(DECK.position.x,DECK.end.x+(1024 if district else 0)):
			if world.stored_material_at(x,y) != 58:
				if x >= 368: turn.east_lost += 1
				turn.rightmost = maxi(turn.rightmost,x)
	if district:
		turn.rooms = document.lights.size()
		check(turn.elapsed==90,"exact district observation window")
		turn.neighbour_cells = 0
		turn.neighbour_lost = 0
		turn.east_mounts = 0
		var original: PackedByteArray = document.baseline.cells
		for y: int in range(112,496):
			for x: int in range(352,extent.x):
				var id := original[(y*extent.x+x)*3]
				if id == 0: continue
				turn.neighbour_cells += 1
				if world.stored_material_at(x,y) != id: turn.neighbour_lost += 1
		for lamp: Dictionary in document.lights:
			var x := int(lamp.at[0])
			if x >= 368 and world.stored_material_at(x,159)==58: turn.east_mounts += 1
		check(turn.neighbour_lost==0 and turn.east_mounts==5,"five neighbouring rooms and their lamp mounts survive")
	turn.native = _native_sha256
	turn.driver = RenderingServer.get_current_rendering_driver_name()
	if not folder.is_empty():
		turn.quality = host.material_relief.settings.quality
		turn.lit = host.material_relief.visible
		turn.view = str(host.current_view_size)
		turn.camera = str(host.camera_origin)
		var report := FileAccess.open(folder.path_join(prefix+".json"),FileAccess.WRITE)
		if report != null: report.store_string(JSON.stringify(turn,"\t"))
	print("BAYS ",JSON.stringify(turn))
	check(ctl.fault.is_empty() and turn.first_motion >= 0,"the west slab falls")
	if span:
		check(turn.east_lost == 308*8 and turn.largest == 10976 and turn.peak == 1,"the entire unsupported slab goes as one body")
		check(turn.first_body == 1 and turn.first_motion in range(1,7),"no deferred split or ghost support")
	elif baseline and not district: check(turn.east_lost > 0,"merged control reproduces the lateral failure")
	else: check(turn.east_lost == 0 and turn.east_body < 0,"independently supported east bay stands")
	return true
