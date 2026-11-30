extends "res://tests/test_object_shard_m4_resilience.gd"

# Exact eroded material geometry is authored through ordinary paused Workbench
# apply. Native promotion and all later Main/Rapier motion are genuine. This
# removes held-input timing from coupled-contact coverage; the separate full
# resilience fixture retains continuous moving erasure and ordinary painting.
const COUPLED_SCHEMA: String = "objectshard-m4-coupled-recovery-v1"
const FIXED_RECIPE: String = "res://tests/fixtures/object_shard_m4_fixed_eroded_pair.json"

func _coupled_event(event: Dictionary, unrelated: int) -> bool:
	var owners: Array=event.get("constraint_owner_ids",[])
	if owners.size()<2: return false
	var sorted: Array=owners.duplicate();sorted.sort()
	var distinct: Dictionary={}
	var positive: bool=true
	for owner: Variant in owners:
		positive=positive and owner is int and int(owner)>0
		distinct[int(owner)]=true
	var result: Dictionary=event.get("physical_constraint",{})
	var constraint: Dictionary=result.get("constraint",{})
	var history: Dictionary=event.get("native_contact_history",{})
	var refusal: Dictionary=event.get("refusal",{}).get("motion_diagnostic",{})
	f.expect(positive and owners==sorted and distinct.size()==owners.size() and owners.size()<=16
		and not owners.has(unrelated) and event.get("native_acknowledged")==true
		and event.get("outcome")=="ActualConstraintNativeAcknowledged"
		and result.get("ok")==true and constraint.get("target_policy")=="previous_native_pose_group"
		and constraint.get("owner_ids",[])==owners and constraint.get("physical_steps_advanced",-1)==0
		and constraint.get("actor_effects_replayed") == false
		and event.get("main_steps_before_constraint")==event.get("main_steps_after_constraint"),
		"actual multi-body exclusion names a bounded distinct connected group and consumes no extra solver or actor interval")
	var native_owners: Array=Array(history.get("constrained_owners",[]))
	var native_sorted: Array=native_owners.duplicate();native_sorted.sort()
	var native_distinct: Dictionary={}
	for owner: Variant in native_owners: native_distinct[int(owner)]=true
	var includes_group: bool=true
	for owner: Variant in owners: includes_group=includes_group and native_owners.has(owner)
	f.expect(includes_group and native_owners==native_sorted and native_distinct.size()==native_owners.size()
		and native_owners.size()<=16 and history.get("committed")==true
		and history.get("pending")==false and history.get("blocked")==false
		and history.get("origin_pose_serial")==refusal.get("contact_history_origin_pose_serial")
		and int(history.get("segments",0))>=2 and int(history.get("segments",0))<=17,
		"native-authored committed contact history acknowledges every actually constrained group member exactly once")
	f.expect(refusal.get("valid")==true and refusal.get("recoverable")==true
		and refusal.get("precommit_refusal")==true and refusal.get("contact_rolled_back")==true
		and refusal.get("poses_restored")==true and refusal.get("occupancy_unchanged")==true
		and refusal.get("material_committed")==false and refusal.get("occupancy_committed")==false
		and refusal.get("composition_attempted")==false
		and refusal.get("contact_history_pending")==true and refusal.get("contact_history_blocked")==false
		and refusal.get("material_revision_before")==refusal.get("material_revision_after")
		and refusal.get("semantic_tick_before")==refusal.get("semantic_tick_after"),
		"the actual original native refusal is precommit with ownership, material revision and semantic time preserved")
	var original: Array=event.get("attempted_physical_poses",[])
	var corrected: Array=result.get("poses",[])
	var originals: Dictionary={}
	for pose: Dictionary in original: originals[int(pose.get("id",0))]=pose
	var targets: Dictionary={}
	for pose: Dictionary in constraint.get("targets",[]): targets[int(pose.get("id",0))]=pose
	var serial: int=-1
	var seen: Dictionary={}
	var intact: bool=original.size()>owners.size() and original.size()<=16 and corrected.size()==original.size() \
		and targets.size()==owners.size()
	for pose: Dictionary in corrected:
		var id: int=int(pose.get("id",0))
		if id<=0 or seen.has(id) or not originals.has(id): intact=false;continue
		seen[id]=true
		var prior: Dictionary=originals[id]
		for key: String in ["session","id","generation","body_generation","geometry_revision","geometry_digest"]:
			intact=intact and pose.get(key)==prior.get(key)
		var current_serial: int=int(pose.get("pose_serial",0))
		intact=intact and current_serial>int(prior.get("pose_serial",0))
		if serial<0: serial=current_serial
		intact=intact and serial==current_serial
		if owners.has(id):
			if not targets.has(id): intact=false;continue
			var target: Dictionary=targets[id]
			for key: String in ["session","id","generation","body_generation","geometry_revision","geometry_digest","x","y"]:
				intact=intact and pose.get(key)==target.get(key)
			intact=intact and absf(float(pose.rotation)-float(target.get("rotation",INF)))<=0.00001
			for key: String in ["vx","vy","angular_velocity"]: intact=intact and float(pose.get(key,INF))==0.0
			intact=intact and pose.get("sleeping")==false
		else:
			for key: String in ["x","y","rotation","vx","vy","angular_velocity","sleeping"]:
				intact=intact and pose.get(key)==prior.get(key)
	# Several disjoint corrections may precede one final native ACK. Earlier
	# events retain their genuine intermediate readback, and the final ACK uses
	# the last complete fresh packet for the same already executed Main step.
	f.expect(intact and seen.has(unrelated) and serial<=int(event.get("acknowledged_pose_serial",-1))
		and int(event.get("acknowledged_control_serial",0))>int(event.get("rejected_control_serial",0))
		and event.get("native_tick_before")==event.get("native_tick_after"),
		"fresh actual complete RID readback preserves every unrelated body state exactly while advancing its observation serial")
	return true

