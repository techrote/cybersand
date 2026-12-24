extends SceneTree
# Runs Collapse Theatre through its own entry points and writes what happened, turn by turn. It presses nothing the
# viewer could not press and never touches a body or a cell. JOB (json): show, tier, turns, shots, speed. OUT: folder.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
var host: Control
var ui: Control
var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JOB")))
var out := OS.get_environment("OUT")
var rows: Array = []
var notes: Array = []
var _last := -1
var _wall := 0

func _initialize() -> void: run.call_deferred()
var _native_next := 0
var frames: Array = [] # [turn, wall, process, physics, CPU to record it, CPU to submit it, GPU] in microseconds, one a drawn frame
var _drawn := 0

func measure() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	RenderingServer.frame_post_draw.connect(func() -> void:
		var now := Time.get_ticks_usec()
		var turn: int = ui.theatre.ticks() if ui != null and is_instance_valid(ui) and ui.theatre.running() and ui.theatre.ctl() != null else -1
		var view := root.get_viewport_rid()
		frames.append([turn,now-_drawn,int(Performance.get_monitor(Performance.TIME_PROCESS)*1e6),int(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1e6),
			int(RenderingServer.viewport_get_measured_render_time_cpu(view)*1000),int(RenderingServer.get_frame_setup_time_cpu()*1000),int(RenderingServer.viewport_get_measured_render_time_gpu(view)*1000)])
		_drawn = now)

func note(kind: String, value: Variant = "") -> void:
	notes.append([kind,value])
	print("WATCH ",kind," ",str(value).left(1200))
func until(what: Callable, label: String, ms: int = 40000) -> bool:
	var end := Time.get_ticks_msec()+ms
	while not what.call():
		if Time.get_ticks_msec() > end:
			note("TIMEOUT",[label,ui.message if ui != null else "",str(host.get("microscenario_error")) if host != null else ""])
			return false
		await process_frame
	return true
func adopt(node: Node) -> void:
	if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost)
func show() -> Control: return ui.theatre

func _physics_process(_delta: float) -> bool:
	if ui == null or not is_instance_valid(ui) or not ui.theatre.running() or ui.theatre.ctl() == null or not ui.theatre.ctl().active(): return false
	var tick: int = ui.theatre.ticks()
	if tick == _last: return false
	_last = tick
	var now := Time.get_ticks_usec()
	var bodies: Array = []
	for s: Dictionary in ui.theatre._shards(): bodies.append([int(s.id),snappedf(s.position_x,.01),snappedf(s.position_y,.01),snappedf(s.rotation,.001),snappedf(s.vx,.1),snappedf(s.vy,.1),1 if s.sleeping else 0,int(s.structural)])
	rows.append({"t":tick,"b":bodies,"us":int(ui.theatre.ctl().last_interval.get("public_turn_usec",0)),"gap":now-_wall,"f":Engine.get_process_frames(),"held":ui.theatre.model.held(),
		"k":ui.theatre.ctl().material._owner.segment_cost_status(true) if job.get("ledger",false) else {}})
	_wall = now
	if _timer != null: _sort_costs(int(rows[-1].us))
	return false

# Developer profile: only when the player's scripts carry the function timer.
var _timer: Variant = load("res://scripts/t9.gd") if ResourceLoader.exists("res://scripts/t9.gd") else null
var _before := [{},{}]
var costs := {"slow":[0,{},{}],"other":[0,{},{}]}
func _sort_costs(usec: int) -> void:
	var into: Array = costs["slow" if usec > 17000 else "other"]
	if _last > 200:
		into[0] += 1
		for name: String in _timer.own:
			into[1][name] = into[1].get(name,0)+_timer.own[name]-_before[0].get(name,0)
			into[2][name] = into[2].get(name,0)+_timer.calls[name]-_before[1].get(name,0)
	_before = [_timer.own.duplicate(),_timer.calls.duplicate()]

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label+".png"))

func census() -> Dictionary:
	# The World's own ledger at this turn: cells of each material, wherever they are.
	var native: Dictionary = ui.theatre.ctl().material._owner._native_world.object_shard_snapshot(false,true) if ui.theatre.ctl() != null and ui.theatre.ctl().active() else {}
	var count := {"tick":int(native.get("tick",-1))}
	var cells: PackedInt64Array = native.get("world_material_counts",PackedInt64Array())
	for id: int in cells.size(): if cells[id] != 0: count[id] = cells[id]
	return count

func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	node_added.connect(adopt)
	if await until(func() -> bool: return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() and not host.shared_workbench.busy(),"workbench"):
		ui = host.shared_workbench
		if DisplayServer.get_name() != "headless" and OS.get_environment("TAKE_FOCUS") == "1": root.grab_focus()
		await watch()
	await finish()

