extends "res://tests/test_pixelboats_hydromechanics.gd"
const MassModel=preload("res://scripts/pixelboat_mass.gd")
const Gear=preload("res://scripts/pixelboat_equipment.gd")
var chosen_model: StringName=Boat.ID
var semantic_steps: int=0
var step_times: Array[int]=[]

func pure_witnesses() -> void:
	for id: StringName in Boat.IDS:
		var definition:=Boat.definition(id)
		check(Rig.validate_definition(definition).is_empty(),"vessel validates: "+str(id))
		check(definition.parts.size()==5 and definition.joints.size()==8,"bounded real apparatus topology: "+str(id))
	var left:=MassModel.properties(3.5,700.0,1.2,Vector2(-8,2))
	var right:=MassModel.properties(3.5,700.0,1.2,Vector2(8,2))
	check(is_equal_approx(left.mass,right.mass) and left.center_of_mass_local.x<0.0 and right.center_of_mass_local.x>0.0,"trim redistributes actual mass without adding mass")
	var velocity:=Vector2(20,-7)
	var angular: float=1.2
	var rotation: float=0.4
	var shifted:=MassModel.transition(left,right,velocity,angular,rotation)
	var momentum: Vector2=float(left.mass)*velocity
	var angular_momentum: float=float(left.inertia)*angular
	check(Vector2(shifted.linear_momentum).distance_to(momentum)<0.0001 and absf(float(shifted.spin_angular_momentum)-angular_momentum)<0.0001,"internal mass-map redistribution preserves linear and COM spin angular momentum")
	var boost:=Vector2(200,-150)
	var boosted:=MassModel.transition(left,right,velocity+boost,angular,rotation)
	check(absf(float(boosted.angular_velocity)-float(shifted.angular_velocity))<0.0001 and Vector2(boosted.linear_velocity).distance_to(Vector2(shifted.linear_velocity)+boost)<0.0001,"internal redistribution is Galilean invariant under coasting")
	var flowing:=MassModel.transition(left,left,velocity,angular,rotation,3.0,3.0,Vector2(-10,5),Vector2(-7,2),Vector2(6,1))
	var flowing_boosted:=MassModel.transition(left,left,velocity+boost,angular,rotation,3.0,3.0,Vector2(-10,5)+boost,Vector2(-7,2),Vector2(6,1))
	check(absf(float(flowing.angular_velocity)-float(flowing_boosted.angular_velocity))<0.0001 and Vector2(flowing_boosted.linear_velocity).distance_to(Vector2(flowing.linear_velocity)+boost)<0.0001,"simultaneous ingress and bilge are Galilean invariant")
	var flooded:=MassModel.properties(3.5,700.0,1.2,Vector2(-8,2),{"mass":2.0,"center_of_mass_local":Vector2(-7,1),"inertia":12.0})
	check(is_equal_approx(flooded.mass,left.mass+2.0) and flooded.center_of_mass_local.x<left.center_of_mass_local.x,"asymmetric real Water loading changes mass and COM")
	var exchanged:=MassModel.transition(left,left,Vector2(20,0),0.0,0.0,20.0,20.0,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO)
	check(exchanged.linear_velocity.x>=0.0 and exchanged.linear_velocity.x<20.0 and Vector2(exchanged.momentum_residual).length()<0.0001,"large equal ingress and comoving bilge remain dissipative without reversal")
	var controller:=BoatController.new()
	check(controller.configure(Boat.boat_defaults()),"default controller configures")
	var response: Dictionary={}
	for step: int in 60: response=controller.advance({"boat":{"pump":true}},0.0,Vector2(-26,4),1.0,DT)
	check(is_equal_approx(response.gravity_multiplier,2.5),"Pump reaches bounded effective gravity")
	response=controller.advance({"boat":{"pump":true,"unweight":true}},0.0,Vector2(-26,4),1.0,DT)
	check(response.gravity_multiplier==1.0,"simultaneous weight modifiers cancel immediately")
	for step: int in 60: response=controller.advance({"boat":{"unweight":true}},0.0,Vector2(-26,4),1.0,DT)
	check(is_equal_approx(response.gravity_multiplier,0.2),"Unweight reaches bounded effective gravity")
	controller.cancel()
	check(controller.gravity_multiplier==1.0 and controller.throttle==0.0,"revocation clears transient demand")
	response=controller.advance({"move":Vector2.RIGHT,"boat":{"brace":true}},0.0,Vector2(-26,4),0.0,DT,2.0,700.0)
	check(response.force==Vector2.ZERO and response.steering_torque>0.0 and response.brace_torque<0.0,"independent steering and angular damping remain available in air")
	var slack:=Gear.tether(Vector2.ZERO,Vector2(4,0),Vector2.ZERO,Vector2.ZERO,10,2,180,28,3500,5000,DT,1)
	var taut:=Gear.tether(Vector2.ZERO,Vector2(20,0),Vector2.ZERO,Vector2.ZERO,10,2,180,28,3500,5000,DT,1)
	var broken:=Gear.tether(Vector2.ZERO,Vector2(50,0),Vector2.ZERO,Vector2.ZERO,10,2,180,28,3500,100,DT,1)
	check(slack.force==Vector2.ZERO and slack.load==0.0,"unilateral tether permits slack")
	check(Vector2(taut.force).is_finite() and taut.load>0.0 and taut.load<=3500.0,"taut tether gives bounded physical force")
	check(broken.broken and broken.force==Vector2.ZERO,"deliberate overload breaks rather than locking pose")
	var retained: Dictionary={"anchor_state":"stowed","drogue_state":"stowed","anchor_point":[0.0,0.0],"anchor_length":0.0,"drogue_length":0.0,"detached_parts":[1],"kick_cooldown":0.0}
	check(Gear.valid_state(retained),"older equipment state remains admitted")
	retained.detached_grace_elapsed=[0.2]
	check(Gear.valid_state(retained),"bounded release grace is persistable")
	retained.detached_grace_elapsed=[0.21]
	check(not Gear.valid_state(retained),"invalid grace cannot mutate restored equipment")

