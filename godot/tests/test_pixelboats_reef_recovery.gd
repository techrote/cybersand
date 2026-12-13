extends "res://tests/test_pixelboats_voyage.gd"

# Ordinary authored Reef, original body roster, real breach Water and actual
# F9 engineering. No pose, velocity, impulse or replacement is used to refloat.
var recovery: Dictionary = {}
var casualty: Node2D
var original_bodies: Array[int] = []
var actor_rids: Array[RID] = []
var conserved_quantity := -1
var last_sample := -1

func quantity(snapshot: CyberSimulationSnapshot) -> int:
	var total := int(snapshot.lab_context.get("wave_flow",{}).get("water_quantity",-1))
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		total += int(row.get("flooding",{}).get("quantity",0))
	return total

func terrain_contact_impulse() -> float:
	var total := 0.0
	for body: RigidBody2D in casualty._parts:
		var state := PhysicsServer2D.body_get_direct_state(body.get_rid())
		if state==null: continue
		for index: int in state.get_contact_count():
			if state.get_contact_collider(index) not in actor_rids:
				total += state.get_contact_impulse(index).length()
	return total

func phase(label: String,ticks: int) -> Dictionary:
	var begin := physics_tick()
	var native_begin := native_tick()
	var started_usec := Time.get_ticks_usec()
	var deadline := Time.get_ticks_msec()+240000
	var previous := begin
	var observations := 0
	var final_y: Array[float] = []
	var final_speed: Array[float] = []
	var contact_frames := 0
	var peak_contact := 0.0
	var maximum_water := 0.0
	while physics_tick()<begin+ticks and Time.get_ticks_msec()<deadline:
		if host.simulation_worker.has_failed(): break
		var snapshot: CyberSimulationSnapshot=host.latest_snapshot
		if snapshot.tick_index!=last_sample:
			last_sample=snapshot.tick_index
			observations+=1
			if not check(quantity(snapshot)==conserved_quantity,"exact Reef exterior plus all owned Water / "+label): return {}
		if physics_tick()!=previous:
			previous=physics_tick()
			var body: Dictionary=ui.body_state(2)
			var contact:=terrain_contact_impulse()
			peak_contact=maxf(peak_contact,contact)
			maximum_water=maxf(maximum_water,float(casualty.pixelboat_state().water_mass))
			if previous>=begin+ticks-300:
				final_y.append(body.position.y)
				final_speed.append(Vector2(body.linear_velocity).length())
				if contact>0.01: contact_frames+=1
		await process_frame
	if not check(physics_tick()>=begin+ticks,"complete Reef physical phase / "+label): return {}
	if not check(quantity(host.latest_snapshot)==conserved_quantity,"completed Reef phase closes exact Water / "+label): return {}
	var mean_y:=0.0
	var mean_speed:=0.0
	for value: float in final_y: mean_y+=value
	for value: float in final_speed: mean_speed+=value
	var result: Dictionary={"label":label,"requested_ticks":ticks,"physical_ticks":physics_tick()-begin,
		"native_ticks":native_tick()-native_begin,"elapsed_usec":Time.get_ticks_usec()-started_usec,
		"settled_mean_y":mean_y/maxi(1,final_y.size()),"settled_mean_speed":mean_speed/maxi(1,final_speed.size()),
		"settled_observations":final_y.size(),"terrain_contact_frames":contact_frames,"peak_terrain_contact_impulse":peak_contact,
		"maximum_water_mass":maximum_water,"body":ui.body_state(2),"machinery":casualty.pixelboat_state(),
		"exact_water":true,"water_quantity":quantity(host.latest_snapshot),"observed_native_completions":observations}
	recovery.phases.append(result)
	print("PIXELBOATS_REEF_PHASE ",JSON.stringify(Catalog._json_value(result)))
	return result

func run() -> void:
	if await make_host(): await recover_reef()
	await finish()

