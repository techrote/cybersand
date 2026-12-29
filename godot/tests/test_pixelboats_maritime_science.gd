extends "res://tests/test_pixelboats_maritime_hydrodynamics.gd"

# Nine actual authored hulls, using their explicit maritime profiles. Native
# prescribed-pose force measurements are separate from free Rapier voyages.
# The timestep comparison checks the force adapter at fixed Water observations;
# it does not imply equivalence of cellular trajectories at different tick rates.
const Maritime = preload("res://scripts/pixelboat_maritime_profile.gd")
const CasePart = preload("res://tests/support/case_part.gd")
var vessels: Array=CasePart.of(Boat.IDS)
var initial_solid_ballast: float=0.0
var initial_trim: float=0.0
# Fixed before this population, from the retained 15,600-step CP08 diagnostic.
# Every four-second window remains visible; none is selected for acceptance.
const LOADING_ARM_STEPS: int=3600
const LOADING_WINDOW_STEPS: int=240
var loading_water: String=""
var loading_bodies: Array[RID]=[]
var loading_masses: Array[float]=[]
var loading_observations: int=0
var loading_water_errors: int=0
var loading_identity_errors: int=0
var loading_mass_errors: int=0


func actor(mass: float = 1.0, position: Vector2 = Vector2(104,86), angle: float = 0.0) -> Dictionary:
	var value: Dictionary=super.actor(mass,position,angle)
	value.workbench_options.hydromechanics=Maritime.hydro(selected_vessel)
	value.workbench_options.boat=Boat.definition(selected_vessel).boat.duplicate(true)
	value.workbench_options.boat.shaft_power=float(Boat.vessel_parameters(selected_vessel).thrust)*40.0
	value.workbench_options.boat.ballast=initial_solid_ballast
	value.workbench_options.boat.trim=initial_trim
	return value


func hull_sample(vessel: StringName, position: Vector2, velocity: Vector2, angle: float, dt: float) -> Dictionary:
	var definition: Dictionary=Boat.definition(vessel)
	var hull: Dictionary=definition.parts[0]
	var states:=PackedFloat64Array()
	var geometry:=PackedFloat64Array()
	var proxy: int=1
	for rectangle: Dictionary in hull.collision_rects:
		var local: Vector2=rectangle.center
		var center: Vector2=position+local.rotated(angle)
		var size: Vector2=rectangle.size
		states.append_array(PackedFloat64Array([proxy,center.x,center.y,angle,size.x,size.y,
			velocity.x,velocity.y,0.0,hull.mass,1,hull.inertia,position.x,position.y,hull.friction,dt,1]))
		geometry.append_array(PackedFloat64Array([local.x,local.y,size.x,size.y]))
		proxy+=1
	return {"session":1,"epoch":1,"states":states,"geometry":geometry,
		"bodies":[{"id":1,"instance_id":1,"generation":1,"first_proxy":1,"count":proxy-1,"budget":20.0,
			"gravity":156.0,"external_drive":false,"hydromechanics":Maritime.hydro(vessel),"hydromechanical_probe":definition.propulsor_mount}]}


func hull_response(vessel: StringName, depth: float, speed: float = 0.0, angle: float = 0.0, dt: float = DT) -> Dictionary:
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var sample: Dictionary=hull_sample(vessel,Vector2(384,depth),Vector2(speed,0),angle,dt)
	if not check(prepare(sample,false),"actual authored hull prepares against prescribed native Water"): return {}
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,true),"actual hull force sample is admitted"): return {}
	var packet: Dictionary=world.workbench_coupling_results()
	if not check(bool(packet.get("valid",false)) and packet.rows.size()==1,"native authored hull has a complete bounded response"): return {}
	return packet.rows[0].hydromechanics


