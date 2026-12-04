extends "res://tests/test_workbench_salva_session.gd"

# Selected addon convenience forces are immediate impulses over the PROJECT
# tick duration. Match them across subdivision without replaying commands.
func command_case(segments: int) -> Dictionary:
	fresh()
	var actor := RigidBody2D.new()
	actor.position = Vector2(100,100)
	actor.mass = 2.0
	actor.inertia = 3.0
	actor.gravity_scale = 0.0
	actor.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	actor.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	actor.linear_damp = 0.0
	actor.angular_damp = 0.0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8,8)
	collision.shape = shape
	actor.add_child(collision)
	board.add_child(actor)
	var members: Array[Dictionary] = [{"logical_id":1,"node":actor,"size":Vector2(8,8),"geometry_revision":0}]
	check(owner.reconcile_members(owner.generation(),owner.roster_status().roster_revision,members).accepted,"force specimen enters sole cohort")
	check(owner.set_fluid_step_segments(get_instance_id(),segments),"bounded segment requirement")
	var commands: Array[Dictionary] = [
		{"kind":"force","body_id":1,"force":Vector2(120,0),"torque":60.0},
		{"kind":"force_at","body_id":1,"force":Vector2(120,0),"offset":Vector2(0,2)},
		{"kind":"impulse","body_id":1,"impulse":Vector2(2,0),"torque":1.0}]
	var observations: Array[Dictionary] = []
	for index: int in range(commands.size()):
		var request := {"generation":owner.generation(),"roster_revision":owner.roster_status().roster_revision,"sequence":index+1,
			"target_step":owner.manual_step_count()+1,"commands":[commands[index]]}
		check(owner.submit_commands(request).accepted,"force or impulse command admitted once")
		check(fluid.before_step(generation,revision).accepted,"empty-fluid companion preserves other segment claim")
		check(owner.advance().accepted,"shared interval advanced")
		check(fluid.after_step(generation).accepted,"completed interval publication")
		check(owner.command_status().published_sequence==index+1,"command consumption exactly once")
		check(owner.solver_segment_count()==(index+1)*segments,"explicit backend call count")
		observations.append({"linear":PhysicsServer2D.body_get_state(actor.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			"angular":PhysicsServer2D.body_get_state(actor.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
			"pose":PhysicsServer2D.body_get_state(actor.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)})
	var result := {"segments":segments,"observations":observations,"duration":fluid.telemetry().advanced_seconds}
	close_fixture()
	return result

func run() -> void:
	var controls: Array[Dictionary] = []
	for segments: int in [1,4,8]: controls.append(command_case(segments))
	var reference: Array = controls[0].observations
	check((reference[0].linear as Vector2).distance_to(Vector2(1,0))<0.0001,"force uses complete 1/60 impulse duration")
	check(absf(float(reference[0].angular)-1.0/3.0)<0.0001,"torque uses complete 1/60 impulse duration")
	for candidate: Dictionary in controls:
		check(absf(float(candidate.duration)-0.05)<0.000001,"three intervals retain actual elapsed time")
		for index: int in range(reference.size()):
			var actual: Dictionary = candidate.observations[index]
			check((actual.linear as Vector2).distance_to(reference[index].linear)<0.0001,"force/impulse linear effect invariant across segments")
			check(absf(float(actual.angular)-float(reference[index].angular))<0.0001,"force_at/torque effect invariant across segments")
	print("WORKBENCH_SALVA_FORCE_SEGMENTS ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"controls":controls}))
	quit(0 if failures.is_empty() else 1)
