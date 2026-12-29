extends SceneTree
# Opens one exemplar map the way the Workbench action does, then photographs it or plays it with real
# key presses. JOB = {"map":id,"shots":[{"view":[x,y,w,h],"name":n}],"drive":[step...],"ticks":n,"actor":1}
# A drive step is {"keys":["W"],"until":"x>370","max":900,"shot":name}; the script never moves a body itself.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
	# Stands in for the player's mouse, a little ahead of the machine, so the real cursor cannot steer a carried tool.
	var pointed := Vector2.INF
	func world_position_from_local_point(point: Vector2, strict: bool = false) -> Vector2: return pointed if pointed.is_finite() else super.world_position_from_local_point(point,strict)
	func world_cell_from_pointer_position(point: Vector2, strict: bool = false) -> Vector2i: return Vector2i(pointed) if pointed.is_finite() else super.world_cell_from_pointer_position(point,strict)
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
var held := {}
var out := ""
func _initialize() -> void: run.call_deferred()
func key(name: String, on: bool) -> void:
	if held.get(name,false) == on: return
	held[name] = on
	var e := InputEventKey.new()
	e.keycode = OS.find_keycode_from_string(name); e.physical_keycode = e.keycode; e.pressed = on
	Input.parse_input_event(e)
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func pause(on: bool) -> void:
	while host.paused != on:
		wb.toggle_pause()
		await process_frame
func shot(name: String, area: Array = []) -> void:
	if not area.is_empty():
		wb.set_camera(0)
		wb._set_view(Vector2(area[0],area[1]),Vector2i(int(area[2]),int(area[3])))
	for i: int in 14: await process_frame
	await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var s: Transform2D = host._world_view_screen_transform()
	root.get_texture().get_image().get_region(Rect2i(Rect2(s*c.position,c.size*s.get_scale()))).save_png(out.path_join(name+".png"))
func pose() -> Dictionary: return wb.body_state(actor)
var actor := 1
var ride := ""
func holds(rule: String) -> bool:
	# "x>370", "y<200", "speed<3" or "step>=2"; several joined by & must all hold.
	for part: String in rule.split("&"):
		var op := ">=" if ">=" in part else ">" if ">" in part else "<"
		var two := part.split(op)
		var b := pose()
		var v := 0.0
		match two[0]:
			"x": v = b.position.x
			"y": v = b.position.y
			"vx": v = b.get("linear_velocity",b.get("velocity",Vector2.ZERO)).x
			"vy": v = b.get("linear_velocity",b.get("velocity",Vector2.ZERO)).y
			"step": v = wb.route.progress
		if not (v > float(two[1]) if op == ">" else v >= float(two[1]) if op == ">=" else v < float(two[1])): return false
	return true
func run() -> void:
	var job: Dictionary = JSON.parse_string(OS.get_environment("JOB"))
	out = OS.get_environment("OUT")
	root.size = Vector2i(int(job.get("w",1600)),int(job.get("h",900)))
	root.unfocusable = true; root.mouse_passthrough = true; root.gui_disable_input = true      # a person using this PC must not steer the run
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	if job.has("ride"): ride = str(job.ride)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	await pause(true)
	var t := Time.get_ticks_msec()
	if job.has("spawn"):                    # a test leg: the same map with the pilot set down further on
		var row: Dictionary = Maps.read(str(job.map))
		row.actors[0].x = job.spawn[0]; row.actors[0].y = job.spawn[1]
		for k: String in job.get("spawns",{}): row.actors[int(k)-1].merge({"x":job.spawns[k][0],"y":job.spawns[k][1]},true)
		if not ride.is_empty(): Maps.with_ride(row,ride)
		var policy := PackedInt32Array(wb.applied.liquid_policy)
		if not wb.ensure_strata().load_document(Maps.make(row,policy)): print("MAP FAIL refused: ",wb.message); quit(1); return
		wb._pending_pilot_id = 1
		Maps._present.call_deferred(wb,row,wb._pending_request_serial)
	elif not Maps._install(wb,str(job.map),"",ride): print("MAP FAIL refused: ",wb.message," | ",wb.strata.message if "message" in wb.strata else ""); quit(1); return
	while wb._name.text != str(job.map):
		await process_frame
		if Time.get_ticks_msec()-t > 90000: print("MAP FAIL timeout: ",wb.message); quit(1); return
	while not ready_now(): await process_frame
	print("MAP open ms ",Time.get_ticks_msec()-t," paused ",host.paused," pilot ",wb.pilot_id()," route ",wb.route.status()," actors ",wb.applied.actors.size())
	wb.workspace_layout.set_collapsed(true)
	if job.has("lit"): print("MAP lighting '",host.set_material_relief(job.lit),"' on ",RenderingServer.get_current_rendering_driver_name())
	for s: Dictionary in job.get("shots",[]): await shot(s.name,s.view)
	if job.get("restore",false): _opening = picture_hash()
	if job.has("drive"): await drive(job)
	if job.get("restore",false): await restored(job)
	print("MAP DONE healthy ",not host.simulation_worker.has_failed()," ",wb.message)
	quit(0)
