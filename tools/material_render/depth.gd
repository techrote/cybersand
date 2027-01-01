extends SceneTree
## Matched stills and timings of authored maps in the ordinary Workbench, one map a process. Driven by depth.py.
## DEPTH = {"views":[[x,y,w,h,name],...],"arms":{name:{setting:value}},"steps":[["blast",x,y,r]|["run",turns]|["still",tag]|["time",seconds,tag]]}
## "still" photographs every view under every arm while paused. "time" holds the first view and measures each arm in
## turn while the simulation runs, twice round, so that a slow drift lands on every arm alike. With a fourth value the pilot
## runs to and fro meanwhile under the camera a player has, so that body, torch and view are all on the move.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
var host: Control
var wb: Control
var job: Dictionary = JSON.parse_string(OS.get_environment("DEPTH"))
var out := OS.get_environment("OUT")
var info := {"times":{}}

func _initialize() -> void: run.call_deferred()

func fail(why: String) -> void:
	print("DEPTH FAIL ",why," ",wb.message if is_instance_valid(wb) else "")
	quit(1)

func until(condition: Callable, seconds: float = 150.0) -> bool:
	var limit := Time.get_ticks_msec()+int(seconds*1000)
	while not condition.call():
		if Time.get_ticks_msec() > limit: return false
		await process_frame
	return true

func wait(n: int) -> void:
	for i: int in n: await process_frame

func pause(on: bool) -> bool:
	return await until(func() -> bool:
		if host.paused == on: return true
		wb.toggle_pause()
		return host.paused == on,20.0)

func percentiles(rows: PackedFloat64Array) -> Dictionary:
	if rows.is_empty(): return {}
	var s := rows.duplicate()
	s.sort()
	var n := s.size()
	var sum := 0.0
	for v: float in s: sum += v
	return {"n":n,"mean":snappedf(sum/n,0.001),"p50":snappedf(s[n/2],0.001),"p95":snappedf(s[n*95/100],0.001),"p99":snappedf(s[n*99/100],0.001),"worst":snappedf(s[n-1],0.001)}

func relief() -> Control: return host.material_relief

# The tools and the score would hide half of the picture. Nothing above or inside the World view is touched.
func clear_desk(node: Node) -> void:
	for child: Node in host.world_view.get_children():
		var code: String = child.get_script().resource_path if child.get_script() != null else ""
		if not code.is_empty() and not ["overlay","presentation","foreground","relief","piece"].any(func(word: String) -> bool: return word in code): child.modulate.a = 0.0
	for child: Node in node.get_children():
		if child == host.world_view: continue
		if child.is_ancestor_of(host.world_view): clear_desk(child)
		elif child is CanvasItem: child.modulate.a = 0.0
		elif child is CanvasLayer: child.visible = false

func set_arm(name_: String) -> void:
	# A setting an older build does not know is carried and ignored, so one job runs on both.
	if relief().has_method("take"):
		var arm: Dictionary = job.arms[name_]
		if arm.get("follow",false) and arm.size() > 1 and not relief().map_air().is_empty():
			# Single values over the map's own look, as it is in the middle of this view.
			arm = CyberAirPresets.at(relief().map_air(),relief().middle(),float(relief().settings.ambient)).merged(arm,true)
			arm.follow = false
		relief().take(arm.merged({"follow":false}),true)
	else: relief().settings.merge(job.arms[name_],true)

func look(view: Array) -> void:
	wb.set_camera(0)
	wb._set_view(Vector2(view[0],view[1]),Vector2i(int(view[2]),int(view[3])))

func still(tag: String) -> bool:
	if not await pause(true): return false
	for view: Array in job.views:
		look(view)
		await wait(3)                        # an arm may ask for the map's own look in the middle of this view
		for arm: String in job.arms:
			set_arm(arm)
			await wait(26)                       # eased lamps settle, and every block of the lit window has had its turn
			await RenderingServer.frame_post_draw
			var c: Rect2 = host.view_content_rect()
			var t: Transform2D = host._world_view_screen_transform()
			var name_ := "%s-%s%s.png" % [view[4],arm,"-"+tag if not tag.is_empty() else ""]
			root.get_texture().get_image().get_region(Rect2i(Rect2(t*c.position,c.size*t.get_scale()))).save_png(out.path_join(name_))
			print("STILL ",name_)
	return true

