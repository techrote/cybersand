extends SceneTree

# Two real excavators share one native World, one Rapier space and one global
# terrain command sequence. This exercises production fleet custody/persistence.
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const EXTENT := Vector2i(1024,512)
var checks: int = 0
var failures: Array[String] = []
var semantic_ticks: int = 0
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_FLEET_CARGO_FAIL: "+label)

func advance(runtime: Node, steps: int, action: Dictionary = {}) -> bool:
	var before: int = runtime.tick
	for index: int in range(steps):
		runtime.step(action,true)
		if runtime.failed: break
	semantic_ticks += runtime.tick-before
	expect(not runtime.failed,"shared mechanical step accepted: "+runtime.last_error)
	expect(runtime.tick-before==steps,"requested shared native/Rapier steps completed")
	return not runtime.failed and runtime.tick-before==steps

func material_ledger(runtime: Node) -> Dictionary:
	var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	var material_count: int = PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)
	var cargo: Dictionary = runtime.world.mechanical_cargo_state()
	var parcels: PackedInt32Array = cargo.get("parcels",PackedInt32Array())
	var held_sand: int = 0
	for index: int in range(0,parcels.size(),5):
		if parcels[index+1]==2: held_sand += 1
	return {"world_sand":material_count,"held_sand":held_sand,"total_sand":material_count+held_sand,
		"buckets":cargo.get("buckets",[]),"native_request_id":cargo.get("last_request_id",-1)}

func bank(runtime: Node, identity: int) -> Dictionary:
	for row: Dictionary in runtime.world.mechanical_cargo_state().get("buckets",[]):
		if int(row.get("bucket_id",-1))==identity: return row
	return {}

func assembly_bodies(runtime: Node) -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	for member: Dictionary in runtime.fleet:
		result.append_array(member.vehicle.bodies())
		result.append_array(member.equipment.bodies())
	return result