func force_population() -> void:
	metrics.force_population=[]
	for vessel: StringName in vessels:
		var definition: Dictionary=Boat.definition(vessel)
		var hull: Dictionary=definition.parts[0]
		var area: float=0.0
		for rectangle: Dictionary in hull.collision_rects: area+=Vector2(rectangle.size).x*Vector2(rectangle.size).y
		var deep: Dictionary=hull_response(vessel,150.0)
		if deep.is_empty(): return
		check(absf(float(deep.wet_area)-area)<0.001 and absf(Vector2(deep.buoyancy_impulse).y+area*0.02*156.0*DT)<0.0001,"full displacement follows the actual authored hull area: "+str(vessel))
		var plus: Dictionary=hull_response(vessel,96.0,0.0,0.10)
		var minus: Dictionary=hull_response(vessel,96.0,0.0,-0.10)
		if plus.is_empty() or minus.is_empty(): return
		var restoring_gradient: float=(float(plus.buoyancy_torque)-float(minus.buoyancy_torque))/(0.20*DT)
		check(restoring_gradient<0.0,"small perturbations have restoring hydrostatic stiffness: "+str(vessel))
		var curve: Array[Dictionary]=[]
		var previous_drag: float=0.0
		for speed: float in [0.0,12.0,24.0,48.0,72.0,96.0]:
			var response: Dictionary=hull_response(vessel,96.0,speed,-0.12)
			if response.is_empty(): return
			var drag: float=-Vector2(response.resistance_impulse).x/DT
			check(drag>=-0.0001 and drag>=previous_drag-0.001 and float(response.resistance_dissipation)>=-0.0001,"actual hull resistance curve opposes speed without unpaid work: "+str(vessel))
			previous_drag=drag
			curve.append({"speed":speed,"drag":drag,"dynamic_lift":-Vector2(response.planing_impulse).y/DT,
				"froude":response.froude_number,"wet_area":response.wet_area,"resistance_scale":response.resistance_scale,"capacity_scale":response.capacity_scale})
		var forces: Array[Vector2]=[]
		var torques: Array[float]=[]
		for rate: float in [30.0,60.0,120.0]:
			var response: Dictionary=hull_response(vessel,96.0,12.0,-0.08,1.0/rate)
			if response.is_empty(): return
			check(is_equal_approx(float(response.resistance_scale),1.0) and is_equal_approx(float(response.capacity_scale),1.0),"timestep force comparison stays below numerical limits: "+str(vessel))
			forces.append(Vector2(response.impulse)*rate)
			torques.append(float(response.torque)*rate)
		var force_error: float=maxf(forces[0].distance_to(forces[1]),forces[2].distance_to(forces[1]))
		var torque_error: float=maxf(absf(torques[0]-torques[1]),absf(torques[2]-torques[1]))
		check(force_error<0.002 and torque_error<0.002,"native actual-hull force and moment scale with 30/60/120Hz sample duration: "+str(vessel))
		metrics.force_population.append({"vessel":str(vessel),"area":area,"maximum_displaced_hull_mass":area*0.02,"dry_hull_mass":hull.mass,
			"restoring_gradient":restoring_gradient,"curves":curve,"timestep_force_error":force_error,"timestep_torque_error":torque_error})


func measure_phase(count: int, thrust: float = 0.0, audit_loading: bool = false) -> Dictionary:
	var sum_y: float=0.0
	var sum_angle: float=0.0
	var sum_vy: float=0.0
	var sum_omega: float=0.0
	var sum_displaced_mass: float=0.0
	var sum_hull_wet_area: float=0.0
	var minimum_y: float=INF
	var maximum_y: float=-INF
	var minimum_dissipation: float=INF
	var count_average: int=mini(count,240)
	for tick: int in count:
		if not step_boat(thrust): return {}
		if audit_loading:
			loading_observations+=1
			if world.get_wave_flow_status().water_quantity!=loading_water: loading_water_errors+=1
			var parts: Array=session._rigs[0]._parts
			if parts.size()!=loading_bodies.size(): loading_identity_errors+=1
			for part: int in mini(parts.size(),loading_bodies.size()):
				if parts[part].get_rid()!=loading_bodies[part]: loading_identity_errors+=1
				if absf(float(parts[part].mass)-loading_masses[part])>0.0001: loading_mass_errors+=1
		var observation: Dictionary=session.observation(0)
		minimum_dissipation=minf(minimum_dissipation,float(observation.hydromechanics.resistance_dissipation))
		if tick>=count-count_average:
			sum_y+=Vector2(observation.position).y
			sum_angle+=wrapf(float(observation.rotation),-PI,PI)
			sum_vy+=Vector2(observation.velocity).y
			sum_omega+=absf(float(observation.angular_velocity))
			sum_hull_wet_area+=float(observation.hydromechanics.wet_area)
			for row: Dictionary in session.bridge.last_application.bodies:
				sum_displaced_mass+=float(row.hydromechanics.wet_area)*0.02
			minimum_y=minf(minimum_y,Vector2(observation.position).y)
			maximum_y=maxf(maximum_y,Vector2(observation.position).y)
	var finish: Dictionary=session.observation(0)
	return {"ticks":count,"samples":count_average,"mean_y":sum_y/count_average,"mean_angle":sum_angle/count_average,"mean_vertical_velocity":sum_vy/count_average,
		"mean_displaced_assembly_mass":sum_displaced_mass/count_average,"mean_hull_wet_area":sum_hull_wet_area/count_average,
		"mean_absolute_spin":sum_omega/count_average,"minimum_y":minimum_y,"maximum_y":maximum_y,
		"minimum_dissipation":minimum_dissipation,"position":finish.position,"velocity":finish.velocity,
		"hull_mass":finish.boat.hull_mass,"assembly_mass":finish.boat.attached_mass,"inertia":finish.boat.inertia,
		"center_of_mass_local":finish.boat.center_of_mass_local,"wet_area":finish.hydromechanics.wet_area}