func actor(mass: float=1.0,position: Vector2=Vector2(104,86),angle: float=0.0) -> Dictionary:
	var result:=super.actor(mass,position,angle)
	result.model=str(chosen_model)
	result.workbench_control=Registry.default_control(str(chosen_model))
	result.workbench_control.source="human"
	return result

func real_step(action: Dictionary={}) -> bool:
	var start: int=Time.get_ticks_usec()
	var command: Dictionary={"move":Vector2.ZERO,"effort":1.0,"boat":{}}
	command.merge(action,true)
	if not session.submit_workbench_action(101,command,{"q":false,"e":false,"s":false,"boost":false},false):
		check(false,"actual human boat action admitted"); return false
	session.advance(DT)
	var sample:=session.pack_workbench_sample()
	if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true):
		check(false,"dynamic native sample accepted at step "+str(session.tick)); return false
	world.water_driver_before_tick()
	if not world.simulation_tick(): check(false,"native semantic tick"); return false
	session.apply_workbench_results(session.tick,world.workbench_coupling_results())
	if not session.bridge.last_application.accepted: check(false,"copied native result accepted: "+str(session.bridge.last_application)); return false
	session.bridge.step()
	session.complete_step()
	semantic_steps+=1
	step_times.append(Time.get_ticks_usec()-start)
	for part: Dictionary in session.observation(0).parts:
		if not Vector2(part.position).is_finite() or not Vector2(part.velocity).is_finite() or not is_finite(float(part.rotation)):
			check(false,"all actual equipment body states finite"); return false
	return true

func steps(count: int,action: Dictionary={}) -> bool:
	for step: int in count:
		if not real_step(action): return false
	return true

func pulse(key: String) -> bool:
	return real_step({"boat":{key:true}}) and real_step()

