extends "res://tests/test_pixelboats_workbench.gd"

# Shared Workbench only. Exercise the normal input lease, real native platform
# edits, shared Rapier space and actor replacement. Headless supplies focus only.
const WISP := "pxf_wisp"
var completed := false

const Tracked = preload("res://scripts/pixeltanks/workbench_tracked_profile.gd")

func run() -> void:
	root.size = Vector2i(1600,900)
	var baseline := Catalog.ids()
	var rig := {"model":"pixeltank_excavator_virtual"}
	var too_late := [rig,{"model":Tracked.ID},{"model":Tracked.ID},{"model":Tracked.ID},rig]
	check("first four" in Catalog.capacity_error(too_late),"material tool limit also applies to a repeated model")
	too_late.pop_back()
	check(Catalog.capacity_error(too_late).is_empty(),"four actors with an excavator first fit")
	var tools := Catalog.resource_usage(too_late)
	check(tools.track_sections == 1 and tools.bodies > 4,
		"only the excavator drive section samples terrain, excluding tools and sampled Scouts")

	check(Tracked.ID not in baseline and Catalog.ids(true).slice(0,baseline.size()) == baseline,
		"opt-in composition preserves the original ordered catalogue")
	check(Catalog.has_model("scout") and Catalog.has_model(Tracked.ID) \
		and Catalog.definition_hash("scout") != Catalog.definition_hash(Tracked.ID),
		"legacy Scout and crawler have different stable identities")
	check(Catalog.entry(Tracked.ID).controllers == ["human","passive"] \
		and Catalog.equipment_error(Tracked.ID,0) != "", "no unsupported control or equipment")
	var use := Catalog.resource_usage([Setup.instance(Tracked.ID,1,Vector2(120,120))])
	check(use.bodies == 1 and use.proxies == 1 and use.joints == 0,"one chassis with one matching mask")
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"ordinary Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"ordinary inlet installed"): await _drive()
	check(completed, "full three-actor playthrough completed")
	release_keys()
	if completed: await _track_capacity()
	if not saved_path.is_empty() and FileAccess.file_exists(saved_path): DirAccess.remove_absolute(saved_path)
	print("WB_TRACKED ",JSON.stringify({"checks":checks,"failures":failures,"native":_native_sha256,"motion":phases}))
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)

func _track_capacity() -> void:
	# Leave an unused logical slot and ample bodies/masks. Only the terrain
	# sampler should reject another virtual drive section.
	var doc := Setup.fresh(ui.applied.liquid_policy,Vector2i(1024,512))
	doc.sandbox_capacity = Setup.SandboxCapacity.defaults()
	doc.sandbox_capacity.logical_limit = 10
	for i: int in 8:
		doc.actors.append(Setup.instance("pixeltank_centipede_virtual",i+1,Vector2(92+i*110,320)))
	doc.actors.append(Setup.instance(Tracked.ID,9,Vector2(960,320)))
	doc.selected = 1
	doc.next_id = 10
	var used := Setup.SandboxCapacity.summary(doc.actors,doc.sandbox_capacity)
	if not check(used.track_sections==16 and used.max_track_sections==16 and Setup.validate(doc).is_empty(),
			"eight articulated Centipedes and a sampled Scout fit the terrain budget"): return
	if not check(ui.apply(doc),"prepare full section capacity / "+str(ui.message)): return
	if not await until(installed,"full capacity installed"): return
	var session: Node = host.physical_actor_session
	if not check(ui.applied.actors.size()==9 and session.bridge._track_sections.size()==used.track_sections \
			and ui.pilot_instance(1),"authoring count matches the installed bridge / "+str(ui.message)): return
	var before: Dictionary = ui.applied.duplicate(true)
	var generation := int(host.last_uploaded_world_generation)
	var worker: Object = host.simulation_worker
	var accepted: bool = ui.place("pixeltank_scout_virtual",Vector2(960,180))
	check(not accepted and "17 virtual track sections" in ui.message and "16" in ui.message,
		"refuse section 17 before preparing a replacement / "+str(ui.message))
	check(installed() and ui.applied==before and ui.pilot_id()==1 and host.physical_actor_session==session \
		and host.simulation_worker==worker and host.last_uploaded_world_generation==generation,
		"capacity refusal preserves the active document, pilot, session, worker and World")

