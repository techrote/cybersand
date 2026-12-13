extends "res://tests/test_workbench_actor_configuration_native.gd"

func run() -> void:
	preload("res://tests/support/web_owner_controls.gd").configure(self)
	await super.run()

func compact_state() -> Dictionary:
	var state: Dictionary = host.physical_actor_session.workbench_actor_state(1)
	var display: Dictionary = host.latest_snapshot.lab_context.get("workbench_display",{})
	return {"position":[state.position.x,state.position.y],"rotation":state.rotation,
		"velocity":[state.linear_velocity.x,state.linear_velocity.y],
		"physical_tick":host.physical_actor_session.tick,"native_tick":host.latest_snapshot.tick_index,
		"accepted":host.physical_actor_session.accepted_commands,
		"completed_sample":host.latest_snapshot.lab_context.get("workbench_completed_sample",-1),
		"display_sample":display.get("sample_tick",-1),
		"presentation_step":host.workbench_presentation_frame.get("rapier_step",-1),
		"legacy_bodies":Array(host.latest_snapshot.current_rigid_body_states),
		"legacy_publication":host.latest_snapshot.consumed_rigid_body_publication}

func exercise() -> void:
	var strata = wb.ensure_strata()
	if not check(strata.load_demo("industrial-assembly"),"full actual Industrial assembly scene admitted"): return
	if not await until(func() -> bool: return not wb.busy() and strata.has_document() and host.physical_actor_session != null,
		"full1024x768 three decorative owners and shared Play installed"): return
	check(wb.applied.extent == [1024,768],"full authored extent retained")
	check(wb.select_instance(1) and wb.pilot_instance(1),"actual Midge selected and piloted")
	if not check(wb.toggle_pause(),"ordinary Play"): return
	keyboard_edge(KEY_D,false)
	keyboard_edge(KEY_W,false)
	if not await ticks(8,"neutral keyboard rearm"): return
	var session = host.physical_actor_session
	var identity: String = session.run_id
	var before := compact_state()
	keyboard_edge(KEY_W,true)
	check(host._workbench_key(KEY_W),"actual Godot W sampled as body-axis thrust")
	if not await ticks(48,"ordinary native and Rapier body-axis thrust"): return
	keyboard_edge(KEY_W,false)
	if not await ticks(3,"keyboard release and consumed modern publication"): return
	check(wb.toggle_pause(),"ordinary Pause after actual thrust")
	for frame: int in 3: await process_frame
	var after := compact_state()
	check(session == host.physical_actor_session and session.run_id == identity,"same physical owner throughout")
	check(float(after.position[1]) < float(before.position[1])-0.25,"actual Midge moves upward under W thrust")
	check(int(after.native_tick)>int(before.native_tick)+32 and int(after.physical_tick)>int(before.physical_tick)+32,
		"native material and physical owner both progress")
	check(int(after.completed_sample)>int(before.completed_sample),"modern consumed sample progresses")
	check(before.legacy_bodies == after.legacy_bodies and before.legacy_publication == after.legacy_publication,
		"legacy body field is not the modern Workbench observation")
	report={"scope":"Native forced synchronous owner control; not browser acceptance", "scene":"industrial-assembly",
		"input":"real sampled keyboard W, existing body-axis thrust", "before":before,"after":after}
