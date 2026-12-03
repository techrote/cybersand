extends SceneTree

const Interval = preload("res://scripts/mechanical_interval_session.gd")
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []

class RetiringPayload:
	extends "res://scripts/mechanical_interval_session.gd"
	func _native_segment_payload(_observation: Dictionary) -> Dictionary:
		shutdown()
		return {"poses": [], "workbench_sample": {}}

class InvalidPayload:
	extends "res://scripts/mechanical_interval_session.gd"
	func _native_segment_payload(_observation: Dictionary) -> Dictionary:
		return {"poses": "invalid", "workbench_sample": {}}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok

func fixture(owner: RefCounted = null) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent": Vector2i(128,128), "workbench": true, "workers": 1}), "actual native World construction")
	if owner == null:
		owner = Interval.new()
	var empty: Array[RigidBody2D] = []
	check(owner.initialize_cohort(view.world_2d.space, empty, PackedVector2Array(), PackedInt64Array()) == OK, "empty mechanical owner construction")
	check(owner.bind_native_world(world).accepted, "actual native owner binding")
	check(not owner.advance().accepted and not world.simulation_tick(), "both uncoordinated advancement routes refuse")
	return {"owner": owner, "view": view, "world": world}

func body(value: Dictionary, sleeping: bool = false) -> RigidBody2D:
	var node := RigidBody2D.new()
	node.position = Vector2(40,40)
	node.mass = 2.0
	node.inertia = 5.0
	node.gravity_scale = 0.0
	node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.linear_damp = 0.0
	node.angular_damp = 0.0
	node.collision_layer = 0
	node.collision_mask = 0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4,4)
	collision.shape = shape
	node.add_child(collision)
	value.view.add_child(node)
	PhysicsServer2D.body_set_state(node.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,sleeping)
	return node

func member(node: RigidBody2D, revision: int = 0, size: Vector2 = Vector2(4,4)) -> Dictionary:
	return {"logical_id":77,"node":node,"geometry_revision":revision,"size":size}

func reconcile(owner: RefCounted, rows: Array[Dictionary]) -> Dictionary:
	return owner.reconcile_members(owner.generation(),owner.roster_status().roster_revision,rows)

func command(owner: RefCounted, kind: String, vector: Vector2) -> Dictionary:
	var operation: Dictionary = {"kind":kind,"body_id":77,"torque":0.0}
	operation[kind] = vector
	var status: Dictionary = owner.command_status()
	return {"generation":owner.generation(),"roster_revision":status.roster_revision,
		"sequence":status.accepted_sequence+1,"target_step":owner.next_step(),"commands":[operation]}

func segment(value: Dictionary) -> bool:
	if not check(value.owner.prepare_segment().accepted,"actual ordered native preparation"):
		return false
	return check(value.owner.advance_segment().accepted,"sole owner advances and native confirms")

func finish(value: Dictionary, remaining: int) -> void:
	for index: int in range(remaining):
		if not segment(value):
			return
	check(value.owner.complete_interval().accepted,"aggregate duration completes one native tick")

func close(value: Dictionary) -> void:
	value.owner.shutdown()
	check(not value.owner.interval_status().native_reference_held,"retirement releases native World reference")
	check(not value.world.simulation_tick(),"retired native World held until replacement")
	check(value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),"ordinary explicit World replacement")
	check(value.world.simulation_tick(),"replacement World continues normally")
	value.view.free()

func cancellation_case() -> void:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	check(reconcile(owner,[member(body(value))]).accepted,"cancel cohort admitted")
	check(owner.submit_commands(command(owner,"impulse",Vector2(100,0))).accepted,"cancel candidate queued")
	check(owner.begin_interval(4).accepted and owner.prepare_segment().accepted,"cancel candidate prepared")
	check(owner.cancel_interval().accepted,"unconsumed native/mechanical interval cancels")
	var status: Dictionary = owner.command_status()
	check(status.accepted_sequence == 1 and status.cancelled_sequence == 1 and status.settled_sequence == 1 and status.dispatched_sequence == 0 and status.published_sequence == 0,"cancel settles without fictitious delivery")
	check(owner.observe().states[3] == 0.0 and value.world.get_tick_index() == 0,"cancel invents no motion or time")
	check(owner.submit_commands(command(owner,"impulse",Vector2(4,0))).accepted,"next command follows cancelled sequence")
	check(owner.begin_interval(2).accepted,"new interval follows cancellation")
	finish(value,2)
	check(absf(owner.observe().states[3]-2.0)<1e-6 and owner.command_status().dispatched_sequence == 2,"only replacement command delivered")
	records.append({"case":"cancel_unconsumed","status":owner.command_status(),"interval":owner.interval_status()})
	close(value)

