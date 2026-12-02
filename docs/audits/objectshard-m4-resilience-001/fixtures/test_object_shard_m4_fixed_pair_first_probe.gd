extends "res://tests/test_object_shard_m4_resilience.gd"

# Production Main/worker/Rapier input and motion. The diagonal held eraser
# releases a neighboring fragment above dense Water; this tests their actual
# coupled exclusion after the editing gesture itself has completed.
const COUPLED_SCHEMA: String = "objectshard-m4-coupled-recovery-v1"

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
		and native_owners.size()<=16 and history.get("committed")==true,
		"native-authored committed contact history acknowledges every actually constrained group member")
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
	var recipe: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("/workspace/scratch/6a8f33b896e6/dense-coupled-native/fixed-eroded-pair-recipe.json"))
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
	evidence.post_erasure_contacts=[]
	for attempt: int in range(1):
		if not await _install_fixed(): break
		# Measure the separate body's real travel from scene admission. A slow
		# pointer gesture can legitimately let it settle before contact recovery;
		# every group event independently proves its exact state is untouched.
		var unrelated: int=0
		var unrelated_start := Vector2.ZERO
		for body: Dictionary in f.diagnostics().get("physics",{}).get("bodies",[]):
			if float(body.get("mass",0))==2.0 and float(body.get("x",0))>240.0:
				unrelated=int(body.id);unrelated_start=Vector2(float(body.x),float(body.y))
		if not f.expect(unrelated>0,"the separate authored two-cell body starts as a distinct physical owner"): break
		var inventory: Dictionary=await f.validate_quantity_ledger()
		if inventory.is_empty(): break
		evidence.live_erosion={"after_inventory":inventory,"setup":"paused fixed eroded recipe; no timed eraser gesture"}
		if not f.expect(f.body_count()>=3,"the actual held eraser releases at least one additional native physical fragment"): break
		var initial: Dictionary=evidence.live_erosion.after_inventory
		var before: Dictionary=f.diagnostics()
		var owner_session: int=int(f.frame().get("session",0))
		var clocks_before: Dictionary=_clocks()
		var initial_tick: int=f.tick()
		var seen: Dictionary={}
		var group_events: Array=[]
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
				if _coupled_event(event,unrelated) and group_events.size()<16: group_events.append(event.duplicate(true))
		var row: Dictionary={"attempt":attempt,"before":before,"at_end":f.diagnostics(),"initial_tick":initial_tick,
			"clocks_before":clocks_before,"coupled_events":group_events,"unique_recoveries_observed":seen.size(),
			"unrelated_owner":unrelated,"unrelated_start_before_erasure":unrelated_start,"erosion":evidence.live_erosion}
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
		f.expect(not group_events.is_empty() and int(f.diagnostics().get("motion_recovery_failures",0))==int(before.get("motion_recovery_failures",0)),
			"each repeated actual split-body contact witnesses an acknowledged multi-body constraint with no unresolved recovery")
		f.expect(f.diagnostics().get("native_instance_id")==before.get("native_instance_id")
			and f.diagnostics().get("world_generation")==before.get("world_generation")
			and int(f.frame().get("session",0))==owner_session,
			"coupled contact preserves the same native World and owner generation throughout actual progression")
		var positions: Dictionary=_positions()
		f.expect(positions.has(unrelated) and positions[unrelated].distance_to(unrelated_start)>8.0,
			"the unrelated two-cell body completes genuine physical travel during the authored interaction")
		row.clocks_at_pause=clocks_at_pause;row.clocks_after=clocks_after;row.after_inventory=final
		row.after=f.diagnostics()
		print("POST_ERASURE_CONTACT_ITERATION ",JSON.stringify(row))
		if not f.failures.is_empty(): break
		if not await _restore_fresh_owner(): break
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
	if f==null: quit(2);return
	f.validate_display()
	evidence.display=f.display_witness()
	await f.close()
	print(JSON.stringify({"schema":COUPLED_SCHEMA,"checks":f.checks,"failures":f.failures,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"evidence":evidence,
		"scope":"three actual Main/Rapier/native split-body Water contacts after genuine live erasure, bounded coupled acknowledgement, independent full inventory and clocks, unrelated body progression and restore"}))
	quit(0 if f.failures.is_empty() else 1)
