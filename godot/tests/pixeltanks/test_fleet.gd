extends SceneTree
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var ticks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_FLEET_FAIL: "+label)

func advance(runtime: Node, count: int, controls: Dictionary = {}) -> void:
	var before: int = runtime.tick
	for i: int in range(count):
		runtime.step(controls,true)
		if runtime.failed: break
	ticks += runtime.tick-before
	expect(not runtime.failed and runtime.tick-before==count,"shared semantic advance: "+runtime.last_error)
	expect(runtime.tick==int(runtime.world.get_tick_index()),"all machines share one native clock")

func fresh() -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	expect(runtime.configure({"vehicle":"scout","architecture":"sampled","environment":"suspension",
		"extent":Vector2i(1024,512),"workers":1}),"fleet world construction")
	return runtime

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	var runtime: Node = fresh()
	if runtime.active():
		expect(runtime.spawn_vehicle(Definitions.entry("mammoth"),Vector2(250,240)),"second complete machine authored")
		expect(not runtime.spawn_vehicle(Definitions.entry("scout"),Vector2(250,240)) and runtime.fleet.size()==2,"overlap refusal preserves existing fleet")
		expect(runtime.spawn_vehicle(Definitions.entry("terraformer"),Vector2(550,240)),"engineering machine joins same native World")
		expect(runtime.spawn_vehicle(Definitions.entry("centipede"),Vector2(780,240)),"articulated machine joins same native World")
		expect(runtime.fleet.size()==4 and runtime.selected_vehicle==3,"new machine selected within bounded fleet")
		expect(not runtime.spawn_vehicle(Definitions.entry("scout"),Vector2(950,240)),"fifth machine refused without unbounded bodies")
		advance(runtime,240)
		for member: Dictionary in runtime.fleet_observation():
			expect(Vector2(member.position).y>260.0,"unselected machine remains physically active")
		expect(runtime.select_vehicle(1),"select heavy crawler without reconstructing terrain")
		advance(runtime,30,{"pump":true})
		for index: int in range(runtime.fleet.size()):
			var body: RigidBody2D = runtime.fleet[index].vehicle.chassis_body()
			var neutral: float = float(runtime.fleet[index].definition.gravity)/float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
			expect(body.gravity_scale>neutral*1.1 if index==1 else is_equal_approx(body.gravity_scale,neutral),"effective loading has one selected assembly owner")
		expect(runtime.select_vehicle(2),"equipment control takeover")
		for member: Dictionary in runtime.fleet:
			var body: RigidBody2D = member.vehicle.chassis_body()
			var neutral: float = float(member.definition.gravity)/float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
			expect(is_equal_approx(body.gravity_scale,neutral),"selection clears prior held loading")
		advance(runtime,360,{"drive":0.4,"tool":true})
		expect(runtime.spawn_object("crate",Vector2(420,240)),"loose object coexists with fleet body map")
		advance(runtime,120)
		var expected_count: int = runtime.observation().body_count
		var world_before: Object = runtime.world
		runtime.set_paused(true)
		var state: Dictionary = runtime.capture_state()
		var broken: Dictionary = state.duplicate(true)
		if not broken.get("fleet_extra",[]).is_empty():
			broken.fleet_extra[0].definition.chassis_mass = -1.0
			expect(not runtime.restore_state(broken),"invalid secondary assembly refused atomically")
			expect(runtime.world==world_before and runtime.fleet.size()==4,"refused continuation retains original fleet and World")
		var path: String = "user://pixeltanks-tests/fleet.pxt"
		expect(bool(Persistence.save(runtime,path).get("ok",false)),"complete multi-machine World saved")
		expect(bool(Persistence.restore(runtime,path).get("ok",false)),"multi-machine World reopens into fresh owners")
		expect(runtime.fleet.size()==4 and runtime.selected_vehicle==2,"fleet identities and selection retained")
		expect(runtime.observation().body_count==expected_count and runtime.objects.count()==1,"reopen neither duplicates nor loses physical objects")
		advance(runtime,180)
		rows.append({"case":"four_machine_continuation","state":runtime.observation()})
	runtime.close()
	expect(runtime.fleet.is_empty() and not runtime.active(),"all fleet owners retire together")
	runtime.free()
	await process_frame

	# Recovery uses two actual crawlers in one World, not a simulated target.
	runtime = fresh()
	if runtime.active():
		expect(runtime.spawn_vehicle(Definitions.entry("scout"),Vector2(155,300)),"recoverable second crawler authored")
		advance(runtime,180)
		runtime.select_vehicle(0)
		var first: Vector2 = runtime.fleet_observation()[0].position
		var second: Vector2 = runtime.fleet_observation()[1].position
		var distance_before: float = first.distance_to(second)
		advance(runtime,1,{"winch":true,"aim":(second-first).normalized()})
		expect(bool(runtime.observation().equipment.tether.get("active",false)),"winch attaches to another vehicle")
		advance(runtime,90,{"reel":1.0,"aim":Vector2.RIGHT})
		var distance_after: float = Vector2(runtime.fleet_observation()[0].position).distance_to(runtime.fleet_observation()[1].position)
		expect(distance_after<distance_before-0.5,"winch physically closes distance between two crawlers")
		rows.append({"case":"vehicle_recovery","distance_before":distance_before,"distance_after":distance_after,"state":runtime.observation()})
	runtime.close()
	runtime.free()
	await process_frame
	print("PIXELTANKS_FLEET_RESULT "+JSON.stringify({"schema":1,"checks":checks,"failures":failures,
		"rows":rows,"semantic_ticks":ticks,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"scope":"shared actual native World and production Rapier assemblies; no renderer throughput claim"}))
	quit(0 if failures.is_empty() else 1)
