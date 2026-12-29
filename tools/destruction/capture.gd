extends SceneTree
## Ordinary Workbench, one case per fresh process. Capture pictures in a
## separate pass so a synchronous GPU readback never enters a timing run.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true

const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const END := {"flood":360,"spillway":360,"wide":620,"acid":620,"water":620,"dry":360,"dense":620,"shutter":160,"theatre":480,"extreme":480,"shelter":280}
var kind := OS.get_environment("CASCADE")
var out := OS.get_environment("CASCADE_OUT")
var photos := OS.get_environment("PHOTOS") == "1"
var profile := OS.get_environment("LEDGER") == "1"
var host: Control
var wb: Control
var ctl: Node
var layer: Node
var relief: Control
var turns := []
var hero_id := 0
var frames := []
var ledger := []
var native_samples := []
var render_samples := []
var start := 0
var last_serial := -1
var upload := 0
var peak := 0
var is_show := false
var lamp_rows := 0
var initial_lighting := 0
var fixture_frames := 0
var missed_light := false
var ready_limit := 0
var stages := []
var releases := []
var shots := []
var known := {}

const WET_SIZE := Vector2i(1536,768)
# Two opposing copies of the spillway share the downstream pool. The
# additional depth is all water, with the original gate and two props.
const FLOOD_SIZE := Vector2i(3072,896)
var wet_size: Vector2i
const Generated = preload("res://scripts/workbench_generated_map.gd")

# Ordinary editable baseline. The gate and both props are severed in a single
# paused operation. The crest separates two initially level stretches of water.
func reservoir() -> Dictionary:
	var cells := PackedByteArray()
	cells.resize(wet_size.x*wet_size.y*3)
	var extra := wet_size.y-WET_SIZE.y
	var flood := kind == "flood"
	for box: Array in [
		[0,736,1536,32,40],[0,0,16,736,40],[1520,0,16,736,40],
		[16,120,558,616,3],[582,560,938,176,3],
		[574,88,8,648,58],[1040,548,18,188,58],
		[680,414,6,322,58],[926,414,6,322,58],[680,394,252,20,62]]:
		if flood and box[0] == 1520: continue
		if flood and box[0] == 582: box[2] += 16
		var y0: int = box[1]+(extra if box[1] == 736 else 0)
		var rows: int = box[3]+(extra if box[1]+box[3] == 736 else 0)
		for y: int in range(y0,y0+rows):
			for x: int in range(box[0],box[0]+box[2]):
				cells[(y*wet_size.x+x)*3] = box[4]
				if flood: cells[(y*wet_size.x+wet_size.x-1-x)*3] = box[4]
	var lamp := CyberLightFixtures.fresh("spot",Vector2(856,230))
	lamp.reach = 510.0
	var lights := [lamp]
	if flood:
		var second := CyberLightFixtures.fresh("spot",Vector2(wet_size.x-856,230))
		second.reach = lamp.reach
		lights.append(second)
	return {"id":kind,"title":"Flood" if flood else "Spillway","about":"Reservoir, gate, supported slab and downstream pool.",
		"extent":[wet_size.x,wet_size.y],"view":[0,0,WET_SIZE.x,WET_SIZE.y],"actors":[],"route":[],
		"parallax":0.0,"fog":0.0,"atmosphere":[],"planes":{"scripted":[],"effects":[],"background":[]},
		"lights":lights,"baseline":{"schema":2,"extent":wet_size,"cells":cells,"sha256":Generated.digest(cells)}}

var surge := {"gate":-1,"crest":-1,"pool":-1,"slab":-1}
func see_surge(n: int) -> void:
	var world: Object = ctl.material._world
	for point: Array in [["gate",592,375],["crest",1049,546],["pool",1280,552]]:
		if surge[point[0]] < 0 and world.stored_material_at(point[1],point[2]) == 3: surge[point[0]] = n
	for row: Dictionary in ctl.material._frame.shards:
		if row.has_body and row.origin_x == 679 and row.position_y+row.height >= 560 and surge.slab < 0: surge.slab = n