func vessel_population() -> void:
	host=Node2D.new()
	root.add_child(host)
	metrics.vessel_population=[]
	for vessel: StringName in vessels:
		selected_vessel=vessel
		initial_solid_ballast=0.0
		initial_trim=0.0
		if not start_boat(1.0,Vector2(104,86)): return
		var water: String=world.get_wave_flow_status().water_quantity
		var ids: Array[RID]=[]
		for body: RigidBody2D in session._rigs[0]._parts: ids.append(body.get_rid())
		# Loading excites actual heave and reflected Water waves. Long windows
		# measure the bounded response without claiming static equilibrium.
		var rest: Dictionary=measure_phase(720)
		if rest.is_empty(): return
		check(rest.mean_y>82.0 and rest.mean_y<115.0 and absf(rest.mean_vertical_velocity)<4.0 and rest.mean_absolute_spin<0.6,"stock maritime vessel reaches a bounded floating state: "+str(vessel))
		check(session._rigs[0].set_pixelboat_parameters({"ballast":1.0,"trim":0.0}),"actual one-unit solid load is accepted: "+str(vessel))
		var loaded: Dictionary=measure_phase(480)
		if loaded.is_empty(): return
		check(absf(float(loaded.hull_mass)-float(rest.hull_mass)-1.0)<0.0001 and float(loaded.inertia)>float(rest.inertia),"loading changes actual hull mass and inertia: "+str(vessel))
		# This new CP07 instrument mistook sequential four-second observations
		# for equilibrium. Keep every phase and its original criterion outcome;
		# loading acceptance uses the fixed full-minute matched arms below.
		var short_loading: Dictionary={"difference":float(loaded.mean_y)-float(rest.mean_y),"threshold":0.15,
			"passed":float(loaded.mean_y)>float(rest.mean_y)+0.15,"dry_ticks":720,"loaded_ticks":480,"averaging_ticks":240,
			"dry_mean_y":rest.mean_y,"loaded_mean_y":loaded.mean_y,
			"disposition":"retained phase-sensitive short-window observation; no equilibrium claim"}
		print("PIXELBOATS_MARITIME_SHORT_WINDOW_OBSERVATION ",str(vessel)," ",JSON.stringify(short_loading))
		check(session._rigs[0].set_pixelboat_parameters({"trim":-0.6}),"stern ballast position is physically admitted: "+str(vessel))
		var stern: Dictionary=measure_phase(480)
		if stern.is_empty(): return
		check(session._rigs[0].set_pixelboat_parameters({"trim":0.6}),"bow ballast position is physically admitted: "+str(vessel))
		var bow: Dictionary=measure_phase(480)
		if bow.is_empty(): return
		check(Vector2(bow.center_of_mass_local).x>Vector2(stern.center_of_mass_local).x+0.1,"moving the same ballast changes actual COM without replacing the vessel: "+str(vessel))
		check(session._rigs[0].set_pixelboat_parameters({"ballast":0.0,"trim":0.0}),"solid load can be removed without replacing the boat")
		var recovered: Dictionary=measure_phase(360)
		if recovered.is_empty(): return
		var driven: Dictionary=measure_phase(180,1.0)
		if driven.is_empty(): return
		var coasting: Dictionary=measure_phase(360)
		if coasting.is_empty(): return
		check(Vector2(driven.position).x>Vector2(recovered.position).x+5.0 and Vector2(driven.velocity).x>2.0,"stock rated propulsion makes continuous forward passage: "+str(vessel))
		check(absf(Vector2(coasting.velocity).x)<absf(Vector2(driven.velocity).x) and float(coasting.minimum_dissipation)>=-0.0001,"actual Water dissipates unpowered motion: "+str(vessel))
		var same_bodies: bool=session._rigs[0]._parts.size()==ids.size()
		for part: int in range(ids.size()): same_bodies=same_bodies and ids[part]==session._rigs[0]._parts[part].get_rid()
		check(same_bodies and world.get_wave_flow_status().water_quantity==water,"loading and navigation retain all actual body identities and Water: "+str(vessel))
		# Mean attitude comparisons use identical initial Water and loading
		# histories. Comparing two consecutive phases can confuse ballast trim
		# with reflected waves still present after the preceding operation.
		var paired_trim: Array[Dictionary]=[]
		initial_solid_ballast=1.0
		for trim: float in [-0.6,0.6]:
			initial_trim=trim
			if not start_boat(1.0,Vector2(104,86)): return
			var paired_water: String=world.get_wave_flow_status().water_quantity
			var trial: Dictionary=measure_phase(1200)
			if trial.is_empty(): return
			trial["trim"]=trim
			paired_trim.append(trial)
			check(world.get_wave_flow_status().water_quantity==paired_water,"paired loading voyage preserves actual Water: "+str(vessel))
		check(float(paired_trim[1].mean_angle)>float(paired_trim[0].mean_angle)+0.01,"paired fresh-World fore/aft loading changes physical mean trim by at least 0.01 rad: "+str(vessel))
		metrics.vessel_population.append({"vessel":str(vessel),"rest":rest,"loaded":loaded,"stern_trim":stern,"bow_trim":bow,
			"recovered":recovered,"driven":driven,"coasting":coasting,"paired_trim":paired_trim,"short_window_loading":short_loading})


