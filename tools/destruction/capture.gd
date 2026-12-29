extends SceneTree
## Ordinary Workbench, one case per fresh process. Capture pictures in a
## separate pass so a synchronous GPU readback never enters a timing run.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true

const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const END := {"wide":620,"acid":620,"water":620,"dry":360,"dense":620,"shutter":160,"theatre":480,"extreme":480,"shelter":280}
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
		if kind in ["water","dry"]:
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
	elif kind == "shelter": wb._set_view(Vector2(2749,901),Vector2i(1024,576))
	elif kind == "wide" or is_show: wb._set_view(Vector2.ZERO,host.world_extent)
	else: wb._set_view(Vector2(2600,445),Vector2i(1460,882))
	ctl = host.workbench_mechanics
	if profile:
		if "trace_turns" in ctl: ctl.trace_turns = true
		if is_show and "trace_costs" in wb.theatre: wb.theatre.trace_costs = true
	layer = ctl._overlay.layer
	relief = host.material_relief
	for i: int in 35: await process_frame
	return ctl.active() and host.paused and is_instance_valid(relief) and relief.error.is_empty()

func on_turn() -> void:
	var n: int = ctl.completed_intervals
	if n > int(END[kind]): return
	var count := 0
	var moving := 0
	var cells := 0
	var largest := 0
	for b: Dictionary in ctl.material._frame.get("shards",[]):
		if not b.get("has_body",false): continue
		if not known.has(b.id):
			known[b.id] = true
			releases.append([n,b.id,b.structural,b.origin_x,b.origin_y])
		count += 1
		cells += int(b.structural)
		largest = maxi(largest,b.structural)
		if absf(b.vx)+absf(b.vy)+absf(b.angular_velocity) > 0.01: moving += 1
	peak = maxi(count,peak)
	turns.append([n,Time.get_ticks_usec()-start,count,moving,cells,largest,ctl.gave,wb.theatre.model.held() if is_show else -1])
	if profile:
		var costs: Dictionary = ctl.material._owner.segment_cost_status(true)
		if is_show and "turn_costs" in wb.theatre: costs.merge(wb.theatre.turn_costs)
		ledger.append([n,costs])
		if "turn_trace" in ctl: stages.append([n,ctl.turn_trace])

		var first := 500 if kind in ["acid","wide","dense","water"] else 1
		if n == first or n == END[kind] or (kind == "shelter" and n in range(82,102)) \
				or (kind == "extreme" and n in [215,241,412,463]):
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
			layer.caster_ms if "caster_ms" in layer else -1, layer.piece_upload_usec if "piece_upload_usec" in layer else -1])
	fixture_frames = relief.frames-initial_lighting
	frames.append([ctl.completed_intervals,Time.get_ticks_usec()-start,upload,layer.uploads,relief.frames,
		relief.shadow_total if "shadow_total" in relief else lamp_rows*fixture_frames,layer.upload_bytes if "upload_bytes" in layer else -1,
		relief.shadow_mask if "shadow_mask" in relief else -1,rear,
		layer.caster_draws if "caster_draws" in layer else -1,
		layer._publication,serial,host.latest_snapshot.tick_index,host.latest_snapshot.render_tick_index,
		host.latest_snapshot.world_revision,host.latest_snapshot.simulation_world_revision,
		host.latest_snapshot.render_snapshot_serial])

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
	start = Time.get_ticks_usec()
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
	if photos and not shots.is_empty():
		print("Missing drawn publications ",shots)
		quit(10)
		return
	if not photos:
		data.summary = summarize()
		data.windows = {}
		if kind == "extreme":
			data.windows.before_release = summarize(216,241)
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
	var last := -1
	var repeated := 0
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
		if completion.has(shown): latency.append((row[1]-completion[shown])/1000.0)
	latency.sort()
	material_lag.sort()
	var intervals := PackedFloat64Array()
	for i: int in range(1,f.size()): intervals.append((f[i][1]-f[i-1][1])/1000.0)
	intervals.sort()
	var worst := INF
	var slow := 0
	var where := 0
	var end := 0
	for i: int in t.size():
		while end < t.size() and t[end][1]-t[i][1] < 1000000: end += 1
		if end < t.size(): worst = minf(worst,(t[end][0]-t[i][0])*1e6/(t[end][1]-t[i][1]))
		if i+30 < t.size() and t[i+30][1]-t[i][1] > slow:
			slow = t[i+30][1]-t[i][1]
			where = t[i][0]
	return {"first":t[0][0],"last":t[-1][0],"frames":intervals.size(),
		"ms_per_turn":(t[-1][1]-t[0][1])/1000.0/(t[-1][0]-t[0][0]),
		"p95":intervals[ceili(intervals.size()*0.95)-1],"p99":intervals[ceili(intervals.size()*0.99)-1],
		"worst_second_tps":worst if is_finite(worst) else null,
		"slowest_30_from":where if slow else null,"slowest_30_ms":slow/30000.0 if slow else null,
		"world_current":material_current,"world_observed":material_lag.size(),
		"world_lag_p95":material_lag[ceili(material_lag.size()*0.95)-1] if material_lag.size() else null,
		"world_serial_changes":texture_changes,"fresh_draws":latency.size(),"repeat_draws":repeated,"turns":t.size(),
		"completion_to_draw_p95":latency[ceili(latency.size()*0.95)-1] if latency.size() else null,
		"max_frame":intervals[-1],
		"world_bytes":f[-1][2]-f[0][2],"piece_uploads":f[-1][3]-f[0][3],"rear_bytes":f[-1][8]-f[0][8],
		"piece_bytes":f[-1][6]-f[0][6] if f[-1][6] >= 0 else null,"rays":f[-1][5]-f[0][5],
		"caster_draws":f[-1][9]-f[0][9] if f[-1][9] >= 0 else null,"bodies":t[-1][2],"loose_cells":t[-1][4]}