func control_witnesses() -> void:
	if not start_boat() or not steps(240): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var body: RigidBody2D=rig.bodies()[0]
	var initial_mass: float=body.mass
	var initial_inertia: float=body.inertia
	var rest: Dictionary=session.observation(0)
	check(absf(rest.velocity.y)<25.0 and rest.position.y>70.0 and rest.position.y<120.0,"real equipped workboat reaches floating equilibrium")
	if not steps(90,{"boat":{"pump":true}}): return
	var pumped: Dictionary=session.observation(0)
	check(body.mass==initial_mass and body.inertia==initial_inertia and is_equal_approx(pumped.boat.gravity_multiplier,2.5),"Pump preserves actual inertia and mass")
	check(pumped.position.y>rest.position.y+1.0,"Pump measurably increases immersion")
	if not steps(90,{"boat":{"unweight":true}}): return
	var unweighted: Dictionary=session.observation(0)
	check(body.mass==initial_mass and is_equal_approx(unweighted.boat.gravity_multiplier,0.2) and unweighted.position.y<pumped.position.y,"Unweight changes force balance and rises without mass change")
	if not steps(30,{"boat":{"pump":true,"unweight":true}}): return
	check(session.observation(0).boat.gravity_multiplier==1.0,"combined held modifiers are neutral in actual runtime")
	rig.cancel()
	check(rig._boat_controller.gravity_multiplier==1.0,"focus/pause cancellation clears effective gravity")
	for actual: RigidBody2D in rig.bodies():
		check(PhysicsServer2D.body_get_constant_force(actual.get_rid())==Vector2.ZERO and PhysicsServer2D.body_get_constant_torque(actual.get_rid())==0.0,"cancellation clears hull and equipment constant forces")
	metrics.gravity={"rest":rest.position,"pumped":pumped.position,"unweighted":unweighted.position,"mass":initial_mass,"inertia":initial_inertia}
	if not start_boat() or not steps(180): return
	if not steps(90,{"move":Vector2.UP}): return
	check(session.observation(0).velocity.x>2.0,"normal forward thrust moves actual equipped vessel")
	if not steps(90,{"move":Vector2.DOWN}): return
	check(session.observation(0).boat.throttle<0.0,"reverse authority is actual force demand")
	# An airborne trial isolates angular damping from wave and contact torque.
	# The normal rough-water compound witness separately exercises Brace there.
	if not start_boat(1.0,Vector2(104,16)) or not steps(20,{"move":Vector2.RIGHT}): return
	var spin: float=absf(session.observation(0).angular_velocity)
	if not steps(24,{"boat":{"brace":true}}): return
	var braced_spin: float=absf(session.observation(0).angular_velocity)
	check(spin>0.1 and braced_spin<spin*0.9 and braced_spin>0.0001,"Brace dissipates actual free angular motion without locking orientation")

func equipment_witnesses() -> void:
	if not start_boat() or not steps(180): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var dry_mass: float=rig.bodies()[0].mass
	if not pulse("ballast"): return
	check(rig.bodies()[0].mass>dry_mass,"B adds actual vessel ballast mass")
	if not steps(100,{"trim":1.0}): return
	check(rig.bodies()[0].center_of_mass.x>1.0 and rig.bodies()[0].inertia>0.0,"Q/E move actual ballast COM and inertia")
	var before_mass: float=rig.pixelboat_state().attached_mass
	if not pulse("drop"): return
	check(rig.pixelboat_state().payload_count==1 and rig.bodies().size()==5 and rig.physical_joint_count()==6,"first payload remains an independent body after two real joints retire")
	check(rig.pixelboat_state().attached_mass<before_mass,"released payload mass leaves the attached vessel")
	if not pulse("drop") or not pulse("drop"): return
	check(rig.pixelboat_state().payload_count==0 and rig.physical_joint_count()==4,"finite payload inventory cannot duplicate mass")
	if not pulse("anchor") or not steps(90,{"move":Vector2.UP,"boat":{"pump":true}}): return
	check(rig.pixelboat_state().anchor_state in ["laboratory","broken"] and is_finite(float(rig.pixelboat_state().anchor_load)),"anchor receives sustained thrust and Pump load")
	if not real_step({"boat":{"kick":true}}): return
	check(rig.pixelboat_state().kick_cooldown>0.0 and Vector2(rig.pixelboat_state().last_kick).length()>0.0,"Kick supplies a bounded actual impulse")
	if not pulse("drogue") or not steps(90,{"move":Vector2.DOWN}): return
	check(rig.pixelboat_state().drogue_state in ["deployed","broken"] and rig.physical_joint_count()==2,"physical drogue trails under reverse thrust with released stow joints")
	var saved:=rig.export_pixelboat_state()
	check(not saved.parameters.has("pump") and not saved.parameters.has("unweight") and saved.equipment.detached_parts.size()==3,"persistence stores apparatus and excludes held modifiers")
	metrics.equipment=rig.pixelboat_state()
	if not start_boat() or not steps(120): return
	rig=session._rigs[0]
	check(rig.set_pixelboat_parameters({"anchor_mode":"physical"}),"physical anchor mode admitted while stowed")
	if not pulse("anchor") or not steps(120,{"boat":{"unweight":true}}): return
	check(rig.pixelboat_state().anchor_state in ["physical","broken"] and rig.physical_joint_count()==6,"physical anchor is a released sinking body on a loaded tether")
	metrics.physical_anchor=rig.pixelboat_state()

