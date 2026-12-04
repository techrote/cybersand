extends "res://tests/test_workbench_salva_ui.gd"

# Cumulative numerical witnesses using the ordinary environment selector,
# native paint transaction queue, authored bodies and existing Play/Pause.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name() == "headless" or super._actor_window_has_focus()
var physical_records: Array[Dictionary] = []
var monitor_wheel := false
var maximum_omega := 0.0
var current_stage := "startup"
var last_progress := 0
var qualification_marker := "WORKBENCH_SALVA_PHYSICS"
var receipt_name := "workbench-salva-physics.json"

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec()-last_progress>10000:
		last_progress=Time.get_ticks_msec()
		var progress := {"stage":current_stage}
		if is_instance_valid(host):
			progress["native_tick"] = host.latest_snapshot.tick_index if host.latest_snapshot!=null else -1
			progress["paused"] = host.paused
			progress["frame_error"] = host._workbench_frame_error
			progress["owner_pending"] = not host.pending_microscenario_apply.is_empty()
			progress["fluid"] = host.workbench_salva.telemetry() if host.workbench_salva!=null else {}
		if is_instance_valid(bench):
			progress["message"]=bench.message
			progress["environment_pending"]=not bench.salva._pending_scene.is_empty()
		print("WORKBENCH_SALVA_PHYSICS_PROGRESS ",JSON.stringify(progress))
	if monitor_wheel and is_instance_valid(host) and host.physical_actor_session != null:
		var bodies: Array = host.physical_actor_session.bodies()
		if not bodies.is_empty():
			maximum_omega = maxf(maximum_omega,absf(float(PhysicsServer2D.body_get_state(
				bodies[0].get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))))
	return false

func environment(id: String) -> bool:
	current_stage="environment_"+id
	if not expect(bench.salva.load_environment(id),"ordinary environment selected: "+id): return false
	return await until(func() -> bool: return installed() and bench.salva._pending_scene.is_empty() \
		and bench.salva.last_environment.get("id","")==id and host.workbench_salva.telemetry().mutation_ready,
		"same native and particle environment committed: "+id)

func mechanical_run(intervals: int) -> Dictionary:
	if OS.has_environment("SALVA_TEST_SEGMENTS"):
		host.workbench_salva.mechanical_segments=int(OS.get_environment("SALVA_TEST_SEGMENTS"))
	current_stage="intervals_"+str(intervals)
	var before: Dictionary = host.workbench_salva.telemetry()
	var native_before: int = host.latest_snapshot.tick_index
	maximum_omega = 0.0
	monitor_wheel = true
	var completed: bool = await advance(intervals)
	monitor_wheel = false
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	await until(func() -> bool: return host.paused and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial \
		and (host.physical_actor_session==null or host.physical_actor_session._suspended),
		"authoritative native pause acknowledgement before inspecting or editing")
	var after: Dictionary = host.workbench_salva.telemetry()
	expect(completed,"real Workbench completes requested mechanical intervals")
	expect(after.fault=="" and host._workbench_frame_error.is_empty(),"native and mechanical owners stay healthy")
	expect(host.latest_snapshot.tick_index>native_before,"native semantic simulation continues")
	var count: int = int(after.steps)-int(before.steps)
	expect(absf(float(after.advanced_seconds)-float(before.advanced_seconds)-count/60.0)<0.000001,
		"reported simulated time matches completed shared intervals")
	return {"before":before,"after":after,"native_before":native_before,
		"native_after":host.latest_snapshot.tick_index,"peak_omega":maximum_omega}

func gate_edit(region: Rect2i) -> Dictionary:
	current_stage="native_gate_edit"
	bench.paint_editor.select_material(SetupData.WALL)
	# A queued native copy is also an authoritative paused-frontier receipt;
	# the immediate post-Pause presentation can precede final worker accounting.
	var retained_materials: PackedInt32Array = await inspect_native(region)
	expect(not retained_materials.is_empty(),"native retaining gate inspected before its removal")
	var old_revision: int = host.latest_snapshot.hard_surface_revision
	var cells := PackedInt32Array()
	for y: int in range(region.position.y,region.end.y):
		for x: int in range(region.position.x,region.end.x): cells.append_array(PackedInt32Array([x,y,0]))
	if not expect(bench.paint_editor.commit_cells(cells,"Remove native retaining gate"),"finite native gate erasure accepted"): return {}
	await until(func() -> bool: return installed() and not bench.paint_editor.busy() \
		and host.latest_snapshot.hard_surface_revision>old_revision and host.workbench_salva.telemetry().mutation_ready,
		"edited native geometry commits to the same shared physical space")
	return {"revision_before":old_revision,"revision_after":host.latest_snapshot.hard_surface_revision,"cells":region.get_area()}