func watch() -> void:
	var asked := Time.get_ticks_msec()
	ui.theatre.bodies = int(job.get("bodies",0))
	ui.theatre.water = str(job.get("water",""))
	ui.theatre.shed = int(job.get("shed",ui.theatre.shed))
	if job.has("slices"): ui.theatre.slices = [[90.0,210.0,210.0],[120.0,280.0,420.0],[140.0,330.0,540.0],[200.0,420.0,700.0]][int(job.slices)]
	ui.theatre.together = int(job.get("together",int(ui.theatre.together))) != 0
	ui.theatre.swift = int(job.get("swift",1)) != 0
	ui.theatre.crewed = int(job.get("crewed",1)) != 0
	ui.theatre.one_update = int(job.get("one",1)) != 0
	if int(job.get("uncapped",0)) != 0: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0 # What a frame really costs.
	ui.theatre.idle = int(job.get("idle",0)) != 0
	if job.has("rubble"): ui.theatre.rubble = Vector3i(int(job.rubble),int(job.rubble),int(job.rubble))
	if not ui.theatre.start(str(job.get("show","west")),str(job.get("tier","show")),false,int(job.get("fall",0))):
		note("refused",ui.message)
		return
	if not await until(func() -> bool: return ui.theatre.phase >= 2,"open"): return
	note("open",{"ms":Time.get_ticks_msec()-asked,"loose at rest":ui.theatre._shards().size(),"standing":ui.theatre.model.held(),"message":ui.message})
	if job.has("speed"): ui.theatre._set_speed(str(job.speed))
	await shot("0-intact")
	note("census before",census())
	if DisplayServer.get_name() != "headless": measure()
	if job.has("vsync"): DisplayServer.window_set_vsync_mode(int(job.vsync))
	if job.get("flat",false): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	ui.theatre.handback = str(job.get("handback","all"))
	if job.get("wide",0): # One fixed view of the whole canvas, for comparing falls that differ.
		ui.theatre.directing = false
		ui._set_view(Vector2.ZERO,Vector2i(ui.theatre.data.extent[0],ui.theatre.data.extent[1]))
	ui.theatre.play()
	if job.get("flat",false): Engine.physics_ticks_per_second = 1000 # As fast as it goes, still one turn a drawn frame: what a turn and its picture really cost.
	if job.get("flat",false): Engine.max_physics_steps_per_frame = 1
	var shots: Array = job.get("shots",[])
	var taken := 0
	while ui.theatre.ctl().active() and ui.theatre.ticks() < int(job.get("turns",600)):
		await process_frame
		if job.has("native") and ui.theatre.ticks() >= _native_next:
			_native_next = ui.theatre.ticks()+int(job.native)
			if ResourceLoader.exists("res://scripts/t9.gd"):
				var timer: Variant = load("res://scripts/t9.gd")
				note("script %d" % ui.theatre.ticks(),[timer.own.duplicate(),timer.all.duplicate(),timer.calls.duplicate()])
			note("admission %d" % ui.theatre.ticks(),ui.theatre.ctl().material._owner._native_world.object_shard_snapshot(false,true).get("admission",{}))
			note("native %d" % ui.theatre.ticks(),ui.theatre.ctl().material._owner._native_world.object_shard_snapshot(false,true).get("metrics",{}))
		if taken < shots.size() and ui.theatre.ticks() >= int(shots[taken]):
			await shot("%d-t%d" % [taken+1,int(shots[taken])])
			taken += 1
	note("census after",census())
	if job.get("bench",false): bench()
	if job.has("wind"): await rewind(int(job.wind))
	if job.has("touching"): touching()

# Click back to an earlier moment through the viewer's own strip, and compare
# every piece there with what it was the first time.
func rewind(turn: int) -> void:
	var first: Array = rows.filter(func(row: Dictionary) -> bool: return int(row.t) == turn)
	var old: Control = host
	var began := Time.get_ticks_msec()
	ui.theatre.wind(turn)
	_last = 1 << 30
	if not await until(func() -> bool:
		for node: Node in root.get_children(): if node is FocusHost and node != old and is_instance_valid(node) and not node.is_queued_for_deletion(): host = node
		return host != old and host.shared_workbench != null and host.shared_workbench.theatre != null and host.shared_workbench.theatre.running() and host.paused and host.shared_workbench.theatre.ticks() >= turn,"wound back",60000): return
	ui = host.shared_workbench
	var again: Array = []
	for s: Dictionary in ui.theatre._shards(): again.append([int(s.id),snappedf(s.position_x,.01),snappedf(s.position_y,.01),snappedf(s.rotation,.001),snappedf(s.vx,.1),snappedf(s.vy,.1),1 if s.sleeping else 0,int(s.structural)])
	note("wound back",{"to":turn,"at":ui.theatre.ticks(),"ms":Time.get_ticks_msec()-began,"pieces":again.size(),"same":not first.is_empty() and str(first[0].b) == str(again)})
	await shot("wound-back")

