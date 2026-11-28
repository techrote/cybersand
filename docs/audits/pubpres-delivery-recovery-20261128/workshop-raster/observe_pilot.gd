extends SceneTree
var app: Control
var ui: Control
var output: FileAccess
var phase := "boot"
var last_usec := -1
var row_count := 0
var pilot_visible_before := false
var snap_stage := 0
var last_visible_position := Vector2.ZERO

func read_pilot(frame: Dictionary, shown: bool) -> void:
	if phase != "running" or int(frame.get("rapier_step",-1)) < 140: return
	var physical_position: Vector2 = app.physical_actor_session.bridge.body_transform(0).origin
	var image := root.get_texture().get_image()
	var drawing: Vector2 = root.get_stretch_transform() * (root.get_screen_transform().affine_inverse() * (frame.camera_mapping*physical_position))
	var center := Vector2i(drawing.round())
	var roi := Rect2i(center-Vector2i(8,8),Vector2i(17,17))
	if image == null or image.is_empty() or not Rect2i(Vector2i.ZERO,image.get_size()).encloses(roi):
		print("INVALID_FRAMEBUFFER ", Engine.get_frames_drawn())
		return
	if snap_stage < 3 and int(frame.rapier_step) >= [140,260,430][snap_stage]:
		var crop := image.get_region(Rect2i(center-Vector2i(35,35),Vector2i(71,71)))
		var prefix := OS.get_environment("STROBE_ROWS").get_basename()
		crop.save_png(prefix+"-crop-"+str(snap_stage)+".png")
		if snap_stage == 1: image.save_png(prefix+"-whole.png")
		print("CAPTURE ",snap_stage," format ",image.get_format()," color ",image.get_pixelv(center)," xy ",center)
		snap_stage+=1
	var crop_bytes := image.get_region(roi).save_png_to_buffer()
	print("PILOT_RASTER ",JSON.stringify({"draw":Engine.get_frames_drawn(),"step":frame.rapier_step,"submitted":shown,"crop_png":Marshalls.raw_to_base64(crop_bytes),"x":center.x,"y":center.y}))
func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/pubpres_task_completion_barrier",false)
	set_meta("cybersand_feature","shared_workbench")
	run.call_deferred()

func sample() -> void:
	if not is_instance_valid(app) or phase == "boot": return
	var f: Dictionary = app.workbench_presentation_frame
	var timing := int(f.get("draw_usec",-1))
	if timing <= last_usec: return
	last_usec = timing
	var groups: Array = []
	var members: Array = []
	var reasons: Dictionary = f.get("reasons",{})
	var poses: Dictionary = f.get("poses",{})
	for p: Dictionary in f.get("parts",[]):
		var body := int(p.get("physical_body_index",p.get("water_body_index",-1)))
		var actor_slot := int(p.actor_id)
		if not groups.has(actor_slot): groups.append(actor_slot)
		if not members.has(body): members.append(body)
	read_pilot(f,members.has(0))
	var row := {"phase":phase,"drawn":Engine.get_frames_drawn(),"clock":timing,"step":f.get("rapier_step",-1),"mask_step":f.get("mask_sample_tick",-1),"valid":f.get("valid",false),"reason":f.get("reason",""),"policy":f.get("policy",""),"groups":groups,"members":members,"poses":poses.keys(),"sources":f.get("sources",{}),"reasons":reasons,"summary":app.workbench_presentation_last}
	output.store_line(JSON.stringify(row))
	row_count+=1
	if row_count%24==0: output.flush()

func wait_ready(count:int) -> bool:
	var until := Time.get_ticks_msec()+45000
	while Time.get_ticks_msec()<until:
		await process_frame
		ui = app.shared_workbench
		if ui != null and not ui.applied.is_empty() and not ui.busy() and ui.applied.get("actors",[]).size()==count and app.pending_microscenario_apply.is_empty() and app._pending_physical_candidate==null:
			if count==0 or app._physical_terrain_ready: return true
	return false

func watch(name_:String, millis:int) -> void:
	phase=name_
	var until:=Time.get_ticks_msec()+millis
	while Time.get_ticks_msec()<until:
		await process_frame
		if DisplayServer.get_name()=="headless": sample()
	output.flush()

func run() -> void:
	print("PROFILE ",OS.get_user_data_dir()," ADAPTER ", RenderingServer.get_video_adapter_name()," DISPLAY ",DisplayServer.get_name())
	if not OS.get_user_data_dir().contains("pubpres-workshop-isolated-"): quit(9);return
	output=FileAccess.open(OS.get_environment("STROBE_ROWS"),FileAccess.WRITE)
	if output==null: quit(8);return
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	if not await wait_ready(0): print("BOOT FAIL"); quit(2);return
	if not ui.load_mixed_actor_workshop(): print("LOAD FAIL ",ui.message); quit(3);return
	if not await wait_ready(6): print("INSTALL FAIL ",ui.message); quit(4);return
	if DisplayServer.get_name()!="headless": RenderingServer.frame_post_draw.connect(sample)
	print("WORKSHOP ",JSON.stringify(ui.applied)," physical_members ",app.rapier_bridge._members.size())
	await watch("paused",1300)
	if not app.paused or not ui.toggle_pause(): quit(5);return
	await watch("running",14000)
	if app.paused or not ui.toggle_pause(): quit(6);return
	await watch("repaused",1300)
	print("DONE ",row_count)
	phase="boot"
	output.close()
	app.queue_free()
	await process_frame
	await process_frame
	quit()