func flooding_witnesses() -> void:
	if not start_boat() or not steps(180): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var dry_mass: float=rig.bodies()[0].mass
	check(rig.set_pixelboat_parameters({"valve_mask":1,"ingress_per_second":32.0}),"stern flooding valve configured")
	if not steps(240): return
	var flooded: Dictionary=rig.pixelboat_state()
	var water_mass: float=float(flooded.get("water_mass",0.0))
	check(water_mass>0.0 and rig.bodies()[0].mass>dry_mass and rig.pixelboat_owns_water(),"actual ingressed cellular Water increases actual inertial mass")
	var receipt: Dictionary=flooded.flooding
	check(not rig.accept_pixelboat_flooding(receipt),"duplicate flooding receipt cannot add mass twice")
	check(rig.set_pixelboat_parameters({"valve_mask":0,"bilge":true,"bilge_per_second":64.0}),"valve closure and independent bilge configured")
	if not steps(240): return
	var recovered: Dictionary=rig.pixelboat_state()
	check(float(recovered.water_mass)<water_mass,"bilge expels owned Water and reduces actual vessel mass")
	metrics.flooding={"before":flooded,"after":recovered}

func live_parameter_witness() -> void:
	if session!=null:
		session.close()
		session.free()
		session=null
	var rejected:=Session.new()
	host.add_child(rejected)
	check(not rejected.configure([actor(28.0)],host.get_world_2d().space,11),"dry near-capacity hull is refused before future ballast or flooding could exceed native mass")
	rejected.close()
	rejected.free()
	if not start_boat(1.0,Vector2(104,16)): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var body: RigidBody2D=rig.bodies()[0]
	var original_mass: float=body.mass
	check(rig.set_pixelboat_parameters({"base_gravity_multiplier":0.5,"angular_damping":0.75,"anchor_offset_x":6.0,"anchor_offset_y":-2.0}),"bounded independent laboratory parameters admitted")
	if not steps(8): return
	check(rig.pixelboat_state().gravity_multiplier==0.5 and body.mass==original_mass,"persistent neutral weight changes force balance without mass change")
	check(is_equal_approx(body.angular_damp,0.75),"live angular damping reaches the real Rapier body property")
	var attachment: Vector2=Vector2(rig._definition.boat_equipment.anchor_attachment)+Vector2(6,-2)
	check(rig.pixelboat_state().anchor_attachment==attachment,"tether uses the edited actual local attachment")
	var settings: Dictionary=rig.pixelboat_state().parameters
	check(not rig.set_pixelboat_parameters({"angular_damping":NAN,"base_gravity_multiplier":2.0}) and rig.pixelboat_state().parameters==settings,"invalid parameter candidate cannot partially change force settings")
	check(session.submit_workbench_action(101,{"move":Vector2.UP,"boat":{"pump":true,"brace":true}},{"q":false,"e":false,"s":false,"boost":false},false),"invalid cadence trial admits a held control lease")
	session.advance(DT)
	check(PhysicsServer2D.body_get_constant_force(body.get_rid())!=Vector2.ZERO,"trial installs an actual pending weight force")
	session.advance(NAN)
	check(session.last_error=="boat_invalid_cadence" and rig._boat_controller.gravity_multiplier==0.5,"invalid cadence revokes held controls to configured neutral")
	for part: RigidBody2D in rig.bodies():
		check(PhysicsServer2D.body_get_constant_force(part.get_rid())==Vector2.ZERO and PhysicsServer2D.body_get_constant_torque(part.get_rid())==0.0,"invalid cadence clears every actual unconsumed apparatus force")
	session.set_suspended(true)
	var legacy:=rig.export_pixelboat_state()
	for key: String in ["base_gravity_multiplier","angular_damping","anchor_offset_x","anchor_offset_y"]: legacy.parameters.erase(key)
	check(rig.restore_pixelboat_state(legacy),"older persisted vessel settings without new optional keys remain admitted")
	check(rig._boat_controller.gravity_multiplier==1.0 and is_equal_approx(body.angular_damp,0.04),"older state restores explicit defaults without inheriting newer transient tuning")
	check(rig.set_pixelboat_parameters({"base_gravity_multiplier":0.5}),"configured neutral remains editable while paused")
	session.set_suspended(false)
	if not steps(4,{"boat":{"pump":true,"unweight":true}}): return
	check(rig.pixelboat_state().gravity_multiplier==0.5,"simultaneous held modifiers return configured neutral weight")

