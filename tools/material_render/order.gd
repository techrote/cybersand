extends SceneTree
# Holds one machine still on one exemplar map and photographs it with lighting off, on and off again, for order.py.
# BENCH = {"map":id,"ride":model or "","spawn":[x,y] or absent,"view":[x,y,w,h] or absent,"run":ticks before the pause,"lit":{relief settings} or {}}
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
var out := ""
func _initialize() -> void: run.call_deferred()
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func pause(on: bool) -> void:
	while host.paused != on:
		wb.toggle_pause()
		await process_frame
func shot(name: String) -> void:
	for i: int in 14: await process_frame
	await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var t: Transform2D = host._world_view_screen_transform()
	root.get_texture().get_image().get_region(Rect2i(Rect2(t*c.position,c.size*t.get_scale()))).save_png(out.path_join(name+".png"))
func old_order(on: bool) -> void:
	# What shipped before: glow and relief after the actors. The control that must fail.
	if on:
		var at: int = host.physical_actor_overlay.get_index()
		host.world_view.move_child(host.glow_overlay,at)
		if is_instance_valid(host.material_relief): host.world_view.move_child(host.material_relief,at)
	else: host.order_world_layers()
# Everything about the machine except the counter that ticks when a window takes the focus and the keys are let go.
func held_state() -> String:
	var state: Dictionary = wb.body_state(1).duplicate()
	state.erase("control_generation")
	return str(state)
func run() -> void:
	var job: Dictionary = JSON.parse_string(OS.get_environment("BENCH"))
	out = OS.get_environment("OUT")
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	await pause(true)
	var row: Dictionary = Maps.read(str(job.map))
	if job.has("spawn"): row.actors[0].x = job.spawn[0]; row.actors[0].y = job.spawn[1]
	if not str(job.get("ride","")).is_empty(): Maps.with_ride(row,str(job.ride))
	if not wb.ensure_strata().load_document(Maps.make(row,PackedInt32Array(wb.applied.liquid_policy))): print("BENCH FAIL ",wb.message); quit(1); return
	wb._pending_pilot_id = 1
	Maps._present.call_deferred(wb,row,wb._pending_request_serial)
	while wb._name.text != str(job.map) or not ready_now(): await process_frame
	wb.workspace_layout.set_collapsed(true)
	if int(job.get("run",0)) > 0:
		var from: int = host.latest_snapshot.tick_index
		await pause(false)
		while int(host.latest_snapshot.tick_index)-from < int(job.run): await process_frame
		await pause(true)
		for i: int in 30: await process_frame
	var at: Vector2 = wb.body_state(1).position
	var view: Array = job.get("view",[at.x-87,at.y-50,175,99])
	wb.set_camera(0)
	wb._set_view(Vector2(view[0],view[1]),Vector2i(int(view[2]),int(view[3])))
	Engine.time_scale = 0.0                 # running water would differ between two pictures of one moment
	var actors: Control = host.physical_actor_overlay
	var lit: Dictionary = job.lit
	var info := {"driver":RenderingServer.get_current_rendering_driver_name(),"model":wb.body_state(1).model,"at":[at.x,at.y],"tick":host.latest_snapshot.tick_index,"faults":{}}
	var pose := held_state()
	# The overlay over plain black and plain white gives each pixel's own colour and coverage.
	# Desktop starts lit. Measure both the unlit plate and the off frames
	# with the relief pass removed, including any suggested map settings.
	host.set_material_relief({})
	await process_frame
	var plate := ColorRect.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.world_view.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.world_view.move_child(plate,actors.get_index())
	for tone: String in ["black","white"]:
		plate.color = Color.BLACK if tone == "black" else Color.WHITE
		await shot("plate-"+tone)
		actors.modulate.a = 0.0
		await shot("plate-"+tone+"-bare")
		actors.modulate.a = 1.0
	# The same with lighting on: a machine takes lamp colour, but from its own cell of light, never from the picture behind it.
	if not lit.is_empty():
		var refused: String = host.set_material_relief(lit)
		if not refused.is_empty(): print("BENCH FAIL ",refused); quit(1); return
		await process_frame
		host.world_view.move_child(plate,actors.get_index()-int(plate.get_index() < actors.get_index()))
		for tone: String in ["black","white"]:
			plate.color = Color.BLACK if tone == "black" else Color.WHITE
			await shot("lit-plate-"+tone)
			actors.modulate.a = 0.0
			await shot("lit-plate-"+tone+"-bare")
			actors.modulate.a = 1.0
		host.set_material_relief({})
	plate.queue_free()
	await process_frame
	for arm: String in ["off","on","again"]+(["off-old","on-old"]):
		if lit.is_empty() and arm.begins_with("on"): continue
		var why: String = host.set_material_relief(lit if arm.begins_with("on") else {})
		if not why.is_empty(): print("BENCH FAIL ",why); quit(1); return
		await process_frame
		old_order(arm.ends_with("old"))
		info.faults[arm] = host.world_layer_fault()
		await shot(arm)
		actors.modulate.a = 0.0
		await shot(arm+"-bare")
		actors.modulate.a = 1.0
	old_order(false)
	info.order = host.world_view.get_children().map(func(n: Node) -> String: return str(n.name))
	info.water = is_instance_valid(actors._water_layer) and actors._water_layer.visible and not actors._water_layer._parts.is_empty()
	info.held = pose == held_state() and info.tick == host.latest_snapshot.tick_index
	if not info.held:
		var now := held_state()
		var i := 0
		while i < mini(pose.length(),now.length()) and pose[i] == now[i]: i += 1
		print("BENCH moved: tick ",info.tick," to ",host.latest_snapshot.tick_index," paused ",host.paused,"; first change ",pose.substr(maxi(i-60,0),110)," | ",now.substr(maxi(i-60,0),110))
	print("BENCH ",JSON.stringify(info))
	quit(0)
