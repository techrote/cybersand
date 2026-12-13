extends SceneTree

# Runs the interactive Crane Load preset through the production native/Rapier
# runtime. Fixture authoring occurs before tick zero and once while the crane
# holds its load, exercising topology refresh without assigning operating poses.
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Experiments = preload("res://scripts/pixeltanks/pixeltanks_experiments.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
var checks: int = 0
var failures: Array[String] = []
var data: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	var runtime := Runtime.new()
	root.add_child(runtime)
	var preset: Dictionary = Experiments.preset("crane_load")
	_check(not preset.is_empty() and runtime.configure(preset.settings),"Crane Load runtime admitted")
	if not runtime.active():
		runtime.free()
		_finish(started)
		return
	var prepared: bool = Experiments.prepare(runtime,"crane_load")
	_check(prepared,"independent heavy crate authored before native clock starts")
	if not prepared:
		runtime.close()
		runtime.free()
		_finish(started)
		return
	var payloads: Array[RigidBody2D] = runtime.objects.bodies()
	_check(payloads.size()==1,"one independently owned lifting load exists")
	var payload: RigidBody2D = payloads[0]
	var initial_count: int = int(runtime.observation().body_count)
	var initial_joints: int = int(runtime.equipment.refresh_observation().joint_count)
	var attached: bool = false
	var topology_refreshed: bool = false
	var released_load_reacquired: bool = false
	var detached_after_release: bool = false
	var payload_before_lift: float = 0.0
	var payload_after_lift: float = 0.0
	var maximum_gap: float = 0.0
	var maximum_tilt: float = 0.0
	var steady_tilt: float = 0.0
	var steady_count: int = 0
	var checkpoints: Array[Dictionary] = []
	for tick: int in range(int(preset.duration_ticks)):
		runtime.step(Experiments.input_for("crane_load",tick,runtime.observation()),true)
		if runtime.failed:
			_check(false,"actual Crane Load semantic step: "+runtime.last_error)
			break
		var equipment: Dictionary = runtime.equipment.refresh_observation()
		var tilt: float = absf(wrapf(Equipment._pose(runtime.vehicle.chassis_body()).get_rotation(),-PI,PI))
		maximum_tilt = maxf(maximum_tilt,tilt)
		if bool(equipment.grapple_attached):
			attached = true
			maximum_gap = maxf(maximum_gap,float(equipment.get("grapple_anchor_error_cells",0.0)))
		if tick>=720 and not bool(equipment.grapple_attached):
			detached_after_release = true
		if tick==359: payload_before_lift = Equipment._pose(payload).origin.y
		if tick==659: payload_after_lift = Equipment._pose(payload).origin.y
		if tick==660:
			_check(bool(equipment.grapple_attached),"topology refresh begins with a physically held load")
			runtime.set_paused(true)
			topology_refreshed = runtime.spawn_object("crate",Vector2(400.0,200.0))
			_check(topology_refreshed,"paused distant object authoring rebuilds the live native/physics roster")
		if tick==720:
			_check(not bool(equipment.grapple_attached),"scheduled release clears the live hook after topology refresh")
			_check(payload.get_rid() not in runtime.equipment._excluded,
				"runtime release removes the payload from equipment ray exclusions")
			var collidable: bool = true
			for part: RigidBody2D in runtime.equipment.bodies():
				collidable = collidable and payload not in part.get_collision_exceptions()
			_check(collidable,"runtime release removes apparatus collision exceptions with the payload")
			released_load_reacquired = runtime.equipment.attach_grapple()
			_check(released_load_reacquired,"the released load is physically reacquired at its existing pose")
			runtime.equipment.detach_grapple()
		if tick>=600 and tick<660:
			steady_tilt += tilt
			steady_count += 1
		if tick in [0,119,179,299,300,359,479,659,720,1079]:
			checkpoints.append({"tick":tick,"equipment":equipment,
				"payload":Equipment._pose(payload).origin,"chassis_tilt":tilt})
	_check(runtime.tick==int(preset.duration_ticks),"complete repeatable Crane Load input schedule executed")
	_check(attached,"actual hook catches the independently authored crate")
	_check(payload_before_lift-payload_after_lift>3.0,"powered crane lifts the real crate above its pre-lift height")
	_check(maximum_gap<2.0,"lifting attachment remains geometrically coherent")
	_check(steady_tilt/maxi(1,steady_count)<0.35,"prepared platform remains within twenty degrees while holding load")
	_check(detached_after_release,"scheduled release removes lifting attachment")
	_check(is_instance_valid(payload) and runtime.objects.bodies().size()==1+int(topology_refreshed),"released crate and authored topology object remain independently owned in World")
	_check(int(runtime.equipment.refresh_observation().joint_count)==initial_joints,"release retires exactly the lifting constraint")
	_check(int(runtime.observation().body_count)==initial_count+int(topology_refreshed),"crane operation retains exactly the explicitly authored body population")
	_check(int(runtime.world.get_tick_index())==runtime.tick,"native and physical clocks remain synchronized")
	data = {"ticks":runtime.tick,"payload_lift_cells":payload_before_lift-payload_after_lift,
		"max_hook_gap":maximum_gap,"max_chassis_tilt":maximum_tilt,
		"steady_chassis_tilt":steady_tilt/maxi(1,steady_count),
		"body_count":int(runtime.observation().body_count),"topology_refreshed":topology_refreshed,
		"released_load_reacquired":released_load_reacquired,"checkpoints":checkpoints,
		"scope":"actual interactive preset with evolving native World, authored independent heavy crate and unfrozen vehicle"}
	runtime.close()
	runtime.free()
	await process_frame
	_finish(started)


func _finish(started: int) -> void:
	var encoded: String = JSON.stringify({"suite":"pixeltanks-equipment-runtime-crane-v1",
		"checks":checks,"failures":failures,"data":data,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"godot":Engine.get_version_info().string,"owner_physically_qualified":false})
	print("PIXELTANKS_EQUIPMENT_RUNTIME_CRANE_RESULT "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