func sustained_loading_arm(load: float) -> Dictionary:
	initial_solid_ballast=load
	initial_trim=0.0
	if not start_boat(1.0,Vector2(104,86)): return {}
	loading_water=world.get_wave_flow_status().water_quantity
	loading_bodies.clear();loading_masses.clear()
	for body: RigidBody2D in session._rigs[0]._parts:
		loading_bodies.append(body.get_rid());loading_masses.append(body.mass)
	loading_observations=0;loading_water_errors=0;loading_identity_errors=0;loading_mass_errors=0
	var first_tick: int=session.tick
	var first_physics_step: int=session.bridge.manual_step_count()
	var first_seconds: float=float(session.observation(0).simulation_time_seconds)
	var windows: Array[Dictionary]=[]
	var sums: Dictionary={"mean_y":0.0,"mean_angle":0.0,"mean_vertical_velocity":0.0,"mean_absolute_spin":0.0,
		"mean_displaced_assembly_mass":0.0,"mean_hull_wet_area":0.0}
	var minimum_y: float=INF
	var maximum_y: float=-INF
	for index: int in range(15):
		var window: Dictionary=measure_phase(LOADING_WINDOW_STEPS,0.0,true)
		if window.is_empty(): return {}
		window["first_tick"]=index*LOADING_WINDOW_STEPS
		windows.append(window)
		for key: String in sums: sums[key]+=float(window[key])*LOADING_WINDOW_STEPS
		minimum_y=minf(minimum_y,float(window.minimum_y));maximum_y=maxf(maximum_y,float(window.maximum_y))
	for key: String in sums: sums[key]/=LOADING_ARM_STEPS
	var finish: Dictionary=session.observation(0)
	var physical_steps: int=session.bridge.manual_step_count()-first_physics_step
	var seconds: float=float(finish.simulation_time_seconds)-first_seconds
	check(loading_observations==LOADING_ARM_STEPS and session.tick-first_tick==LOADING_ARM_STEPS and physical_steps==LOADING_ARM_STEPS and absf(seconds-60.0)<0.000001,
		"matched loading arm completes all 3600 native/Rapier steps and sixty semantic seconds: "+str(selected_vessel))
	check(loading_water_errors==0 and loading_identity_errors==0,"every sustained loading step retains exact Water and original body identities: "+str(selected_vessel))
	check(loading_mass_errors==0,"every sustained loading step retains actual installed mass: "+str(selected_vessel))
	var ids_before: Array[int]=[]
	var ids_after: Array[int]=[]
	var masses_after: Array[float]=[]
	for rid: RID in loading_bodies: ids_before.append(rid.get_id())
	for body: RigidBody2D in session._rigs[0]._parts: ids_after.append(body.get_rid().get_id());masses_after.append(body.mass)
	sums.merge({"ballast":load,"ticks":session.tick-first_tick,"samples":loading_observations,"physics_ticks":physical_steps,"seconds":seconds,
		"windows":windows,"window_steps":LOADING_WINDOW_STEPS,"minimum_y":minimum_y,"maximum_y":maximum_y,
		"hull_mass":finish.boat.hull_mass,"assembly_mass":finish.boat.attached_mass,"inertia":finish.boat.inertia,
		"center_of_mass_local":finish.boat.center_of_mass_local,"body_ids_before":ids_before,"body_ids_after":ids_after,
		"body_masses_before":loading_masses.duplicate(),"body_masses_after":masses_after,
		"water_checks":loading_observations,"identity_checks":loading_observations,"mass_checks":loading_observations,
		"water_before":loading_water,"water_after":world.get_wave_flow_status().water_quantity,
		"water_errors":loading_water_errors,"identity_errors":loading_identity_errors,"mass_errors":loading_mass_errors},true)
	return sums