func _drive() -> void:
	var scene: Dictionary = ui.applied.duplicate(true)
	scene.edits.append([240,218,470,8,Setup.WALL])
	if not check(ui.apply(scene),"install an authored hard platform above the inlet"): return
	if not await until(installed,"native platform acknowledged"): return
	ui.open_actor_composition()
	await process_frame
	if not check(is_instance_valid(ui._actor_panel) and Tracked.ID in ui._actor_panel._models,
			"PixelTanks is available through ordinary actor composition"): return
	ui._actor_panel.hide()
	await process_frame
	if not check(ui.place(Tracked.ID,Vector2(348,180)),"place Scout on the shared canvas"): return
	if not await until(installed,"two actors installed"): return
	check(ui.applied.actors.size() == 2 and ui.applied.actors[0].model == Config.MODEL \
		and ui.applied.actors[1].model == Tracked.ID,"placement retains existing boat")
	if not check(ui.place(WISP,Vector2(405,120)),"place Wisp above the tracked course"): return
	if not await until(installed,"three actors installed"): return
	if not check(ui.applied.actors.size() == 3 and ui.actor(ui.applied,3).get("model") == WISP,
			"one inlet with boat, Scout and Wisp"): return
	check(Tracked.ID in ui._roster_models and Tracked.ID in ui._model_ids,"Pilot and compact Place expose the placed actor")
	# With an aircraft in the scene, Place can queue a transaction. Check
	# the final refusal and retained owners, not just the submission boolean.
	var installed_session: Node = host.physical_actor_session
	ui.place(Tracked.ID,Vector2(2,180))
	if not await until(func() -> bool: return ui.pixel_flight.pending.is_empty() and installed(),
			"aircraft retention fence completed"): return
	check(ui.applied.actors.size() == 3 and host.physical_actor_session == installed_session \
		and "whole body" in ui.message,"out-of-bounds placement refused / "+str(ui.message))
	var stale: Dictionary = ui.applied.duplicate(true)
	stale.actors[1].hash = Catalog.definition_hash("scout")
	check(Setup.validate(stale) != "", "stale catalogue identity refused")
	var session: Node2D = host.physical_actor_session
	var worker: Object = host.simulation_worker
	var space: RID = session.bridge._space
	var generation := int(host.last_uploaded_world_generation)
	for id: int in [1,2,3]:
		var body: RigidBody2D = session._rigs[session.slot_for_instance(id)].bodies()[0]
		check(PhysicsServer2D.body_get_space(body.get_rid()) == space,"body in shared space "+str(id))
	if not check(ui.pilot_model(WISP) and ui.pilot_id() == 3,"take control of Wisp"): return
	if not check(ui.toggle_pause(),"play"): return
	if not await _segment("fall",16): return
	check(phases[-1].y > 181 and phases[-1].contacts == 0,"gravity acts before contact")
	var initial: Vector2 = ui.body_state(3).position
	key(KEY_W,true)
	if not await _segment("fly",38): return
	key(KEY_W,false)
	var flight: Dictionary = ui.actor_observation(3).get("pixelflyers",{})
	check(flight.get("forces",{}).get("valid",false) and flight.forces.thrust.y < 0 \
		and ui.body_state(3).position.y < initial.y, "pilot Wisp in the same sky")
	if not check(ui.pilot_model(Config.MODEL) and ui.pilot_id() == 1, "take control of the existing boat"): return
	if not await _segment("rearm boat",5): return
	key(KEY_W,true)
	if not await _segment("drive boat",70): return
	key(KEY_W,false)
	var boat: Dictionary = ui.actor_observation(1)
	check(boat.boat.throttle > 0 and float(boat.boat.get("propulsive_step_work",0.0)) > 0.0 \
		and float(boat.get("hydromechanics",{}).get("wet_area",0.0)) > 0.0, "boat drives in real Water")
	check(phases[-1].contacts >= 2 and phases[-1].y < 211, "unpiloted springs carry Scout above the surface")
	if not check(ui.pilot_model(Tracked.ID) and ui.pilot_id() == 2,"take control of the placed Scout"): return
	if not await _segment("rearm Scout",5): return
	var start_x: float = phases[-1].x
	key(KEY_D,true)
	if not await _segment("drive",90): return
	key(KEY_D,false)
	var forward: Dictionary = phases[-1]
	check(forward.x > start_x+16.0 and forward.speed > 15.0 and forward.contacts > 0,
		"belt drives forward through actual hard contacts")
	key(KEY_S,true)
	if not await _segment("brake",54): return
	key(KEY_S,false)
	check(absf(phases[-1].speed) < 0.25 * forward.speed,"held brake slows the body")
	var stop_x: float = phases[-1].x
	key(KEY_A,true)
	if not await _segment("reverse",66): return
	key(KEY_A,false)
	check(phases[-1].x < stop_x-12.0 and phases[-1].speed < -15.0,"reverse traction")
	if not check(ui.hand_back_pilot() and ui.pilot_id() == 0 and session.workbench_control(2).source == "passive",
			"Scout hands back to passive without a scripted controller"): return
	if not await _segment("coast after handback",6): return
	check(phases[-1].contacts > 0 and is_zero_approx(float(phases[-1].torque)) and phases[-1].speed < -5.0,
		"release keeps support and momentum without powered thrust")
	check(ui.pilot_instance(2) and ui.hand_back_pilot() and session.workbench_control(2).source == "passive",
		"reclaim and restore the previous passive controller")
	check(ui.pilot_instance(3) and ui.hand_back_pilot() and session.workbench_control(3).source == "passive",
		"aircraft hands back to passive")
	check(ui.pilot_instance(1) and ui.hand_back_pilot() and session.workbench_control(1).source == "scripted",
		"ordinary motorboat retains its scripted fallback")
	check(session == host.physical_actor_session and worker == host.simulation_worker \
		and session.bridge._space == space and int(host.last_uploaded_world_generation) == generation,
		"pilot handovers preserved one physical session, space and cellular World")
	check(ui.toggle_pause(),"pause before authored save")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"native edits settled"): return
	saved_name = "tracked-qualification-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	ui._name.text = saved_name
	if not check(ui.save_setup(),"ordinary save"): return
	saved_path = Setup._path(saved_name)
	var before: Dictionary = JSON.parse_string(JSON.stringify(ui.applied,"",true,true))
	if not check(ui.load_setup(),"ordinary load"): return
	if not await until(installed,"reopened boat, Wisp and Scout"): return
	await process_frame
	var after: Dictionary = JSON.parse_string(JSON.stringify(ui.applied,"",true,true))
	check(before == after, "authored identities, controls, flight materials and terrain survive reload")
	check(ui.actor_observation(1).has("boat") and ui.actor_observation(3).has("pixelflyers"),
		"pilotable peers restored")
	check(ui.pilot_instance(2) and ui.actor_observation(2).has("pixeltanks"),"reloaded Scout remains pilotable")
	var rendered: Array = host.physical_actor_session.render_parts()
	var rollers := 0
	for part: Dictionary in rendered:
		if int(part.actor_id) == 1 and part.get("markings") == Tracked.ID: rollers += part.rollers.size()
	check(rollers == 4,"presentation contains four roller samples")
	completed = true

func _segment(label: String, steps: int) -> bool:
	var start := physical_tick()
	var native_begin := native_tick()
	if not await until(func() -> bool: return physical_tick() >= start+steps and native_tick() > native_begin,
			"completed physical and cellular steps during "+label): return false
	var state: Dictionary = ui.body_state(2)
	var obs: Dictionary = ui.actor_observation(2)
	var tracks: Dictionary = obs.get("pixeltanks",{})
	if not check(not tracks.is_empty() and tracks.contact_observation_valid and str(obs.fault).is_empty() \
			and ui.actor_observation(1).has("boat"), "both actor observations, "+label): return false
	phases.append({"phase":label,"physics":physical_tick()-start,"native":native_tick()-native_begin,
		"x":state.position.x,"y":state.position.y,"speed":state.linear_velocity.x,
		"contacts":tracks.contact_count,"belt":tracks.track_speed,"torque":tracks.motor_torque})
	return true
