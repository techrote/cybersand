extends SceneTree

# Real native water + ordinary Workbench actor/Rapier owner, synchronous
# qualification. Headless results do not establish owner-perceived playfeel.
const Session = preload("res://scripts/physical_actor_session.gd")
const Registry = preload("res://scripts/workbench_actor_catalog.gd")
const Boat = preload("res://scripts/pixelboat_profile.gd")
const Rig = preload("res://scripts/physical_actor_rig.gd")
const BoatController = preload("res://scripts/pixelboat_controller.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const DT := 1.0/60.0
const SIZE := Vector2i(384,256)
var checks: int = 0
var failures: int = 0
var bridge: Variant
var checked: Dictionary
var world: Variant
var host: Node2D
var session: CyberPhysicalActorSession
var metrics: Dictionary = {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		push_error("PIXELBOATS_HYDROMECHANICS: "+label)
	return ok


func prepare(sample: Dictionary, wave: bool = true) -> bool:
	var generic:=PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset: int=(int(member.first_proxy)-1)*17
		var values: PackedFloat64Array=sample.states
		var center: Vector2=Vector2(values[offset+12],values[offset+13])-Vector2(member.get("hydromechanical_com_offset",Vector2.ZERO)).rotated(values[offset+3])
		generic.append_array(PackedFloat32Array([member.id,center.x,center.y,values[offset+3],
			values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options := {"workbench_extent":SIZE,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":sample,"region":PackedInt32Array([0,0,SIZE.x,SIZE.y]),
		"intent":"exploratory","definition_hash":checked.hash,"initial_bodies":generic,
		"workbench_worker_threads":1}
	if wave: options.workbench_wave_flow=true
	var cells := PackedInt32Array([0,252,384,4,1,0,0,4,252,1,380,0,4,252,1,4,96,376,156,3])
	var token: int = bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	if token<=0: print("PIXELBOATS_PREPARATION: ",bridge.get_last_error())
	return token>0 and bridge.commit_liquid_world(world,token)


func sample_at(position: Vector2, velocity: Vector2 = Vector2.ZERO, angle: float = 0.0, serial: int = 1) -> Dictionary:
	return {"session":1,"epoch":1,
		"states":PackedFloat64Array([1,position.x,position.y,angle,24,12,velocity.x,velocity.y,0,3.5,serial,210,position.x,position.y,.4,DT,1]),
		"geometry":PackedFloat64Array([0,0,24,12]),
		"bodies":[{"id":1,"instance_id":1,"generation":1,"first_proxy":1,"count":1,"budget":20.0,
			"gravity":156.0,"external_drive":false,"hydromechanics":Boat.hydro_defaults(),"hydromechanical_probe":Vector2(-14,3)}]}


func native_response(position: Vector2, velocity: Vector2 = Vector2.ZERO, angle: float = 0.0, wave: bool = true, planing: float = 0.0, model: String = "") -> Dictionary:
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var sample := sample_at(position,velocity,angle)
	if planing>0.0: sample.bodies[0].hydromechanics["planing"]=planing
	if not model.is_empty(): sample.bodies[0].hydromechanics["model"]=model
	if not check(prepare(sample,wave),"prepare native hydro body"): return {}
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,true),"native hydro sample accepted"): return {}
	var packet: Dictionary=world.workbench_coupling_results()
	if not check(packet.valid and packet.rows.size()==1 and packet.rows[0].has("hydromechanics"),"valid copied hydro receipt"): return {}
	var hash_before: String=world.get_physical_state_hash()
	check(world.workbench_coupling_results()==packet and world.get_physical_state_hash()==hash_before,"repeated hydro readback is pure")
	return packet.rows[0].hydromechanics


func static_witnesses() -> void:
	var propulsor:=BoatController.new()
	check(propulsor.configure(Boat.boat_defaults()),"bounded propulsor profile accepted")
	var air: Dictionary={}
	for tick: int in 60:
		air=propulsor.advance({"move":Vector2.UP},0.3,Vector2(-26,4),0.0,DT)
	check(air.force==Vector2.ZERO and air.torque==0.0,"full commanded throttle supplies no airborne force")
	var full_power: Dictionary=propulsor.advance({"move":Vector2.UP},0.0,Vector2(-26,4),1.0,DT)
	check(Vector2(full_power.force).x>200.0 and float(full_power.torque)<0.0,"wet thrust acts at the stern mounting point")
	var braced: Dictionary=propulsor.advance({"move":Vector2.UP,"boat":{"brace":true}},0.0,Vector2(-26,4),1.0,DT,2.0,700.0)
	check(braced.force==full_power.force and braced.brace_torque<0.0,"Brace adds angular damping without increasing thrust")
	propulsor.cancel()
	var left: Dictionary=propulsor.advance({"move":Vector2.LEFT},0.0,Vector2(-26,4),0.0,DT)
	var right: Dictionary=propulsor.advance({"move":Vector2.RIGHT},0.0,Vector2(-26,4),0.0,DT)
	check(left.force==Vector2.ZERO and right.force==Vector2.ZERO and float(left.torque)<0.0 and float(right.torque)>0.0,"A/D give opposite airborne torque without propulsion")
	var neutral: Dictionary=propulsor.advance({"move":Vector2.ZERO},1.5,Vector2(-26,4),0.0,DT)
	check(neutral.force==Vector2.ZERO and neutral.torque==0.0,"neutral has no upright servo")
	for tick: int in 60:
		propulsor.advance({"move":Vector2.UP,"boat":{"unweight":true}},PI*0.5,Vector2(-26,4),1.0,DT)
	var space: Dictionary=propulsor.advance({"boat":{"unweight":true},"move":Vector2(-1,-1)},PI*0.5,Vector2(-26,4),1.0,DT)
	check(absf(Vector2(space.force).x)<0.01 and Vector2(space.force).y>200.0 and float(space.steering_torque)<0.0 and is_equal_approx(float(space.gravity_multiplier),0.2),"Unweight changes vessel weight while rotated thrust and steering remain independent")
	propulsor.cancel()
	check(propulsor.throttle==0.0 and propulsor.trim==0.0,"control cancellation clears future propulsive demand")
	var dry:=native_response(Vector2(128,70))
	if dry.is_empty(): return
	check(dry.wet_area==0.0 and dry.impulse==Vector2.ZERO and dry.torque==0.0 and dry.propulsor_wetness==0.0,"dry body gets no lift, drag, pitch assistance or propulsor authority")
	var full:=native_response(Vector2(128,120))
	check(absf(float(full.wet_area)-288.0)<0.01,"fully submerged volume equals actual rectangle area")
	check(absf(Vector2(full.buoyancy_impulse).y+0.02*288.0*156.0*DT)<0.001,"native displaced-volume hydrostatics has expected units")
	var partial:=native_response(Vector2(128,96))
	# The first real overlap ejects the initially hidden Water into adjacent
	# columns; the measured displaced surface may rise above the initial y=96.
	check(float(partial.wet_area)>80.0 and float(partial.wet_area)<288.0,"partial submersion measures fractional draft after real displacement")
	var pitched:=native_response(Vector2(128,96),Vector2.ZERO,0.2)
	check(float(pitched.buoyancy_torque)<-0.1,"bow-down immersion supplies restoring torque through buoyancy location")
	var moving:=native_response(Vector2(128,96),Vector2(32,0))
	check(Vector2(moving.resistance_impulse).x<0.0,"wet body resists forward coasting")
	var shallow:=native_response(Vector2(128,96),Vector2(0,8))
	var hard:=native_response(Vector2(128,96),Vector2(0,35))
	check(Vector2(hard.resistance_impulse).y<Vector2(shallow.resistance_impulse).y*3.0,"hard water entry produces stronger resistance than gentle entry")
	var current:=native_response(Vector2(128,96),Vector2(32,0),0.0,false)
	check(float(current.wet_area)>80.0 and Vector2(current.resistance_impulse).x<0.0,"Current Water shares generic buoyancy/drag opt-in")
	var quantity: String=world.get_wave_flow_status().get("water_quantity","")
	# Profile metadata is immutable for a prepared physical owner.
	var altered:=sample_at(Vector2(128,96),Vector2(32,0),0.0,2)
	altered.bodies[0].hydromechanics.density=0.04
	check(not world.prepare_workbench_coupling(altered.states,altered.geometry,altered.bodies,1,1,true),"live hydro coefficient mutation refused; fresh preparation required")
	if not quantity.is_empty(): check(world.get_wave_flow_status().water_quantity==quantity,"refused hydro mutation preserves Water quantity")
	for bad: Variant in [{"density":0.0,"drag":1.0,"slam":1.0},{"density":0.02,"drag":NAN,"slam":1.0},{"density":0.02,"drag":1.0,"slam":1.0,"unknown":1}]:
		var invalid:=sample_at(Vector2(128,96))
		invalid.bodies[0].hydromechanics=bad
		world=ClassDB.instantiate(&"CyberNativeCellWorld")
		check(not prepare(invalid),"native rejects malformed/nonfinite hydro profile")
	# Actual native adapter reads a prescribed moving, inclined hull against
	# real Water. This is a force receipt witness, not free vessel navigation.
	var planing:=native_response(Vector2(128,96),Vector2(60,0),-0.2,true,1.0)
	var no_planing:=native_response(Vector2(128,96),Vector2(60,0),-0.2,true)
	if not planing.is_empty() and not no_planing.is_empty():
		check(Vector2(planing.planing_impulse).y<0.0 and float(planing.planing_coefficient)==1.0,"native wet inclined keel reports actual dynamic lift")
		check(Vector2(no_planing.planing_impulse)==Vector2.ZERO,"native opt-out leaves no added planing impulse")
		check(Vector2(planing.buoyancy_impulse).distance_to(Vector2(no_planing.buoyancy_impulse))<0.001,"planing does not alter hydrostatic displacement")
	var planing_dry:=native_response(Vector2(128,70),Vector2(60,0),-0.2,true,1.0)
	var planing_deep:=native_response(Vector2(128,125),Vector2(60,0),-0.2,true,1.0)
	if not planing_dry.is_empty() and not planing_deep.is_empty():
		check(Vector2(planing_dry.planing_impulse).length()<0.00001 and Vector2(planing_deep.planing_impulse).length()<0.00001,"dry and fully submerged native receipts have no free-surface correction")
	var maximum:=sample_at(Vector2(190,128),Vector2.ZERO,PI/4.0)
	maximum.states[4]=128.0; maximum.states[5]=128.0
	maximum.geometry=PackedFloat64Array([0,0,128,128])
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if check(prepare(maximum),"maximum admitted rotated hydro geometry prepares"):
		check(world.prepare_workbench_coupling(maximum.states,maximum.geometry,maximum.bodies,1,1,true),"maximum geometry has bounded coupling")
		var maximum_packet: Dictionary=world.workbench_coupling_results()
		if check(maximum_packet.valid,"maximum geometry returns explicit valid hydro result"):
			var maximum_hydro: Dictionary=maximum_packet.rows[0].hydromechanics
			check(int(maximum_hydro.sample_rows)<=192 and int(maximum_hydro.volume_samples)<=4096,"row and quadrature capacity holds at maximum rotation")
	var overlap:=sample_at(Vector2(128,120))
	overlap.bodies[0].count=2
	overlap.states=PackedFloat64Array([1,125,120,0,12,12,0,0,0,3.5,1,210,128,120,.4,DT,1,
		2,131,120,0,12,12,0,0,0,3.5,1,210,128,120,.4,DT,1])
	overlap.geometry=PackedFloat64Array([-3,0,12,12,3,0,12,12])
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	check(not prepare(overlap),"overlapping compound volumes are refused before hydro can double-count them")
	metrics.static={"partial_area":partial.wet_area,"full_area":full.wet_area,
		"pitched_torque":pitched.buoyancy_torque,"coast_impulse":moving.resistance_impulse,
		"gentle_entry":shallow.resistance_impulse,"hard_entry":hard.resistance_impulse}


func actor(mass: float = 1.0, position: Vector2 = Vector2(104,86), angle: float = 0.0) -> Dictionary:
	var control:=Registry.default_control(str(Boat.ID))
	control.source="human"
	return {"model":str(Boat.ID),"instance_id":101,"position":position,"spawn_rotation":angle,"producer":"human",
		"usable_index":-1,"workbench_control":control,"canvas_extent":SIZE,
		"workbench_options":{"response":"LA-SELECTIVE","budget":20.0,"mass_multiplier":mass,
			"inertia_multiplier":1.0,"thrust_multiplier":1.0,"torque_multiplier":1.0,"boost_multiplier":2.0}}


func start_boat(mass: float = 1.0, position: Vector2 = Vector2(104,86), angle: float = 0.0) -> bool:
	if session!=null:
		session.close()
		session.free()
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	session=Session.new()
	host.add_child(session)
	if not check(session.configure([actor(mass,position,angle)],host.get_world_2d().space,11),"ordinary Workbench motorboat session configured / "+session.last_error): return false
	var sample:=session.pack_workbench_sample()
	check(sample.bodies.size()==5 and sample.states.size()==10*17,"hull and four physical equipment bodies own ten native proxies")
	if not check(prepare(sample),"native prepares the real boat geometry"): return false
	check(session.bridge.queue_hard_surface_chunk_snapshot(world.get_hard_surface_chunk_rectangles()),"real native terrain queued to Rapier")
	session.bridge.process_hard_surface_collider_budget(256,0)
	return true


func step_boat(move: float = 0.0, brace: bool = false) -> bool:
	return step_action({"move":Vector2(0,-move),"boat":{"brace":brace},"effort":1.0})


func step_action(action: Dictionary) -> bool:
	if not session.submit_workbench_action(101,action,
			{"q":false,"e":false,"s":false,"boost":false},false):
		check(false,"human control lease accepted")
		return false
	session.advance(DT)
	var sample:=session.pack_workbench_sample()
	if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true):
		check(false,"real boat native coupling accepted at step %d" % session.tick)
		return false
	# The ordinary desktop worker explicitly invokes this exclusive-owner hook
	# once before a semantic tick; a synchronous fixture must do the same.
	world.water_driver_before_tick()
	if not world.simulation_tick():
		check(false,"real native boating tick completed")
		return false
	session.apply_workbench_results(session.tick,world.workbench_coupling_results())
	if not session.bridge.last_application.accepted:
		check(false,"real boat response consumed / "+str(session.bridge.last_application))
		return false
	session.bridge.step()
	session.complete_step()
	return true


func run_steps(count: int, move: float = 0.0, brace: bool = false) -> bool:
	for tick: int in count:
		if not step_boat(move,brace): return false
	return true


func physical_witnesses() -> void:
	host=Node2D.new()
	root.add_child(host)
	if not start_boat(): return
	var water_start: String=world.get_wave_flow_status().water_quantity
	if not run_steps(240): return
	var rest: Dictionary=session.observation(0)
	check(absf(Vector2(rest.velocity).y)<12.0 and Vector2(rest.position).y>86.0 and Vector2(rest.position).y<105.0,"real boat floats at bounded equilibrium draft")
	check(absf(float(rest.angular_velocity))<1.0,"real buoyancy and wet drag settle angular motion")
	var rest_x: float=rest.position.x
	if not run_steps(120,1.0): return
	var forward: Dictionary=session.observation(0)
	check(forward.position.x>rest_x+8.0 and forward.velocity.x>5.0,"forward throttle drives real hull through Water")
	check(Vector2(forward.applied_impulse).x>0.0,"propulsion is an applied stern force")
	if not run_steps(90): return
	var coast: Dictionary=session.observation(0)
	check(Vector2(coast.applied_impulse).length()<0.001,"neutral throttle reaches zero propulsive force")
	check(absf(coast.velocity.x)<absf(forward.velocity.x),"coasting loses speed through Water resistance")
	if not run_steps(180,-1.0): return
	var reverse: Dictionary=session.observation(0)
	check(reverse.velocity.x < -3.0,"reverse throttle brakes then drives astern")
	check(world.get_wave_flow_status().water_quantity==water_start,"coupled boating preserves exact closed Water quantity")
	var wake: Dictionary=world.get_water_driver().get("wake",{})
	check(int(wake.get("changed_faces",0))>0 or int(wake.get("last_changed_faces",0))>0,"real moving hull changes retained Water flow")
	metrics.motion={"rest":rest.position,"rest_velocity":rest.velocity,"forward":forward.position,
		"forward_velocity":forward.velocity,"coast_velocity":coast.velocity,"reverse_velocity":reverse.velocity,"wake":wake}
	if not start_boat(1.7) or not run_steps(300): return
	var loaded: Dictionary=session.observation(0)
	check(loaded.position.y>rest.position.y+0.5,"higher real mass increases equilibrium draft")
	metrics.motion.loaded=loaded.position
	if not start_boat() or not run_steps(240): return
	check(Vector2(session.observation(0).position).distance_to(rest.position)<1.0,"reset repeats the same calm-water initial condition")
	if not run_steps(120,1.0,true): return
	var braced_motion: Dictionary=session.observation(0)
	check(bool(braced_motion.boat.get("brace",false)) and braced_motion.position.x>rest_x+8.0 and float(braced_motion.boat.brace_torque)*float(braced_motion.boat.angular_velocity)<=0.001,"Brace resists spin while actual wet propulsion remains active")
	metrics.motion.braced_velocity=braced_motion.velocity
	metrics.motion.loaded_velocity=loaded.velocity


func trajectory(count: int, throttle: float = 0.0) -> Dictionary:
	var result := {"minimum_y":INF,"maximum_y":-INF,"minimum_angle":INF,"maximum_angle":-INF,
		"maximum_fall_speed":0.0,"maximum_entry_impulse":0.0,"maximum_wet_area":0.0,
		"minimum_wet_area":INF,"capacity_limited_steps":0,"completed_steps":0,"samples":[]}
	var previous_angle: float=session.observation(0).rotation
	var unwrapped_angle: float=previous_angle
	for tick: int in count:
		if not step_boat(throttle): break
		var observation: Dictionary=session.observation(0)
		var hydro: Dictionary=observation.get("hydromechanics",{})
		result.minimum_y=minf(result.minimum_y,observation.position.y)
		result.maximum_y=maxf(result.maximum_y,observation.position.y)
		# Crossing +/-PI is not an artificial full revolution in the witness.
		unwrapped_angle+=wrapf(float(observation.rotation)-previous_angle,-PI,PI)
		previous_angle=observation.rotation
		result.minimum_angle=minf(result.minimum_angle,unwrapped_angle)
		result.maximum_angle=maxf(result.maximum_angle,unwrapped_angle)
		result.maximum_fall_speed=maxf(result.maximum_fall_speed,observation.velocity.y)
		result.maximum_entry_impulse=maxf(result.maximum_entry_impulse,-Vector2(hydro.get("resistance_impulse",Vector2.ZERO)).y)
		result.maximum_wet_area=maxf(result.maximum_wet_area,float(hydro.get("wet_area",0.0)))
		result.minimum_wet_area=minf(result.minimum_wet_area,float(hydro.get("wet_area",0.0)))
		result.capacity_limited_steps+=int(float(hydro.get("capacity_scale",1.0))<0.9999)
		result.completed_steps+=1
		if tick%30==0:
			result.samples.append({"step":tick,"position":observation.position,"velocity":observation.velocity,
				"rotation":observation.rotation,"angular_velocity":observation.angular_velocity,"wet_area":hydro.get("wet_area",0.0),
				"resistance":hydro.get("resistance_impulse",Vector2.ZERO),"capacity_scale":hydro.get("capacity_scale",1.0)})
	result.final=session.observation(0).position
	result.final_velocity=session.observation(0).velocity
	result.final_angle=unwrapped_angle
	return result


func dynamic_witnesses() -> void:
	metrics.entries=[]
	for specification: Dictionary in [{"name":"flat","angle":0.0,"mass":1.0},
			{"name":"bow_down","angle":0.38,"mass":1.0},{"name":"loaded_bow_down","angle":0.38,"mass":1.6}]:
		if not start_boat(specification.mass,Vector2(104,28),specification.angle): return
		var water: String=world.get_wave_flow_status().water_quantity
		var path:=trajectory(300)
		path.name=specification.name
		path.mass_multiplier=specification.mass
		check(path.completed_steps==300 and path.maximum_fall_speed>90.0,"high-speed "+specification.name+" drop completes actual coupled entry")
		check(path.maximum_entry_impulse>10.0 and path.maximum_wet_area>250.0,"entry resistance engages the submerged hull: "+specification.name)
		check(path.final.y<125.0 and absf(path.final_velocity.y)<20.0,"boat resurfaces and recovers after "+specification.name+" entry")
		check(world.get_wave_flow_status().water_quantity==water,"closed Water quantity survives "+specification.name+" impact")
		metrics.entries.append(path)
	if not start_boat(1.0,Vector2(104,70),deg_to_rad(120.0)): return
	var capsize:=trajectory(360)
	check(capsize.completed_steps==360 and capsize.maximum_angle-capsize.minimum_angle>0.1,"overturned hull has free dynamic angular response")
	check(Vector2(capsize.final).is_finite(),"overturned entry stays finite without artificial righting")
	metrics.capsize=capsize
	if not start_boat() or not run_steps(240): return
	var water: String=world.get_wave_flow_status().water_quantity
	var request: Dictionary=world.set_water_driver({"enabled":true,"region":Rect2i(320,80,16,150),
		"amplitude":30.0,"period_ticks":64,"current":-2.0,"restart":true})
	if not check(bool(request.get("accepted",false)),"rough-water driver acts through real native Water"): return
	var rough:=trajectory(600)
	rough.driver=world.get_water_driver()
	check(rough.completed_steps==600 and int(rough.driver.changed_faces)>0,"rough Water advances accepted native forcing and coupled boat")
	check(rough.maximum_y-rough.minimum_y>1.0 and rough.maximum_angle-rough.minimum_angle>0.02,"travelling forced Water changes boat height and pitch")
	check(world.get_wave_flow_status().water_quantity==water,"rough-water driving and repeated hull interaction preserve closed Water quantity")
	metrics.rough=rough


func plain(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x,value.y]
	if value is Dictionary:
		var result: Dictionary={}
		for key: Variant in value: result[str(key)]=plain(value[key])
		return result
	if value is Array:
		var result: Array=[]
		for item: Variant in value: result.append(plain(item))
		return result
	return value


func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"source-matched native and Rapier runtime available"):
		quit(1); return
	check(Rig.validate_definition(Boat.definition()).is_empty(),"physical boat geometry validates")
	check(Registry.has_model(str(Boat.ID)) and Registry.proxy_count(str(Boat.ID))==10,"boat is an ordinary shared Workbench catalogue model")
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	static_witnesses()
	physical_witnesses()
	if failures==0: dynamic_witnesses()
	if session!=null:
		session.close()
		session.free()
	if host!=null: host.free()
	print("PIXELBOATS_HYDROMECHANICS_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_HYDROMECHANICS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