# The grid alone loses sight of airborne spray. Both observations are
# taken at a settled owner boundary outside the measured interval.
func water_balance() -> Dictionary:
	var grid: Dictionary = ctl.material._world.water_experiment_observation(Vector2i.ZERO,wet_size)
	var status: Dictionary = ctl.material._world.get_wave_flow_status()
	var spray: Dictionary = status.get("spill",{})
	grid.total = int(status.water_quantity)
	grid.vented = int(ctl.material._world.object_shard_metrics().get("vented_cells",-1))
	grid.airborne = int(spray.get("in_flight_units",0))
	grid.parcels = int(spray.get("parcels_live",0))
	return grid


func _initialize() -> void:
	run.call_deferred()

func ready_when(condition: Callable) -> bool:
	while not condition.call():
		if Time.get_ticks_msec() > ready_limit: return false
		await process_frame
	return true

func installed() -> bool:
	return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() and not host.shared_workbench.busy()

func prepare() -> bool:
	ready_limit = Time.get_ticks_msec()+150000
	root.unfocusable = true
	root.mouse_passthrough = true
	root.gui_disable_input = true
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not await ready_when(installed): return false
	wb = host.shared_workbench
	var requested := OS.get_environment("CASCADE_WORKERS").to_int()
	if requested in [1,2,4,6]:
		host.workbench_water_options["workbench_worker_threads"] = requested
		host.microscenario_liquid_setup["workbench_worker_threads"] = requested
	is_show = kind in ["theatre","extreme"]
	if is_show:
		wb.theatre.water = "wave"
		if not wb.theatre.start("west","extreme" if kind == "extreme" else "show",false,0): return false
		if not await ready_when(func() -> bool: return wb.theatre.phase >= 2): return false
		wb.theatre.directing = false
	else:
		var row: Dictionary
		if kind in ["spillway","flood"]:
			wet_size = FLOOD_SIZE if kind == "flood" else WET_SIZE
			row = reservoir()
		elif kind in ["water","dry"]:
			var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/exemplar_maps/acidfall.json"))
			if kind == "dry": spec.fills = []
			else:
				for fill: Dictionary in spec.fills: fill.material = 3
			row = Maps._variant(spec)
		else:
			row = Maps.read({"shutter":"shutter","shelter":"bunker-xl"}.get(kind,"acidfall"))
		if kind == "dense":
			for i: int in 11:
				var lamp := CyberLightFixtures.fresh("strip" if i < 6 else "spot",Vector2(2750+i%4*325,590+i/4*300))
				lamp.reach = 215.0
				lamp.strength = 0.8
				row.lights.append(lamp)
		row.start_breakable = true
		if not wb.ensure_strata().load_document(Maps.make(row,wb.session_policy()),false): return false
		wb._pending_pilot_id = 1
		Maps._present.call_deferred(wb,row,wb._pending_request_serial)
		if not await ready_when(func() -> bool: return wb.breakable.awake): return false
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	if kind == "shutter": wb._set_view(Vector2(1640,556),Vector2i(450,100))
	elif kind in ["spillway","flood"]: wb._set_view(Vector2.ZERO,WET_SIZE)
	elif kind == "shelter": wb._set_view(Vector2(2749,901),Vector2i(1024,576))
	elif kind == "wide" or is_show: wb._set_view(Vector2.ZERO,host.world_extent)
	else: wb._set_view(Vector2(2600,445),Vector2i(1460,882))
	ctl = host.workbench_mechanics
	if profile:
		if "trace_turns" in ctl: ctl.trace_turns = true
		if ctl.material._world.has_method("set_wave_task_timings"): ctl.material._world.set_wave_task_timings(true)
		if is_show and "trace_costs" in wb.theatre: wb.theatre.trace_costs = true
	layer = ctl._overlay.layer
	relief = host.material_relief
	for i: int in 35: await process_frame
	return ctl.active() and host.paused and is_instance_valid(relief) and relief.error.is_empty()

