extends SceneTree

const Owned = preload("res://scripts/rapier_owned_session.gd")
class FaultyBatch extends "res://scripts/rapier_owned_session.gd":
	var fault: String = ""
	func _read_completed_transforms() -> Array:
		var poses: Array = super._read_completed_transforms()
		if fault == "short": poses.pop_back()
		elif fault == "nonfinite": poses[0] = Transform2D(0, Vector2(INF, 0))
		elif fault == "wrong_type": return [Vector2.ZERO, poses[1]]
		return poses

var checks: int = 0
var failures: Array[String] = []
func _initialize() -> void: run.call_deferred()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("BATCH_PUBLICATION: " + label)

func run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var bodies: Array[RigidBody2D] = []
	for index: int in range(2):
		var body := RigidBody2D.new()
		body.position = Vector2(50+50*index, 40)
		body.gravity_scale = 0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8, 6)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		body.add_child(collider)
		view.add_child(body)
		bodies.append(body)
	var sizes := PackedVector2Array([Vector2(8,6), Vector2(8,6)])
	var ids := PackedInt64Array([71,29])
	var world: RID = view.world_2d.space
	for fault: String in ["short", "nonfinite", "wrong_type"]:
		var initial := FaultyBatch.new()
		initial.fault = fault
		check(initial.initialize_owned(world,bodies,sizes,ids)==ERR_INVALID_DATA, fault+" initial incomplete publication refuses")
		check(not initial.is_initialized() and initial.observe().retired, fault+" failed initial owner retires")
		check(not initial.outcome().get("advanced",true) and initial.outcome().get("reason","")=="publication_incomplete", fault+" initial refusal reports no integration")
		check(not get_meta(Owned.LEASES_META,{}).has(world.get_id()), fault+" initialization releases lease")
		initial.fault = ""
		check(initial.initialize_owned(world,bodies,sizes,ids)==OK, fault+" retired owner may reinitialize")
		var generation: int = initial.generation()
		PhysicsServer2D.body_set_state(bodies[1].get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,true)
		check(initial.advance().accepted, fault+" ordinary complete batch advances")
		var observation: Dictionary = initial.observe()
		check(observation.body_ids==ids and observation.states.size()==20, fault+" supplied identity order remains exact")
		for index: int in range(2):
			var pose: Transform2D = PhysicsServer2D.body_get_state(bodies[index].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			check(Vector2(observation.states[index*10],observation.states[index*10+1])==pose.origin, fault+" actual per-body oracle agrees")
		var before: Transform2D = PhysicsServer2D.body_get_state(bodies[0].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		check(initial.submit_commands({"generation":generation,"sequence":1,"target_step":2,
			"commands":[{"kind":"velocity","body_id":71,"linear":Vector2(60,0),"angular":0.0}]}).accepted,
			fault+" command is admitted before injected publication loss")
		initial.fault = fault
		var result: Dictionary = initial.advance()
		var after: Transform2D = PhysicsServer2D.body_get_state(bodies[0].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		check(not result.accepted and result.reason=="publication_incomplete" and result.advanced and result.step==2,
			fault+" poststep refusal reports the integration that actually happened")
		check(after.origin.x>before.origin.x+0.9, fault+" completed physical motion is not concealed")
		check(not initial.is_initialized() and initial.observe().retired and initial.observe().states.is_empty(),
			fault+" incomplete completed cohort is quarantined and never published")
		check(not initial.submit_commands({}).accepted and not initial.advance().accepted, fault+" failed cohort cannot continue")
		check(not get_meta(Owned.LEASES_META,{}).has(world.get_id()), fault+" failed completed owner releases lease")
		var replacement := Owned.new()
		check(replacement.initialize_owned(world,bodies,sizes,ids)==OK and replacement.generation()>generation,
			fault+" successor gets new fenced generation")
		check(replacement.advance().accepted, fault+" successor continues real mechanics")
		replacement.shutdown()
	view.free()
	check(get_meta(Owned.LEASES_META,{}).is_empty(), "all leases retire")
	print("RAPIER_BATCH_PUBLICATION ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"scope":"actual ordered batch oracle; incomplete/invalid delivery before and after integration; retirement and continuation"}))
	quit(0 if failures.is_empty() else 1)
