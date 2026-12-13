extends "res://tests/test_pixelboats_marine_operations.gd"
# Continuous, freely moving production-Rapier navigation in a deep finite pool.
# Geometry-derived trim only positions real solid ballast; no attitude force.
const NAV_EXTENT:=Vector2i(1024,256)
var navigation_metrics: Dictionary={}

func real_step(action: Dictionary={}) -> bool:
	var accepted:=super.real_step(action)
	if not accepted:
		print("PIXELBOATS_SUBMERGED_REFUSAL ",JSON.stringify(plain({"tick":session.tick,
			"observation":session.observation(0),"state":session._rigs[0].pixelboat_state(),
			"sample":session.pack_workbench_sample(),"native":world.workbench_coupling_results(),
			"water":world.get_wave_flow_status()})))
	return accepted

func actor(mass: float=1.0,position: Vector2=Vector2(128,86),angle: float=0.0) -> Dictionary:
	var result:=super.actor(mass,position,angle)
	result.canvas_extent=NAV_EXTENT
	result.workbench_options["boat"]={"thrust_multiplier":1.0,"throttle_slew":2.4,
		"shaft_power":float(Boat.vessel_parameters(chosen_model).thrust)*40.0}
	return result

func prepare(sample: Dictionary,_wave: bool=true) -> bool:
	var generic:=PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset: int=(int(member.first_proxy)-1)*17
		var values: PackedFloat64Array=sample.states
		generic.append_array(PackedFloat32Array([member.id,values[offset+12],values[offset+13],values[offset+3],
			values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary={"workbench_extent":NAV_EXTENT,"workbench_response":"LA-SELECTIVE","workbench_sample":sample,
		"region":PackedInt32Array([0,0,NAV_EXTENT.x,NAV_EXTENT.y]),"intent":"exploratory","definition_hash":checked.hash,
		"initial_bodies":generic,"workbench_worker_threads":1,"workbench_wave_flow":true}
	var cells:=PackedInt32Array([0,252,1024,4,1,0,0,4,252,1,1020,0,4,252,1,4,96,1016,156,3])
	var token: int=bridge.prepare_liquid_world(world,cells,checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(),bridge.default_liquid_policy(),options)
	return token>0 and bridge.commit_liquid_world(world,token)

func submerged_witness(model: StringName) -> void:
	chosen_model=model
	if not start_boat(1.0,Vector2(128,86)): return
	var rig: Node2D=session._rigs[0]
	var ballast: float=MaritimeProfile.diving_ballast(model)
	var trim: float=MaritimeProfile.diving_trim(model,ballast)
	check(not rig._boat_runtime.settings.get("level_trim",false) and not Boat.boat_defaults().has("level_trim"),"legacy missing level-trim field remains manual")
	var original: Dictionary=rig.export_pixelboat_state()
	check(not rig.set_pixelboat_parameters({"level_trim":1}) and rig.export_pixelboat_state()==original,"malformed trim mode is refused before owner mutation")
	check(rig.set_pixelboat_parameters({"ballast":ballast,"trim":trim,"tank_fill":0.0,"tank_rate":64.0,"level_trim":true}),"install real neutral-dive ballast and geometry-derived trim")
	conserved_quantity=total_water()
	if not marine_steps(180): return
	check(rig.set_pixelboat_parameters({"depth_hold":true,"depth_target":155.0}),"select actual submerged navigation depth")
	var deep:=depth_window(1800)
	if deep.is_empty(): return
	check(absf(float(deep.mean)-155.0)<8.0,"physically descend and hold a submerged operating depth")
	check(absf(wrapf(float(deep.state.attitude),-PI,PI))<0.5,"real ballast trim produces a navigable submerged attitude")
	var begin: Vector2=session.observation(0).position
	var minimum: float=INF
	var maximum: float=-INF
	var maximum_pitch: float=0.0
	var maximum_speed: float=0.0
	var minimum_wet: float=1.0
	var minimum_wet_snapshot: Dictionary={}
	var trim_start: int=rig.pixelboat_state().flooding.transfer_ledger.trim_transfer
	var largest_pump_budget: int=0
	var prior_pump: Dictionary=world.get_pixelboat_flooding_state().owners[0]
	var samples: Array=[]
	for tick: int in 1200:
		var command: Dictionary={"move":Vector2(0,-0.35),"boat":{"brace":true}}
		if not real_step(command): return
		check(total_water()==conserved_quantity,"every submerged powered step preserves exact Water custody")
		var view: Dictionary=session.observation(0)
		minimum=minf(minimum,view.position.y)
		maximum=maxf(maximum,view.position.y)
		maximum_pitch=maxf(maximum_pitch,absf(wrapf(view.rotation,-PI,PI)))
		maximum_speed=maxf(maximum_speed,Vector2(view.velocity).length())
		var immersion: float=rig._hydro_observation.get("immersion",0.0)
		if immersion<minimum_wet:
			minimum_wet=immersion
			var origin: Vector2i=Vector2i(view.position)-Vector2i(40,20)
			var materials: Array[int]=[]
			var masks: Array[int]=[]
			var quantities: Array[int]=[]
			var face_flux: Array[int]=[]
			for y: int in range(origin.y,origin.y+40):
				for x: int in range(origin.x,origin.x+80):
					var cell: Dictionary=world.inspect_wave_flow_cell(Vector2i(x,y))
					materials.append(int(cell.get("material",-1)))
					masks.append(world.rigid_body_id_at(x,y))
					quantities.append(int(cell.get("stored_mass",-1)))
					face_flux.append(int(cell.get("face_flux",0)))
			var sampled: Dictionary=session.bridge.sampled_pose(101,int(session.bridge.last_application.bodies[0].sample))
			var native_pose: Transform2D=sampled.get("pose",Transform2D.IDENTITY)
			minimum_wet_snapshot={"tick":tick,"position":view.position,"angle":view.rotation,
				"native_origin":native_pose.origin,"native_angle":native_pose.get_rotation(),
				"hydro":rig._hydro_observation.duplicate(true),"origin":origin,"size":Vector2i(80,40),
				"materials":materials,"masks":masks,"quantities":quantities,"face_flux":face_flux}
		var pump: Dictionary=world.get_pixelboat_flooding_state().owners[0]
		var moved: int=0
		for stream: String in ["trim_transfer","ballast_ingress","ballast_discharge"]:
			moved+=int(pump.transfer_ledger[stream])-int(prior_pump.transfer_ledger[stream])
		largest_pump_budget=maxi(largest_pump_budget,moved)
		check(float(moved)<=float(prior_pump.tank_credit)+64.0*255.0*DT+0.00001,"trim and depth share one finite real pump budget")
		prior_pump=pump
		if tick%120==0: samples.append({"tick":tick,"position":view.position,"velocity":view.velocity,"attitude":view.rotation,"water_mass":rig.pixelboat_state().water_mass})
	var finish: Vector2=session.observation(0).position
	check(finish.x-begin.x>120.0,"actual propulsion continuously traverses a substantial submerged reach")
	check(minimum>128.0 and maximum<180.0 and minimum_wet>0.9,"travel remains genuinely submerged under ballast depth control")
	check(maximum_pitch<0.65,"submerged travel retains bounded physical attitude without an autopitch force")
	check(finish.x<980.0,"continuous underwater route stays inside the real basin")
	check(int(rig.pixelboat_state().flooding.transfer_ledger.trim_transfer)>trim_start,"level machinery actually redistributes owned Water internally")
	check(rig.set_pixelboat_parameters({"level_trim":false,"tank_trim":-0.2}),"operator can relinquish automatic trim to manual plumbing")
	if not marine_steps(2): return
	check(is_equal_approx(float(rig._boat_runtime.flood_settings.tank_trim),-0.2),"manual tank trim is not overwritten when level mode is off")
	check(rig.set_pixelboat_parameters({"level_trim":true}),"operator restores the physical trim governor")
	check(rig.set_pixelboat_parameters({"depth_target":120.0}),"operator requests a shallower moving-voyage depth")
	var ascent:=depth_window(1200)
	if ascent.is_empty(): return
	check(float(ascent.mean)<float(deep.mean)-20.0 and absf(float(ascent.mean)-120.0)<8.0,"same vessel ascends through real tank discharge")
	check(rig.set_pixelboat_parameters({"emergency_blow":true}),"emergency recovery from continuous submerged voyage")
	var recovered:=depth_window(900)
	if recovered.is_empty(): return
	check(float(recovered.mean)<115.0 and float(recovered.state.water_mass)<0.01,"original physical vessel returns to the surface with tanks empty")
	navigation_metrics[str(model)]={"ballast":ballast,"trim":trim,"deep":deep,"ascent":ascent,"recovered":recovered,
		"start":begin,"finish":finish,"minimum_y":minimum,"maximum_y":maximum,"maximum_pitch":maximum_pitch,
		"minimum_immersion":minimum_wet,"maximum_speed":maximum_speed,"samples":samples}
	navigation_metrics[str(model)]["minimum_wet_snapshot"]=minimum_wet_snapshot
	navigation_metrics[str(model)]["largest_pump_budget"]=largest_pump_budget

func vessel_models() -> Array[StringName]:
	var models: Array[StringName]=[&"pixelboat_survey"]
	if OS.get_cmdline_user_args().has("--include-tug"): models.append(&"pixelboat_tug")
	return models

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"actual maritime native and Rapier available"):
		quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new()
	root.add_child(host)
	var models:=vessel_models()
	for model: StringName in models: submerged_witness(model)
	check(navigation_metrics.size()==models.size(),"every selected vessel completes submerged travel ascent and emergency recovery")
	if session!=null:
		session.close()
		session.free()
	host.free()
	print("PIXELBOATS_SUBMERGED_NAVIGATION_METRICS ",JSON.stringify(plain(navigation_metrics)))
	print("PIXELBOATS_SUBMERGED_NAVIGATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