# Thrust, gravity and drag of the two body-axis craft: point the nose along the push that is needed, then pulse W to match its size.
const LANDERS := {"arcadelander":[440.0,32.0,1.4],"jetbarrel":[510.0,110.0,0.32]}
var _model := ""
var _duty := 0.0
var _flown := -1
func _land(b: Dictionary, v: Vector2, want: Vector2) -> void:
	var k: Array = LANDERS[_model]
	var push := (want-v)*3.2+want*float(k[2])+Vector2(0,-float(k[1]))
	push.y = minf(push.y,-float(k[1])*0.25) if absf(push.x) < 60.0 else push.y
	var turn := wrapf(push.angle()+PI*0.5-float(b.get("rotation",0.0)),-PI,PI)-float(b.get("angular_velocity",0.0))*0.06
	key("D",turn > 0.10); key("A",turn < -0.10)
	var tick := int(host.latest_snapshot.tick_index)
	if tick == _flown: return
	_flown = tick
	if tick%30 == 0 and OS.has_environment("MAP_TRACE"): print("MAP land ",tick," at ",(b.position as Vector2).round()," v ",v.round()," want ",want.round()," rot %.2f turn %.2f duty %.2f " % [float(b.get("rotation",0.0)),turn,_duty],held," ",b.keys() if tick < 60 else "")
	_duty = minf(_duty+clampf(push.length()/float(k[0]),0.0,1.0)*maxf(cos(turn),0.0),2.0)
	key("W",_duty >= 1.0 or (_duty > 0.35 and held.get("W",false)))
	if held.get("W",false): _duty -= 1.0
func fly(step: Dictionary, start: int) -> void:
	_model = str(wb.actor(wb.applied,actor).get("model",""))
	# A person's hands on W, A and D, no more: it reads where the craft is and presses keys.
	for w: Array in step.fly:
		var from: int = host.latest_snapshot.tick_index
		var before := pose().position as Vector2
		var slow := 0
		var detour := Vector2.INF
		while int(host.latest_snapshot.tick_index)-from < int(step.get("limit",900)) and not host.simulation_worker.has_failed():
			await process_frame
			if host.paused:
				print("MAP paused itself: ",wb.message)
				for k: String in held.keys(): key(k,false)
				await pause(false)
				for i: int in 14: await process_frame
			var b := pose()
			var at: Vector2 = b.position
			var v: Vector2 = b.get("linear_velocity",b.get("velocity",Vector2.ZERO))
			var gap := Vector2(w[0],w[1])-at
			# Clipped something: back away from it, level with the way through, then try again.
			if gap.length() > float(w[2] if w.size() > 2 else 26):
				slow = slow+1 if v.length() < 9.0 else 0
				if slow > 50 and detour == Vector2.INF:
					detour = Vector2(at.x-signf(gap.x)*(45.0+randf()*30.0),w[1]) if absf(gap.x) > 30.0 else Vector2(w[0],at.y-signf(gap.y)*40.0)
					print("MAP backing off at ",at.round()," tick ",int(host.latest_snapshot.tick_index)-start)
				if detour != Vector2.INF:
					if at.distance_to(detour) < 16.0 or slow > 140: detour = Vector2.INF; slow = 0
					else: gap = detour-at
			if (Vector2(w[0],w[1])-at).length() < float(w[2] if w.size() > 2 else 26): break
			var want := gap.limit_length(1.0)*minf(gap.length()*1.3,float(step.get("speed",95)))
			if LANDERS.has(_model): _land(b,v,want); continue
			var lean := clampf((want.x-v.x)*0.012,-0.55,0.55)
			var turn := lean-wrapf(float(b.get("rotation",0.0)),-PI,PI)
			key("D",turn > 0.05); key("A",turn < -0.05)
			key("W",v.y > want.y-4.0 and absf(wrapf(float(b.get("rotation",0.0)),-PI,PI)) < 1.1)
			var tick: int = int(host.latest_snapshot.tick_index)-from
			if tick > 300 and tick%200 == 0: print("MAP stuck? ",at.round()," v ",v.round()," rot %.2f" % float(b.get("rotation",0.0))," held ",held," pilot ",wb.pilot_id()," ",str(wb.actor_observation(1).get("pixelflyers",{})).left(500))
			if wb.route.progress != _seen: _seen = wb.route.progress; print("MAP step ",_seen," tick ",int(host.latest_snapshot.tick_index)-start," at ",at.round())
		if step.get("strict",false) and (pose().position as Vector2).distance_to(Vector2(w[0],w[1])) > 110.0:
			print("MAP STOP flight missed ",w," at ",(pose().position as Vector2).round())
			break
		print("MAP way ",w," at ",(pose().position as Vector2).round()," tick ",int(host.latest_snapshot.tick_index)-start)
	for k: String in held.keys(): key(k,false)