func timed(seconds: float, tag: String, pace: bool = false) -> bool:
	if pace: wb.set_camera(1)
	else: look(job.views[0])
	if not await pause(false): return false
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	var all := {}
	var side := 0
	var turns_at := 0
	for round_: int in 2:
		for arm: String in job.arms:
			set_arm(arm)
			await wait(30)
			var rows: Dictionary = all.get_or_add(arm,{})
			var last := Time.get_ticks_usec()
			var end := last+int(seconds*5e5)
			while last < end:
				await process_frame
				var now := Time.get_ticks_usec()
				var sample := {"frame":(now-last)/1000.0,"draw_gpu":RenderingServer.viewport_get_measured_render_time_gpu(view),
					"draw_cpu":RenderingServer.viewport_get_measured_render_time_cpu(view),"light_pass":relief().pass_ms,
					"native_step":float(host.latest_snapshot.render_worker_step_time_ms)}
				for key: String in relief().pass_breakdown: if key != "gpu_frame": sample["pass_"+key] = relief().pass_breakdown[key]
				for key: String in sample: rows.get_or_add(key,PackedFloat64Array()).append(sample[key])
				last = now
				if pace and now >= turns_at:
					if side != 0: hold(KEY_D if side > 0 else KEY_A,false)
					side = 1 if side <= 0 else -1
					hold(KEY_D if side > 0 else KEY_A,true)
					turns_at = now+1200000
	if side != 0: hold(KEY_D if side > 0 else KEY_A,false)
	for arm: String in all:
		var table := {}
		for key: String in all[arm]: table[key] = percentiles(all[arm][key])
		var gpu := PackedFloat64Array()
		for i: int in all[arm].draw_gpu.size(): gpu.append(all[arm].draw_gpu[i]+all[arm].light_pass[i])
		table.total_gpu = percentiles(gpu)
		info.times[arm+("-"+tag if not tag.is_empty() else "")] = table
	return await pause(true)

func hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func turn() -> int:
	return host.workbench_mechanics.completed_intervals if is_instance_valid(host.workbench_mechanics) else int(host.latest_snapshot.tick_index)

