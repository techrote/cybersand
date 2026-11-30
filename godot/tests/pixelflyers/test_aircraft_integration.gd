extends SceneTree
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
var failures: Array[String] = []
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	for model: String in Aircraft.ids():
		var state := Aircraft.initial_state(model)
		check(not state.is_empty(),model+" native initial structure")
		check(Aircraft.validate_state(state,model).is_empty(),model+" strict state validation")
		var setup := Setup.fresh(PackedInt32Array(),Vector2i(1024,1024))
		setup.actors = [Setup.instance(model,1,Vector2(300,300))]
		setup.next_id = 2
		setup.sandbox_capacity = {"version":1,"logical_limit":16,"body_limit":128,"proxy_limit":512}
		var definitions := Setup.physical_definitions(setup)
		check(Session.valid_definitions(definitions),model+" Workbench admission")
		var session := Session.new()
		owner.add_child(session)
		var configured := session.configure(definitions,owner.get_world_2d().space,1)
		check(configured,model+" actual physical session: "+session.last_error)
		if configured:
			check(session.submit_workbench_action(1,{"pixelflyers":{"thrust":0.5,"pump":true}},{"q":false,"e":false,"s":false,"boost":false},false),model+" command admission")
			session.advance(1.0/60.0)
			var sample := session.pack_workbench_sample()
			check(not sample.is_empty() and sample.pixelflyers.size()==1,model+" copied native transfer")
			session.bridge.step()
			session.complete_step()
			var view := session.observation(0)
			check(view.has("pixelflyers") and str(view.fault).is_empty(),model+" actual step and telemetry")
			check(view.pixelflyers.forces.gravity_multiplier==2.0,model+" effective gravity")
			check(not session.render_parts().is_empty(),model+" actual material render geometry")
			session.close()
		session.free()
	owner.free()
	print(JSON.stringify({"checks":checks,"failures":failures,"scope":"actual Workbench Session/Rapier + native aircraft owner; cellular World qualified separately"}))
	quit(0 if failures.is_empty() else 1)