func retrieval_witness() -> void:
	if not start_boat() or not steps(180): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	check(rig.set_pixelboat_parameters({"anchor_mode":"physical"}),"retrieval selects actual anchor body")
	if not pulse("anchor") or not pulse("drogue") or not steps(180): return
	check(rig.physical_joint_count()==4 and rig._detached.size()==2,"deployed apparatus removes exactly four stow joints")
	if not pulse("anchor") or not pulse("drogue") or not steps(180): return
	var state: Dictionary=rig.pixelboat_state()
	check(state.anchor_state=="stowed" and state.drogue_state=="stowed" and rig.physical_joint_count()==8 and rig._detached.is_empty(),"both devices retrieve to eight real joints")
	var equipment: RefCounted=rig._boat_runtime.equipment
	for part: int in [3,4]:
		var distance: float=equipment._pose(part).origin.distance_to(equipment._pose(0)*Vector2(rig._part_defs[part].offset))
		check(distance<=5.1,"retrieved device lies within physical stow tolerance")
	session.set_suspended(true)
	var retained: Array=session._retained_parts(0)
	check(rig.restore_pixelboat_state(rig.export_pixelboat_state()),"retrieved apparatus reconstructs persisted stow joints")
	check(retained==session._retained_parts(0) and rig.physical_joint_count()==8,"stow restore preserves all real poses and velocities")
	session.set_suspended(false)
	if not steps(60): return
	check(rig.physical_joint_count()==8 and rig._detached.is_empty(),"reconstructed stow joints remain stable")
	if not pulse("drop") or not steps(30) or not pulse("anchor") or not steps(90) or not pulse("anchor") or not steps(180): return
	check(rig.pixelboat_state().anchor_state=="stowed" and rig.physical_joint_count()==6,"anchor can retrieve with an already detached physical payload")
	check(not rig.bodies()[3].get_collision_exceptions().has(rig.bodies()[1]) and not rig.bodies()[1].get_collision_exceptions().has(rig.bodies()[3]),"restow does not permanently hide collisions with a mature detached payload")
	var saved: Dictionary=rig.export_pixelboat_state()
	check(saved.equipment.detached_grace_elapsed==[0.2],"save records expired release grace without unbounded history")

func full_flood_recovery_witness() -> void:
	chosen_model=&"pixelboat_flood_test"
	if not start_boat() or not steps(180): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var dry: Dictionary=rig.pixelboat_state()
	var quantity: int=int(world.get_wave_flow_status().water_quantity)
	check(rig.set_pixelboat_parameters({"ballast":0.5,"valve_mask":3,"ingress_per_second":32.0}),"known ballast and both real valves configured")
	if not steps(600): return
	var full: Dictionary=rig.pixelboat_state()
	check(int(full.flooding.quantity)==int(full.flooding.capacity) and absf(float(full.water_mass)-3.36)<0.0001,"actual cellular compartments completely flood")
	check(int(world.get_wave_flow_status().water_quantity)+int(full.flooding.quantity)==quantity,"moving full vessel conserves external plus internal integer Water")
	check(full.position.y>dry.position.y+25.0 and full.linear_velocity.y>2.0,"full flooding causes actual loss of buoyant equilibrium")
	check(absf(float(full.attached_mass)-float(dry.attached_mass)-0.5-float(full.water_mass))<0.0001,"full assembly mass counts Water and apparatus once")
	check(rig.set_pixelboat_parameters({"valve_mask":0,"bilge":true,"bilge_per_second":64.0}),"sunk vessel starts bilge recovery")
	if not steps(360): return
	var recovered: Dictionary=rig.pixelboat_state()
	check(recovered.flooding.quantity==0 and recovered.water_mass==0.0 and not rig.pixelboat_owns_water(),"bilge returns all owned Water")
	check(int(world.get_wave_flow_status().water_quantity)==quantity,"full bilge recovery conserves exact quantity")
	check(recovered.position.y<full.position.y-20.0 and recovered.position.y<110.0,"bilge alone restores flotation without pose reset")
	metrics.full_flood={"dry_y":dry.position.y,"full_y":full.position.y,"full_vy":full.linear_velocity.y,"full_mass":full.attached_mass,"quantity":full.flooding.quantity,"water_mass":full.water_mass,"recovered_y":recovered.position.y}
	chosen_model=Boat.ID