# What each loose piece rests against, asked of the solver: another piece, a
# terrain tile or the canvas frame.
func touching() -> void:
	var owner: Object = ui.theatre.ctl().material._owner
	var names := {}
	for id: int in owner._material_bodies: names[owner._material_bodies[id].node.get_rid()] = id
	for tile: int in owner._material_terrain: names[owner._material_terrain[tile].node.get_rid()] = "terrain %d" % tile
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(owner._space)
	for id: int in owner._material_bodies:
		var node: RigidBody2D = owner._material_bodies[id].node
		var hits := {}
		var under := {}
		for index: int in PhysicsServer2D.body_get_shape_count(node.get_rid()):
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape_rid = PhysicsServer2D.body_get_shape(node.get_rid(),index)
			query.transform = Transform2D(PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)).translated(Vector2(0,0.5))*PhysicsServer2D.body_get_shape_transform(node.get_rid(),index)
			query.collision_mask = 0xffffffff
			query.exclude = [node.get_rid()]
			for hit: Dictionary in space.intersect_shape(query,16):
				var name_: Variant = names.get(hit.rid,str(hit.collider))
				hits[name_] = true
				if name_ is String and name_.begins_with("terrain"): # Which solid cells, and of what.
					var tile: Dictionary = owner._material_terrain[int(name_.trim_prefix("terrain "))]
					var place: Transform2D = PhysicsServer2D.body_get_shape_transform(hit.rid,hit.shape)
					var half: Vector2 = PhysicsServer2D.shape_get_data(PhysicsServer2D.body_get_shape(hit.rid,hit.shape))
					var corner := Vector2i((place.origin-half).round())
					under["%d,%d %dx%d of %d" % [corner.x,corner.y,int(half.x*2),int(half.y*2),int(owner._native_world.stored_material_at(corner.x,corner.y))]] = true
		note("touching %d" % id,{"on":hits.keys(),"solid":under.keys(),"asleep":node.sleeping,"islands":ui.theatre.ctl().material._shard(id).get("islands",0),"box":Rect2(node.position,Vector2(ui.theatre.ctl().material._shard(id).width,ui.theatre.ctl().material._shard(id).height)),"cells":int(ui.theatre.ctl().material._shard(id).structural)})

# What one call of each kind costs on the World as it stands.
func bench() -> void:
	var owner: Object = ui.theatre.ctl().material._owner
	var world: Object = owner._native_world
	var timed := func(label: String, times: int, what: Callable) -> void:
		var began := Time.get_ticks_usec()
		for i: int in times: what.call()
		note("bench",[label,snappedf(float(Time.get_ticks_usec()-began)/times,0.1)])
	timed.call("sync snapshot",200,func() -> void: world.object_shard_sync_snapshot())
	timed.call("presentation snapshot",200,func() -> void: world.object_shard_presentation_snapshot())
	timed.call("full snapshot",50,func() -> void: world.object_shard_snapshot(false,true))
	timed.call("nothing to discover",200,func() -> void: world.object_shard_prepare_next())
	timed.call("roster",50,func() -> void: owner._reconcile_material_members())
	timed.call("terrain read back",50,func() -> void: owner._terrain_read = false; owner._terrain_read_back())
	timed.call("interval status",200,func() -> void: world.mechanical_interval_status(false))
	timed.call("roster status",200,func() -> void: owner.roster_status())
	for id: int in owner._material_bodies:
		var record: Dictionary = owner._material_bodies[id]
		if not record.active: continue
		var rects: PackedInt32Array = record.rectangles
		timed.call("shapes match %d" % (rects.size()/4),20,func() -> void: owner._material_shapes_match(record.node.get_rid(),rects))
		var shapes: Array = record.node.get_children().filter(func(child: Node) -> bool: return child is CollisionShape2D)
		timed.call("move %d shapes" % shapes.size(),2,func() -> void:
			for shape: CollisionShape2D in shapes: shape.position += Vector2(0,0.25))

func finish() -> void:
	var fault := "never opened"
	if ui != null and is_instance_valid(ui) and ui.theatre.ctl() != null:
		fault = ui.theatre.ctl().fault
		note("report",ui.theatre.report())
		if not fault.is_empty():
			note("why",str(ui.theatre.ctl().last_interval).left(6000))
			note("action",str(ui.theatre.ctl().last_action).left(6000))
			note("native",str(ui.theatre.ctl().material._owner._native_world.object_shard_status() if ui.theatre.ctl().material._owner._native_world.has_method("object_shard_status") else "").left(4000))
	var file := FileAccess.open(out.path_join("run.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"crew":ui.theatre.crew.log if ui != null else [],"refused":ui.theatre.crew.refused if ui != null else {},"rows":rows,"frames":frames,"costs":costs,"notes":notes,"fault":fault}))
	file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if fault.is_empty() else 1)
