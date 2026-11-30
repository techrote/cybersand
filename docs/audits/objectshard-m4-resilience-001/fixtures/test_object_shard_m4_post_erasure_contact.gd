extends "res://tests/test_object_shard_m4_resilience.gd"

func _run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	input=InputFixture.new(self)
	f=input.f
	if not await f.open("tower"):
		await _finish(); return
	evidence.post_erasure_contacts=[]
	for attempt: int in range(3):
		if not await _install("water") or not await _live_erosion(0.12): break
		var initial: Dictionary=evidence.live_erosion.after_inventory
		var before: Dictionary=f.diagnostics()
		var clocks_before: Dictionary=_clocks()
		var initial_tick: int=f.tick()
		var seen: Dictionary={}
		var clear_events: Array=[]
		var deadline: int=Time.get_ticks_msec()+40000
		if not f.play(): break
		while f.tick()<initial_tick+200 and Time.get_ticks_msec()<deadline and f.runtime().held_reason.is_empty():
			await process_frame
			for event: Dictionary in f.diagnostics().get("recent_motion_recoveries",[]):
				var sequence: int=int(event.get("sequence",0))
				if seen.has(sequence): continue
				seen[sequence]=true
				var proof: Dictionary=event.get("physical_constraint",{}).get("constraint",{}).get("guard",{}).get("monotone_escape",{})
				if proof.get("actual_plane_clear")==true and clear_events.size()<16: clear_events.append(event.duplicate(true))
		var row: Dictionary={"attempt":attempt,"before":before,"at_end":f.diagnostics(),"initial_tick":initial_tick,
			"clocks_before":clocks_before,"clear_plane_events":clear_events,"unique_recoveries_observed":seen.size(),
			"erosion":evidence.live_erosion}
		evidence.post_erasure_contacts.append(row)
		if not f.expect(f.tick()>=initial_tick+200 and f.runtime().held_reason.is_empty(),
			"actual edited fragments continue into dense-Water floor contact for 200 semantic ticks"): break
		var clocks_at_pause: Dictionary=_clocks()
		if not await f.pause(): break
		var final: Dictionary=await f.validate_quantity_ledger()
		if final.is_empty(): break
		var clocks_after: Dictionary=_clocks()
		var completed: int=int(clocks_after.intervals)-int(clocks_before.intervals)
		f.expect(int(clocks_at_pause.actor_tick)-int(clocks_before.actor_tick)==int(clocks_at_pause.intervals)-int(clocks_before.intervals)
			and clocks_after.actor_tick==clocks_at_pause.actor_tick and int(clocks_after.native_tick)-int(clocks_before.native_tick)==completed,
			"post-erasure contact preserves actual running actor/native interval clocks and pause fence")
		f.expect(int(clocks_after.rapier_steps)-int(clocks_before.rapier_steps)==int(clocks_after.material_steps)-int(clocks_before.material_steps),
			"post-erasure contact executes no unaccounted Rapier replay")
		f.expect(initial.total_material_counts[Setup.WOOD]==final.total_material_counts[Setup.WOOD]
			and initial.water.independent_total_quantity==final.water.independent_total_quantity,
			"post-erasure contact conserves all remaining Wood and complete Water quantum inventory")
		row.clocks_at_pause=clocks_at_pause;row.clocks_after=clocks_after;row.after_inventory=final
		row.after=f.diagnostics()
		print("POST_ERASURE_CONTACT_ITERATION ",JSON.stringify(row))
		if not f.failures.is_empty(): break
	await _finish()

func _finish() -> void:
	if f!=null and not f.failures.is_empty() and f.runtime()!=null:
		var bridge: RefCounted = f.runtime().bridge
		var bodies: Array = []
		for id: int in bridge.bodies:
			var body: Dictionary = bridge.bodies[id]
			var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var sample: Dictionary = {"id":id,"rid":body.rid.get_id(),"actual_transform":actual,
				"actual_origin":[actual.origin.x,actual.origin.y],"actual_angle":actual.get_rotation(),
				"mass":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_MASS),
				"inertia":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_INERTIA),
				"actual_bounds":bridge._compound_bounds(body,actual)}
			for key: String in ["rectangles","motion_reference","motion_radius","rotation_radius","rotation","geometry_revision"]:
				sample[key]=body.get(key)
			bodies.append(sample)
		var terrain: Array = []
		for id: int in bridge.terrain:
			var record: Dictionary = bridge.terrain[id]
			terrain.append({"id":id,"rid":record.rid.get_id(),"rectangles":record.get("constraint_rectangles"),
				"revision":record.get("revision"),"digest":record.get("digest"),
				"installed_after_step":record.get("installed_after_step")})
		print("EDITOR_ORACLE_FAILURE_GEOMETRY ",JSON.stringify({"frame":f.frame(),"bodies":bodies,
			"terrain":terrain,"bridge_steps":bridge.steps,"diagnostics":f.diagnostics()}))
	await super._finish()
