extends "res://backend_probe_base.gd"

# Independent spaces deliberately use matching local Rapier body-slot order.
# A RID's World identity is part of its identity, even when handle slots match.
const DT := 1.0 / 60.0

func pair_impulse(a: RID, b: RID) -> Array:
	var value: Vector2 = ClassDB.class_call_static(SERVER, &"bodies_get_contact_impulse", a, b)
	return [value.x, value.y]

func specimen(cycle: int) -> Dictionary:
	config = {"friction":0.0,"restitution":0.0,"can_sleep":false}
	var first := make_space(0.0)
	var wall_a := body(rectangle(Vector2(0.5,16.0)),Vector2(128.0,0.0),false)
	var mass_a := float(cycle + 1)
	var a := body(rectangle(Vector2.ONE),Vector2(125.0,0.0),true,mass_a)
	PhysicsServer2D.body_set_state(a,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(120.0,0.0))
	var before_a := state_of(a)
	step(DT)
	var completed_a := state_of(a)
	var second := make_space(0.0)
	var wall_b := body(rectangle(Vector2(0.5,16.0)),Vector2(128.0,0.0),false)
	var mass_b := float(cycle + 2)
	var b := body(rectangle(Vector2.ONE),Vector2(125.0,0.0),true,mass_b)
	PhysicsServer2D.body_set_state(b,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(240.0,0.0))
	var before_b := state_of(b)
	step(DT)
	var completed_b := state_of(b)
	var manager := make_manager()
	space = first
	var snapshot_a := export_bytes(manager)
	space = second
	var snapshot_b := export_bytes(manager)
	var local := [pair_impulse(a,wall_a),pair_impulse(wall_a,a),pair_impulse(b,wall_b),pair_impulse(wall_b,b)]
	var foreign := [pair_impulse(a,wall_b),pair_impulse(wall_b,a),pair_impulse(b,wall_a),pair_impulse(wall_a,b)]
	var repeated := [pair_impulse(a,wall_b),pair_impulse(wall_b,a),pair_impulse(b,wall_a),pair_impulse(wall_a,b)]
	space = first
	var unchanged_a := snapshot_a == export_bytes(manager)
	space = second
	var unchanged_b := snapshot_b == export_bytes(manager)
	var states_unchanged := completed_a == state_of(a) and completed_b == state_of(b)
	# Removing and reinserting a foreign body's local handle must not make it a
	# valid member of the first World. No additional physical step is performed.
	PhysicsServer2D.body_set_space(wall_b,RID())
	var detached := pair_impulse(a,wall_b)
	PhysicsServer2D.body_set_space(wall_b,second)
	var reattached := pair_impulse(a,wall_b)
	var memberships := PhysicsServer2D.body_get_space(a) == first and PhysicsServer2D.body_get_space(b) == second and PhysicsServer2D.body_get_space(wall_b) == second
	manager.get_parent().free()
	cleanup()
	PhysicsServer2D.free_rid(first)
	return {"cycle":cycle,"mass_a":mass_a,"mass_b":mass_b,"before_a":before_a,"before_b":before_b,
		"completed_a":completed_a,"completed_b":completed_b,"local":local,"foreign":foreign,
		"repeated":repeated,"detached":detached,"reattached":reattached,"memberships":memberships,
		"snapshots_unchanged":unchanged_a and unchanged_b,"snapshot_bytes":[snapshot_a.size(),snapshot_b.size()],
		"states_unchanged":states_unchanged,"manual_steps":2,"retired_resources":resources.size(),"retired_space":not space.is_valid()}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var cases: Array = []
	for cycle in range(6):
		cases.append(specimen(cycle))
	var report := {"schema":"rapier-contact-space-isolation/v1","cases":cases,"failures":failures,
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),"fixture_sha256":FileAccess.get_sha256(get_script().resource_path)}
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify(report))
	file.close()
	print("CONTACT_SPACE_ISOLATION ",JSON.stringify({"cases":cases.size(),"failures":failures}))
	quit(0 if failures.is_empty() else 1)