func delayed_loading_witness() -> void:
	if not start_boat() or not steps(180): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	check(rig.set_pixelboat_parameters({"valve_mask":1,"ingress_per_second":32.0}),"lag witness opens actual inlet")
	var accepted_hull: int=0
	for iteration: int in 120:
		if not session.submit_workbench_action(101,{"move":Vector2.ZERO,"effort":1.0,"boat":{}},{"q":false,"e":false,"s":false,"boost":false},false):
			check(false,"lag witness control lease"); return
		session.advance(DT)
		var sample:=session.pack_workbench_sample()
		if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true):
			check(false,"lag witness native sample"); return
		world.water_driver_before_tick()
		if not world.simulation_tick(): check(false,"lag witness semantic tick"); return
		var packet: Dictionary=world.workbench_coupling_results()
		# Emulate an outstanding worker receipt while the main-thread owner
		# installs a parameter change through the same runtime mass subsystem.
		check(rig.set_pixelboat_parameters({"ballast":1.5,"trim":-0.6+iteration*0.01}),"lag witness parameter edit")
		rig._boat_runtime._apply_loading()
		session.apply_workbench_results(session.tick,packet)
		var action: Dictionary={}
		for candidate: Dictionary in session.bridge.last_application.bodies:
			if int(candidate.id)==1: action=candidate
		if iteration==0:
			check(action.get("refusal")=="mass_properties_changed","large loading jump rejects old force")
		elif not action.has("refusal"): accepted_hull+=1
		var native: Dictionary={}
		for row: Dictionary in packet.rows:
			if int(row.id)==1: native=row.flooding
		check(rig._boat_runtime.pending_flood.get("revision",-1)==native.get("revision",-2),"owned Water receipt survives force refusal/lag")
		session.bridge.step()
		session.complete_step()
		semantic_steps+=1
	if not steps(2): return
	check(accepted_hull>=115,"continuous small trim updates retain bounded delayed hydro response")
	check(rig.pixelboat_state().water_mass>0.0,"lagged flooding still reaches actual body mass")
	metrics.delayed_loading={"iterations":120,"accepted_hull_wrenches":accepted_hull,"state":rig.pixelboat_state()}

func compound_witness() -> void:
	if not start_boat() or not steps(180): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var water_driver: Dictionary=world.set_water_driver({"enabled":true,"region":Rect2i(320,80,16,150),
		"amplitude":30.0,"period_ticks":64,"current":-2.0,"restart":true})
	if not check(bool(water_driver.get("accepted",false)),"compound rough-water generator accepted"): return
	check(rig.set_pixelboat_parameters({"ballast":3.0,"trim":0.8,"valve_mask":3,"bilge":true,"ingress_per_second":8.0}),"compound actual loading configured")
	if not pulse("anchor") or not pulse("drogue"): return
	var before: int=semantic_steps
	var initial_joints: int=rig.physical_joint_count()
	for step: int in 1800:
		var buttons: Dictionary={"pump":step%240<80,"unweight":step%240>=120 and step%240<200,
			"brace":step%90<30,"kick":step%100==0,"drop":step==100 or step==500,
			"ballast":step in [350,700,1050,1400]}
		var action: Dictionary={"move":Vector2(sin(step*0.02),-sin(step*0.008)),"trim":sin(step*0.004),"boat":buttons}
		if not real_step(action): return
		var state: Dictionary=rig.pixelboat_state()
		if not is_finite(float(state.hull_mass)) or not is_finite(float(state.inertia)) or not is_finite(float(state.anchor_load)) or not is_finite(float(state.drogue_load)):
			check(false,"compound finite force and mass properties"); return
	check(semantic_steps-before==1800,"compound stress records 1800 actual semantic steps")
	check(rig.bodies().size()==5 and rig.physical_joint_count()<=initial_joints,"compound equipment lifecycle remains bounded")
	metrics.compound={"semantic_steps":semantic_steps-before,"duration_seconds":1800.0*DT,
		"initial_body_count":5,"final_body_count":rig.bodies().size(),"initial_joints":initial_joints,
		"final_joints":rig.physical_joint_count(),"final":rig.pixelboat_state()}