# The clean reset: Restore start must bring back every cell and look, every machine to its place and every device closed.
func picture_hash() -> Array:
	var cells: Image = host.world_shader.get_shader_parameter("current_world_texture").get_image()
	cells.convert(Image.FORMAT_R8)
	return [cells.get_data(),wb.applied.actors.map(func(a: Dictionary) -> Vector2: return wb.body_state(int(a.id)).get("position",Vector2.INF).round())]
var _opening: Array = []
func restored(_job: Dictionary) -> void:
	await pause(true)
	var played := picture_hash()
	var changed := 0
	for i: int in played[0].size(): changed += int(played[0][i] != _opening[0][i])
	wb.restore_start()
	for i: int in 60: await process_frame
	while not ready_now(): await process_frame
	for i: int in 30: await process_frame
	var again := picture_hash()
	var left := 0
	for i: int in again[0].size(): left += int(again[0][i] != _opening[0][i])
	var plant: Dictionary = host.latest_snapshot.lab_context.get("workbench_equipment",{})
	print("MAP RESET cells changed by play ",changed,", still different after Restore start ",left,"; machines home ",again[1] == _opening[1]," ",again[1],"; devices closed ",not plant.get("configured",false) or (not plant.drain.open and not plant.nozzle.on and not plant.valves.any(func(v: Dictionary) -> bool: return v.open) and plant.links.all(func(l: Dictionary) -> bool: return not l.done)),"; course ",wb.route.progress)
	await shot("restored")
var _seen := -1
var _clock := 0
# Godot lets go of every key when any window takes the focus. A person would still be holding it.
func _hold() -> void:
	for name: String in held:
		var code := OS.find_keycode_from_string(name)
		if held[name] and not Input.is_key_pressed(code): held[name] = false; key(name,true)
var _driving := false
func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	if _clock > 0 and now-_clock > 200000: print("MAP hitch %.0f ms at tick %d" % [(now-_clock)/1000.0,int(host.latest_snapshot.tick_index) if host != null and host.latest_snapshot != null else -1])
	_clock = now
	_hold()
	if host != null and wb != null and _driving:
		var b: Dictionary = wb.body_state(actor)
		if not b.is_empty(): host.pointed = b.position+Vector2(-20.0 if held.get("A",false) else 20.0,-6.0)
	return false