func advance(count: int) -> bool:
	var from := turn()
	return await pause(false) and await until(func() -> bool: return turn() >= from+count) and await pause(true)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	set_meta("cybersand_feature","shared_workbench")
	var keys: bool = job.steps.any(func(step: Array) -> bool: return step[0] in ["key","torch","walk"] or (step[0] == "time" and step.size() > 3))
	root.unfocusable = not keys                  # a window that cannot have the focus is not sent any keys
	root.mouse_passthrough = true                # the desktop's own cursor must not lay a brush preview in the picture
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool:
		wb = host.shared_workbench
		if wb != null and "refused" in str(wb.message).to_lower() and wb.applied.is_empty(): return true      # no use in waiting for it
		return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting):
		fail("the map did not open"); return
	if wb.applied.is_empty(): fail("the map was refused"); return
	if job.get("breakable",false) and not await until(func() -> bool: return wb.breakable.awake): fail("Breakable did not wake"); return
	if not await pause(true): fail("no pause"); return
	wb.workspace_layout.set_collapsed(true)
	clear_desk(host)
	await wait(20)
	if not is_instance_valid(relief()) or not relief().error.is_empty(): fail("no lit renderer"); return
	relief().settings.still = float(job.get("still",1.0))
	# The torch points ahead, wherever the cursor of this desktop happens to be. "point" aims it.
	if relief().get("pilot_light") != null:
		relief().pilot_light.pointer = func() -> Vector2: return Vector2(-1e6,-1e6)
		relief().pilot_light._known = false      # it may have followed that cursor while the map opened
	info.merge({"map":args,"device":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"window":[root.size.x,root.size.y],"extent":[host.world_extent.x,host.world_extent.y],"lights":relief()._placed_lights().size()})
	for step: Array in job.steps:
		match step[0]:
			"still":
				if not await still(str(step[1])): fail("still"); return
			"time":
				relief().settings.still = 0.0
				if not await timed(float(step[1]),str(step[2]),step.size() > 3): fail("time"); return
				relief().settings.still = float(job.get("still",1.0))
			"light":                             # a lamp of the map's own, turned or moved for the pictures that follow
				var lamps: Array = relief()._placed_lights().duplicate(true)
				lamps[int(step[1])][str(step[2])] = step[3]
				relief().fixtures = lamps
			"key":                               # hold a key for so many turns, as a player would
				var began := turn()
				var code: Key = OS.find_keycode_from_string(str(step[1]))
				wb.set_camera(1)                 # the free camera takes the walking keys for itself
				if not await pause(false): fail("key"); return
				await until(func() -> bool: return turn() >= began+8)      # keys held across a pause are not taken
				hold(code,true)
				if not await advance(int(step[2])): fail("key"); return
				hold(code,false)
			"torch":                             # the key a player presses for it, sent as the system would send it
				if not await pause(false): fail("torch"); return      # paused, the key belongs to the editor
				await wait(12)
				hold(OS.find_keycode_from_string(relief().pilot_light.key),true)
				hold(OS.find_keycode_from_string(relief().pilot_light.key),false)
				if not await pause(true): fail("torch"); return
				info["torch"] = relief().pilot_light.lit
			"point":                             # the mouse, over a cell of the first view
				look(job.views[0])
				await wait(3)
				var area: Rect2 = host.view_content_rect()
				var spot: Vector2 = host._world_view_screen_transform()*(area.position+(Vector2(step[1],step[2])-Vector2(host.camera_origin))/Vector2(host.current_view_size)*area.size)
				var inside: Vector2 = host._world_view_screen_transform().affine_inverse()*spot
				relief().pilot_light.pointer = func() -> Vector2: return inside
				if step.size() > 3: continue           # the torch alone: an open brush would lay its preview there
				var moved := InputEventMouseMotion.new()
				moved.position = spot
				moved.global_position = spot
				Input.parse_input_event(moved)
				Input.flush_buffered_events()
				await wait(3)
			"walk":                              # to the left or right until the pilot stands within two cells of x
				wb.set_camera(1)
				if not await pause(false): fail("walk"); return
				var began_ := turn()
				await until(func() -> bool: return turn() >= began_+8)
				var limit := Time.get_ticks_msec()+25000
				var side := 0
				while Time.get_ticks_msec() < limit:
					var x: float = host.physical_actor_overlay.presentation_bounds(1)[0].get_center().x
					var want := 0 if absf(x-float(step[1])) < 2.5 else 1 if x < float(step[1]) else -1
					if want != side:
						if side != 0: hold(KEY_D if side > 0 else KEY_A,false)
						if want != 0: hold(KEY_D if want > 0 else KEY_A,true)
						side = want
					if want == 0: break
					await process_frame
				if side != 0: hold(KEY_D if side > 0 else KEY_A,false)
				if not await advance(20): fail("walk"); return
			"blast":
				wb.breakable.radius = int(step[3])
				if not wb.breakable.blast(Vector2i(int(step[1]),int(step[2]))): fail("blast"); return
			"run":
				if not await advance(int(step[1])): fail("turns"); return
	info["view_cells"] = [host.current_view_size.x,host.current_view_size.y]
	info["points_in_range"] = relief().shadow_slots
	info["vram_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,0.1)
	info["healthy"] = not host.simulation_worker.has_failed()
	info["pilot"] = str(host.physical_actor_session.observe_position(0)) if is_instance_valid(host.physical_actor_session) and host.physical_actor_session.has_method("observe_position") else ""
	print("DEPTH ",JSON.stringify(info))
	quit(0)
