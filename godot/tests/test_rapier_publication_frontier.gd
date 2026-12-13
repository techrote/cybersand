extends SceneTree

const Owned = preload("res://scripts/rapier_owned_session.gd")
class CountedSession extends "res://scripts/rapier_owned_session.gd":
	var dynamic_refreshes := 0
	func refresh_dynamic_states() -> void:
		dynamic_refreshes += 1
		super.refresh_dynamic_states()

var checks := 0
var failures: Array[String] = []
var bodies: Array[RigidBody2D] = []
var session: RefCounted
var callback_count := 0
var refresh_deltas: Array[int] = []

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PUBLICATION_FRONTIER: " + label)

func during_contact(_other: Node) -> void:
	callback_count += 1
	# This actual query-flush callback edits both a sleeping body's pose and
	# another body's velocity. Published values must be newer than the active
	# transform batch, and include the completed callback's dynamic state.
	PhysicsServer2D.body_set_state(bodies[1].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(0.25,Vector2(180,110)))
	PhysicsServer2D.body_set_state(bodies[1].get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(4.75,-2.125))
	PhysicsServer2D.body_set_state(bodies[1].get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.625)
	PhysicsServer2D.body_set_state(bodies[1].get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,false)
	PhysicsServer2D.body_set_state(bodies[2].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(0.9,Vector2(250,150)))
	PhysicsServer2D.body_set_state(bodies[2].get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,true)

func verify_publication(label: String) -> void:
	var publication: Dictionary = session.observe()
	check(publication.step == session.manual_step_count() and publication.generation == session.generation(),
		label + " completed step and generation are exact")
	check(publication.states.size() == bodies.size()*Owned.OBSERVATION_STRIDE
		and publication.body_ids == PackedInt64Array([101,102,103]),label + " detached roster is exact")
	for slot: int in range(bodies.size()):
		var rid: RID = bodies[slot].get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var linear: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var sleeping: bool = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)
		var mass: float = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)
		var expected := PackedFloat64Array([pose.origin.x,pose.origin.y,pose.get_rotation(),linear.x,linear.y,
			angular,mass,10,10,1.0 if sleeping else 0.0])
		for field: int in range(Owned.OBSERVATION_STRIDE):
			check(absf(publication.states[slot*Owned.OBSERVATION_STRIDE+field]-expected[field]) <= 0.000001,
				"%s body %d field %d matches actual completed server state" % [label,slot,field])
	var detached: Dictionary = session.observe()
	detached.states[0] = -9000
	detached.body_ids[0] = -7
	detached["step"] = -1
	check(session.observe() == publication,label + " returned record and packed arrays cannot mutate publication")

func complete_turn(label: String) -> void:
	var previous: Dictionary = session.observe()
	var saved: Dictionary = previous.duplicate(true)
	var before: int = session.dynamic_refreshes
	var outcome: Dictionary = session.advance()
	refresh_deltas.append(session.dynamic_refreshes-before)
	check(outcome.accepted and outcome.step == previous.step+1,label + " one physical step completes")
	check(previous == saved,label + " prior detached observation survives later publication")
	verify_publication(label)

func run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	for slot: int in range(3):
		var body := RigidBody2D.new()
		body.position = Vector2(100+slot*60,100)
		body.mass = 2.0+slot
		body.gravity_scale = 0.0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(10,10)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		view.add_child(body)
		bodies.append(body)
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,slot != 0)
	bodies[0].contact_monitor = true
	bodies[0].max_contacts_reported = 4
	bodies[0].body_entered.connect(during_contact)
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(100,108)
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(40,4)
	var floor_collision := CollisionShape2D.new()
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	session = CountedSession.new()
	check(session.initialize_owned(view.world_2d.space,bodies,PackedVector2Array([Vector2(10,10),Vector2(10,10),Vector2(10,10)]),
		PackedInt64Array([101,102,103])) == OK,"owned population admits with sleeping members")
	verify_publication("initial")
	var initial: Dictionary = session.observe()
	PhysicsServer2D.body_set_state(bodies[2].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(1.125,Vector2(300,50)))
	PhysicsServer2D.body_set_state(bodies[2].get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,true)
	check(session.observe() == initial,"external pending transform cannot rewrite completed publication")
	complete_turn("sleeping external transform")
	check(session.observe().states[20] == 300 and session.observe().states[21] == 50,
		"sleeping body absent from active transform batch still publishes actual new pose")
	view.add_child(floor_body)
	PhysicsServer2D.body_set_state(bodies[0].get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(0,30))
	for index: int in range(12):
		complete_turn("contact turn %d" % index)
		if callback_count > 0: break
	check(callback_count > 0,"actual contact callback edited active and sleeping state during query flush")
	check(session.observe().states[20] == 250 and session.observe().states[21] == 150,
		"publication includes sleeping pose changed after the active transform batch")
	for index: int in range(6):
		var rid: RID = bodies[1].get_rid()
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(2+index,-0.5*index))
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.125*index)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING,index%2 == 0)
		complete_turn("sleep/wake turn %d" % index)
	var steps: int = session.manual_step_count()
	session.shutdown()
	check(session.observe().retired and session.observe().states.is_empty(),"retirement publishes exact empty roster")
	check(session.manual_step_count() == steps,"publication and retirement add no hidden step")
	var final: Dictionary = session.terrain_resource_accounting()
	check(final.unreleased.is_empty() and final.created_bodies == final.released_bodies
		and final.created_shapes == final.released_shapes,"final raw-resource accounting closes")
	view.free()
	print("RAPIER_PUBLICATION_FRONTIER ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"callback_count":callback_count,"dynamic_refreshes_per_step":refresh_deltas,
		"scope":"actual completed server state, sleeping edits, query-flush mutation and detached observations"}))
	quit(0 if failures.is_empty() else 1)