func recover_reef() -> bool:
	if not check(ui.pixelboats.load_scene("reef_passage",{},Vector2i(1024,512),&"pixelboat_survey"),"ordinary authored Reef with Survey admitted"): return false
	if not await until(installed,"Reef owners and original cargo installed"): return false
	rig=ui.pixelboats.selected_rig()
	var session: Node2D=host.physical_actor_session
	casualty=session._rigs[session.slot_for_instance(2)]
	var cargo: Node2D=session._rigs[session.slot_for_instance(3)]
	for body: RigidBody2D in session.bodies():
		original_bodies.append(body.get_instance_id())
		actor_rids.append(body.get_rid())
	check(original_bodies.size()==11,"original Survey, Skiff and cargo retain eleven actual bodies")
	check(float(casualty.pixelboat_state().parameters.ballast)==3.0,"authored casualty uses three units of real solid ballast")
	check(is_equal_approx(cargo._parts[0].mass,2.6),"original salvage barrel has real mass 2.6")
	check(ui.actor(ui.applied,2).control.source=="passive" and float(casualty.pixelboat_state().parameters.thrust_multiplier)==0.0,"casualty stays unpowered and passive")
	check(float(casualty.pixelboat_state().flood_settings.breach_b)==0.45 and float(casualty.pixelboat_state().water_mass)==0.0,"damaged casualty begins with empty owned compartments")
	var aperture:=Vector2(casualty.pixelboat_state().flood_settings.breach_b_x,casualty.pixelboat_state().flood_settings.breach_b_y)
	check(aperture==Vector2(23,-4.5),"authored damage uses the exposed fore plate")
	var aperture_world: Vector2=PhysicsServer2D.body_get_state(casualty._parts[0].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)*aperture
	var minimum_clearance:=INF
	for index: int in casualty._parts.size():
		var definition: Dictionary=casualty._definition.parts[index]
		var pose: Transform2D=PhysicsServer2D.body_get_state(casualty._parts[index].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var local:=pose.affine_inverse()*aperture_world
		for rectangle: Dictionary in definition.get("collision_rects",[{"center":Vector2.ZERO,"size":definition.size}]):
			var bounds:=Rect2(Vector2(rectangle.get("center",Vector2.ZERO))-Vector2(rectangle.size)*0.5,rectangle.size)
			var nearest:=local.clamp(bounds.position,bounds.end)
			minimum_clearance=minf(minimum_clearance,local.distance_to(nearest))
	check(minimum_clearance>1.0,"actual opening clears every hull and carried-equipment rectangle by over one cell")
	var sea:=Scenes.waterline(host.world_extent)
	conserved_quantity=quantity(host.latest_snapshot)
	recovery={"scene":"reef_passage","extent":host.world_extent,"sea":sea,"phases":[],
		"original_body_ids":original_bodies.duplicate(),"initial_casualty":casualty.pixelboat_state(),
		"initial_cargo":ui.body_state(3),"water_quantity":conserved_quantity,"ordinary_f9_controls":false,
		"aperture_local":aperture,"aperture_geometry_clearance":minimum_clearance}
	if not check(ui.toggle_pause(),"Play physical Reef flooding and grounding"): return false
	var grounded:=await phase("damaged flooding and grounding",1200)
	if grounded.is_empty(): return false
	check(float(grounded.machinery.water_mass)>0.9 and float(grounded.machinery.attached_mass)>7.932,"actual breach Water exceeds full-assembly displacement capacity")
	check(float(grounded.settled_mean_y)>sea+16 and int(grounded.terrain_contact_frames)>30,"flooded original Skiff remains grounded below the surface route")
	check(float(ui.body_state(3).position.y)>sea+20,"original dense salvage body remains submerged below the route")
	check(ui.select_instance(2),"inspect original casualty without replacing or piloting it")
	await pulse(KEY_F9)
	var lab: RefCounted=ui.pixelboats.laboratory
	if not check(is_instance_valid(lab.window) and lab.window.visible,"ordinary F9 opens casualty machinery"): return false
	var ballast: float=casualty.pixelboat_state().parameters.ballast
	lab.marine_fields.breach_a.value=0.0
	lab.marine_fields.breach_b.value=0.0
	lab.bilge.button_pressed=true
	lab.fields.bilge_per_second.value=64.0
	lab.apply_fields()
	var settings: Dictionary=casualty.pixelboat_state().flood_settings
	recovery.ordinary_f9_controls=check(settings.bilge and settings.breach_a==0.0 and settings.breach_b==0.0,"F9 repair and bilge control reach the original damaged owner")
	check(casualty.pixelboat_state().parameters.ballast==ballast,"repair and bilge preserve actual solid ballast")
	lab.close()
	var refloated:=await phase("repair, bilge and physical refloating",1200)
	if refloated.is_empty(): return false
	check(float(refloated.machinery.water_mass)<0.01,"bilge returns actual owned Water to the same exterior")
	check(float(refloated.settled_mean_y)<float(grounded.settled_mean_y)-10.0 and float(refloated.settled_mean_y)<sea+12,"original casualty physically rises clear of grounding and refloats")
	check(int(refloated.terrain_contact_frames)<10,"recovered Skiff no longer rests on terrain in its settled window")
	var final_bodies: Array[int]=[]
	for body: RigidBody2D in session.bodies(): final_bodies.append(body.get_instance_id())
	recovery.final_body_ids=final_bodies
	recovery.original_roster=check(final_bodies==original_bodies,"recovery preserves all original eleven body identities")
	recovery.final_water_quantity=quantity(host.latest_snapshot)
	recovery.exact_water=check(int(recovery.final_water_quantity)==conserved_quantity,"complete Reef recovery conserves all external and internal Water")
	recovery.final_cargo=ui.body_state(3)
	recovery.completed=failures.is_empty()
	return bool(recovery.completed)

func finish() -> void:
	check(bool(recovery.get("completed",false)),"complete actual Reef grounding and recovery")
	print("PIXELBOATS_REEF_RECOVERY_RESULT ",JSON.stringify(Catalog._json_value({"suite":"pixelboats_reef_recovery",
		"checks":checks,"passed":failures.is_empty(),"failures":failures,"operation":recovery,
		"source_revision":source_revision,"native_sha256":native_sha256,"platform":OS.get_name(),
		"headless":DisplayServer.get_name()=="headless","rendered_fps":null,"elapsed_usec":Time.get_ticks_usec()-started})))
	await release_host()
	print("PIXELBOATS_REEF_RECOVERY: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
