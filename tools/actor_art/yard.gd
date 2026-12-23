extends SceneTree
# Photographs and exercises machines in the ordinary Workbench with real key presses. Never moves a body itself.
# JOB = {"map":id,"ride":model,"lit":{..}|absent,"steps":[step...]}. Steps:
#  {"ticks":n}                                   let the world run
#  {"keys":["W"],"ticks":n,"name":s,"every":k}   hold keys; with a name, keep a picture every k ticks that follows the actor
#  {"tap":{"Space":[period,hold]},...}           rhythm on top of held keys
#  {"shot":name,"view":[x,y,w,h]} or {"shot":name,"around":id,"size":[w,h]}   paused still
#  {"reset":1}                                   the Workbench's own Reset selected
#  {"set":{"property":value}}                    host presentation property, used for matched on/off pictures
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
	# Stands in for the pilot's mouse, so a run never takes over the real cursor. Keys are real key presses.
	var pointed := Vector2.INF
	func world_position_from_local_point(point: Vector2, strict: bool = false) -> Vector2: return pointed if pointed.is_finite() else super.world_position_from_local_point(point,strict)
	func world_cell_from_pointer_position(point: Vector2, strict: bool = false) -> Vector2i: return Vector2i(pointed) if pointed.is_finite() else super.world_cell_from_pointer_position(point,strict)
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
var out := ""
var held := {}
var actor := 1
var trace: Array = []
var gaps := PackedFloat32Array()
var _last := 0
var _measure := false
func _initialize() -> void: run.call_deferred()
func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	if _measure and _last > 0: gaps.append((now-_last)/1000.0)
	_last = now
	for name: String in held: if held[name] and not Input.is_key_pressed(OS.find_keycode_from_string(name)): held[name] = false; key(name,true)      # a focus change lets go of every key
	return false
func key(name: String, on: bool) -> void:
	if held.get(name,false) == on: return
	held[name] = on
	var e := InputEventKey.new()
	e.keycode = OS.find_keycode_from_string(name); e.physical_keycode = e.keycode; e.pressed = on
	Input.parse_input_event(e)
func tick() -> int: return int(host.latest_snapshot.tick_index) if host.latest_snapshot != null else -1
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func pause(on: bool) -> void:
	while host.paused != on:
		wb.toggle_pause()
		await process_frame
func body(id: int) -> Dictionary: return wb.body_state(id)
func look(origin: Vector2, size: Vector2i) -> void:
	wb.set_camera(0)
	wb._set_view(origin,size)
func grab(name: String) -> void:
	await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var s: Transform2D = host._world_view_screen_transform()
	root.get_texture().get_image().get_region(Rect2i(Rect2(s*c.position,c.size*s.get_scale()))).save_png(out.path_join(name+".png"))
func aim(step: Dictionary) -> void:
	if step.has("view"): look(Vector2(step.view[0],step.view[1]),Vector2i(int(step.view[2]),int(step.view[3])))
	elif step.has("size"):
		var at: Vector2 = body(int(step.get("around",actor))).get("position",Vector2.ZERO)
		var size := Vector2(step.size[0],step.size[1])
		look((at-size*Vector2(0.5,float(step.get("rise",0.6)))).round(),Vector2i(size))
func run() -> void:
	var job: Dictionary = JSON.parse_string(OS.get_environment("JOB"))
	out = OS.get_environment("OUT")
	root.size = Vector2i(int(job.get("w",1600)),int(job.get("h",900)))
	root.unfocusable = true; root.mouse_passthrough = true; root.gui_disable_input = true      # a person using this PC must not steer the run
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	await pause(true)
	var t := Time.get_ticks_msec()
	if not Maps._install(wb,str(job.map),"",str(job.get("ride",""))): print("YARD FAIL refused: ",wb.message); quit(1); return
	while wb._name.text != str(job.map):
		await process_frame
		if Time.get_ticks_msec()-t > 60000: print("YARD FAIL timeout: ",wb.message); quit(1); return
	while not ready_now(): await process_frame
	wb.workspace_layout.set_collapsed(true)
	if job.has("lit"): print("YARD lighting '",host.set_material_relief(job.lit),"' on ",RenderingServer.get_current_rendering_driver_name())
	print("YARD open actors ",wb.applied.actors.size()," pilot ",wb.pilot_id()," at ",body(1).get("position",Vector2.INF))
	for step: Dictionary in job.steps: await act(step)
	for k: String in held.keys(): key(k,false)
	await pause(true)
	gaps.sort()
	var n := gaps.size()
	if n > 20: print("YARD frames %d median %.2f p95 %.2f p99 %.2f worst %.2f ms" % [n,gaps[n/2],gaps[n*95/100],gaps[n*99/100],gaps[n-1]])
	print("YARD trace ",JSON.stringify(trace))
	print("YARD DONE healthy ",not host.simulation_worker.has_failed()," ",wb.message)
	quit(0)
