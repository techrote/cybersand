extends "res://tests/test_pixelboats_hydromechanics.gd"

# Inherited fixtures use the actual native World, production Workbench body
# owner and selected Rapier backend. Every new hull explicitly selects v2;
# ordinary legacy actor definitions and the inherited population stay intact.
var selected_vessel: StringName = Boat.ID
var maritime_extent: Vector2i = SIZE
var engine_power: float = 1.0
var helm_torque: float = -1.0
var shaft_rating: float = 0.0


func actor(mass: float = 1.0, position: Vector2 = Vector2(104,86), angle: float = 0.0) -> Dictionary:
	var value: Dictionary=super.actor(mass,position,angle)
	value.model=str(selected_vessel)
	value.workbench_control=Registry.default_control(str(selected_vessel))
	value.workbench_control.source="human"
	value.workbench_options.hydromechanics={"density":0.02,"drag":1.0,"slam":1.0,"planing":1.0,"model":"maritime-v2"}
	value.canvas_extent=maritime_extent
	if engine_power!=1.0 or helm_torque>=0.0 or shaft_rating>0.0:
		value.workbench_options.boat=Boat.definition(selected_vessel).boat.duplicate(true)
		value.workbench_options.boat.thrust_multiplier=engine_power
		if helm_torque>=0.0: value.workbench_options.boat.steering_torque=helm_torque
		if shaft_rating>0.0: value.workbench_options.boat.shaft_power=shaft_rating
	return value


