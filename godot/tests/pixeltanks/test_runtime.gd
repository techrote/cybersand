extends SceneTree
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_RUNTIME_FAIL: "+label)

func advance(runtime: Node, count: int, action: Dictionary = {}) -> void:
	var before: int = runtime.tick
	for i: int in range(count):
		runtime.step(action,true)
		if runtime.failed:
			expect(false,"integrated tick: "+runtime.last_error)
			break
	semantic_ticks += runtime.tick-before
	expect(runtime.tick-before == count,"completed %d requested native/Rapier steps" % count)
	expect(int(runtime.world.get_tick_index()) == runtime.tick,"native and mechanical semantic tick agree")

func make_runtime(model: String = "scout", architecture: String = "sampled",
		environment: String = "suspension", extent: Vector2i = Vector2i(512,512)) -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var admitted: bool = runtime.configure({"vehicle":model,"architecture":architecture,
		"environment":environment,"extent":extent,"workers":1})
	expect(admitted,model+" / "+architecture+" constructs: "+runtime.last_error)
	return runtime

func count_sand(runtime: Node) -> int:
	var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(512,512))
	return PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)

func _run() -> void:
	var start: int = Time.get_ticks_usec()
	var runtime: Node = make_runtime()
	if not runtime.active():
		_finish(start)
		return
	advance(runtime,180)
	var supported: Vector2 = runtime.observation().position
	expect(supported.y > 250.0 and supported.y < 380.0,"crawler remains supported above hard native floor")
	var baseline_mass: float = runtime.vehicle.chassis_body().mass
	var neutral_scale: float = runtime.vehicle.chassis_body().gravity_scale
	advance(runtime,12,{"pump":true})
	expect(runtime.vehicle.chassis_body().mass == baseline_mass,"Pump does not change inertial mass")
	expect(float(runtime.observation().vehicle.effective_gravity_multiplier)>1.0,"Pump increases assembly loading")
	advance(runtime,12,{"unweight":true})
	expect(float(runtime.observation().vehicle.effective_gravity_multiplier)<1.0,"Unweight reduces assembly loading")
	advance(runtime,12,{"pump":true,"unweight":true})
	expect(is_equal_approx(float(runtime.observation().vehicle.effective_gravity_multiplier),1.0),"simultaneous effective-load controls neutral")
	runtime.clear_actions()
	expect(is_equal_approx(runtime.vehicle.chassis_body().gravity_scale,neutral_scale),"cleared held actions release gravity")
	advance(runtime,1,{"ballast":true})
	expect(runtime.vehicle.chassis_body().mass > baseline_mass,"ballast changes actual Rapier mass after native sample")
	advance(runtime,60,{"trim":0.7,"ride":0.3,"brace":true})
	expect(float(runtime.observation().vehicle.trim)>0.0,"fore/aft trim changes with accepted coupling")
	var before_drop: int = runtime.observation().body_count
	advance(runtime,1,{"drop_weight":true,"pump":true})
	expect(runtime.observation().body_count == before_drop+1,"detached ballast registers one independent native owner")
	advance(runtime,60)
	var drive_start: Vector2 = runtime.observation().position
	advance(runtime,180,{"drive":1.0})
	expect(runtime.observation().position.x > drive_start.x+15.0,"native-coupled drive makes forward progress")
	advance(runtime,30,{"brake":true})
	rows.append({"case":"integrated_drive","state":runtime.observation()})
	runtime.set_paused(true)
	var path: String = "user://pixeltanks-tests/continuation.pxt"
	var saved: Dictionary = Persistence.save(runtime,path)
	expect(bool(saved.get("ok",false)),"complete native and mechanical continuation saved")
	var pose: Vector2 = runtime.observation().position
	var saved_tick: int = runtime.tick
	var reopened: Dictionary = Persistence.restore(runtime,path)
	expect(bool(reopened.get("ok",false)),"saved assembly reopens without exit-tree destruction: "+str(reopened.get("reason","accepted")))
	expect(runtime.active() and not runtime.failed,"restored mechanical owner remains live")
	expect(runtime.tick == saved_tick and runtime.observation().position.distance_to(pose)<0.01,"restored tick and pose exact")
	advance(runtime,30,{"drive":-1.0})
	var before_bad: Vector2 = runtime.observation().position
	var original: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if not original.is_empty():
		var altered: PackedByteArray = original.duplicate()
		altered[altered.size()-1] = altered[altered.size()-1]^1
		var damaged := FileAccess.open(path+".damaged",FileAccess.WRITE)
		damaged.store_buffer(altered)
		damaged.close()
		expect(not bool(Persistence.restore(runtime,path+".damaged").get("ok",true)),"corrupt save refused")
		expect(runtime.observation().position == before_bad,"corrupt save retains running assembly")
	runtime.set_paused(true)
	var invalid: Dictionary = runtime.capture_state()
	if invalid.get("ok",false):
		var retained_world: Object = runtime.world
		var retained_chassis: RigidBody2D = runtime.vehicle.chassis_body()
		for malformed_key: String in ["view","vehicle","equipment","cargo","objects","fleet_extra","selected_vehicle","workers"]:
			var malformed: Dictionary = invalid.duplicate(true)
			malformed[malformed_key] = "invalid typed field"
			expect(not runtime.restore_state(malformed),"malformed "+malformed_key+" refuses before adoption")
			var after_refusal: Dictionary = runtime.capture_state()
			expect(runtime.world==retained_world and runtime.vehicle.chassis_body()==retained_chassis \
				and after_refusal.native==invalid.native and after_refusal.cargo==invalid.cargo,
				"malformed "+malformed_key+" retains exact native/cargo/body ownership")
		var bad_clock: Dictionary = invalid.duplicate(true)
		bad_clock.tick = int(bad_clock.tick)+1
		expect(not runtime.restore_state(bad_clock),"outer semantic tick mismatch refused")
		invalid.equipment.bucket_cells = int(invalid.equipment.bucket_cells)+1
		expect(not runtime.restore_state(invalid),"equipment/native cargo mismatch refused before adoption")
		expect(runtime.active() and runtime.observation().position == before_bad,"invalid cargo restore retains prior World")
	runtime.close()
	runtime.free()
	await process_frame

	# All published presets own distinguishable mass/equipment, with real joints.
	for model: String in ["mammoth","terraformer","excavator","atlas","proteus","centipede"]:
		runtime = make_runtime(model)
		if runtime.active():
			advance(runtime,180)
			var state: Dictionary = runtime.observation()
			expect(not runtime.failed and state.position.is_finite(),model+" integrated support stays finite")
			if model in ["terraformer","excavator","atlas"]:
				expect(int(state.equipment.joint_count)>0,model+" owns actual articulated constraints")
			if model=="centipede":
				expect(int(state.vehicle.get("section_count",0))==2 and int(state.vehicle.joint_count)>0,"CENTIPEDE owns two hinge-connected sections")
				advance(runtime,600,{"drive":0.65,"brace":true})
				runtime.set_paused(true)
				var articulated_saved: Dictionary = Persistence.save(runtime,path)
				expect(bool(articulated_saved.get("ok",false)) and bool(Persistence.restore(runtime,path).get("ok",false)),"articulated native assembly reopens into fresh owners")
				advance(runtime,60,{"drive":-0.4})
			rows.append({"case":"population","model":model,"state":runtime.observation()})
		runtime.close()
		runtime.free()
		await process_frame
	runtime = make_runtime("atlas","sampled","suspension")
	if runtime.active():
		advance(runtime,180)
		var before_objects: int = runtime.observation().body_count
		expect(runtime.spawn_object("heavy_crate",Vector2(130,250)),"existing Workbench rig creates independent native-coupled cargo")
		expect(runtime.observation().body_count==before_objects+1,"cargo adds exactly one physical/native owner")
		expect(not runtime.spawn_object("crate",Vector2(130,250)),"overlapping loose objects refused")
		if runtime.objects.count()==1:
			var cargo_body: RigidBody2D = runtime.objects.bodies()[0]
			expect(is_equal_approx(cargo_body.mass,6.0),"heavy crate has actual authored inertial mass")
			advance(runtime,120)
			var cargo_pose: Transform2D = PhysicsServer2D.body_get_state(cargo_body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			expect(cargo_pose.origin.y>255.0 and cargo_pose.origin.y<375.0,"cargo falls onto native support without scripted transforms")
			runtime.set_paused(true)
			expect(bool(Persistence.save(runtime,path).get("ok",false)) and bool(Persistence.restore(runtime,path).get("ok",false)),"independent objects survive continuation")
			expect(runtime.objects.count()==1 and runtime.observation().body_count==before_objects+1,"continuation reconstructs each independent object exactly once")
			advance(runtime,60)
		rows.append({"case":"independent_objects","state":runtime.observation()})
	runtime.close()
	runtime.free()
	await process_frame
	runtime = make_runtime("scout","suspended_wheels")
	if runtime.active():
		advance(runtime,240,{"drive":0.6})
		expect(int(runtime.observation().vehicle.joint_count)>0,"alternative wheel architecture has real constraints")
		rows.append({"case":"physical_wheels_native","state":runtime.observation()})
	runtime.close()
	runtime.free()
	await process_frame

	runtime = make_runtime("proteus","linked_tracks","granular")
	if runtime.active():
		advance(runtime,1200,{"drive":0.5,"brace":true})
		var linked: Dictionary = runtime.observation()
		expect(int(linked.body_count)>=29 and int(linked.vehicle.joint_count)>=28,"native laboratory retains individual physical track links and joints")
		expect(not runtime.failed,"linked tracks remain finite under actual granular coupling")
		rows.append({"case":"linked_tracks_native","state":linked})
	runtime.close()
	runtime.free()
	await process_frame

	# Seed a real granular bank at the current cutting mouth. This authored
	# arrangement isolates tool transfer from reach and driving difficulty.
	runtime = make_runtime("excavator","sampled","articulation")
	if runtime.active():
		advance(runtime,180)
		var parts: Array[RigidBody2D] = runtime.equipment.bodies()
		expect(parts.size()>=3,"excavator has boom, stick and bucket bodies")
		if parts.size()>=3:
			var bucket_pose: Transform2D = PhysicsServer2D.body_get_state(parts[2].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			var mouth: Vector2 = bucket_pose*Vector2(3.0,7.0)
			runtime.paint(Vector2i(mouth),2,7)
			var material_before: int = count_sand(runtime)
			var angles_before: Array = runtime.observation().equipment.actuators
			advance(runtime,30,{"tool":true})
			var collected: int = int(runtime.observation().equipment.bucket_cells)
			expect(collected>0,"powered bucket collects nearby actual native grains")
			expect(count_sand(runtime)+collected == material_before,"complete canvas plus bucket material conserved")
			runtime.set_paused(true)
			var cargo_saved: Dictionary = Persistence.save(runtime,path)
			expect(bool(cargo_saved.get("ok",false)) and bool(Persistence.restore(runtime,path).get("ok",false)),"loaded articulated bucket survives continuation")
			expect(int(runtime.observation().equipment.bucket_cells)==collected,"native and equipment cargo count restored")
			advance(runtime,120,{"equipment_axis":Vector3(-0.4,0.3,-0.2)})
			var angles_after: Array = runtime.observation().equipment.actuators
			expect(not angles_before.is_empty() and absf(float(angles_before[0].angle)-float(angles_after[0].angle))>0.03,"powered boom changes measured joint angle")
			advance(runtime,120,{"dump":true})
			expect(int(runtime.observation().equipment.bucket_cells)<collected,"bucket releases stored grains into native World")
			expect(count_sand(runtime)+int(runtime.observation().equipment.bucket_cells)==material_before,"release conserves complete canvas plus remaining bucket")
			rows.append({"case":"native_excavation","collected":collected,"state":runtime.observation()})
	runtime.close()
	runtime.free()
	await process_frame

	# Sustained coupled execution uses the same production runtime and bounded histories.
	runtime = make_runtime("scout","sampled","granular")
	if runtime.active():
		for batch: int in range(12):
			advance(runtime,300,{"drive":0.4 if batch%2==0 else -0.4,
				"pump":batch%4==0,"unweight":batch%4==2,"brace":batch%3==0})
			if runtime.failed: break
		expect(runtime.history.size()<=600,"mechanical history stays bounded")
		expect(runtime.terrain.history().size()<=240,"material history stays bounded")
		expect(runtime.observation().body_count==1,"sustained crawler creates no orphaned payloads")
		rows.append({"case":"sustained_3600","state":runtime.observation()})
	runtime.close()
	runtime.free()
	await process_frame

	for extent: Vector2i in [Vector2i(8192,1024),Vector2i(4096,2048)]:
		var world_start: int = Time.get_ticks_usec()
		runtime = make_runtime("scout","sampled","traverse" if extent.x==8192 else "ascent",extent)
		if runtime.active():
			var far_spawn := Vector2(extent.x-96,extent.y*0.70-120.0) if extent.x==8192 else Vector2(extent.x-96,64)
			expect(runtime.spawn_vehicle(Definitions.entry("mammoth"),far_spawn),"principal World admits distant independent machine")
			runtime.select_vehicle(0)
			var remote_trace: Array[Dictionary] = []
			var supported_tail_ticks: int = 0
			var settled_steps: int = 0
			for settle_tick: int in range(180):
				runtime.step({},true)
				if runtime.failed: break
				settled_steps += 1
				semantic_ticks += 1
				if runtime.fleet.size()==2:
					var remote: Dictionary = runtime.fleet[1].vehicle.refresh_observation()
					if settle_tick>=120 and int(remote.contact_count)>0: supported_tail_ticks += 1
					if settle_tick%30==29:
						remote_trace.append({"tick":runtime.tick,"position":remote.position,"velocity":remote.linear_velocity,
							"contacts":remote.contact_count,"normal_load":remote.normal_load_estimate,"wheels":remote.wheels})
			expect(settled_steps==180 and runtime.tick==int(runtime.world.get_tick_index()),"remote settling completes actual shared ticks")
			if runtime.fleet.size()==2:
				var far: Dictionary = runtime.fleet[1].vehicle.refresh_observation()
				expect(Vector2(far.position).y>far_spawn.y+10.0 and supported_tail_ticks>=30,
					"offscreen machine has sustained actual support after its authored drop")
			print("PIXELTANKS_REMOTE_SUPPORT "+JSON.stringify({"extent":str(extent),"spawn":far_spawn,
				"supported_tail_ticks":supported_tail_ticks,"trace":remote_trace}))
			var drive_origin: Vector2 = runtime.observation().position
			var timings: Array[float] = []
			for step_index: int in range(2400):
				var observation: Dictionary = runtime.step({"drive":0.8,"brace":true},true)
				if runtime.failed: break
				semantic_ticks += 1
				timings.append(float(observation.step_ms))
				if step_index%600==599: print("PIXELTANKS_LARGE_PROGRESS ",extent," tick=",runtime.tick," position=",observation.position)
			expect(timings.size()==2400 and not runtime.failed,"principal world completes sustained coupled drive")
			expect(runtime.observation().position.x>drive_origin.x+200.0,"principal world makes substantial unassisted progress")
			if extent.y==2048: expect(runtime.observation().position.y<drive_origin.y-25.0,"principal Ascent makes an actual lower-ramp climb")
			timings.sort()
			var timing_summary: Dictionary = {}
			if not timings.is_empty():
				timing_summary = {"samples":timings.size(),"p50_ms":timings[int((timings.size()-1)*0.50)],"p95_ms":timings[int((timings.size()-1)*0.95)],"p99_ms":timings[int((timings.size()-1)*0.99)]}
			# Retain the initial 2,400-tick comparison above, then continue the same
			# actual drive through later terrain. Progress is evidence, not a
			# promise that one crawler can clear every authored challenge.
			var exploration_start: Vector2 = runtime.observation().position
			var tail_start: Vector2 = exploration_start
			var furthest_x: float = exploration_start.x
			var exploration_timings: Array[float] = []
			for extension_tick: int in range(4800):
				if extension_tick==4200: tail_start = runtime.observation().position
				var continued: Dictionary = runtime.step({"drive":0.8,"brace":true},true)
				if runtime.failed: break
				semantic_ticks += 1
				exploration_timings.append(float(continued.step_ms))
				furthest_x = maxf(furthest_x,continued.position.x)
				if extension_tick%1200==1199:
					print("PIXELTANKS_EXPLORATION_PROGRESS ",extent," tick=",runtime.tick," position=",continued.position)
			expect(exploration_timings.size()==4800 and not runtime.failed,"later principal route completes 4,800 further physical steps")
			var exploration_end: Vector2 = runtime.observation().position
			exploration_timings.sort()
			var exploration: Dictionary = {"steps":exploration_timings.size(),"start":exploration_start,
				"end":exploration_end,"furthest_x":furthest_x,"extension_distance":exploration_end.x-exploration_start.x,
				"last_600_tick_distance":exploration_end.x-tail_start.x,"final_velocity":runtime.observation().velocity,
				"scope":"same uninterrupted unassisted runtime; unfinished routes and terminal stalls are recorded"}
			if not exploration_timings.is_empty():
				exploration["step_p50_ms"] = exploration_timings[int((exploration_timings.size()-1)*0.50)]
				exploration["step_p95_ms"] = exploration_timings[int((exploration_timings.size()-1)*0.95)]
				exploration["step_p99_ms"] = exploration_timings[int((exploration_timings.size()-1)*0.99)]
			runtime.set_view(Rect2i(extent-Vector2i(512,288),Vector2i(512,288)))
			expect(runtime.refresh_render(true),"far-edge large-world render crop succeeds")
			expect(runtime.view.end == extent,"camera reaches principal canvas far boundary")
			expect(runtime.observation().collider_count<=32768,"large-world terrain collider cap respected")
			runtime.set_paused(true)
			var continuation_start: int = Time.get_ticks_usec()
			var large_save: Dictionary = Persistence.save(runtime,path)
			var save_ms: float = (Time.get_ticks_usec()-continuation_start)/1000.0
			expect(bool(large_save.get("ok",false)),"principal World with remote machine serializes completely")
			continuation_start = Time.get_ticks_usec()
			var large_restore: Dictionary = Persistence.restore(runtime,path)
			var restore_ms: float = (Time.get_ticks_usec()-continuation_start)/1000.0
			expect(bool(large_restore.get("ok",false)),"principal World continuation reopens: "+str(large_restore.get("reason","accepted")))
			expect(runtime.fleet.size()==2 and runtime.config.extent==extent,"large continuation preserves both machines and exact canvas")
			advance(runtime,60)
			timing_summary["save_ms"] = save_ms
			timing_summary["restore_ms"] = restore_ms
			var saved_file := FileAccess.open(path,FileAccess.READ)
			if saved_file != null:
				timing_summary["continuation_bytes"] = saved_file.get_length()
				saved_file.close()
			rows.append({"case":"principal_world","extent":str(extent),"construction_and_drive_ms":(Time.get_ticks_usec()-world_start)/1000.0,"timings":timing_summary,"exploration":exploration,"remote_support":{"supported_tail_ticks":supported_tail_ticks,"trace":remote_trace},"distance":runtime.observation().position.x-drive_origin.x,"state":runtime.observation(),"scope":"construction, 7440 actual coupled ticks, 7200 uninterrupted drive ticks, remote support, distant crop and complete continuation; not complete traversal"})
		runtime.close()
		runtime.free()
		await process_frame
	_finish(start)

func _finish(start: int) -> void:
	var report := {"schema":1,"checks":checks,"failures":failures,"rows":rows,
		"semantic_ticks":semantic_ticks,"wall_seconds":(Time.get_ticks_usec()-start)/1000000.0,
		"headless":DisplayServer.get_name()=="headless","owner_physically_qualified":false}
	print("PIXELTANKS_RUNTIME_RESULT "+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