func dynamic_case() -> void:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	check(owner.begin_interval(4).accepted and segment(value),"empty population consumes first segment")
	var node: RigidBody2D = body(value,true)
	check(reconcile(owner,[member(node)]).accepted,"sleeping body joins between segments")
	check(owner.prepare_segment().accepted,"new roster preparation")
	check(owner.submit_commands(command(owner,"force",Vector2(120,0))).accepted,"prepared-segment force queued")
	check(owner.advance_segment().accepted,"new body participates")
	check(absf(owner.observe().states[3]-0.25)<1e-6,"force consumes only one segment duration")
	var pose: Transform2D = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(reconcile(owner,[]).accepted,"body retires before next segment")
	finish(value,2)
	check(not PhysicsServer2D.body_get_space(node.get_rid()).is_valid() and PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)==pose,"retired body absent for remaining interval")
	records.append({"case":"dynamic_empty_admit_retire","status":owner.interval_status()})
	close(value)

func geometry_case() -> void:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	var node: RigidBody2D = body(value)
	check(reconcile(owner,[member(node)]).accepted,"geometry cohort admitted")
	check(owner.submit_commands(command(owner,"force",Vector2(120,0))).accepted,"original geometry sustained load queued")
	check(owner.begin_interval(4).accepted and segment(value),"original geometry consumes one share")
	(node.get_child(0) as CollisionShape2D).shape.size = Vector2(8,4)
	check(not reconcile(owner,[member(node,0,Vector2(8,4))]).accepted,"stale geometry refused")
	check(reconcile(owner,[member(node,1,Vector2(8,4))]).accepted,"fresh geometry restores continuation")
	finish(value,3)
	check(absf(owner.observe().states[3]-0.25)<1e-6 and owner.interval_status().cancelled_sustained_loads == 1,"old load not transferred to replacement geometry")
	records.append({"case":"geometry_load_cancellation","status":owner.interval_status()})
	close(value)

func partial_case(mode: String) -> void:
	var supplied: RefCounted = null
	if mode == "payload_retire":
		supplied = RetiringPayload.new()
	elif mode == "payload_invalid":
		supplied = InvalidPayload.new()
	var value: Dictionary = fixture(supplied)
	var owner: RefCounted = value.owner
	check(owner.begin_interval(4).accepted and owner.prepare_segment().accepted,"partial interval prepared")
	var outcome: Dictionary = owner.advance_segment()
	if mode == "cancel_after_segment":
		check(outcome.accepted,"partial consumed segment received")
		outcome = owner.cancel_interval()
	check(not outcome.accepted and outcome.get("partial",false),"irreversible progress returns explicit partial disposition")
	check(owner.manual_step_count() == 1 and absf(owner.interval_status().consumed_delta-1.0/240.0)<1e-12,"retirement/error preserves consumed time")
	check(value.world.get_tick_index() == 0 and not owner.begin_interval(1).accepted and not owner.advance().accepted,"partial failure cannot restart clocks")
	records.append({"case":mode,"outcome":outcome,"native":value.world.mechanical_interval_status()})
	close(value)

func native_commit_before_mechanics() -> void:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	check(owner.begin_interval(2).accepted,"native-only effect interval begins")
	check(value.world.diagnostic_fill_rect(Vector2i(40,40),Vector2i(1,1),1),"actual native material commits at Ready boundary")
	check(value.world.stored_material_at(40,40) == 1 and value.world.get_tick_index() == 0,"native material exists without semantic time advancement")
	var result: Dictionary = owner.cancel_interval()
	check(not result.accepted and result.get("partial",false),"native commitment produces partial disposition before first solver segment")
	var status: Dictionary = owner.interval_status()
	check(status.phase == "fault" and status.native_effects_committed and status.consumed_delta == 0.0
		and status.native_consumed_delta == 0.0 and owner.manual_step_count() == 0,"material effects and zero consumed time remain separately truthful")
	check(value.world.stored_material_at(40,40) == 1,"cancellation does not roll back committed native matter")
	check(not owner.begin_interval(2).accepted and not owner.advance().accepted,"native-only partial interval requires explicit replacement")
	records.append({"case":"native_commit_before_mechanics","result":result,"native":value.world.mechanical_interval_status()})
	close(value)


func run() -> void:
	cancellation_case()
	native_commit_before_mechanics()
	dynamic_case()
	geometry_case()
	for mode: String in ["cancel_after_segment","payload_invalid","payload_retire"]:
		partial_case(mode)
	await process_frame
	await process_frame
	check((get_meta(Interval.LEASES_META,{}) as Dictionary).is_empty(),"all owner/space lifetimes complete")
	print("MECHANICAL_INTERVAL_LIFECYCLE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"scope":"actual native intervals, material-only commitment cancellation and selected-backend cohorts; coherent-body coupling qualified separately"}))
	quit(0 if failures.is_empty() else 1)
