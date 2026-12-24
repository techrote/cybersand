extends SceneTree
# Walks the player's own route from a lit Workbench map to the graded Grey Area 51 scene and back, with real keys and clicks, for scenes.py.
# BENCH = {"map":id,"lit":{relief settings}}
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Control
var out := ""
var info := {"steps":[]}
func _initialize() -> void: run.call_deferred()
func fail(why: String) -> void:
	info.failed = why
	print("BENCH ",JSON.stringify(info))
	quit(1)
func until(what: String, test: Callable, limit := 60000) -> bool:
	var end := Time.get_ticks_msec()+limit
	while Time.get_ticks_msec() < end:
		if test.call(): info.steps.append(what); return true
		await process_frame
	fail("timed out: "+what)
	return false
func key(code: Key, ctrl := false) -> void:
	for on: bool in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code; e.physical_keycode = code; e.pressed = on; e.ctrl_pressed = ctrl
		Input.parse_input_event(e)
		await process_frame
		await process_frame
func click(button: Control, window: Window) -> void:
	# Main window coordinates; an embedded dialog adds its own position.
	var at: Vector2 = button.get_global_transform_with_canvas()*(button.size*0.5)
	if window != root: at += Vector2(window.position)
	at = root.get_final_transform()*at
	for on: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; e.pressed = on
		Input.parse_input_event(e)
		await process_frame
		await process_frame
func shot(name: String) -> void:
	for i: int in 16: await process_frame
	await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var t: Transform2D = host._world_view_screen_transform()
	root.get_texture().get_image().get_region(Rect2i(Rect2(t*c.position,c.size*t.get_scale()))).save_png(out.path_join(name+".png"))
func state(name: String) -> void:
	var p: RefCounted = host.blacksite_nine_presentation
	info[name] = {"fault":host.world_layer_fault(),"grey":p.grey_active(),"grade":p.grade_overlay.visible,"relief":is_instance_valid(host.material_relief) and host.material_relief.visible,
		"order":host.world_view.get_children().filter(func(n: Node) -> bool: return n is CanvasItem and n.visible).map(func(n: Node) -> String: return str(n.name))}
func open_map(id: String) -> bool:
	if not await until("Workbench open",func() -> bool: return is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null and current_scene.latest_snapshot != null and not current_scene.shared_workbench.applied.is_empty() and not current_scene.shared_workbench.busy(true)): return false
	host = current_scene
	var wb: Control = host.shared_workbench
	if not host.paused: wb.toggle_pause()
	await until("paused",func() -> bool: return host.paused and not wb.busy(true))
	if not Maps._install(wb,id,""): fail(str(wb.message)); return false
	return await until(id+" open",func() -> bool: return wb._name.text == id and not wb.busy(true))
func menu_button(text: String) -> Button:
	for node: Node in current_scene.find_children("*","Button",true,false):
		if (node as Button).text.begins_with(text): return node
	return null
func pick(text: String) -> bool:
	if not await until("launcher",func() -> bool: return is_instance_valid(current_scene) and current_scene.scene_file_path == "res://feature_launcher.tscn" and menu_button(text) != null): return false
	var button := menu_button(text)
	for i: int in 6: await process_frame
	(button.get_parent().get_parent() as ScrollContainer).ensure_control_visible(button)
	for i: int in 6: await process_frame
	await click(button,root)
	return true
func overlay_of(name: String) -> Control: return host.physical_actor_overlay if name == "hull" else host.actor_prototype_overlay
func plates(name: String, lit: Dictionary = {}) -> void:
	for state_: String in ["","lit-"]:
		host.set_material_relief(lit if state_ == "lit-" else {})
		for i: int in 4: await process_frame
		await _plates(state_+name)
func _plates(tag: String) -> void:
	var name := tag.trim_prefix("lit-")
	# The actor overlay over plain black and white: each pixel's own colour and coverage.
	var actors: Control = overlay_of(name)
	var plate := ColorRect.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.world_view.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for tone: String in ["black","white"]:
		plate.color = Color.BLACK if tone == "black" else Color.WHITE
		host.world_view.move_child(plate,actors.get_index()-int(plate.get_index() < actors.get_index()))
		await shot(tag+"-plate-"+tone)
		actors.modulate.a = 0.0
		await shot(tag+"-plate-"+tone+"-bare")
		actors.modulate.a = 1.0
	plate.queue_free()
	await process_frame