func prepare(sample: Dictionary, wave: bool = true) -> bool:
	if maritime_extent==SIZE: return super.prepare(sample,wave)
	var generic:=PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset: int=(int(member.first_proxy)-1)*17
		var values: PackedFloat64Array=sample.states
		var center: Vector2=Vector2(values[offset+12],values[offset+13])-Vector2(member.get("hydromechanical_com_offset",Vector2.ZERO)).rotated(values[offset+3])
		generic.append_array(PackedFloat32Array([member.id,center.x,center.y,values[offset+3],
			values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary={"workbench_extent":maritime_extent,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":sample,"region":PackedInt32Array([0,0,maritime_extent.x,maritime_extent.y]),
		"intent":"exploratory","definition_hash":checked.hash,"initial_bodies":generic,"workbench_worker_threads":1}
	if wave: options.workbench_wave_flow=true
	var width: int=maritime_extent.x
	var height: int=maritime_extent.y
	var cells:=PackedInt32Array([0,height-4,width,4,1,0,0,4,height-4,1,width-4,0,4,height-4,1,4,96,width-8,height-100,3])
	var token: int=bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	return token>0 and bridge.commit_liquid_world(world,token)


func maritime_static() -> void:
	var powered:=BoatController.new()
	var tuning: Dictionary=Boat.boat_defaults()
	tuning.shaft_power=8800.0
	check(powered.configure(tuning),"finite shaft rating is an explicit optional boat parameter")
	for tick: int in 60: powered.advance({"move":Vector2.UP},0.0,Vector2(-26,4),1.0,DT)
	var bollard: Dictionary=powered.advance({"move":Vector2.UP,"boat":{"tow":false}},0.0,Vector2(-26,4),1.0,DT)
	var fast: Dictionary=powered.advance({"move":Vector2.UP},0.0,Vector2(-26,4),1.0,DT,0.0,700.0,120.0)
	check(Vector2(bollard.force).x>200.0 and bool(bollard.valid),"powered bollard thrust and inert tow edge retain ordinary control")
	check(float(fast.propulsive_power)<=float(fast.shaft_power_limit)+0.00001 and float(fast.propulsion_power_scale)<0.5,"forward propeller power is bounded at high Water-relative speed")
	for tick: int in 60: powered.advance({"move":Vector2.DOWN},0.0,Vector2(-26,4),1.0,DT)
	var reverse: Dictionary=powered.advance({"move":Vector2.DOWN},0.0,Vector2(-26,4),1.0,DT,0.0,700.0,-120.0)
	var braking: Dictionary=powered.advance({"move":Vector2.DOWN},0.0,Vector2(-26,4),1.0,DT,0.0,700.0,120.0)
	check(Vector2(reverse.force).x<0.0 and float(reverse.propulsive_power)>0.0 and float(reverse.propulsive_power)<=float(reverse.shaft_power_limit)+0.00001,"powered reverse obeys its signed Water-relative shaft budget")
	check(Vector2(braking.force).x<-100.0 and float(braking.propulsive_power)<0.0,"reverse braking remains a bounded dissipative force")
	var partial: Dictionary=powered.advance({"move":Vector2.DOWN},0.0,Vector2(-26,4),0.5,DT,0.0,700.0,-120.0)
	var dry: Dictionary=powered.advance({"move":Vector2.DOWN},0.0,Vector2(-26,4),0.0,DT,0.0,700.0,-120.0)
	check(is_equal_approx(float(partial.shaft_power_limit),float(reverse.shaft_power_limit)*0.5) and dry.force==Vector2.ZERO and float(dry.shaft_power_limit)==0.0,"actual wetness scales shaft authority and dry propulsion supplies no power")
	# Independently recompute the finite isolated motor impulse's translational
	# and rotational work, including reversal within a coarse semantic step.
	var worst_motor_work_error: float=0.0
	var minimum_motor_work: float=INF
	for direction: float in [-1.0,1.0]:
		for tick: int in 60: powered.advance({"move":Vector2(0,-direction)},0.0,Vector2(-26,4),1.0,DT)
		for mass: float in [0.1,3.5,10.0]:
			for step: float in [1.0/120.0,1.0/30.0,0.1]:
				for speed: float in [-200.0,-10.0,0.0,10.0,200.0]:
					for mount: Vector2 in [Vector2(-26,4),Vector2(0,20)]:
						var response: Dictionary=powered.advance({"move":Vector2(0,-direction)},0.37,mount,1.0,step,0.0,70.0,speed,mass)
						var impulse: Vector2=Vector2(response.force)*step
						var spin: float=float(response.propulsion_torque)*step
						var work: float=Vector2(response.force).dot(Vector2.RIGHT.rotated(0.37))*speed*step+0.5*(impulse.length_squared()/mass+spin*spin/70.0)
						var error: float=work-float(response.shaft_step_work_limit)
						var tolerance: float=0.00001+0.000002*maxf(absf(work),float(response.shaft_step_work_limit))
						worst_motor_work_error=maxf(worst_motor_work_error,error)
						minimum_motor_work=minf(minimum_motor_work,work)
						check(error<tolerance and absf(work-float(response.propulsive_step_work))<tolerance,"finite propeller work includes actual force and independent mounting torque")
	metrics.propeller={"worst_finite_work_error":worst_motor_work_error,"minimum_finite_work":minimum_motor_work}
	var still: Dictionary=native_response(Vector2(128,96),Vector2.ZERO,0.0,true,1.0,"maritime-v2")
	if still.is_empty(): return
	check(still.model=="displaced-volume/maritime-v2" and is_equal_approx(float(still.hull_length),24.0) and is_equal_approx(float(still.hull_depth),12.0),"maritime native receipt identifies model and actual admitted geometry")
	var centre: Vector2=Vector2(still.center_of_buoyancy)-Vector2(128,96)
	check(absf(centre.cross(Vector2(still.buoyancy_impulse))-float(still.buoyancy_torque))<0.001,"reported native buoyancy centre reproduces displaced-volume moment")
	var moving: Dictionary=native_response(Vector2(128,96),Vector2(60,0),-0.2,true,1.0,"maritime-v2")
	if not moving.is_empty():
		check(Vector2(moving.planing_impulse).y<0.0 and float(moving.froude_number)>0.3,"actual inclined wet keel develops length-dependent dynamic lift")
		check(float(moving.resistance_dissipation)>=-0.00001 and float(moving.resistance_energy_change)<=float(moving.sampled_water_work)+0.00001,"native finite drag work is paid by sampled Water work")
	var deep: Dictionary=native_response(Vector2(128,130),Vector2(60,20),-0.2,true,1.0,"maritime-v2")
	if not deep.is_empty():
		check(is_equal_approx(float(deep.immersion),1.0) and Vector2(deep.entry_impulse).length()<0.00001 and Vector2(deep.planing_impulse).length()<0.00001 and Vector2(deep.wave_resistance_impulse).length()<0.00001,"fully submerged native hull has no recurring surface-entry or planing pressure")
		check(Vector2(deep.resistance_impulse).length()>0.1,"submerged native hull retains actual drag")
	for bad: Variant in ["future-v9",2,true,null]:
		var invalid: Dictionary=sample_at(Vector2(128,96))
		invalid.bodies[0].hydromechanics.model=bad
		world=ClassDB.instantiate(&"CyberNativeCellWorld")
		check(not prepare(invalid),"unknown or malformed native model selector is rejected")
	metrics.maritime_static={"still":still,"moving":moving,"deep":deep}


func maritime_force_ownership() -> void:
	var records: Array[Dictionary]=[]
	for model: String in ["wet-surface-v1","maritime-v2"]:
		var hydro: Dictionary=native_response(Vector2(128,104),Vector2(12,-3),0.17,true,0.0,model)
		if hydro.is_empty(): return
		var water: String=world.get_wave_flow_status().water_quantity
		if not check(world.simulation_tick(),"Water-only force-owner witness advances actual cellular Water"): return
		var packet: Dictionary=world.workbench_coupling_results()
		if not check(packet.valid and packet.rows.size()==1,"Water-only witness returns its generation-fenced completed row"): return
		var row: Dictionary=packet.rows[0]
		var difference: Vector2=Vector2(row.impulse)-Vector2(row.hydromechanics.impulse)
		if model=="maritime-v2":
			check(row.get("water_force_policy","")=="distributed-maritime-v2-plus-booked-parcel-momentum","maritime row identifies its single distributed Water-force owner")
			check(difference.length()<0.00001 and absf(float(row.torque)-float(row.hydromechanics.torque))<0.00001,"v2 completed wrench contains no second fixed overlap or attempted-flow Water push")
			check(Vector2(row.get("legacy_water_overlap_excluded",Vector2.ZERO)).length()+Vector2(row.get("legacy_water_contacts_excluded",Vector2.ZERO)).length()>0.01,"actual excluded legacy Water reactions are present in the stress fixture")
		else:
			check(difference.length()>0.01 and not row.has("water_force_policy"),"legacy v1 retains its original Water reaction as a matched control")
		check(world.get_wave_flow_status().water_quantity==water,"choosing the Water force owner preserves conservative cell movement")
		records.append({"model":model,"total_impulse":row.impulse,"hydro_impulse":row.hydromechanics.impulse,"difference":difference,
			"excluded_overlap":row.get("legacy_water_overlap_excluded",Vector2.ZERO),"excluded_contacts":row.get("legacy_water_contacts_excluded",Vector2.ZERO)})
	metrics.force_ownership=records


func maritime_vessels() -> void:
	metrics.maritime_vessels=[]
	for vessel: StringName in [&"pixelboat_rescue",&"pixelboat_hydrocraft",&"pixelboat_barge"]:
		selected_vessel=vessel
		if not start_boat(1.0,Vector2(72,86)) or not run_steps(180): return
		var start: Dictionary=session.observation(0)
		var water: String=world.get_wave_flow_status().water_quantity
		var peak_speed: float=0.0
		var peak_lift: float=0.0
		var minimum_dissipation: float=INF
		var max_fraction: float=0.0
		for step: int in 150:
			if not step_boat(1.0): return
			var observation: Dictionary=session.observation(0)
			var hydro: Dictionary=observation.get("hydromechanics",{})
			check(hydro.get("model","")=="displaced-volume/maritime-v2","actual production hull consumes matching maritime model")
			peak_speed=maxf(peak_speed,Vector2(observation.velocity).x)
			peak_lift=maxf(peak_lift,-Vector2(hydro.get("planing_impulse",Vector2.ZERO)).y/DT)
			minimum_dissipation=minf(minimum_dissipation,float(hydro.get("resistance_dissipation",-INF)))
			max_fraction=maxf(max_fraction,float(hydro.get("immersion",0.0)))
		var finish: Dictionary=session.observation(0)
		check(Vector2(finish.position).x>Vector2(start.position).x+12.0 and peak_speed>8.0,"maritime vessel makes actual coupled forward passage: "+str(vessel))
		check(minimum_dissipation>=-0.0001 and Vector2(finish.position).is_finite(),"maritime vessel remains finite with passive local resistance: "+str(vessel))
		check(world.get_wave_flow_status().water_quantity==water,"maritime passage preserves exact closed Water quantity: "+str(vessel))
		metrics.maritime_vessels.append({"vessel":str(vessel),"start":start.position,"finish":finish.position,"peak_speed":peak_speed,
			"peak_dynamic_lift":peak_lift,"minimum_resistance_dissipation":minimum_dissipation,"maximum_immersion":max_fraction,
			"final_attitude":finish.rotation,"final_velocity":finish.velocity})
	selected_vessel=Boat.ID


func maritime_high_speed() -> void:
	# Explicit active helm commands and rated engine settings are external
	# actuation. No pose/velocity setting or hidden hull-righting force is used.
	selected_vessel=&"pixelboat_hydrocraft"
	maritime_extent=Vector2i(4096,256)
	engine_power=2.0
	helm_torque=8000.0
	shaft_rating=float(Boat.vessel_parameters(selected_vessel).thrust)*40.0
	metrics.high_speed=[]
	for release_cargo: bool in [false,true]:
		if not start_boat(1.0,Vector2(72,86)) or not run_steps(180): return
		var members: Array=session.pack_workbench_sample().bodies
		var inherited_model: bool=members.size()==5
		for member: Dictionary in members: inherited_model=inherited_model and member.hydromechanics.get("model","")=="maritime-v2"
		check(inherited_model,"actual cargo, anchor and drogue inherit their maritime hull's Water force owner")
		var water: String=world.get_wave_flow_status().water_quantity
		var start: Dictionary=session.observation(0)
		var ids: Array[RID]=[]
		for body: RigidBody2D in session._rigs[0]._parts: ids.append(body.get_rid())
		var driver: Dictionary=world.set_water_driver({"enabled":true,"region":Rect2i(256,80,16,150),
			"amplitude":24.0,"period_ticks":96,"current":-1.0,"restart":true})
		if not check(bool(driver.get("accepted",false)),"high-speed passage uses real finite Water wave forcing"): return
		var peak_speed: float=0.0
		var peak_lift: float=0.0
		var late_lift: float=0.0
		var assisted_steps: int=0
		var peak_pitch: float=0.0
		var propulsion_work: float=0.0
		var helm_work: float=0.0
		var peak_shaft_power: float=0.0
		var power_overrun: float=0.0
		var step_work_overrun: float=0.0
		var finite_motor_work: float=0.0
		var commanded_work: float=0.0
		var available_work: float=0.0
		var water_work: float=0.0
		var dissipated_work: float=0.0
		var minimum_dissipation: float=INF
		var minimum_immersion: float=1.0
		var maximum_immersion: float=0.0
		var speed_windows: Array[float]=[]
		var window_speed: float=0.0
		for tick: int in 1080:
			var before: Dictionary=session.observation(0)
			var steering: float=clampf(25.0*wrapf(-0.12-float(before.rotation),-PI,PI)-4.0*float(before.angular_velocity),-1.0,1.0)
			if not step_action({"move":Vector2(steering,-1.0),"boat":{"drop":release_cargo and tick in [1,3]},"effort":1.0}): return
			var observation: Dictionary=session.observation(0)
			var hydro: Dictionary=observation.hydromechanics
			var load: Dictionary=observation.boat
			peak_shaft_power=maxf(peak_shaft_power,float(load.propulsive_power))
			power_overrun=maxf(power_overrun,float(load.propulsive_power)-float(load.shaft_power_limit))
			step_work_overrun=maxf(step_work_overrun,float(load.propulsive_step_work)-float(load.shaft_step_work_limit))
			finite_motor_work+=float(load.propulsive_step_work)
			commanded_work+=float(load.propulsive_power)*DT
			available_work+=float(load.shaft_power_limit)*DT
			water_work+=float(hydro.sampled_water_work)
			dissipated_work+=float(hydro.resistance_dissipation)
			minimum_dissipation=minf(minimum_dissipation,float(hydro.resistance_dissipation))
			minimum_immersion=minf(minimum_immersion,float(hydro.immersion))
			maximum_immersion=maxf(maximum_immersion,float(hydro.immersion))
			var lift: float=-Vector2(hydro.planing_impulse).y/DT
			peak_speed=maxf(peak_speed,Vector2(observation.velocity).x)
			window_speed+=Vector2(observation.velocity).x
			if (tick+1)%120==0:
				speed_windows.append(window_speed/120.0)
				window_speed=0.0
			peak_lift=maxf(peak_lift,lift)
			peak_pitch=maxf(peak_pitch,absf(wrapf(float(observation.rotation),-PI,PI)))
			if tick>=840: late_lift+=lift
			if Vector2(observation.velocity).x>50.0 and lift>0.1*float(load.hull_mass)*156.0: assisted_steps+=1
			var velocity_mid: Vector2=(Vector2(before.velocity)+Vector2(observation.velocity))*0.5
			var spin_mid: float=(float(before.angular_velocity)+float(observation.angular_velocity))*0.5
			propulsion_work+=(Vector2(load.force).dot(velocity_mid)+float(load.propulsion_torque)*spin_mid)*DT
			helm_work+=float(load.steering_torque)*spin_mid*DT
		var finish: Dictionary=session.observation(0)
		check(Vector2(finish.position).x>Vector2(start.position).x+200.0 and peak_speed>50.0,"bounded physical controls produce continuous high-speed rough-water travel")
		check(assisted_steps>=120 and peak_pitch<0.8,"sustained high-speed dynamic support remains controllable through actual waves")
		check(propulsion_work>0.0 and is_finite(helm_work),"high-speed actuation work is measured separately from passive hydrodynamics")
		check(power_overrun<0.00001 and peak_shaft_power<=shaft_rating*engine_power+0.00001 and finish.hydromechanics.has("propulsor_flow"),"actual native propulsor-flow observations bound positive shaft power")
		check(commanded_work<=available_work+0.00001 and minimum_dissipation>=-0.00001,"sustained propulsion obeys sampled work budget and passive hull drag dissipates energy")
		check(step_work_overrun<0.00001 and finite_motor_work<=available_work+0.00001,"actual production propeller's finite translational-plus-pitch impulse obeys its shaft energy budget")
		check(speed_windows.size()==9 and absf(speed_windows[-1]-speed_windows[-2])<maxf(5.0,0.1*speed_windows[-1])
			and Vector2(finish.position).x<float(maritime_extent.x-128),"eighteen-second powered passage reaches an interior speed plateau without boundary braking")
		check(world.get_wave_flow_status().water_quantity==water and int(world.get_water_driver().changed_faces)>0,"rough-water high-speed passage preserves exact closed Water quantity")
		var identity_retained: bool=ids.size()==session._rigs[0]._parts.size()
		for part: int in range(ids.size()): identity_retained=identity_retained and ids[part]==session._rigs[0]._parts[part].get_rid()
		check(identity_retained and session._rigs[0]._detached.size()==(2 if release_cargo else 0),"cargo operation preserves actual body identities and release topology")
		metrics.high_speed.append({"released_payloads":release_cargo,"start":start.position,"finish":finish.position,
			"peak_speed":peak_speed,"peak_dynamic_lift":peak_lift,"late_mean_dynamic_lift":late_lift/240.0,
			"dynamic_support_steps":assisted_steps,"peak_pitch":peak_pitch,"propulsion_work_estimate":propulsion_work,
			"helm_work_estimate":helm_work,"hull_mass":finish.boat.hull_mass,"assembly_mass":finish.boat.attached_mass,
			"peak_shaft_power":peak_shaft_power,"shaft_power_rating":shaft_rating*engine_power,"power_overrun":power_overrun,
			"commanded_propulsive_work":commanded_work,"available_shaft_work":available_work,
			"finite_propulsive_work":finite_motor_work,"maximum_step_work_overrun":step_work_overrun,
			"sampled_water_work":water_work,"resistance_dissipation":dissipated_work,"minimum_resistance_dissipation":minimum_dissipation,
			"minimum_immersion":minimum_immersion,"maximum_immersion":maximum_immersion,"two_second_mean_speeds":speed_windows,
			"late_dynamic_fraction_of_assembly_weight":late_lift/240.0/(float(finish.boat.attached_mass)*156.0),
			"final_velocity":finish.velocity})
	if metrics.high_speed.size()==2:
		check(float(metrics.high_speed[1].peak_speed)>1.2*float(metrics.high_speed[0].peak_speed),"releasing real wet cargo measurably changes high-speed loading and drag")
	maritime_extent=SIZE
	selected_vessel=Boat.ID
	engine_power=1.0
	helm_torque=-1.0
	shaft_rating=0.0


func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"source-matched native and Rapier runtime available"):
		quit(1); return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	maritime_static()
	if failures==0: maritime_force_ownership()
	if failures==0: physical_witnesses()
	if failures==0: dynamic_witnesses()
	if failures==0: maritime_vessels()
	if failures==0: maritime_high_speed()
	if session!=null:
		session.close()
		session.free()
	if host!=null: host.free()
	print("PIXELBOATS_MARITIME_HYDRODYNAMICS_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_MARITIME_HYDRODYNAMICS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
