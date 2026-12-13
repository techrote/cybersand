extends "res://tests/test_pixelboats_renaissance_mechanics.gd"
const MaritimeProfile=preload("res://scripts/pixelboat_maritime_profile.gd")

var conserved_quantity: int=0

func actor(mass: float=1.0,position: Vector2=Vector2(104,86),angle: float=0.0) -> Dictionary:
	var result:=super.actor(mass,position,angle)
	result.workbench_options["hydromechanics"]=MaritimeProfile.hydro(chosen_model)
	return result

func total_water() -> int:
	return int(world.get_wave_flow_status().water_quantity)+int(world.get_pixelboat_flooding_state().quantity)

func marine_step() -> bool:
	if not real_step(): return false
	return check(total_water()==conserved_quantity,"every completed marine step conserves external and owned Water")

func marine_steps(count: int) -> bool:
	for tick: int in count:
		if not marine_step(): return false
	return true

func depth_window(count: int,last: int=300) -> Dictionary:
	var values: Array[float]=[]
	var minimum: float=INF
	var maximum: float=-INF
	var max_speed: float=0.0
	for tick: int in count:
		if not marine_step(): return {}
		var state: Dictionary=session.observation(0)
		if tick>=count-last:
			values.append(state.position.y)
			minimum=minf(minimum,state.position.y)
			maximum=maxf(maximum,state.position.y)
			max_speed=maxf(max_speed,absf(state.velocity.y))
	var mean: float=0.0
	for value: float in values: mean+=value
	return {"mean":mean/maxi(1,values.size()),"minimum":minimum,"maximum":maximum,"max_speed":max_speed,
		"state":session._rigs[0].pixelboat_state(),"hydro":session._rigs[0]._hydro_observation.duplicate(true),"application":session.bridge.last_application.duplicate(true)}

func depth_witness() -> void:
	chosen_model=&"pixelboat_survey"
	if not start_boat(): return
	var rig: Node2D=session._rigs[0]
	check(rig.set_pixelboat_parameters({"ballast":1.9,"tank_fill":0.0,"tank_rate":64.0}),"survey installs finite solid ballast and metered real Water control")
	conserved_quantity=total_water()
	if not marine_steps(240): return
	var rest: Dictionary=session.observation(0)
	var dry_mass: float=rig._parts[0].mass
	check(rig.set_pixelboat_parameters({"depth_hold":true,"depth_target":155.0}),"submerged target selects tank-only depth governor")
	var deep:=depth_window(2400)
	if deep.is_empty(): return
	check(float(deep.mean)>rest.position.y+35.0,"actual tank loading descends into sustained submerged operation")
	check(absf(float(deep.mean)-155.0)<8.0 and float(deep.maximum)-float(deep.minimum)<12.0,"depth governor stabilizes actual vessel near target")
	check(rig._parts[0].mass>dry_mass and float(rig.pixelboat_state().water_mass)>0.0,"descent uses actual owned Water inertial mass")
	check(is_equal_approx(float(rig.pixelboat_state().gravity_multiplier),1.0),"depth governor preserves ordinary gravity")
	check(rig.set_pixelboat_parameters({"depth_target":120.0}),"operator requests ascent through metered ballast")
	var shallow:=depth_window(1800)
	if shallow.is_empty(): return
	check(float(shallow.mean)<float(deep.mean)-20.0 and absf(float(shallow.mean)-120.0)<8.0,"vessel physically ascends and holds second depth")
	check(rig.set_pixelboat_parameters({"emergency_blow":true}),"emergency discharge latches independent recovery")
	var surface:=depth_window(900)
	if surface.is_empty(): return
	check(float(surface.mean)<115.0 and float(rig.pixelboat_state().water_mass)<0.01,"emergency blow returns real Water and resurfaces")
	metrics.depth={"rest":rest.position,"deep":deep,"shallow":shallow,"surface":surface}

