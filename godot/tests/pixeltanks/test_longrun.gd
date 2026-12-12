extends SceneTree

# Sustained production-runtime workload, with one exclusive native World and
# one Rapier space. No transform driving, synthetic material plane or per-tick
# full-canvas scan. Rendering is excluded; process RSS is an external observer.
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const EXTENT := Vector2i(1024,512)
const RUN_TICKS: int = 18000
const CHECKPOINT_PERIOD: int = 600
const VEHICLE_ORDER: Array[int] = [3,0,1,2]
const PAYLOAD_TICK: int = 1980
var checks: int = 0
var failures: Array[String] = []
var semantic_ticks: int = 0
var rows: Array[Dictionary] = []
var step_ms: Array[float] = []
var memory_samples: Array[int] = []
var transfer_totals := {"moved":0,"collected":0,"released":0}
var baseline_sand: int = 0
var initial_bodies: int = 0
var seed_ticks: int = 0
var midpoint: Dictionary = {}
var previous_global_id: int = 0
var native_cargo_scan_count: int = 0
var completed_control_ticks: int = 0
var last_step: Dictionary = {}
var tool_fixtures: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_LONGRUN_FAIL: "+label)

func advance(runtime: Node, count: int, action: Dictionary = {}) -> bool:
	var before: int = runtime.tick
	for index: int in range(count):
		last_step = runtime.step(action,true)
		if runtime.failed: break
	semantic_ticks += runtime.tick-before
	if runtime.failed:
		expect(false,"actual runtime step: "+runtime.last_error)
		return false
	if runtime.tick-before!=count:
		expect(false,"requested semantic ticks complete")
		return false
	return true

func bodies(runtime: Node) -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	for member: Dictionary in runtime.fleet:
		result.append_array(member.vehicle.bodies())
		result.append_array(member.equipment.bodies())
	return result

func ledger(runtime: Node) -> Dictionary:
	native_cargo_scan_count += 1
	var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	var cells: PackedByteArray = snapshot.get("cells",PackedByteArray())
	expect(bool(snapshot.get("ok",false)) and cells.size()==EXTENT.x*EXTENT.y,
		"checkpoint native material snapshot exact")
	var sand: int = cells.count(2)
	var cargo: Dictionary = runtime.world.mechanical_cargo_state()
	var parcels: PackedInt32Array = cargo.get("parcels",PackedInt32Array())
	var held: int = 0
	for index: int in range(0,parcels.size(),5):
		if parcels[index+1]==2: held += 1
	return {"world_sand":sand,"held_sand":held,"total_sand":sand+held,
		"buckets":cargo.get("buckets",[]),"native_request_id":cargo.get("last_request_id",-1)}