func drive(job: Dictionary) -> void:
	actor = int(job.get("actor",1))
	wb.route.restart() if wb.route.has_method("restart") else null
	wb.set_camera(1)
	_driving = true
	await pause(false)
	var frames := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	var start: int = host.latest_snapshot.tick_index
	var seen := -1
	var said := -999
	for step: Dictionary in job.drive:
		for k: String in held.keys(): key(k,false)
		if step.has("pilot"): wb.pilot_instance(int(step.pilot)); actor = int(step.pilot)
		if step.has("actor"): actor = int(step.actor)      # the Course has handed over; follow the machine that is now driven
		for i: int in 14: await process_frame   # the pilot lease wants to see neutral after a pause
		for k: String in step.get("keys",[]): key(k,true)
		var hopped := {}
		var anchor: Vector2 = pose().position
		var since: int = host.latest_snapshot.tick_index
		var freed := -1
		var from: int = host.latest_snapshot.tick_index
		while int(host.latest_snapshot.tick_index)-from < int(step.get("max",600)) and not host.simulation_worker.has_failed():
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append((now-last)/1000.0); last = now
			if host.paused and not step.get("paused",false): await pause(false)
			var tick: int = int(host.latest_snapshot.tick_index)-start
			if wb.route.progress != seen:
				seen = wb.route.progress
				print("MAP step ",seen," tick ",tick," at ",pose().position.round())
			if tick-said >= int(job.get("say",150)):
				said = tick
				var plant: Dictionary = host.latest_snapshot.lab_context.get("workbench_equipment",{})
				if plant.get("configured",false): print("MAP plant pipe ",int(plant.pipe.stock)/maxi(int(plant.water_unit),1)," drain ",plant.drain.open," nozzle ",plant.nozzle.on," valves ",plant.valves.map(func(v: Dictionary) -> bool: return v.open)," links ",plant.get("links",[]).map(func(l: Dictionary) -> int: return l.held))
				print("MAP t ",tick," pos ",pose().position.round()," rot %.2f" % float(pose().get("rotation",0.0))," keys ",step.get("keys",[]))
			# "hop":[x,...] taps Space once as each x is passed, "twice" adds the second jump near the top
			for h: Variant in step.get("hop",[]):
				if h in hopped: continue
				var x: float = pose().position.x
				if (x >= float(h)) == ("D" in step.keys or "W" in step.keys) and absf(x-float(h)) < 40.0:
					hopped[h] = tick
					key("Space",true)
			for h: Variant in hopped:
				if tick-int(hopped[h]) == int(step.get("hold",16)): key("Space",false)
				if step.get("twice",false) and tick-int(hopped[h]) == 26: key("Space",true)
				if step.get("twice",false) and tick-int(hopped[h]) == 40: key("Space",false)
			# "cruise":{"y":330,"lift":["W"]} holds a height by hand: lift below it, let go above it
			if step.has("cruise"): for k: String in step.cruise.lift: key(k,pose().position.y > float(step.cruise.y) and pose().get("linear_velocity",pose().get("velocity",Vector2.ZERO)).y > -70.0)
			# "tap":{key:[period,hold]} presses a key in a steady rhythm
			for k: String in step.get("tap",{}): key(k,(int(host.latest_snapshot.tick_index)-from)%int(step.tap[k][0]) < int(step.tap[k][1]))
			# "unstick": a player who has gone nowhere for a second taps jump; every such tap is reported
			if step.get("unstick",false):
				var here: Vector2 = pose().position
				var clock: int = host.latest_snapshot.tick_index
				if here.distance_to(anchor) > 14.0: anchor = here; since = clock
				elif clock-since > 60 and freed < 0: freed = clock; key("Space",true); print("MAP hop free at ",here.round()," tick ",tick)
				if freed >= 0 and clock-freed > 14: key("Space",false)
				if freed >= 0 and clock-freed > 40: freed = -1; since = clock
			if step.has("until") and holds(step.until): break
		if step.get("must",false) and not holds(step.until):
			print("MAP input rearm ",host._actor_input_rearm," pilot ",wb.pilot_id()," move ",wb.actor_observation(actor).get("action",{}).get("move")," D ",Input.is_key_pressed(KEY_D)," A ",Input.is_key_pressed(KEY_A)," energy ",wb.actor_observation(actor).get("energy")," sleeping ",host.physical_actor_session._rigs[host.physical_actor_session.slot_for_instance(actor)].bodies()[0].sleeping," modal ",wb.modal_input_blocked())
			print("MAP STOP waiting for ",step.until," at ",pose().position.round()," tick ",int(host.latest_snapshot.tick_index)-start)
			await pause(true)
			await shot("stop")
			break
		if step.has("fly"):
			await fly(step,start)
			last = Time.get_ticks_usec()
		if step.has("shot"):
			await pause(true)
			await shot(step.shot,step.get("view",[]))
			if step.has("view"): wb.set_camera(1)
			await pause(false)
			last = Time.get_ticks_usec()
	for k: String in held.keys(): key(k,false)
	await pause(true)
	frames.sort()
	var n := frames.size()
	print("MAP frames ",n," median %.2f p95 %.2f p99 %.2f worst %.2f ms" % [frames[n/2],frames[n*95/100],frames[n*99/100],frames[n-1]]," ticks ",int(host.latest_snapshot.tick_index)-start)
	print("MAP result progress ",wb.route.progress," of ",wb.applied.get("route_events",[]).size()," receipts ",wb.route.receipts.size()," at ",pose().position.round())