func rough_flood_witness() -> void:
	chosen_model=&"pixelboat_flood_test"
	if not start_boat(): return
	var rig: Node2D=session._rigs[0]
	check(rig.set_pixelboat_parameters({"ballast":3.0,"trim":-0.5,"damage_enabled":true,"breach_a":0.85,"breach_b":0.45}),"damaged vessel retains two independently leaking spaces")
	conserved_quantity=total_water()
	var driver: Dictionary=world.set_water_driver({"enabled":true,"region":Rect2i(320,80,16,150),"amplitude":30.0,"period_ticks":64,"current":-2.0,"restart":true})
	check(bool(driver.get("accepted",false)),"rough environment uses actual native Water forcing")
	var damaged:=depth_window(900)
	if damaged.is_empty(): return
	var water_mass: float=rig.pixelboat_state().water_mass
	check(water_mass>0.5 and float(damaged.mean)>110.0,"rough-water breaches cause real loading and loss of flotation")
	check(int(world.get_water_driver().get("changed_faces",0))>0,"rough-water forcing actually evolves exterior Water")
	check(rig.set_pixelboat_parameters({"bilge":true,"bilge_per_second":64.0}),"independent bilge fights remaining damage")
	var recovered:=depth_window(2400)
	if recovered.is_empty(): return
	check(float(rig.pixelboat_state().water_mass)<water_mass*0.5,"pumps remove real flooded inventory despite remaining leaks")
	check(float(recovered.mean)<float(damaged.mean)-10.0 and float(recovered.mean)<130.0,"actual damaged vessel refloats through bilge recovery")
	check(float(rig._boat_runtime.flood_settings.breach_a)==0.85 and float(rig._boat_runtime.flood_settings.breach_b)==0.45,"recovery does not silently repair the hull")
	metrics.rough_damage={"damaged":damaged,"recovered":recovered,"driver":world.get_water_driver()}

func impact_witness() -> void:
	chosen_model=Boat.ID
	if not start_boat(1.0,Vector2(350,45),0.5): return
	var rig: Node2D=session._rigs[0]
	check(rig.set_pixelboat_parameters({"damage_enabled":true}),"contact-driven seal damage admitted")
	for part: int in range(1,5): rig._boat_runtime.equipment._release(part)
	conserved_quantity=total_water()
	if not marine_steps(2): return
	PhysicsServer2D.body_apply_central_impulse(rig._parts[0].get_rid(),Vector2(1200,0))
	var contacts: Array=[]
	for tick: int in 90:
		if not marine_step(): return
		var direct: PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(rig._parts[0].get_rid())
		for i: int in direct.get_contact_count():
			contacts.append({"step":tick,"impulse":direct.get_contact_impulse(i),"point":direct.get_contact_local_position(i),"normal":direct.get_contact_local_normal(i),"position":direct.transform.origin})
	var damage: Dictionary=rig.pixelboat_state().get("damage",{})
	check(not damage.is_empty() and float(damage.get("impulse",0.0))>0.0,"oblique actual Rapier collision causes persistent hull seal damage")
	if not damage.is_empty():
		var point: Vector2=damage.point_local
		check(rig._boat_runtime._outside_hull(point),"oblique contact breach lies outside actual hull union")
		var key: String="breach_a" if int(damage.compartment)==0 else "breach_b"
		check(float(rig.export_pixelboat_state().flood_settings[key])>0.0,"impact damage joins ordinary voyage persistence")
	metrics.impact={"contacts":contacts,"damage":damage,"state":rig.pixelboat_state()}

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"rebuilt marine native and Rapier available"):
		quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new()
	root.add_child(host)
	var selected: String="all"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--marine-case="): selected=argument.trim_prefix("--marine-case=")
	if selected in ["all","depth"]: depth_witness()
	if selected in ["all","rough"]: rough_flood_witness()
	if selected in ["all","impact"]: impact_witness()
	if session!=null:
		session.close()
		session.free()
	host.free()
	print("PIXELBOATS_MARINE_OPERATIONS_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_MARINE_OPERATIONS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
