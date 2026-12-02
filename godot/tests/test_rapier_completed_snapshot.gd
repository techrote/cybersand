extends SceneTree

const Owned = preload("res://scripts/rapier_owned_session.gd")
const SERVER = &"RapierPhysicsServer2D"
class FaultOwner extends "res://scripts/rapier_owned_session.gd":
	var fault := ""
	func _read_completed_snapshot() -> Variant:
		var value: Dictionary = super._read_completed_snapshot()
		match fault:
			"count": value.masses = PackedFloat32Array()
			"nonfinite": value.angular[0] = INF
			"wrong_type": value.linear = "invalid"
			"refused": value.accepted = false
			"wrong_schema": value.schema = 2
			"untyped": value.transforms = []
		return value

var checks := 0
var failures: Array[String] = []
var fault_rows: Array = []

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("COMPLETED_SNAPSHOT: " + label)

func fixture(count: int) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var bodies: Array[RigidBody2D] = []
	var rids: Array[RID] = []
	for index: int in range(count):
		var body := RigidBody2D.new()
		body.position = Vector2(50+index*30,70)
		body.rotation = float(index)*0.03125
		body.mass = float(index+2)
		body.gravity_scale = 0.0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8,8)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		view.add_child(body)
		bodies.append(body)
		rids.append(body.get_rid())
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(index,0.25*index))
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.0625*index)
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,index%2 == 1)
	return {"view":view,"space":view.world_2d.space,"bodies":bodies,"rids":rids}

func snapshot(space: RID, rids: Array[RID]) -> Dictionary:
	return ClassDB.class_call_static(SERVER,&"space_get_bodies_snapshot",space,rids)

func verify(value: Dictionary, rids: Array[RID], label: String) -> void:
	check(value.get("accepted",false),label+" admitted")
	if not value.get("accepted",false): return
	for index: int in range(rids.size()):
		var rid: RID = rids[index]
		check(value.transforms[index] == PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM),label+" transform")
		check(value.linear[index] == PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),label+" linear")
		check(value.angular[index] == PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),label+" angular")
		check(value.masses[index] == PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),label+" authored mass")
		check(value.sleeping[index] == PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),label+" sleep")

func refuse(space: RID, rids: Array[RID], reason: String) -> void:
	var value: Dictionary = snapshot(space,rids)
	check(value.get("accepted") == false and value.get("reason") == reason,"whole batch refuses "+reason)
	check(not value.has("transforms") and not value.has("linear"),"refusal exposes no partial arrays")

func fault_case(kind: String) -> void:
	var f: Dictionary = fixture(4)
	var owner := FaultOwner.new()
	var sizes := PackedVector2Array([Vector2(8,8),Vector2(8,8),Vector2(8,8),Vector2(8,8)])
	owner.fault = kind
	check(owner.initialize(f.space,f.bodies,sizes) == ERR_INVALID_DATA,kind+" initialization refuses")
	check(not owner.is_initialized() and get_meta(Owned.LEASES_META,{}).is_empty(),kind+" failed initialization owns no lease")
	var failed_resources: Dictionary = owner.terrain_resource_accounting()
	check(failed_resources.unreleased.is_empty() and failed_resources.created_bodies==failed_resources.released_bodies,kind+" failed initialization retires its raw terrain")
	owner.fault = ""
	check(owner.initialize(f.space,f.bodies,sizes) == OK,kind+" healthy retry initializes")
	check(owner.completed_snapshot_statistics().enabled,kind+" actual batch enabled")
	check(owner.advance().accepted,kind+" healthy step completes")
	var before: int = owner.manual_step_count()
	var pose: Transform2D = PhysicsServer2D.body_get_state(f.rids[0],PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(owner.submit_commands({"generation":owner.generation(),"sequence":1,"target_step":before+1,
		"commands":[{"kind":"velocity","body_id":1,"linear":Vector2(12,0),"angular":0.0}]}).accepted,kind+" command admitted")
	owner.fault = kind
	var result: Dictionary = owner.advance()
	check(result.get("accepted") == false and result.get("advanced") == true and result.get("phase")=="quarantined",kind+" completed failure is explicit")
	check(owner.manual_step_count()==before+1 and owner.observe().retired,kind+" actual step retained and publication retired")
	var after: Transform2D = PhysicsServer2D.body_get_state(f.rids[0],PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(absf(after.origin.x-pose.origin.x-0.2)<0.00001,kind+" exactly one real physical turn occurred")
	check(not owner.advance().accepted and owner.manual_step_count()==before+1,kind+" no silent retry after quarantine")
	check(get_meta(Owned.LEASES_META,{}).is_empty(),kind+" lease retired")
	fault_rows.append({"kind":kind,"outcome":result,"resources":owner.terrain_resource_accounting()})
	f.view.free()

func run() -> void:
	check(ClassDB.class_has_method(SERVER,&"space_get_bodies_snapshot"),"built addon exposes the exact snapshot method")
	if not failures.is_empty(): finish(); return
	var f: Dictionary = fixture(32)
	var other: Dictionary = fixture(1)
	var original: Dictionary = snapshot(f.space,f.rids)
	verify(original,f.rids,"original")
	var saved: Dictionary = original.duplicate(true)
	var reverse: Array[RID] = f.rids.duplicate()
	reverse.reverse()
	verify(snapshot(f.space,reverse),reverse,"ordered reverse")
	for index: int in range(f.rids.size()):
		PhysicsServer2D.body_set_param(f.rids[index],PhysicsServer2D.BODY_PARAM_MASS,float(index+4))
		PhysicsServer2D.body_set_state(f.rids[index],PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.25,Vector2(index*30,120)))
	verify(snapshot(f.space,f.rids),f.rids,"immediate sleeping and mass edits")
	check(original == saved,"prior batch survives later reads and actual edits")
	original.transforms[0] = Transform2D.IDENTITY
	original.linear[0] = Vector2(9999,9999)
	verify(snapshot(f.space,f.rids),f.rids,"detached mutation")
	refuse(RID(),f.rids,"space")
	refuse(f.space,[f.rids[0],other.rids[0]],"membership")
	refuse(f.space,[f.rids[0],f.rids[0]],"duplicate")
	refuse(f.space,[f.rids[0],RID()],"body")
	var area: RID = PhysicsServer2D.area_create()
	refuse(f.space,[f.rids[0],area],"body")
	PhysicsServer2D.free_rid(area)
	var retired: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.free_rid(retired)
	refuse(f.space,[f.rids[0],retired],"body")
	var over: Array[RID] = []
	over.resize(4097)
	over.fill(f.rids[0])
	refuse(f.space,over,"capacity")
	check(snapshot(f.space,[]).accepted,"empty request is bounded and ordered")
	var thread := Thread.new()
	check(thread.start(func() -> Dictionary: return snapshot(f.space,f.rids))==OK,"foreign thread starts")
	var foreign: Dictionary = thread.wait_to_finish()
	check(foreign.get("accepted")==false and foreign.get("reason")=="owner_thread","foreign thread refuses before physics state access")
	f.view.free()
	other.view.free()
	for kind: String in ["count","nonfinite","wrong_type","refused","wrong_schema","untyped"]: fault_case(kind)
	finish()

func finish() -> void:
	print("RAPIER_COMPLETED_SNAPSHOT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"faults":fault_rows,
		"scope":"actual same-space complete body snapshot, no integration side effect, detached values and fail-whole-batch retirement"}))
	quit(0 if failures.is_empty() else 1)
