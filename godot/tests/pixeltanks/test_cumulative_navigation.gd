extends SceneTree
var failures: Array[String]=[]
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	set_meta("cybersand_feature","pixeltanks")
	if change_scene_to_file("res://pixeltanks.tscn")!=OK: quit(1);return
	await process_frame
	await process_frame
	var workshop: Node=current_scene
	var runtime: Node=workshop.runtime
	for i: int in range(12): runtime.step({"drive":0.4},true)
	var reference: WeakRef=weakref(runtime.world)
	var before: int=runtime.tick
	var event:=InputEventKey.new()
	event.keycode=KEY_F2
	event.physical_keycode=KEY_F2
	event.pressed=true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	await process_frame
	await physics_frame
	await process_frame
	if current_scene.scene_file_path!="res://feature_launcher.tscn": failures.append("F2 did not return to ordinary launcher")
	if reference.get_ref()!=null: failures.append("native World retained after F2")
	print("TANK_F2_RETIRE "+JSON.stringify({"before_tick":before,"failures":failures,"scene":current_scene.scene_file_path,
		"active_objects":PhysicsServer2D.get_process_info(PhysicsServer2D.INFO_ACTIVE_OBJECTS)}))
	quit(0 if failures.is_empty() else 1)