func _departure_event(event: Dictionary) -> bool:
	var guard: Dictionary=event.get("physical_constraint",{}).get("constraint",{}).get("guard",{}).get("internal",{})
	var count: int=int(guard.get("departing_pairs",0))
	if count<=0: return false
	var examples: Array=guard.get("departure_examples",[])
	var owners: Array=event.get("constraint_owner_ids",[])
	var sound: bool=guard.get("ok")==true and guard.get("clock_steps",-1)==0 		and guard.get("basis_source")=="actual_current_and_previously_observed_RID_transforms" 		and examples.size()==mini(count,16)
	for example: Dictionary in examples:
		var pair: Array=example.get("owners",[])
		var shapes: Array=example.get("shapes",[])
		var proof: Dictionary=example.get("certificate",{})
		sound=sound and pair.size()==2 and pair[0]!=pair[1] and owners.has(pair[0]) and owners.has(pair[1]) 			and shapes.size()==2 and int(shapes[0])>=0 and int(shapes[1])>=0
		sound=sound and proof.get("ok")==true and proof.get("outcome")=="ExistingActualPairSeparates" 			and float(proof.get("initial_depth",0.0))>0.0 			and float(proof.get("initial_directed_gap",0.0))==-float(proof.get("initial_depth",0.0)) 			and float(proof.get("endpoint_separation_margin",0.0))>0.0 			and float(proof.get("minimum_separating_derivative",-1.0))>=0.0 			and proof.get("minimum_depth_axis")==true and proof.get("new_contact") == false 			and int(proof.get("subdivisions_added",-1))==0
		for key: String in ["initial_depth","endpoint_separation_margin","minimum_separating_derivative","rounding_allowance","derivative_allowance"]:
			sound=sound and proof.has(key) and is_finite(float(proof.get(key,INF)))
	f.expect(sound,"actual joined group recovery proves every retained original contact can only separate without new contact or extra steps")
	return true

func _restore_fresh_owner() -> bool:
	var before: Dictionary=f.diagnostics()
	var session: int=int(f.frame().get("session",0))
	if not f.expect(f.bench.restore_start(),"Restore current authored start admitted after coupled contact"): return false
	if not await f.until(f.installed,"fresh authored start installed after coupled contact"): return false
	f.expect(f.body_count()==0 and f.bench.object_shard_m4_port.pending_count()==0,
		"restore retires all coupled physical bodies and edit transactions")
	if not f.play(): return false
	if not await f.until(func(): return int(f.diagnostics().get("world_generation",0))>int(before.get("world_generation",0)) \
		and int(f.frame().get("session",0))!=session,"restore establishes a fresh native generation and owner session"): return false
	return await f.pause()