func multiple_vessel_witness() -> void:
	if session!=null:
		session.close()
		session.free()
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	session=Session.new()
	host.add_child(session)
	var second: Dictionary=actor(1.0,Vector2(230,86))
	second.instance_id=102
	if not check(session.configure([actor(),second],host.get_world_2d().space,11),"two actual equipped vessels share the existing physical owner"): return
	var sample:=session.pack_workbench_sample()
	check(sample.bodies.size()==10 and sample.states.size()==20*17,"two vessels charge ten actual bodies and twenty proxies")
	if not check(prepare(sample),"native admits both real vessel compounds"): return
	session.bridge.queue_hard_surface_chunk_snapshot(world.get_hard_surface_chunk_rectangles())
	session.bridge.process_hard_surface_collider_budget(256,0)
	for tick: int in 360:
		var action: Dictionary={"move":Vector2.DOWN if tick>90 else Vector2.ZERO,"boat":{"drop":tick==160}}
		if not session.submit_workbench_action(102,action,{"q":false,"e":false,"s":false,"boost":false},false):
			check(false,"second vessel control lease"); return
		if not real_step({"move":Vector2.UP if tick>90 else Vector2.ZERO,"boat":{"pump":tick<60,"drop":tick==120}}): return
		if tick==30:
			check(session._rigs[0].pixelboat_state().gravity_multiplier>2.0 and session._rigs[1].pixelboat_state().gravity_multiplier==1.0,"Pump remains vessel-specific with another active vessel")
		for body: RigidBody2D in session._rigs[1].bodies():
			var pose: Transform2D=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			if not pose.origin.is_finite() or not velocity.is_finite(): check(false,"second assembly remains finite"); return
	check(session.bodies().size()==10 and session._rigs[0].physical_joint_count()==6 and session._rigs[1].physical_joint_count()==6,"both released payloads remain in the bounded shared physical roster")
	check(session._rigs[0].pixelboat_state().payload_count==1 and session._rigs[1].pixelboat_state().payload_count==1,"payload inventories remain independent")
	metrics.multiple_vessels={"semantic_steps":360,"bodies":10,"proxies":20,"remaining_joints":12}

func lifecycle_witnesses() -> void:
	var new_models: Array[StringName]=[&"pixelboat_rescue",&"pixelboat_tug",&"pixelboat_survey",&"pixelboat_platform"]
	var successor_navigation: Array[Dictionary]=[]
	for model: StringName in Boat.IDS:
		chosen_model=model
		if not start_boat() or not steps(90): return
		var rig: CyberPhysicalActorRig=session._rigs[0]
		check(rig.bodies().size()==5 and rig.physical_joint_count()==8,"fresh vessel reconstructs all apparatus: "+str(model))
		if model not in new_models: continue
		# Real compact-basin motion; no pose assignment or relocation after
		# admission. Record adverse progress and keep the four new hulls in HOLD.
		if not steps(150): return
		var rest: Dictionary=session.observation(0)
		var water_start: String=world.get_wave_flow_status().water_quantity
		var start_tick: int=semantic_steps
		var wet_peak: float=0.0
		var thrust_peak: float=0.0
		for tick: int in 120:
			if not real_step({"move":Vector2.UP}): return
			wet_peak=maxf(wet_peak,float(rig._hydro_observation.get("propulsor_wetness",0.0)))
			thrust_peak=maxf(thrust_peak,Vector2(session.observation(0).applied_impulse).length())
		var forward: Dictionary=session.observation(0)
		var progress: float=float(forward.position.x)-float(rest.position.x)
		var conserved: bool=world.get_wave_flow_status().water_quantity==water_start
		check(wet_peak>0.0 and thrust_peak>0.0,"actual wet propulsion on "+str(model))
		check(progress>5.0,"actual positive forward travel on "+str(model))
		check(conserved,"closed basin retains exact Water on "+str(model))
		successor_navigation.append({"model":str(model),"steps":semantic_steps-start_tick,"progress":progress,
			"peak_propulsor_wetness":wet_peak,"peak_applied_impulse":thrust_peak,"water_conserved":conserved})
	metrics.successor_navigation=successor_navigation
	check(successor_navigation.size()==4,"all four new models complete compact navigation trials")
	chosen_model=Boat.ID
	for cycle: int in 3:
		if not start_boat() or not steps(90) or not pulse("drop") or not pulse("anchor") or not pulse("drogue"): return
		check(session._rigs[0].bodies().size()==5,"repeat teardown/recreation retains exact bounded body roster")