func on_turn() -> void:
	var n: int = ctl.completed_intervals
	if n > int(END[kind]): return
	if n != turns.size()+1:
		push_error("Missing or duplicate completion at %d" % n)
		quit(11)
		return
	if kind in ["spillway","flood"]: see_surge(n)
	# Do not submit a further interval while the final picture is pending.
	if n == int(END[kind]): host.paused = true
	var count := 0
	var moving := 0
	var cells := 0
	var largest := 0
	hero_id = 0
	for b: Dictionary in ctl.material._frame.get("shards",[]):
		if not b.get("has_body",false): continue
		if not known.has(b.id):
			known[b.id] = true
			releases.append([n,b.id,b.structural,b.origin_x,b.origin_y])
		count += 1
		cells += int(b.structural)
		if b.structural > largest:
			largest = b.structural
			hero_id = b.id
		if absf(b.vx)+absf(b.vy)+absf(b.angular_velocity) > 0.01: moving += 1
	peak = maxi(count,peak)
	turns.append([n,Time.get_ticks_usec()-start,count,moving,cells,largest,ctl.gave,wb.theatre.model.held() if is_show else -1])
	if profile:
		var costs: Dictionary = ctl.material._owner.segment_cost_status(true)
		if is_show and "turn_costs" in wb.theatre: costs.merge(wb.theatre.turn_costs)
		ledger.append([n,costs])
		if "turn_trace" in ctl: stages.append([n,ctl.turn_trace])

		var first := 500 if kind in ["acid","wide","dense","water"] else 1
		if n == first or n == END[kind] or (kind in ["spillway","flood"] and n in [40,100,180,260]) or (kind == "shelter" and n in range(82,102)) \
				or (kind == "extreme" and n in [215,241,283,363,412,463]):
			native_samples.append([n,ctl.material._world.object_shard_metrics()])

func on_picture() -> void:
	if not relief.visible and kind != "wide": missed_light = true
	var serial: int = host.last_uploaded_render_snapshot_serial
	if serial != last_serial:
		last_serial = serial
		upload += int(host._material_publication_last.get("submitted_bytes",0))
	var rear := 0
	if is_instance_valid(wb.strata) and is_instance_valid(wb.strata.presenter):
		for surface: Variant in wb.strata.presenter._surfaces.values():
			rear += surface.uploaded_bytes
	if profile:
		render_samples.append([ctl.completed_intervals,serial,relief.pass_ms if relief.visible else -1.0,
			host._material_publication_last.get("backend_submit_usec",-1),
			host._material_publication_last.get("tile_assembly_usec",-1),
			relief.pass_breakdown if "pass_breakdown" in relief else {},
			layer.caster_ms if "caster_ms" in layer else -1, layer.piece_upload_usec if "piece_upload_usec" in layer else -1,
			host._material_image_patch_usec,host._presentation_upload_cache_usec,
			host._material_publication_last.get("staged_bytes",0),host._material_publication_last.get("span_count",0),
			host._material_publication_last.get("mode",""),host._material_publication_last.get("submitted_bytes",0)])
	fixture_frames = relief.frames-initial_lighting
	# A new publication can still start its interpolation at the old pose.
	# Observe the actual transform of the largest loose piece separately.
	var hero: Dictionary = layer._pieces.get(hero_id,{})
	var contribution := -1
	if hero.has("drawn") and hero.turn == layer._publication and hero.turn == ctl.completed_intervals:
		var drawn: Transform2D = hero.drawn
		var previous: Transform2D = hero.from
		contribution = 2 if previous.is_equal_approx(hero.to) else int(not drawn.is_equal_approx(previous))
	frames.append([ctl.completed_intervals,Time.get_ticks_usec()-start,upload,layer.uploads,relief.frames,
		relief.shadow_total if "shadow_total" in relief else lamp_rows*fixture_frames,layer.upload_bytes if "upload_bytes" in layer else -1,
		relief.shadow_mask if "shadow_mask" in relief else -1,rear,
		layer.caster_draws if "caster_draws" in layer else -1,
		layer._publication,serial,host.latest_snapshot.tick_index,host.latest_snapshot.render_tick_index,
		host.latest_snapshot.world_revision,host.latest_snapshot.simulation_world_revision,
		host.latest_snapshot.render_snapshot_serial,hero_id,contribution])

	# A worker may finish while awaiting another process_frame. Capture the
	# pose already handed to the drawing layer, never the next completion.
	if photos and not shots.is_empty() and layer._publication == int(shots.front()):
		save_picture(shots.pop_front())

