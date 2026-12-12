extends "res://tests/test_pixelboats_hydromechanics.gd"
const Towing=preload("res://scripts/pixelboat_towing.gd")
const Gear=preload("res://scripts/pixelboat_equipment.gd")
var tow: RefCounted
var reel_demand: float=0.0

func start_pair(air: bool=false) -> bool:
	if tow!=null: tow.close()
	if session!=null:
		session.close()
		session.free()
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	session=Session.new()
	host.add_child(session)
	var first:=actor(1.0,Vector2(230,35 if air else 86))
	var second:=actor(1.0,Vector2(130,35 if air else 86))
	second.instance_id=102
	if not check(session.configure([first,second],host.get_world_2d().space,31),"two real maritime owners configure"): return false
	if not check(prepare(session.pack_workbench_sample()),"two vessels share one native Water world"): return false
	session.bridge.queue_hard_surface_chunk_snapshot(world.get_hard_surface_chunk_rectangles())
	session.bridge.process_hard_surface_collider_budget(256,0)
	tow=session._boat_towing
	reel_demand=0.0
	if not check(tow!=null,"ordinary session owns the actual tow manager"): return false
	if air:
		for rig: Node2D in session._rigs:
			for body: RigidBody2D in rig._parts:
				body.gravity_scale=0.0
				body.linear_damp=0.0
				body.angular_damp=0.0
	return true

func pair_step(throttle: float=0.0,coupled: bool=true) -> bool:
	for instance: int in [101,102]:
		if not session.submit_workbench_action(instance,{"move":Vector2(0,-throttle if instance==101 else 0),"boat":{},"reel":reel_demand if instance==101 else 0.0,"effort":1.0},{"q":false,"e":false,"s":false,"boost":false},false): return check(false,"vessel controls admitted")
	session.advance(DT)
	if coupled:
		var sample:=session.pack_workbench_sample()
		if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true): return check(false,"moving tow native body roster")
		world.water_driver_before_tick()
		if not world.simulation_tick(): return check(false,"coupled Water tick")
		session.apply_workbench_results(session.tick,world.workbench_coupling_results())
		if not session.bridge.last_application.accepted: return check(false,"both hydrodynamic responses consumed")
	session.bridge.step()
	session.complete_step()
	return true

func pair_steps(count: int,throttle: float=0.0,coupled: bool=true) -> bool:
	for tick: int in count:
		if not pair_step(throttle,coupled): return false
	return true

func momentum() -> Dictionary:
	var linear:=Vector2.ZERO
	var angular: float=0.0
	for rig: Node2D in session._rigs:
		for body: RigidBody2D in rig._parts:
			var pose: Transform2D=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var spin: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
			linear+=body.mass*velocity
			angular+=(pose*body.center_of_mass).cross(body.mass*velocity)+body.inertia*spin
	return {"linear":linear,"angular":angular}