func seed_bucket_mouth(runtime: Node) -> bool:
	var parts: Array[RigidBody2D] = runtime.equipment.bodies()
	expect(parts.size()>=3,"selected excavator owns boom, stick and bucket")
	if parts.size()<3: return false
	var pose: Transform2D = PhysicsServer2D.body_get_state(parts[2].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var mouth: Vector2 = pose*Vector2(3.0,7.0)
	var inside: bool = Rect2(Vector2(8,8),Vector2(EXTENT)-Vector2(16,16)).has_point(mouth)
	expect(inside,"authored material bank is fully inside native extent")
	if not inside: return false
	expect(runtime.paint(Vector2i(mouth.floor()),2,7),"actual Sand authored beside the cutting mouth")
	return true

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var admitted: bool = runtime.configure({"vehicle":"excavator","architecture":"sampled",
		"environment":"articulation","extent":EXTENT,"workers":1})
	expect(admitted,"primary excavator constructed")
	if not admitted:
		runtime.free()
		_finish(started)
		return
	expect(runtime.spawn_vehicle(Definitions.entry("excavator","sampled"),Vector2(330,180)),
		"second actual excavator appended with independent cargo owner")
	expect(runtime.fleet.size()==2,"two machines retained in shared World")
	if runtime.fleet.size()!=2 or not advance(runtime,180):
		runtime.free()
		_finish(started)
		return
	expect(runtime.select_vehicle(0),"first cargo owner selected")
	if not seed_bucket_mouth(runtime):
		runtime.free()
		_finish(started)
		return
	var first_total: int = int(material_ledger(runtime).total_sand)
	if not advance(runtime,30,{"tool":true}):
		runtime.free()
		_finish(started)
		return
	var first_count: int = int(bank(runtime,1).get("remaining",0))
	expect(first_count>0,"first articulated bucket collects actual native material")
	expect(int(bank(runtime,2).get("remaining",-1))==0,"parked peer cannot receive first bucket material")
	expect(int(material_ledger(runtime).total_sand)==first_total,"first collection conserves World plus cargo")
	expect(runtime._cargo_consistent(),"first native receipt agrees with actual equipment mass/count")
	expect(runtime.select_vehicle(1),"second cargo owner selected")
	if not seed_bucket_mouth(runtime):
		runtime.free()
		_finish(started)
		return
	var total: int = int(material_ledger(runtime).total_sand)
	if not advance(runtime,30,{"tool":true}):
		runtime.free()
		_finish(started)
		return
	var second_count: int = int(bank(runtime,2).get("remaining",0))
	expect(second_count>0,"second articulated bucket collects under its own local request sequence")
	expect(int(bank(runtime,1).get("remaining",-1))==first_count,"selection and peer operation preserve first cargo")
	expect(int(material_ledger(runtime).total_sand)==total and runtime._cargo_consistent(),
		"two native cargo owners and actual equipment masses remain consistent")
	rows.append({"case":"both_loaded","ledger":material_ledger(runtime),"body_count":runtime.observation().body_count})

	# Replaying the selected equipment-local identity must be stopped before a
	# fresh global native identity could release a second set of real cells.
	var equipment_view: Dictionary = runtime.equipment.refresh_observation()
	var last_receipt: Dictionary = equipment_view.get("last_material_receipt",{})
	var local_identity: int = int(last_receipt.get("equipment_request_id",0))
	var cargo_before: Dictionary = runtime.world.mechanical_cargo_state()
	var native_identity: int = int(cargo_before.last_request_id)
	expect(local_identity>0,"actual selected equipment receipt retains local identity")
	var replay: Array[Dictionary] = runtime.terrain.apply_requests([{"kind":"release",
		"origin":Vector2i(800,100),"radius":4,"max_cells":16,"bucket_id":2,"request_id":local_identity}])
	expect(replay.size()==1 and str(replay[0].get("reason",""))=="stale_equipment_request",
		"actual fleet request replay refused before native transfer")
	var cargo_after: Dictionary = runtime.world.mechanical_cargo_state()
	expect(cargo_after.parcels==cargo_before.parcels and int(cargo_after.last_request_id)==native_identity,
		"replay retains every exact parcel and native command identity")

	runtime.set_paused(true)
	var path: String = "user://pixeltanks-tests/fleet-cargo.pxt"
	var save: Dictionary = Persistence.save(runtime,path)
	expect(bool(save.get("ok",false)),"two loaded machines saved in one continuation")
	var old_bodies: Array[RigidBody2D] = assembly_bodies(runtime)
	var loaded_tick: int = runtime.tick
	var old_body_count: int = old_bodies.size()
	var reopened: Dictionary = Persistence.restore(runtime,path)
	expect(bool(reopened.get("ok",false)),"two loaded machines reopen: "+str(reopened.get("reason","accepted")))
	if not bool(reopened.get("ok",false)):
		runtime.free()
		_finish(started)
		return
	expect(runtime.fleet.size()==2 and runtime.selected_vehicle==1 and runtime.tick==loaded_tick,
		"fleet, selected owner and semantic clock restored")
	expect(assembly_bodies(runtime).size()==old_body_count,"loaded restoration recreates each physical part once")
	for body: RigidBody2D in old_bodies:
		expect(not is_instance_valid(body),"previous physical owner retired during adoption")
	expect(int(bank(runtime,1).get("remaining",-1))==first_count and
		int(bank(runtime,2).get("remaining",-1))==second_count and runtime._cargo_consistent(),
		"both restored native buckets agree with actual equipment")
	expect(int(material_ledger(runtime).total_sand)==total,"loaded fleet continuation conserves complete Sand custody")
	var retained: Dictionary = runtime.capture_state()
	var child_count: int = runtime.get_child_count()
	var invalid: Dictionary = retained.duplicate(true)
	invalid.fleet_extra[0].equipment.bucket_mass = float(invalid.fleet_extra[0].equipment.bucket_mass)+0.025
	expect(not runtime.restore_state(invalid),"second machine cargo mismatch refuses whole candidate")
	expect(runtime.capture_state().native==retained.native and runtime.get_child_count()==child_count and
		runtime.world.mechanical_cargo_state().parcels==cargo_after.parcels and runtime._cargo_consistent(),
		"malformed peer cargo preserves live World and retires candidate ownership")

	expect(runtime.select_vehicle(0),"first owner selected after fresh reconstruction")
	if not advance(runtime,120,{"equipment_axis":Vector3(-0.4,0.3,-0.2)}) or not advance(runtime,120,{"dump":true}):
		runtime.free()
		_finish(started)
		return
	expect(int(bank(runtime,1).get("remaining",first_count))<first_count,
		"first loaded bucket releases actual grains through runtime equipment")
	expect(int(bank(runtime,2).get("remaining",-1))==second_count,
		"first owner release never spends parked peer cargo")
	expect(int(material_ledger(runtime).total_sand)==total and runtime._cargo_consistent(),
		"first release preserves shared native/equipment custody")
	expect(runtime.select_vehicle(1),"second owner selected for unloading")
	if not advance(runtime,120,{"equipment_axis":Vector3(-0.4,0.3,-0.2)}) or not advance(runtime,120,{"dump":true}):
		runtime.free()
		_finish(started)
		return
	expect(int(bank(runtime,2).get("remaining",second_count))<second_count,
		"second loaded bucket releases through its newly reconstructed local sequence")
	expect(int(material_ledger(runtime).total_sand)==total and runtime._cargo_consistent(),
		"both unloading operations conserve complete World plus native cargo")
	rows.append({"case":"after_reopen_and_unload","ledger":material_ledger(runtime),
		"body_count":runtime.observation().body_count,"tick":runtime.tick})
	var final_bodies: Array[RigidBody2D] = assembly_bodies(runtime)
	runtime.close()
	runtime.free()
	for body: RigidBody2D in final_bodies:
		expect(not is_instance_valid(body),"final fleet part retired without orphaned physical owner")
	_finish(started)

func _finish(started: int) -> void:
	print("PIXELTANKS_FLEET_CARGO_RESULT "+JSON.stringify({"schema":1,"checks":checks,
		"failures":failures,"semantic_ticks":semantic_ticks,"rows":rows,
		"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"scope":"actual shared native World, Rapier excavators, terrain facade and runtime continuation"}))
	quit(0 if failures.is_empty() else 1)