func _install_fixed() -> bool:
	if not await f.pause(): return false
	var recipe: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FIXED_RECIPE))
	if not f.expect(recipe.get("schema")=="objectshard-fixed-eroded-pair-recipe-v1",
		"fixed eroded material recipe has its exact authored schema"): return false
	var data: Dictionary=Scenes.create("resilience_water",PackedInt32Array(f.bench.applied.liquid_policy))
	data.edits=[]
	data.edits.append_array(recipe.base_walls)
	data.edits.append_array(recipe.water)
	for key: String in ["1","3"]: data.edits.append_array(recipe.wood_parts[key])
	data.edits.append_array(recipe.unrelated_two_cell)
	if not f.expect(f.bench.apply(data),"fixed paused-authored947/637 material recipe admitted"): return false
	if not await f.until(f.installed,"fixed authored material World installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return f.runtime().owns_terrain() and f.body_count()>=3,"three real native promoted physical bodies installed"): return false
	if not await f.pause(): return false
	var masses: Array=[]
	for body: Dictionary in f.diagnostics().get("physics",{}).get("bodies",[]): masses.append(int(body.mass))
	masses.sort()
	return f.expect(masses==[2,637,947],"actual promoted body masses match the exact fixed eroded components")

func _run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	input=InputFixture.new(self)
	f=input.f
	if not await f.open("tower"):
		await _finish(); return
	evidence.fixed_pair_contacts=[]
	evidence.fixed_recipe={"path":FIXED_RECIPE,"sha256":FileAccess.get_sha256(FIXED_RECIPE),
		"scope":"paused ordinary authored material; no supplied poses, velocities or physical/native receipts"}
	for attempt: int in range(3):
		if not await _install_fixed(): break
		# Measure the separate body's real travel from scene admission. Every
		# group event separately proves its exact physical state is untouched.
		var unrelated: int=0
		var unrelated_start := Vector2.ZERO
		for body: Dictionary in f.diagnostics().get("physics",{}).get("bodies",[]):
			if float(body.get("mass",0))==2.0 and float(body.get("x",0))>240.0:
				unrelated=int(body.id);unrelated_start=Vector2(float(body.x),float(body.y))
		if not f.expect(unrelated>0,"the separate authored two-cell body starts as a distinct physical owner"): break
		var inventory: Dictionary=await f.validate_quantity_ledger()
		if inventory.is_empty(): break
		if not f.expect(f.body_count()==3,"fixed eroded components remain three distinct actual physical owners"): break
		var initial: Dictionary=inventory
		var before: Dictionary=f.diagnostics()
		var owner_session: int=int(f.frame().get("session",0))
		var clocks_before: Dictionary=_clocks()
		var initial_tick: int=f.tick()
		var seen: Dictionary={}
		var group_events: Array=[]
		var departure_events: int=0
		var deadline: int=Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("operation_seconds")
		if not f.play(): break
		while f.tick()<initial_tick+200 and Time.get_ticks_msec()<deadline and f.runtime().held_reason.is_empty() and f.failures.is_empty():
			await process_frame
			for event: Dictionary in f.diagnostics().get("recent_motion_recoveries",[]):
				var sequence: int=int(event.get("sequence",0))
				if sequence<=int(before.get("motion_recovery_attempts",0)) \
					or event.get("world_generation")!=before.get("world_generation") \
					or int(event.get("shard_session",0))!=owner_session: continue
				if seen.has(sequence): continue
				# The diagnostic journal exposes in-flight constraints. Only a
				# genuine native acknowledgement makes an event countable here;
				# a failed continuation still fails the enclosing live World run.
				if event.get("native_acknowledged")!=true: continue
				seen[sequence]=true
				if _coupled_event(event,unrelated):
					var departure: bool=_departure_event(event)
					if departure: departure_events+=1
					if group_events.size()<16: group_events.append(event.duplicate(true))
					elif departure and departure_events==1: group_events[15]=event.duplicate(true)
		var row: Dictionary={"attempt":attempt,"before":before,"at_end":f.diagnostics(),"initial_tick":initial_tick,
			"clocks_before":clocks_before,"coupled_events":group_events,"contact_departure_events":departure_events,"unique_recoveries_observed":seen.size(),
			"unrelated_owner":unrelated,"unrelated_start":unrelated_start,"before_inventory":initial}
		evidence.fixed_pair_contacts.append(row)
		if not f.expect(f.tick()>=initial_tick+200 and f.runtime().held_reason.is_empty(),
			"actual fixed eroded fragments continue into dense-Water floor contact for 200 semantic ticks"): break
		var clocks_at_pause: Dictionary=_clocks()
		if not await f.pause(): break
		var final: Dictionary=await f.validate_quantity_ledger()
		if final.is_empty(): break
		var clocks_after: Dictionary=_clocks()
		var completed: int=int(clocks_after.intervals)-int(clocks_before.intervals)
		f.expect(int(clocks_at_pause.actor_tick)-int(clocks_before.actor_tick)==int(clocks_at_pause.intervals)-int(clocks_before.intervals)
			and clocks_after.actor_tick==clocks_at_pause.actor_tick and int(clocks_after.native_tick)-int(clocks_before.native_tick)==completed,
			"fixed eroded-pair contact preserves actual running actor/native interval clocks and pause fence")
		f.expect(int(clocks_after.rapier_steps)-int(clocks_before.rapier_steps)==int(clocks_after.material_steps)-int(clocks_before.material_steps),
			"fixed eroded-pair contact executes no unaccounted Rapier replay")
		f.expect(initial.total_material_counts[Setup.WOOD]==final.total_material_counts[Setup.WOOD]
			and initial.water.independent_total_quantity==final.water.independent_total_quantity,
			"fixed eroded-pair contact conserves all remaining Wood and complete Water quantum inventory")
		f.expect(not group_events.is_empty() and departure_events>0 and int(f.diagnostics().get("motion_recovery_failures",0))==int(before.get("motion_recovery_failures",0)),
			"each fresh World witnesses an acknowledged group constraint with proven actual contact departure and no unresolved recovery")
		f.expect(f.diagnostics().get("native_instance_id")==before.get("native_instance_id")
			and f.diagnostics().get("world_generation")==before.get("world_generation")
			and int(f.frame().get("session",0))==owner_session,
			"coupled contact preserves the same native World and owner generation throughout actual progression")
		var positions: Dictionary=_positions()
		f.expect(positions.has(unrelated) and positions[unrelated].distance_to(unrelated_start)>8.0,
			"the unrelated two-cell body completes genuine physical travel during the authored interaction")
		row.clocks_at_pause=clocks_at_pause;row.clocks_after=clocks_after;row.after_inventory=final
		row.after=f.diagnostics()
		print("FIXED_PAIR_CONTACT_ITERATION ",JSON.stringify(row))
		if not f.failures.is_empty(): break
		if not await _restore_fresh_owner(): break
	var completed_worlds: int=0
	for row: Dictionary in evidence.fixed_pair_contacts:
		if row.has("after_inventory") and row.has("after") and not row.get("coupled_events",[]).is_empty() and int(row.get("contact_departure_events",0))>0: completed_worlds+=1
	f.expect(completed_worlds==3,"all three fresh fixed eroded-pair Worlds complete their actual coupled recovery and inventory gates")
	await _finish()

func _numeric_observation(observation: Dictionary) -> Dictionary:
	var result: Dictionary={}
	for key: String in ["source","step","main_step_serial","pose"]:
		if observation.has(key): result[key]=observation[key]
	if observation.get("transform") is Transform2D:
		var transform: Transform2D=observation.transform
		result["origin"]=[transform.origin.x,transform.origin.y]
		result["basis"]=[transform.x.x,transform.x.y,transform.y.x,transform.y.y]
	return result

func _finish() -> void:
	if f!=null and not f.failures.is_empty() and f.runtime()!=null:
		var bridge: RefCounted = f.runtime().bridge
		var bodies: Array = []
		for id: int in bridge.bodies:
			var body: Dictionary = bridge.bodies[id]
			var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var sample: Dictionary = {"id":id,"rid":body.rid.get_id(),"actual_transform":actual,
				"actual_origin":[actual.origin.x,actual.origin.y],"actual_angle":actual.get_rotation(),
				"actual_basis":[actual.x.x,actual.x.y,actual.y.x,actual.y.y],
				"mass":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_MASS),
				"inertia":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_INERTIA),
				"actual_bounds":bridge._compound_bounds(body,actual)}
			for key: String in ["rectangles","motion_reference","motion_radius","rotation_radius","rotation","geometry_revision"]:
				sample[key]=body.get(key)
			for key: String in ["prior_main_observation","last_main_observation"]:
				sample[key]=_numeric_observation(body.get(key,{}))
			bodies.append(sample)
		var terrain: Array = []
		for id: int in bridge.terrain:
			var record: Dictionary = bridge.terrain[id]
			terrain.append({"id":id,"rid":record.rid.get_id(),"rectangles":record.get("constraint_rectangles"),
				"revision":record.get("revision"),"digest":record.get("digest"),
				"installed_after_step":record.get("installed_after_step")})
		print("COUPLED_RECOVERY_FAILURE_GEOMETRY ",JSON.stringify({"frame":f.frame(),"bodies":bodies,
			"terrain":terrain,"bridge_steps":bridge.steps,"diagnostics":f.diagnostics()}))
	if f==null: quit(2);return
	f.validate_display()
	evidence.display=f.display_witness()
	await f.close()
	print(JSON.stringify({"schema":COUPLED_SCHEMA,"checks":f.checks,"failures":f.failures,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"evidence":evidence,
		"scope":"three fresh fixed eroded-pair ordinary Workbench Worlds with genuine Main/Rapier/native Water contacts, bounded coupled acknowledgement, independent full inventory and clocks, unrelated body progression and restore"}))
	quit(0 if f.failures.is_empty() else 1)