func cargo_recovery_witness() -> void:
	chosen_model=&"pixelboat_platform"
	if not start_boat() or not steps(240): return
	var rig: CyberPhysicalActorRig=session._rigs[0]
	var equipment: RefCounted=rig._boat_runtime.equipment
	var start: Vector2=session.observation(0).position
	var original_mass: float=rig.pixelboat_state().attached_mass
	var body: RigidBody2D=rig.bodies()[1]
	var identity: RID=body.get_rid()
	var payload_mass: float=body.mass
	var conserved: String=world.get_wave_flow_status().water_quantity
	if not steps(60,{"move":Vector2.UP,"boat":{"brace":true}}) or not steps(90): return
	var progress: float=Vector2(session.observation(0).position).x-start.x
	check(progress>5.0,"engineering platform transports existing physical payload")
	if not pulse("drop") or not steps(18): return
	check(rig._detached.has(1) and rig.physical_joint_count()==6 and body.get_rid()==identity,"transported cargo is released as the same actual body")
	var peak_load: float=0.0
	var recovered: bool=false
	for tick: int in 360:
		if not real_step({"boat":{"recover":true,"brace":true}}): return
		peak_load=maxf(peak_load,float(equipment.cargo_load))
		if not rig._detached.has(1):
			recovered=true
			break
	check(recovered and rig.physical_joint_count()==8 and body.get_rid()==identity and body.mass==payload_mass,"finite winch recovers the released payload with original identity and mass")
	check(peak_load>0.0 and peak_load<=160.0001,"real finite cargo winch is exercised")
	check(is_equal_approx(float(rig.pixelboat_state().attached_mass),original_mass),"recovery restores attached mass without duplication")
	if not real_step(): return
	check(equipment.cargo_target==-1 and equipment.cargo_load==0.0,"releasing held recovery neutralizes winch")
	check(world.get_wave_flow_status().water_quantity==conserved,"cargo operation retains exact closed-basin Water")
	metrics.cargo_recovery={"travel":progress,"peak_load":peak_load,"captured":recovered,"recoveries":equipment.cargo_recoveries,"same_body":body.get_rid()==identity}
	chosen_model=Boat.ID

func run() -> void:
	pure_witnesses()
	if "--pure" in OS.get_cmdline_user_args():
		print("PIXELBOATS_RENAISSANCE_MECHANICS: %d checks, %d failures, 0 semantic steps" % [checks,failures])
		quit(1 if failures else 0)
		return
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"actual native and Rapier runtime available"):
		quit(1)
		return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new()
	root.add_child(host)
	if failures==0: control_witnesses()
	if failures==0: live_parameter_witness()
	if failures==0: equipment_witnesses()
	if failures==0: flooding_witnesses()
	if failures==0: full_flood_recovery_witness()
	if failures==0: retrieval_witness()
	if failures==0: delayed_loading_witness()
	if failures==0: compound_witness()
	if failures==0: multiple_vessel_witness()
	if failures==0: lifecycle_witnesses()
	if failures==0: cargo_recovery_witness()
	if session!=null:
		session.close()
		session.free()
	if host!=null: host.free()
	if not step_times.is_empty():
		step_times.sort()
		metrics.step_timing_us={"count":step_times.size(),"p50":step_times[int(step_times.size()*0.5)],
			"p95":step_times[mini(step_times.size()-1,int(step_times.size()*0.95))],
			"p99":step_times[mini(step_times.size()-1,int(step_times.size()*0.99))],"maximum":step_times[-1]}
	metrics.total_semantic_steps=semantic_steps
	metrics.simulated_seconds=semantic_steps*DT
	print("PIXELBOATS_RENAISSANCE_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_RENAISSANCE_MECHANICS: %d checks, %d failures, %d semantic steps" % [checks,failures,semantic_steps])
	quit(1 if failures else 0)
