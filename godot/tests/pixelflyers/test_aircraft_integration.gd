extends SceneTree
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
const Rig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const InputLifecycle = preload("res://tests/pixelflyers/input_lifecycle_fixture.gd")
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
			# Current native preparation compares this separate legacy physical
			# packet against the rigid origin; the compound sample carries COM.
			var bootstrap := session.bridge.pack_body_states()
			var initial_pose: Transform2D = PhysicsServer2D.body_get_state(session.bodies()[0].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			check(bootstrap.size()==11 and Vector2(bootstrap[1],bootstrap[2]).is_equal_approx(initial_pose.origin),model+" current physical bootstrap retains rigid origin rather than custom COM")
			check(not bool(PhysicsServer2D.body_get_state(session.bodies()[0].get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)),model+" newly created aircraft is awake before its first physical step")
			check(Vector2(PhysicsServer2D.body_get_state(session.bodies()[0].get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).is_equal_approx(Vector2(float(Aircraft.record(model).speed),0.0)),model+" owner acquisition preserves authored launch motion")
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
			var before := session.capture_aircraft_state(1)
			var retuned := before.duplicate(true)
			retuned.flight.max_thrust = float(retuned.flight.max_thrust)+1.0
			check(not session.retune_pixelflyers(1,retuned).is_empty(),model+" rejects retune outside pause boundary")
			session.set_suspended(true)
			var body: RigidBody2D = session.bodies()[0]
			var identity := body.get_rid()
			var mass := body.mass
			var pose: Transform2D = PhysicsServer2D.body_get_state(identity,PhysicsServer2D.BODY_STATE_TRANSFORM)
			check(session.retune_pixelflyers(1,retuned).is_empty(),model+" applies validated live flight parameters")
			var after := session.capture_aircraft_state(1)
			check(after.flight.max_thrust==retuned.flight.max_thrust and after.payload==before.payload and after.structure==before.structure,model+" retune preserves exact owned material and cargo")
			check(body.get_rid()==identity and body.mass==mass and PhysicsServer2D.body_get_state(identity,PhysicsServer2D.BODY_STATE_TRANSFORM)==pose,model+" retune preserves actual body, mass and pose")
			var invalid := after.duplicate(true)
			invalid.ballast += 1.0
			check(not session.retune_pixelflyers(1,invalid).is_empty() and session.capture_aircraft_state(1)==after,model+" live retune refuses untransacted mass change")
			session.close()
		session.free()
	contact_receipt_replay(owner)
	owner.free()
	var input_lifecycle: Dictionary = InputLifecycle.new().run(self,check)
	print(JSON.stringify({"checks":checks,"failures":failures,"scope":"actual Workbench Session/Rapier + native aircraft owner; cellular World qualified separately","input_lifecycle":input_lifecycle}))
	quit(0 if failures.is_empty() else 1)

func contact_receipt_replay(owner: Node2D) -> void:
	var material := Structure.new()
	var cells := PackedByteArray()
	cells.resize(49)
	for y: int in range(1,6):
		for x: int in range(1,6):
			if x in [1,5] or y in [1,5]: cells[y*7+x] = 107
	check(material.configure(Vector2i(7,7),cells,[]).accepted,"contact receipt native material fixture")
	var state := Aircraft.initial_state("pxf_icarus")
	state.structure = material.export_state()
	state.environment_damage = true
	var rig := Rig.new()
	owner.add_child(rig)
	var configured := rig.configure(Aircraft.definition("pxf_icarus",state),Vector2(300,300))==OK
	check(configured,"contact receipt actual aircraft owner configures")
	if configured:
		var probe: Dictionary = rig.structure.contact_candidates(1,0)[0]
		var contact := {"cell":[probe.cell.x,probe.cell.y],"target":107,"environment_material":6,"roll":0,"structure_revision":rig.structure.revision(),"sample":15,"world_cell":[300,300]}
		var receipt := {"state":state.payload.duplicate(true),"contacts_sample":15,"contacts_scanned":8,"contacts":[contact]}
		check(rig.accept_payload(receipt,15) and rig.drain_environment_contacts().size()==1,"fresh copied native reaction queues once")
		var cursor: int = rig._contact_cursor
		check(rig.accept_payload(receipt,16) and rig.drain_environment_contacts().is_empty() and rig._contact_cursor==cursor,"repeated contact observation does not replay reaction or advance cursor")
		receipt.contacts_sample = 14
		receipt.contacts[0].sample = 14
		check(rig.accept_payload(receipt,17) and rig.drain_environment_contacts().is_empty() and rig._contact_cursor==cursor,"out-of-order contact observation is ignored independently of fresh cargo receipt")
		receipt.contacts_sample = 30
		check(rig.accept_payload(receipt,30) and rig.drain_environment_contacts().is_empty(),"mismatched inner contact sample cannot queue a reaction")
		receipt.contacts_sample = 31
		receipt.contacts[0].sample = 31
		check(rig.accept_payload(receipt,31) and rig.drain_environment_contacts().size()==1,"next coherent contact observation still queues")
		check(rig.structure.export_state()==state.structure,"copied observation admission never directly mutates native structure")
	rig.close()
	rig.free()