func mechanical_witness() -> void:
	if not start_pair(true): return
	check(not tow.attach(101,101) and not tow.attach(101,999),"self and absent endpoints refuse attachment")
	check(not session.pixelboat_tow_attach(101,102,0,session.epoch+1),"stale attachment request epoch refused")
	if not check(session.pixelboat_tow_attach(101,102,0,session.epoch),"actual in-range fittings attach through owner API"): return
	var original: Dictionary=tow.observation(101)
	check(float(original.load)==0.0,"cast cable starts slack")
	var first: Dictionary=momentum()
	reel_demand=-1.0
	var peak_load: float=0.0
	var both_driven: bool=false
	for tick: int in 60:
		if not pair_step(0,false): return
		peak_load=maxf(peak_load,float(tow.observation(101).load))
		both_driven=both_driven or (tow.is_driven(101,0) and tow.is_driven(102,0))
	var after: Dictionary=momentum()
	var state: Dictionary=tow.observation(101)
	check(state.state=="attached" and state.length<original.length-20.0,"finite winch takes up cable")
	check(float(state.winch_work)>0.0 and peak_load>0.0,"winch records real tension and external actuator work")
	check(Vector2(after.linear).distance_to(Vector2(first.linear))<0.02,"actual isolated Rapier pair conserves linear momentum")
	check(absf(float(after.angular)-float(first.angular))<3.0,"actual isolated Rapier pair conserves angular momentum within solver tolerance")
	check(absf(float(state.angular_residual))<0.02,"force pair has bounded world angular residual")
	check(both_driven,"both endpoints advertise external drive while loaded")
	var saved: Dictionary=session._rigs[0].export_pixelboat_state().equipment
	check(Gear.valid_state(saved) and saved.has("tow"),"cable joins ordinary vessel persistence")
	var bad: Dictionary=saved.duplicate(true)
	bad.tow.target_part=9
	check(not Gear.valid_state(bad),"invalid saved endpoint is refused")
	tow.close()
	tow=Towing.new()
	session._boat_towing=tow
	reel_demand=0.0
	check(tow.configure(session) and tow.has_line(101) and tow.lines[101].reel==0.0,"restoration neutralizes held winch")
	check(tow.observation(101).length==state.length,"restoration retains exact line length")
	metrics.isolated={"initial":first,"final":after,"line":state}
	session.epoch+=1
	session.tick+=1
	tow.advance(DT)
	check(not tow.has_line(101) and not tow.is_driven(101,0),"retired epoch fences old coupling")
	check(tow.observation(101).state=="broken","retired endpoint reports lost cable")
	if not start_pair(true): return
	check(tow.attach_nearest(102),"rear approach casts to a real nearby vessel fitting")
	var rear: Dictionary=tow.lines.get(102,{})
	if not rear.is_empty():
		check(rear.source_local==session._rigs[1]._definition.boat_equipment.anchor_attachment \
			and rear.target_local==session._rigs[0]._definition.boat_equipment.drogue_attachment,
			"rear approach selects source bow and target stern without moving either body")
		var source_position: Vector2=session.observation(1).position
		check(source_position.distance_to(Vector2(130,35))<0.001,"casting does not teleport the approaching source")
		var tampered: Dictionary=session._rigs[1].export_pixelboat_state().equipment.tow.duplicate(true)
		tampered.source_local=[0.0,0.0]
		check(tow._make_link(102,101,0,tampered).is_empty(),"saved cable cannot invent a new hull fitting")

func water_witness() -> void:
	if not start_pair() or not pair_steps(180): return
	var water: String=world.get_wave_flow_status().water_quantity
	var initial: Vector2=session.observation(1).position
	if not check(tow.attach(101,102),"floating distressed vessel attaches"): return
	var maximum_load: float=0.0
	for tick: int in 420:
		if not pair_step(1.0): return
		maximum_load=maxf(maximum_load,float(tow.observation(101).get("load",0.0)))
	var final_position: Vector2=session.observation(1).position
	check(tow.has_line(101) and maximum_load>1.0,"sustained coupled tow transmits tension")
	check(final_position.x>initial.x+10.0,"unpowered vessel travels under actual tow")
	check(world.get_wave_flow_status().water_quantity==water,"tow preserves closed Water quantity")
	metrics.coupled={"initial":initial,"final":final_position,"maximum_load":maximum_load,"line":tow.observation(101)}
	tow.release(101)
	check(not tow.has_line(101) and tow.observation(101).state=="released","manual release retains both vessels")
	if not start_pair(true): return
	var target: Node2D=session._rigs[1]
	var cargo: RigidBody2D=target._parts[1]
	var identity: int=cargo.get_instance_id()
	check(not tow.attach(101,102,1),"still-carried foreign cargo refuses capture")
	check(target._boat_runtime.equipment._release(1),"payload releases its actual joints")
	if not check(tow.attach(101,102,1),"salvage joins existing cargo body"): return
	reel_demand=-1.0
	var before: float=Vector2(tow.observation(101).source_point).distance_to(Vector2(tow.observation(101).target_point))
	if not pair_steps(120,0,false): return
	var state: Dictionary=tow.observation(101)
	check(cargo.get_instance_id()==identity and cargo.mass==0.5 and target._detached.has(1),"cargo identity and mass survive retrieval")
	check(Vector2(state.source_point).distance_to(Vector2(state.target_point))<before-10.0,"winch physically retrieves cargo")
	metrics.salvage=state
	session._rigs[0].set_pixelboat_parameters({"break_threshold":0.1})
	PhysicsServer2D.body_apply_central_impulse(cargo.get_rid(),Vector2(-60,0))
	if not pair_steps(20,0,false): return
	check(not tow.has_line(101) and tow.observation(101).state=="broken","overloaded real cable breaks")

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"native and Rapier available"):
		quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new()
	root.add_child(host)
	mechanical_witness()
	water_witness()
	if tow!=null: tow.close()
	if session!=null:
		session.close()
		session.free()
	host.free()
	print("PIXELBOATS_TOWING_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_TOWING: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