func arms(name: String, lit: Dictionary) -> bool:
	var p: RefCounted = host.blacksite_nine_presentation
	var actors: Control = overlay_of(name)
	for arm: Array in [["both",lit,true],["grade",{},true],["relief",lit,false],["plain",{},false],["both-again",lit,true]]:
		var why: String = host.set_material_relief(arm[1])
		if not why.is_empty(): fail(why); return false
		p.atmosphere_button.button_pressed = arm[2]
		for i: int in 4: await process_frame
		state(name+"-"+arm[0])
		await shot(name+"-"+arm[0])
		actors.modulate.a = 0.0
		await shot(name+"-"+arm[0]+"-bare")
		actors.modulate.a = 1.0
	return true
func run() -> void:
	var job: Dictionary = JSON.parse_string(OS.get_environment("BENCH"))
	out = OS.get_environment("OUT")
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	change_scene_to_file("res://main.tscn")
	if not await open_map(str(job.map)): return
	var why: String = host.set_material_relief(job.lit)
	info.driver = RenderingServer.get_current_rendering_driver_name()
	if not why.is_empty(): fail(why); return
	state("map")
	await shot("map")
	# The scene launchers must not replace an authored Workbench World from inside it.
	info.refused_inside = not host.blacksite_nine_presentation.launch_grey() and host.pending_microscenario_apply.is_empty()
	await key(KEY_F2)
	var dialog: ConfirmationDialog = host.shared_workbench.workspace_layout.exit_dialog
	if not await until("exit question",func() -> bool: return dialog.visible): return
	for i: int in 6: await process_frame
	await click(dialog.get_ok_button(),dialog)
	if not await pick("Grey Area 51"): return
	if not await until("Grey Area 51 graded",func() -> bool: return is_instance_valid(current_scene) and current_scene.scene_file_path == "res://main.tscn" and current_scene.get("blacksite_nine_presentation") != null and current_scene.blacksite_nine_presentation.grey_active() and current_scene.blacksite_nine_presentation.grade_overlay.visible): return
	host = current_scene
	var p: RefCounted = host.blacksite_nine_presentation
	if not host.paused: await key(KEY_P)
	if not await until("Grey Area 51 paused",func() -> bool: return host.paused): return
	p.frame_view(1)
	Engine.time_scale = 0.0
	if not await arms("player",job.lit): return
	# The sampled player is part of the palette picture; a selected machine is an actor overlay.
	info.player = [host.character_position.x,host.character_position.y,host.camera_origin.x,host.camera_origin.y,host.current_view_size.x,host.current_view_size.y]
	Engine.time_scale = 1.0
	# A sampled machine keeps the grade. A physics machine retires it by design; lighting stays available to both.
	for model: String in ["machine","hull"]:
		Engine.time_scale = 1.0
		host.set_material_relief({})
		var physical := model == "hull"
		if not host.apply_actor_prototype_configuration(StringName(("rapier/" if physical else "")+str(job.rig)),&"human",false): fail("refused "+model); return
		var drawn := func() -> bool: return (host.physical_actor_session != null and not host.physical_actor_overlay._parts.is_empty()) if physical else (host.latest_snapshot != null and not host.latest_snapshot.actor_prototypes.is_empty())
		if not await until(model+" in Grey Area 51",func() -> bool: return p.grey_active() and host._actor_reset_receipt == 0 and p.grade_overlay.visible != physical and drawn.call()): return
		if not host.paused: await key(KEY_P)
		for i: int in 20: await process_frame
		host.camera_follow_enabled = false
		host.current_view_size = Vector2i(160,96)
		host.camera_origin = (Vector2(host.physical_actor_overlay._parts[0].transform.origin) if physical else Vector2(host.microscenario_definition.player_start[0],host.microscenario_definition.player_start[1])).round()-Vector2(80,56)
		host.camera_origin = host.camera_origin.max(Vector2(32,32))
		for i: int in 6: await process_frame
		Engine.time_scale = 0.0
		host.set_material_relief(job.lit)
		p.atmosphere_button.button_pressed = true
		await plates(model,job.lit)
		if not await arms(model,job.lit): return
	Engine.time_scale = 1.0
	await key(KEY_F2)
	if not await pick("Development workbench"): return
	if not await open_map(str(job.map)): return
	host.set_material_relief(job.lit)
	for i: int in 4: await process_frame
	state("return")
	await shot("return")
	print("BENCH ",JSON.stringify(info))
	quit(0)
