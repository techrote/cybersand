extends "res://tests/test_cumulative_mechanical_workbench.gd"

# Match tools/web/play_workbench.mjs matterworks using authored coordinates on
# the submitted view. Launch with -- --map=matterworks --desk.
func run() -> void:
	root.size = Vector2i(2400,1440)
	set_meta("cybersand_feature","shared_workbench")
	var scene := load("res://main.tscn").instantiate() as Control
	root.add_child(scene)
	current_scene = scene
	host = scene
	if await until(func() -> bool: return host.shared_workbench != null,"Open Workbench"):
		bench = host.shared_workbench
		if await until(func() -> bool: return bench.breakable.awake and not bench.busy(),"Breakable live"):
			controller = host.workbench_mechanics
			await exercise()
	finish()


func bodies() -> Array:
	return controller.material._frame.get("shards",[]).filter(func(row: Dictionary) -> bool: return row.has_body)


func turns(count: int) -> bool:
	var target: int = host.latest_snapshot.tick_index+count
	return await until(func() -> bool: return host.latest_snapshot.tick_index >= target,"Advance to %d"%target,12000)


func click(at: Vector2i) -> bool:
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position+(Vector2(at)+Vector2(0.5,0.5)-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
	var hit: Vector2i = host.world_cell_from_pointer_position(local,true)
	if not check(hit==at,"Target %s reaches Play, hit %s, origin %s, view %s"%[at,hit,host.camera_origin,host.current_view_size]): return false
	var before: int = bench.breakable.blasts
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = local
		bench._world_input(event)
	print("MATTERWORKS blast ",hit," ",bench.message)
	return check(bench.breakable.blasts==before+1,"Blast accepted")


func exercise() -> void:
	check(bench._name.text=="matterworks" and bench.breakable.radius==14 and bench.breakable.tool==0,"Unchanged start")
	if not check(bench.camera_navigation.fit_world(),"Fit the factory"): return
	for i: int in 4: await process_frame
	if not check(host.paused and bench.toggle_pause(),"Play"): return
	if not await turns(18): return
	check(controller.gave==0 and bodies().is_empty(),"Undisturbed supports hold")
	if not click(Vector2i(216,219)) or not await turns(28): return
	check(controller.gave==0 and bodies().is_empty(),"Released grain is not a rigid body")
	if not click(Vector2i(1397,244)): return
	if not await until(func() -> bool: return not bodies().is_empty(),"Flue released a body",8000): return
	var id: int = bodies()[0].id
	var initial: Dictionary = controller.material.body_summary(id)
	if not await until(func() -> bool: return controller.gave>0,"Load broke supports",8000): return
	if not await turns(12): return
	if not check(bench.toggle_pause(),"Pause"): return
	if not await until(func() -> bool: return host.latest_snapshot.paused,"Acknowledge pause"): return
	var final: Dictionary = controller.material.body_summary(id)
	if not check(not final.is_empty(),"Released body is still present"): return
	check(final.position_y>initial.position_y and final.native_tick>initial.native_tick,"Published pose fell")
	check(bench.paint_editor.completed_actions==0,"Blasts did not issue a paint gesture")
	check(controller.fault.is_empty() and controller.active(),"Mechanical interval remains healthy")
	print("MATTERWORKS body ",id," y ",initial.position_y," -> ",final.position_y,
		" loose ",bodies().size()," broken ",controller.gave," tick ",final.native_tick)
	for i: int in 8: await process_frame
	check(controller.material.body_summary(id)==final,"No pose changes after acknowledged pause")