func seed_tool(runtime: Node, fleet_index: int) -> bool:
	expect(runtime.select_vehicle(fleet_index),"select material-tool owner")
	var parts: Array[RigidBody2D] = runtime.equipment.bodies()
	if parts.size()<=2:
		expect(false,"real articulated bucket body exists")
		return false
	var pose: Transform2D = PhysicsServer2D.body_get_state(parts[2].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	# Same external cutting point used by the real equipment request. The
	# original unsupported grain cloud fell out of reach before selection.
	var mouth: Vector2 = pose*Vector2(3,5)
	var bounds := Rect2(Vector2(24,24),Vector2(EXTENT)-Vector2(48,48))
	if not bounds.has_point(mouth):
		expect(false,"tool witness remains inside authored canvas")
		return false
	var center_x: int = int(floor(mouth.x))
	var shelf_y: int = int(floor(mouth.y))+5
	var shelf_origin := Vector2i(center_x-12,shelf_y)
	var sand_origin := Vector2i(center_x-8,shelf_y-8)
	# Authored laboratory shelf: below the bucket collider, clear of its
	# front outrigger, with real Sand retained at cutting height. All
	# authoring occurs before the fixed conservation baseline.
	var supported: bool = runtime.world.diagnostic_fill_rect(shelf_origin,Vector2i(32,2),58)
	var seeded: bool = runtime.world.diagnostic_fill_rect(sand_origin,Vector2i(16,8),2)
	expect(supported and seeded,"author actual supported material bank before fixed conservation baseline")
	expect(runtime._sync_terrain(),"authored shelf colliders synchronized before coupled operation")
	tool_fixtures.append({"fleet_index":fleet_index,"cutting_mouth":[mouth.x,mouth.y],
		"shelf_origin":[shelf_origin.x,shelf_origin.y],"shelf_size":[32,2],
		"sand_origin":[sand_origin.x,sand_origin.y],"sand_size":[16,8],
		"semantics":"native authored fixture before conservation baseline; no later reseeding"})
	return supported and seeded and not runtime.failed

func controls(index: int, offset: int, total_step: int) -> Dictionary:
	var action := {"brake":true,"brace":true}
	if index in [0,1]:
		if offset<60: action["tool"] = true
		if offset>=90 and offset<180: action["equipment_axis"] = Vector3(-0.25,0.15,-0.10)
		if offset>=240 and offset<270: action["dump"] = true
		if offset>=270 and offset<360: action["equipment_axis"] = Vector3(0.25,-0.15,0.10)
		if offset>=360 and offset<420: action["pump"] = true
		if offset>=420 and offset<480: action["unweight"] = true
	else:
		if index==2 and offset==0: action["ballast"] = true
		if index==2 and total_step==PAYLOAD_TICK: action["drop_weight"] = true
		if offset>=30 and offset<150:
			action["drive"] = 0.15
			action["brake"] = false
		if offset>=210 and offset<330:
			action["drive"] = -0.15
			action["brake"] = false
		if offset>=390 and offset<450: action["pump"] = true
		if offset>=450 and offset<510: action["unweight"] = true
		if index==3: action["tool"] = true
	return action

func checkpoint(runtime: Node, control_ticks: int) -> bool:
	var state: Dictionary = runtime.observation()
	var count: Dictionary = ledger(runtime)
	var refs: Array[RigidBody2D] = bodies(runtime)
	var expected: int = initial_bodies+(1 if control_ticks>PAYLOAD_TICK else 0)
	var live: Dictionary = {}
	var positions: Array = []
	var finite: bool = true
	for body: RigidBody2D in refs:
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		finite = finite and pose.is_finite() and velocity.is_finite()
		live[body.get_rid().get_id()] = true
		positions.append([pose.origin.x,pose.origin.y,pose.get_rotation()])
	expect(not runtime.failed,"checkpoint runtime healthy")
	expect(runtime.tick==seed_ticks+control_ticks and state.native_tick==runtime.tick,
		"native and Rapier semantic clocks remain coherent")
	expect(int(count.total_sand)==baseline_sand,"complete World plus every native bank conserves Sand")
	expect(runtime._cargo_consistent(),"all equipment masses and counts agree with native cargo")
	expect(refs.size()==expected and int(state.body_count)==expected and live.size()==expected,
		"body roster contains only four assemblies and one deliberate detached payload")
	expect(runtime.fleet.size()==4,"all four original machines remain owned")
	expect(finite,"every retained physical transform and velocity remains finite")
	expect(runtime.history.size()<=600 and runtime.terrain.history().size()<=240,
		"simulation and material history remain bounded")
	expect(int(count.native_request_id)>=previous_global_id,"global material identity never regresses")
	previous_global_id = int(count.native_request_id)
	var memory: int = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	memory_samples.append(memory)
	rows.append({"control_ticks":control_ticks,"native_tick":state.native_tick,
		"body_count":refs.size(),"unique_rids":live.size(),"fleet_count":runtime.fleet.size(),
		"hard_collider_count":state.collider_count,
		"joint_count":_joint_count(runtime),"godot_static_memory_bytes":memory,
		"runtime_children":runtime.get_child_count(),"history_count":runtime.history.size(),
		"material_history_count":runtime.terrain.history().size(),"ledger":count,
		"positions":positions,"material_totals":runtime.terrain.telemetry().totals,
		"last_step_ms":state.step_ms,"native_ms":state.native_ms,"rapier_ms":state.physics_ms})
	print("PIXELTANKS_LONGRUN_PROGRESS "+JSON.stringify({"control_ticks":control_ticks,
		"native_tick":state.native_tick,"bodies":refs.size(),"sand":count.total_sand,
		"transfers":runtime.terrain.telemetry().totals,"failures":failures.size()}))
	return failures.is_empty()

func _joint_count(runtime: Node) -> int:
	var total: int = 0
	for member: Dictionary in runtime.fleet:
		total += int(member.vehicle.refresh_observation().get("joint_count",0))
		total += int(member.equipment.refresh_observation().get("joint_count",0))
	return total

func resume_midpoint(runtime: Node) -> bool:
	runtime.set_paused(true)
	var retained: Dictionary = runtime.capture_state()
	expect(bool(retained.get("ok",false)),"midpoint continuation capture accepted")
	if not bool(retained.get("ok",false)): return false
	var old_bodies: Array[RigidBody2D] = bodies(runtime)
	var old_count: int = old_bodies.size()
	var old_tick: int = runtime.tick
	var before_cargo: Dictionary = runtime.world.mechanical_cargo_state()
	var before_totals: Dictionary = runtime.terrain.telemetry().totals
	for key: String in transfer_totals:
		transfer_totals[key] = int(transfer_totals[key])+int(before_totals.get(key,0))
	var path_value := "user://pixeltanks-tests/longrun.pxt"
	var save_started: int = Time.get_ticks_usec()
	var saved: Dictionary = Persistence.save(runtime,path_value)
	expect(bool(saved.get("ok",false)),"sustained midpoint continuation saved with readback")
	if not bool(saved.get("ok",false)): return false
	var restored: Dictionary = Persistence.restore(runtime,path_value)
	expect(bool(restored.get("ok",false)),"sustained midpoint continuation restored: "+str(restored.get("reason","accepted")))
	if not bool(restored.get("ok",false)): return false
	var reopened: Dictionary = runtime.capture_state()
	var after_cargo: Dictionary = runtime.world.mechanical_cargo_state()
	expect(bool(reopened.get("ok",false)) and reopened.native==retained.native,
		"midpoint exact native continuation bytes retained")
	expect(after_cargo.parcels==before_cargo.parcels and after_cargo.last_request_id==before_cargo.last_request_id,
		"midpoint exact native cargo and shared command identity retained")
	expect(runtime.tick==old_tick and bodies(runtime).size()==old_count and runtime.fleet.size()==4,
		"midpoint semantic clock and complete fleet reconstructed once")
	for body: RigidBody2D in old_bodies:
		expect(not is_instance_valid(body),"midpoint previous physical part retired")
	runtime.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	runtime.set_view(Rect2i(0,0,256,192))
	midpoint = {"native_tick":runtime.tick,"body_count":bodies(runtime).size(),
		"fleet_count":runtime.fleet.size(),"retired_body_count":old_count,
		"native_bytes":retained.native.size(),"saved_payload_bytes":saved.get("bytes",0),
		"saved_sha256":saved.get("sha256",""),
		"native_request_id":after_cargo.last_request_id,
		"save_and_reopen_ms":float(Time.get_ticks_usec()-save_started)/1000.0,
		"native_bytes_equal":reopened.native==retained.native,"cargo_tuples_equal":after_cargo.parcels==before_cargo.parcels}
	return failures.is_empty()

func distribution(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {}
	var ordered: Array[float] = values.duplicate()
	ordered.sort()
	var total: float = 0.0
	for value: float in values: total += value
	return {"samples":ordered.size(),"p50_ms":ordered[int((ordered.size()-1)*0.50)],
		"p95_ms":ordered[int((ordered.size()-1)*0.95)],
		"p99_ms":ordered[int((ordered.size()-1)*0.99)],"maximum_ms":ordered.back(),
		"total_measured_step_ms":total,
		"semantic_steps_per_measured_step_second":values.size()*1000.0/maxf(0.001,total)}

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	if not ClassDB.class_exists("CyberNativeCellWorld") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		expect(false,"source-matched native and actual Rapier available")
		_finish(started)
		return
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var admitted: bool = runtime.configure({"vehicle":"excavator","architecture":"sampled",
		"environment":"granular","extent":EXTENT,"workers":1})
	expect(admitted,"sustained shared native World constructed")
	if not admitted:
		runtime.free()
		_finish(started)
		return
	for spawn: Dictionary in [
			{"id":"excavator","position":Vector2(500,240)},
			{"id":"mammoth","position":Vector2(700,260)},
			{"id":"terraformer","position":Vector2(360,260)}]:
		expect(runtime.spawn_vehicle(Definitions.entry(spawn.id,"sampled"),spawn.position),
			"append actual "+str(spawn.id)+" to sustained fleet")
	if runtime.fleet.size()!=4 or runtime.failed:
		runtime.free()
		_finish(started)
		return
	runtime.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	runtime.set_view(Rect2i(0,0,256,192))
	for selected: int in [0,1]:
		expect(runtime.select_vehicle(selected),"deploy selected excavator's physical support legs")
		if not advance(runtime,1,{"outriggers":true}) or not advance(runtime,1,{}):
			runtime.free()
			_finish(started)
			return
	if not advance(runtime,236,{}):
		runtime.free()
		_finish(started)
		return
	for selected: int in [0,1]:
		if not seed_tool(runtime,selected):
			runtime.free()
			_finish(started)
			return
	seed_ticks = runtime.tick
	initial_bodies = bodies(runtime).size()
	var first_ledger: Dictionary = ledger(runtime)
	baseline_sand = int(first_ledger.total_sand)
	expect(initial_bodies==15,"four authored machines own fifteen physical parts before deliberate payload release")
	expect(baseline_sand>0,"actual granular material exists before sustained workload")
	if not checkpoint(runtime,0):
		runtime.free()
		_finish(started)
		return

	for step: int in range(RUN_TICKS):
		var selected: int = VEHICLE_ORDER[int(step/CHECKPOINT_PERIOD)%VEHICLE_ORDER.size()]
		var offset: int = step%CHECKPOINT_PERIOD
		if offset==0:
			expect(runtime.select_vehicle(selected),"periodic vehicle selection remains valid")
		if not advance(runtime,1,controls(selected,offset,step)): break
		completed_control_ticks += 1
		step_ms.append(float(last_step.get("step_ms",0.0)))
		if completed_control_ticks%CHECKPOINT_PERIOD==0:
			if not checkpoint(runtime,completed_control_ticks): break
			if completed_control_ticks==RUN_TICKS/2 and not resume_midpoint(runtime): break

	expect(completed_control_ticks==RUN_TICKS,"18000 sustained controlled semantic ticks completed")
	expect(runtime.tick==seed_ticks+RUN_TICKS,"native clock includes every warmup and sustained tick")
	expect(not midpoint.is_empty(),"actual midpoint save/reopen executed")
	if runtime.active() and not runtime.failed:
		var final_count: Dictionary = ledger(runtime)
		expect(int(final_count.total_sand)==baseline_sand and runtime._cargo_consistent(),
			"final material and all equipment cargo remain exact")
		var totals: Dictionary = runtime.terrain.telemetry().totals
		for key: String in transfer_totals:
			transfer_totals[key] = int(transfer_totals[key])+int(totals.get(key,0))
		expect(int(transfer_totals.collected)>0 and int(transfer_totals.released)>0,
			"longrun exercises actual collection and release, not only idling")
		expect(int(transfer_totals.moved)>0,"longrun exercises actual conservative blade/rut displacement")
	var final_bodies: Array[RigidBody2D] = bodies(runtime)
	runtime.close()
	runtime.free()
	for body: RigidBody2D in final_bodies:
		expect(not is_instance_valid(body),"final longrun physical part retired")
	_finish(started)

func _finish(started: int) -> void:
	var memory := {"scope":"Godot tracked static allocations; excludes complete native allocator, process RSS and GPU",
		"samples":memory_samples.size(),"performance_pass_threshold":null}
	if not memory_samples.is_empty():
		memory["first_bytes"] = memory_samples.front()
		memory["last_bytes"] = memory_samples.back()
		memory["delta_bytes"] = memory_samples.back()-memory_samples.front()
		memory["minimum_bytes"] = memory_samples.min()
		memory["maximum_bytes"] = memory_samples.max()
	print("PIXELTANKS_LONGRUN_RESULT "+JSON.stringify({"schema":1,"checks":checks,"failures":failures,
		"semantic_ticks":semantic_ticks,"controlled_ticks":completed_control_ticks,
		"warmup_ticks":seed_ticks,"requested_controlled_ticks":RUN_TICKS,
		"extent":[EXTENT.x,EXTENT.y],"population":["excavator","excavator","mammoth","terraformer"],
		"world_and_all_bank_sand_baseline":baseline_sand,"transfer_events":transfer_totals,
		"material_full_canvas_scans":native_cargo_scan_count,
		"checkpoints":rows,"midpoint":midpoint,"step_time":distribution(step_ms),"memory":memory,
		"authored_tool_fixtures":tool_fixtures,"vehicle_selection_order":VEHICLE_ORDER,
		"deliberate_payload_release_control_tick":PAYLOAD_TICK,
		"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"scope":"actual production runtime; all machines remain physical while parked or offscreen; rendering excluded",
		"render_fps":null,"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)