func sustained_loading_population() -> void:
	metrics.loading_protocol={"version":2,"steps":LOADING_ARM_STEPS,"seconds":60.0,"window_steps":LOADING_WINDOW_STEPS,
		"threshold_cells":0.15,"selection":"all 3600 observations in both matched fresh Worlds; no favorable window selection"}
	for vessel_index: int in range(vessels.size()):
		var vessel: StringName=vessels[vessel_index]
		selected_vessel=vessel
		var dry: Dictionary=sustained_loading_arm(0.0)
		if dry.is_empty(): return
		var loaded: Dictionary=sustained_loading_arm(1.0)
		if loaded.is_empty(): return
		check(absf(float(loaded.assembly_mass)-float(dry.assembly_mass)-1.0)<0.0001 and absf(float(loaded.hull_mass)-float(dry.hull_mass)-1.0)<0.0001 and float(loaded.inertia)>float(dry.inertia),
			"matched sustained loading adds exactly one real mass unit and actual inertia: "+str(vessel))
		var delta: float=float(loaded.mean_y)-float(dry.mean_y)
		check(delta>0.15,"additional real loading increases whole-sixty-second mean hull-origin depth by at least 0.15 cells: "+str(vessel))
		check(float(loaded.mean_displaced_assembly_mass)>float(dry.mean_displaced_assembly_mass),"sustained real loading increases actual mean displaced Water mass: "+str(vessel))
		var differences: Array[Dictionary]=[]
		for index: int in range(dry.windows.size()):
			var difference: float=float(loaded.windows[index].mean_y)-float(dry.windows[index].mean_y)
			differences.append({"first_tick":dry.windows[index].first_tick,"ticks":LOADING_WINDOW_STEPS,
				"difference":difference,"short_window_criterion_passed":difference>0.15})
		var result: Dictionary={"vessel":str(vessel),"difference":delta,"threshold":0.15,"passed":delta>0.15,
			"displaced_mass_difference":float(loaded.mean_displaced_assembly_mass)-float(dry.mean_displaced_assembly_mass),
			"temporal_window_differences":differences}
		metrics.vessel_population[vessel_index]["sustained_loading"]=[dry,loaded]
		metrics.vessel_population[vessel_index]["sustained_loading_result"]=result
		print("PIXELBOATS_MARITIME_SUSTAINED_LOADING ",JSON.stringify(plain(result)))


func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"source-matched native and Rapier runtime available"):
		quit(1); return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	maritime_extent=Vector2i(768,256)
	if not check(not vessels.is_empty(),"selected part contains authored vessels"):
		quit(1); return
	force_population()
	if failures==0: vessel_population()
	if metrics.get("vessel_population",[]).size()==vessels.size(): sustained_loading_population()
	if session!=null:
		session.close()
		session.free()
	if host!=null: host.free()
	print("PIXELBOATS_MARITIME_SCIENCE_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_MARITIME_SCIENCE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