func plain(p: Dictionary) -> Dictionary:
	var q := {}
	for k: String in p: q[k] = [p[k].origin.x,p[k].origin.y,p[k].get_rotation()] if p[k] is Transform2D else [p[k].x,p[k].y] if p[k] is Vector2 else Array(p[k]).map(func(v: Variant) -> Variant: return [v.x,v.y] if v is Vector2 else v) if p[k] is PackedVector2Array or p[k] is Array else p[k]
	return q
func note(tag: String, start: int) -> void:
	var b := body(actor)
	if b.is_empty(): return
	var v: Vector2 = b.get("linear_velocity",b.get("velocity",Vector2.ZERO))
	var slot: int = host.physical_actor_session.slot_for_instance(actor)
	var rig: Node = host.physical_actor_session._rigs[slot] if slot >= 0 else null
	var cue: Dictionary = rig.presentation_cue() if rig != null and rig.has_method("presentation_cue") else {}
	trace.append([tag,tick()-start,snappedf(b.position.x,0.1),snappedf(b.position.y,0.1),snappedf(float(b.get("rotation",0.0)),0.01),snappedf(v.x,0.1),snappedf(v.y,0.1),
		snappedf(float(cue.get("charge",0.0)),0.01),snappedf(absf(float(cue.get("thrust",0.0))),0.01),int(cue.get("rope") is Vector2),int(bool(b.get("gripped",wb.actor_observation(actor).get("gripped",false))))])
# Where the pilot's mouse points: World cells from the machine.
func point(offset: Array) -> void:
	host.pointed = body(actor).position+Vector2(offset[0],offset[1])
func act(step: Dictionary) -> void:
	if step.has("actor"): actor = int(step.actor)
	if step.has("set"):
		for k: String in step.set: host.set(k,step.set[k])
	if step.has("call"): print("YARD call ",step.call," ",wb.callv(step.call,step.get("args",[])))
	if step.has("parts"): print("YARD parts ",JSON.stringify(host.physical_actor_session.render_parts().map(plain)))
	if step.has("reset"):
		await pause(true)
		wb.reset_selected() if wb.has_method("reset_selected") else print("YARD no reset_selected")
		while not ready_now(): await process_frame
		note("reset",tick())
	if step.has("shot"):
		await pause(true)
		aim(step)
		for i: int in int(step.get("wait",14)): await process_frame
		await grab(str(step.shot))
		return
	if not step.has("ticks"): return
	aim(step)
	if step.get("follow",false): wb.set_camera(1)
	await pause(false)
	for i: int in 14: await process_frame    # a pilot lease wants to see neutral first
	if step.has("point"): point(step.point)
	else: host.pointed = Vector2.INF
	for k: String in step.get("keys",[]): key(k,true)
	var start := tick()
	var seen := -1
	var shot := 0
	_measure = step.get("measure",false)
	note(str(step.get("name","go")),start)
	while tick()-start < int(step.ticks) and not host.simulation_worker.has_failed():
		await process_frame
		if host.paused:
			print("YARD paused itself: ",wb.message)
			await pause(false)
		var now := tick()-start
		if now == seen: continue
		seen = now
		for k: String in step.get("tap",{}): key(k,now%int(step.tap[k][0]) < int(step.tap[k][1]))
		if step.has("point") and now%4 == 0: point(step.point)
		if now%5 == 0: note(str(step.get("name","go")),start)
		if step.has("every") and now >= shot*int(step.every):
			_measure = false
			if step.has("size") and not step.has("view"): aim(step); await process_frame
			await grab("%s_%02d" % [step.name,shot])
			shot += 1
			_measure = step.get("measure",false)
	_measure = false
	for k: String in held.keys(): key(k,false)