func save_picture(turn: int) -> void:
	var f := "%s/%s-%04d.png" % [out,kind,turn]
	if root.get_texture().get_image().save_png(f) != OK: quit(3)

func run() -> void:
	seed(1082)
	if kind not in END or not await prepare():
		print("Setup failed ",kind," ",wb.message if is_instance_valid(wb) else "")
		quit(2)
		return
	var data := {"case":kind,"photos":photos,"profile":profile,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"adapter":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"godot":Engine.get_version_info().hash,"resolution":str(root.size),"camera":str(host.camera_origin),"view":str(host.current_view_size),
		"wave":host.microscenario_liquid_setup.get("workbench_wave_flow",false),"quality":relief.settings.quality,
		"lamps":relief._placed_lights().size(),"lit":relief.visible,"slots":ctl.body_capacity,
		"workers":host.latest_snapshot.scheduler_thread_capacity_hint,
		"worker_request":host.latest_snapshot.native_worker_request,"actor":wb.pilot_id(),"publication":host._material_publication_last.get("mode","?")}
	print("START ",JSON.stringify(data))
	if not data.wave or data.driver != "vulkan" or (not data.lit and kind != "wide"):
		quit(4)
		return
	if photos:
		await RenderingServer.frame_post_draw
		save_picture(0)
	initial_lighting = relief.frames
	for count: int in CyberLightFixtures.share(relief._placed_lights()): lamp_rows += count
	ctl.turn_finished.connect(on_turn)
	RenderingServer.frame_post_draw.connect(on_picture)
	if kind in ["spillway","flood"]:
		data.initial_water = water_balance()
	start = Time.get_ticks_usec()
	if kind in ["spillway","flood"]:
		var cuts: Array[Vector2i] = []
		# Keep the camera and cut depth fixed in the deeper variant.
		# The submerged ends of the supports remain on the new floor.
		var post_height := 310
		for box: Rect2i in [Rect2i(574,88,8,512),Rect2i(680,426,6,post_height),Rect2i(926,426,6,post_height)]:
			for y: int in range(box.position.y,box.end.y):
				for x: int in range(box.position.x,box.end.x):
					cuts.append(Vector2i(x,y))
					if kind == "flood": cuts.append(Vector2i(wet_size.x-1-x,y))
		data.removed = ctl.sever(cuts).get("removed_cells",0)
		if data.removed != cuts.size():
			print("Failed gate cut ",data.removed)
			quit(6)
			return
	if kind in ["shutter","shelter"]:
		wb.breakable.radius = 12 if kind == "shelter" else 4
		if not wb.breakable.blast(Vector2i(3285,1196) if kind == "shelter" else Vector2i(1804,573)):
			quit(5)
			return
	if kind == "dry":
		var cut: Array[Vector2i] = []
		for y: int in range(970,980):
			for x: int in range(3150,3660): cut.append(Vector2i(x,y))
		data.removed = ctl.sever(cut,true).get("removed_cells",0)
		if data.removed == 0:
			quit(6)
			return
	if is_show: wb.theatre.play()
	else: wb.toggle_pause()
	shots = [1,5,30,90,145] if kind == "shutter" else ([60,160,260,330] if is_show or kind == "dry" else [360,500,555,615])
	if kind in ["spillway","flood"]: shots = [1,35,90,175,260,355]
	if kind == "shelter": shots = [82,88,91,98,130,230]
	if kind == "extreme": shots = [210,232,241,242,248,270,427,463]
	while ctl.completed_intervals < int(END[kind]):
		await process_frame
		if not ctl.active() or not ctl.fault.is_empty() or Time.get_ticks_usec()-start > 360000000:
			print("HOLD ",ctl.completed_intervals," ",ctl.fault)
			quit(7)
			return
	await RenderingServer.frame_post_draw
	RenderingServer.frame_post_draw.disconnect(on_picture)
	ctl.turn_finished.disconnect(on_turn)
	# Block new physics callbacks while quit is queued. Finish an already
	# admitted turn before the tree starts retiring the solver nodes.
	if not host.paused and not wb.toggle_pause():
		quit(9)
		return
	if not ctl.settle_for_pause():
		quit(9)
		return
	if kind in ["spillway","flood"]:
		data.final_water = water_balance()
		data.surge = surge
		print("SURGE ",surge," ",data.initial_water," ",data.final_water)
	if turns.size() != int(END[kind]):
		quit(11)
		return
	if photos and not shots.is_empty():
		print("Missing drawn publications ",shots)
		quit(10)
		return
	if not photos:
		data.summary = summarize()
		data.windows = {}
		if kind in ["water","acid","wide","dense"]:
			data.windows.whole = summarize(0,int(END[kind]))
		elif kind in ["spillway","flood"]:
			data.windows.impact = summarize(68,145)
		elif kind == "extreme":
			data.windows.before_release = summarize(216,241)
			data.windows.late = summarize(284,363)
			data.windows.pile = summarize(413,463)
		elif kind == "shelter":
			data.windows.release = summarize(82,101)
			data.windows.after = summarize(102,280)
		print("RESULT ",JSON.stringify(data.summary))
	data.merge({"releases":releases,"turns":turns,"frames":frames,"ledger":ledger,"peak":peak,"final_view":str(host.current_view_size),
		"final_camera":str(host.camera_origin),"final_lit":relief.visible,"error":relief.error})
	if profile:
		data.native_samples = native_samples
		data.render_samples = render_samples
		data.stages = stages
		data.start_us = start
	if is_show:
		data.broken = wb.theatre.model.broken
		data.events = wb.theatre.events
	if "shadow_counts" in relief: data.shadow_counts = Array(relief.shadow_counts)
	var f := FileAccess.open(out.path_join(kind+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("FINISH ",kind," ",turns.back()," peak ",peak," ",data.final_camera," ",data.final_view)
	quit(0 if relief.error.is_empty() and not missed_light and data.final_camera == data.camera and data.final_view == data.view and data.lit == data.final_lit else 8)



# Wall-clock frame intervals and completed turns are distinct populations.
# A sample runs from the first completed turn at/after the lower bound
# through the last one at/before the upper bound. No extrapolated short tail.
func summarize(lo: int = -1, hi: int = -1) -> Dictionary:
	if lo < 0: lo = 500 if kind in ["acid","wide","dense","water"] else 0
	if hi < 0: hi = END[kind]
	var within := func(row: Array) -> bool: return row[0] >= lo and row[0] <= hi
	var t := turns.filter(within)
	var f := frames.filter(within)
	if t.size() < 2 or f.size() < 2: return {}
	# The pose publication is what the overlay actually consumed. A completion
	# alone can precede it. Repeated pictures may still interpolate motion.
	var completion := {}
	for row: Array in t: completion[row[0]] = row[1]
	var latency := PackedFloat64Array()
	var cycle := PackedFloat64Array()
	var last := -1
	var repeated := 0
	var previous_pose := 0
	var changed_pose := 0
	var texture_changes := 0
	var material_current := 0
	var material_lag := PackedInt32Array()
	var prior_serial: int = f[0][11]
	for row: Array in f:
		if row[11] == row[16]:
			if row[14] == row[15]: material_current += 1
			material_lag.append(0 if row[14] == row[15] else maxi(0,row[12]-row[13]))
		if row[11] != prior_serial: texture_changes += 1
		prior_serial = row[11]
		var shown: int = row[10]
		if last == shown:
			repeated += 1
			continue
		last = shown
		if completion.has(shown):
			latency.append((row[1]-completion[shown])/1000.0)
			# A faster solver can finish earlier in a presentation interval.
			# Also measure a whole turn plus the wait for its first draw.
			if completion.has(shown-1):
				cycle.append((row[1]-completion[shown-1])/1000.0)
			if row[18] == 0: previous_pose += 1
			if row[18] == 1: changed_pose += 1
	latency.sort()
	cycle.sort()
	material_lag.sort()
	var release_turns := {}
	for event: Array in releases: release_turns[event[0]] = true
	var key_turn := int({"shelter":88,"extreme":242,"spillway":80,"flood":80}.get(kind,-1))
	var key_frame := -1.0
	var key_latency := -1.0
	var release_at := -1
	var release_ms := 0.0
	var last_shown: int = f[0][10]
	for i: int in range(1,f.size()):
		var shown: int = f[i][10]
		if shown != last_shown and shown == key_turn and completion.has(shown):
			key_frame = (f[i][1]-f[i-1][1])/1000.0
			key_latency = (f[i][1]-completion[shown])/1000.0
		if shown != last_shown and release_turns.has(shown):
			var elapsed: float = (f[i][1]-f[i-1][1])/1000.0
			if elapsed > release_ms:
				release_at = shown
				release_ms = elapsed
		last_shown = shown
	var intervals := PackedFloat64Array()
	for i: int in range(1,f.size()): intervals.append((f[i][1]-f[i-1][1])/1000.0)
	intervals.sort()
	var worst := INF
	var worst_at := -1
	var slow := 0
	var where := 0
	var end := 0
	for i: int in t.size():
		while end < t.size() and t[end][1]-t[i][1] < 1000000: end += 1
		if end < t.size():
			var speed: float = (t[end][0]-t[i][0])*1e6/(t[end][1]-t[i][1])
			if speed < worst:
				worst = speed
				worst_at = t[i][0]
		if i+30 < t.size() and t[i+30][1]-t[i][1] > slow:
			slow = t[i+30][1]-t[i][1]
			where = t[i][0]
	return {"first":t[0][0],"last":t[-1][0],"frames":intervals.size(),
		"draws_per_second":intervals.size()*1000000.0/(f[-1][1]-f[0][1]),
		"completed_per_second":(t[-1][0]-t[0][0])*1000000.0/(t[-1][1]-t[0][1]),
		"ms_per_turn":(t[-1][1]-t[0][1])/1000.0/(t[-1][0]-t[0][0]),
		"p95":intervals[ceili(intervals.size()*0.95)-1],"p99":intervals[ceili(intervals.size()*0.99)-1],
		"worst_second_from":worst_at,"worst_second_tps":worst if is_finite(worst) else null,
		"slowest_30_from":where if slow else null,"slowest_30_ms":slow/30000.0 if slow else null,
		"draws":f.size(),"hero_previous":previous_pose,"hero_advanced":changed_pose,"key_turn":key_turn,"key_frame":key_frame,"key_to_draw":key_latency,
		"world_current":material_current,"world_observed":material_lag.size(),
		"world_lag_p95":material_lag[ceili(material_lag.size()*0.95)-1] if material_lag.size() else null,
		"world_serial_changes":texture_changes,"fresh_draws":latency.size(),"repeat_draws":repeated,"turns":t.size(),
		"previous_completion_to_draw_p95":cycle[ceili(cycle.size()*0.95)-1] if cycle.size() else null,
		"completion_to_draw_p95":latency[ceili(latency.size()*0.95)-1] if latency.size() else null,
		"max_frame":intervals[-1],"release_frame":release_ms,"release_turn":release_at,
		"world_bytes":f[-1][2]-f[0][2],"piece_uploads":f[-1][3]-f[0][3],"rear_bytes":f[-1][8]-f[0][8],
		"piece_bytes":f[-1][6]-f[0][6] if f[-1][6] >= 0 else null,"rays":f[-1][5]-f[0][5],
		"caster_draws":f[-1][9]-f[0][9] if f[-1][9] >= 0 else null,"bodies":t[-1][2],"loose_cells":t[-1][4]}