func dam_witness() -> void:
	if not await environment("dam"): return
	var original: Dictionary = fluid()
	expect(int(original.count)>=200,"finite externally authored dam reservoir")
	expect(original.same_workbench_space and host.physical_actor_session != null,"native dam and real barrel share Workbench ownership")
	var retained_run := await mechanical_run(180)
	var retained: Dictionary = fluid()
	var escaped := 0
	var maximum_y := -INF
	for point: Vector2 in retained.positions:
		if point.x>182.0: escaped+=1
		maximum_y=maxf(maximum_y,point.y)
	expect(int(retained.count)==int(original.count),"retained reservoir preserves population")
	expect(escaped==0 and maximum_y<230.0,"actual native gate retains the dam reservoir")
	await capture("dam-retained")
	var edited := await gate_edit(Rect2i(170,52,10,174))
	var released_run := await mechanical_run(180)
	var downstream := 0
	for point: Vector2 in fluid().positions:
		if point.x>190.0: downstream+=1
	expect(int(fluid().count)==int(original.count),"dam release preserves every particle")
	expect(downstream>=40,"native gate removal releases liquid into the downstream channel")
	await capture("dam-released")
	physical_records.append({"case":"ordinary_workbench_dam","particles":original.count,"retained_beyond_gate":escaped,
		"retained_max_y":maximum_y,"released_downstream":downstream,"native_edit":edited,
		"retained_run":retained_run,"released_run":released_run})

func wheel_witness() -> void:
	if not await environment("waterwheel"): return
	expect(host.physical_actor_session != null,"ordinary mechanical wheel admitted")
	if not expect(bench.salva.clear_liquid(),"matched dry control retires the finite source"): return
	await mechanical_run(1)
	expect(int(fluid().count)==0,"dry control has no live fluid")
	var dry := await mechanical_run(120)
	expect(float(dry.peak_omega)<0.001,"passive dry wheel has no invisible drive")
	if not await environment("waterwheel"): return
	var population: int = fluid().count
	var held := await mechanical_run(120)
	expect(float(held.peak_omega)<0.001,"upstream retained water does not pre-drive the wheel")
	var edited := await gate_edit(Rect2i(166,34,8,92))
	var wet := await mechanical_run(240)
	var actual: RigidBody2D = host.physical_actor_session.bodies()[0]
	var pose: Transform2D = PhysicsServer2D.body_get_state(actual.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	expect(float(wet.peak_omega)>0.1,"released actual particle liquid rotates the same-space wheel")
	expect(pose.origin.distance_to(Vector2(300,190))<2.0,"actual fixed joint supports the rotating assembly")
	expect(int(fluid().count)==population,"mechanical reaction preserves particle population")
	await capture("waterwheel-driven")
	physical_records.append({"case":"ordinary_workbench_waterwheel","dry":dry,"held":held,"wet":wet,
		"native_edit":edited,"angle":pose.get_rotation(),"pin_error":pose.origin.distance_to(Vector2(300,190)),"particles":population})

func run() -> void:
	root.size = Vector2i(1280,800)
	root.gui_embed_subwindows = true
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://workbench-salva-physics")
	DirAccess.make_dir_recursive_absolute(output)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opens")
	bench = host.shared_workbench
	if await until(installed,"native World installs"):
		await dam_witness()
		if failures==0: await wheel_witness()
	await finish()

func finish() -> void:
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	expect((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all physical Workbench leases retire")
	var result := {"ok":failures==0,"checks":assertions,"failures":failures,"records":physical_records,
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),"captures":captures,
		"global_rayon_threads":OS.get_environment("RAYON_NUM_THREADS"),
		"scope":"actual Workbench native and mechanical witnesses; pointer/camera/submitted pixels have a separate gate"}
	var file := FileAccess.open(output.path_join(receipt_name),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t")+"\n")
	print(qualification_marker+" ",JSON.stringify(result))
	quit(0 if failures==0 else 1)
