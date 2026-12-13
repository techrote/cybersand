extends "res://tests/test_object_shard_m5_destruction_tools.gd"

## Actual scene policy. Copied-frontier controls exercise detached bookkeeping
## only and never mutate the native/mechanical World.
var policy_evidence: Dictionary = {}


func policy_layout() -> Dictionary:
	var viewport: Vector2=workshop.get_viewport_rect().size
	var scroll: Rect2=workshop._detail_scroll.get_global_rect()
	var content: Rect2=workshop._detail_panel.get_global_rect()
	var bar: VScrollBar=workshop._detail_scroll.get_v_scroll_bar()
	return {"viewport":[viewport.x,viewport.y],"scroll_position":[scroll.position.x,scroll.position.y],
		"scroll_size":[scroll.size.x,scroll.size.y],"content_size":[content.size.x,content.size.y],
		"clip_contents":workshop._detail_scroll.clip_contents,"horizontal_mode":workshop._detail_scroll.horizontal_scroll_mode,
		"vertical_mode":workshop._detail_scroll.vertical_scroll_mode,"vertical_bar_visible":bar.visible,
		"maximum":bar.max_value,"page":bar.page,"value":bar.value,
		"scope":"actual Control layout; no rendered pixel or OS gesture claim"}


func policy_sample() -> Dictionary:
	var owner: RefCounted = workshop._owner
	var status: Dictionary = owner.m5_status()
	var compact: Array[Dictionary] = []
	for slot: Dictionary in status.get("microfragments",[]):
		compact.append({"slot":slot.slot,"active":slot.active,"observation":slot.observation.duplicate(true),
			"completed_native_tick":slot.completed_native_tick,"world_credited_atoms":slot.world_credited_atoms})
	var claims: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var at := Vector2i(claim.position[0],claim.position[1])
		claims.append({"claim":claim.duplicate(true),"x":at.x,"y":at.y,"actual":workshop._world.object_shard_inspect_cell(at),
			"stored_material":workshop._world.stored_material_at(at.x,at.y),"mask":workshop._world.rigid_body_id_at(at.x,at.y)})
	var native_status: Dictionary = {}
	for field: String in ["world_identity","world_incarnation","owner_generation","native_instance_id",
		"motion_lane_generation","motion_frontier","motion_active","motion_held","pending","tick","motion","debris"]:
		native_status[field]=status[field]
	return {"tick":workshop._world.get_tick_index(),"physics_step":owner._manual_step_count,
		"world_identity":str(status.world_identity),"compact":compact,"actual_physical":actual_roster(owner),
		"complete_material_counts":complete_inventory(owner).complete_material_counts,
		"native_readback":claims,"native_status":native_status.duplicate(true),"policy":workshop._representation_policy.status(),
		"policy_query_usec":workshop._last_policy_usec,
		"frontier":workshop._last_policy_frontier.duplicate(true),"pending":owner._m5_pending,
		"paused":workshop._paused,"resume_intent":workshop._policy_resume_after_retirement,
		"events":workshop._diagnostic_events.filter(func(value: Dictionary) -> bool: return value.kind=="policy-rest-preparation").duplicate(true)}


func drain_policy_route(label: String, before: Dictionary, inspection: Dictionary, queued: Dictionary) -> bool:
	var stages: Array[Dictionary] = []
	for attempt: int in range(32):
		if not workshop._renaissance_queue.has_work(): break
		workshop._pump_renaissance_work()
		stages.append(workshop._renaissance_queue.status().duplicate(true))
	var results: Array = workshop._renaissance_queue.results()
	if not check(not workshop._renaissance_queue.has_work() and results.size()==1 and results[0].accepted,
		label+":actual candidate completes through the existing owner"): return false
	policy_evidence.routes.append({"label":label,"before":before,"after":tool_snapshot(),
		"inspection":inspection,"queued":queued,"stages":stages,"receipt":results[0].receipt.duplicate(true)})
	return tool_check_census(label)


func paused_policy_probe(label: String) -> bool:
	var before: Dictionary = tool_snapshot()
	var first: Dictionary = workshop._observe_renaissance_policy()
	var state: Dictionary = workshop._representation_policy.status()
	var answers: Array[Dictionary] = []
	for repeated: int in range(20): answers.append(workshop._observe_renaissance_policy())
	var after: Dictionary = tool_snapshot()
	var result: Dictionary = {"label":label,"before":before,"first":first,"state_before_repeats":state,
		"answers":answers,"after":after,"state_after_repeats":workshop._representation_policy.status()}
	policy_evidence.paused_probes.append(result)
	return check(first.get("accepted",false) and state==result.state_after_repeats and
		promotion_authority(before)==promotion_authority(after),label+":paused reads preserve material, physical time and policy history")


func policy_cut_route(id: int, label: String) -> bool:
	if not tool_cut(id,label+"-cut"): return false
	var before: Dictionary = tool_snapshot()
	var inspection: Dictionary = workshop._component_inspection.duplicate(true)
	var decision: Dictionary = {}
	for event: Dictionary in workshop._diagnostic_events:
		if event.kind=="policy-route-candidate": decision=event.receipt.duplicate(true)
	if not check(workshop._renaissance_queue.has_work() and decision.get("destination","")=="native",
		label+":actual acknowledged cut queues a qualified native candidate"): return false
	return drain_policy_route(label,before,inspection,{"accepted":true,"policy":decision})


func copied_frontier_controls(frontiers: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if frontiers.is_empty(): return result
	var latest: Dictionary = frontiers[-1]
	for kind: String in ["repeat","skipped_tick","wake","replacement","world_replacement","stale_attempt"]:
		var policy: RefCounted = workshop.RepresentationPolicy.new()
		for frontier: Dictionary in frontiers: policy.observe(frontier)
		var before: Dictionary = policy.status()
		var copied: Dictionary = latest.duplicate(true)
		var row: Dictionary = {}
		for candidate: Dictionary in copied.slots:
			if candidate.active: row=candidate;break
		var value: Dictionary = {}
		var candidate: Dictionary = {}
		if kind=="stale_attempt":
			candidate={"slot":row.slot,"world_identity":copied.world_identity,"world_incarnation":copied.world_incarnation,
				"owner_generation":str(int(copied.owner_generation)+1),"destination_generation":row.observation.destination_generation,
				"resource_id":row.observation.resource_id,"transaction":row.observation.transaction,"completed_tick":int(copied.completed_tick)}
			policy.record_attempt(candidate,{"accepted":false,"reason":"copied_adverse_only"})
		else:
			if kind!="repeat":
				var delta: int = 2 if kind=="skipped_tick" else 1
				copied.completed_tick=str(int(copied.completed_tick)+delta)
				copied.physics_step=str(int(copied.physics_step)+delta*4)
				for slot: Dictionary in copied.slots:
					if slot.active:
						slot.completed_native_tick=copied.completed_tick
						slot.observation.completed_tick=str(int(slot.observation.completed_tick)+delta)
						slot.observation.physics_step=copied.physics_step
			if kind=="wake":
				row.observation.sleeping=false
				row.observation.pose[4]=1.0
			elif kind=="replacement":
				row.observation.destination_generation=str(int(row.observation.destination_generation)+10)
				row.observation.resource_id=str(int(row.observation.resource_id)+10000)
				row.observation.transaction=str(int(row.observation.transaction)+10)
			elif kind=="world_replacement":
				copied.world_identity=str(int(copied.world_identity)+10000)
				copied.world_incarnation=str(int(copied.world_incarnation)+1)
			value=policy.observe(copied)
		result.append({"case":kind,"before":before,"frontier":copied,"candidate":candidate,
			"response":value,"after":policy.status(),"scope":"copied genuine frontier, detached policy only; no owner operation"})
	return result


func actual_policy() -> void:
	workshop=Workshop.instantiate()
	root.add_child(workshop)
	workshop._paused=true
	workshop._segments=4
	await process_frame
	await process_frame
	tool_evidence={"events":[],"interval_blocks":[]}
	policy_evidence={"case_id":"M5-R13-scene-representation-policy-001","routes":[],"paused_probes":[],
		"samples":[],"retirements":[],"scope":"opt-in actual scene policy; exact owner remains authoritative"}
	policy_evidence.manual_events=tool_evidence.events
	policy_evidence.initial_layout=policy_layout()
	if not check(not workshop._stopped and not workshop._auto_route_after_cut and not workshop._auto_retire_resting,
		"both experimental automatic policies are disabled by default"): return
	expected_tools=complete_inventory(workshop._owner).complete_material_counts.duplicate()
	policy_evidence.initial=tool_snapshot()
	var ids: Array=workshop._owner._material_bodies.keys();ids.sort()
	if not tool_cut(int(ids[0]),"stationary-manual-cut") or not tool_cut(int(ids[1]),"moving-manual-cut"): return
	if not tool_route(int(ids[0]),true,"stationary-manual-compact"): return
	var before_launch: Dictionary=tool_snapshot()
	var source: Dictionary=workshop._owner._find_material(int(ids[1]))
	var commands: Array[Dictionary]=[{"kind":"impulse","body_id":int(ids[1]),
		"impulse":Vector2(15.0,0.0)*float(source.mass),"torque":0.0}]
	if not check(workshop._step(commands),"actual source translation uses one existing-owner impulse"): return
	policy_evidence.launch={"before":before_launch,"after":tool_snapshot(),"source":str(ids[1]),
		"impulse":[15.0*float(source.mass),0.0],"torque":0.0}
	workshop._auto_route_after_cut=true
	var before: Dictionary=tool_snapshot()
	var queued: Dictionary=workshop._policy_route_after_cut(int(ids[1]))
	if not check(queued.get("accepted",false) and queued.policy.destination=="compact",
		"off-grid moving source uses conservative compact candidate fallback"): return
	if not drain_policy_route("moving-compact-candidate",before,workshop._component_inspection.duplicate(true),queued): return
	var deferred_before: Dictionary=tool_snapshot()
	var deferred: Dictionary=workshop._policy_route_after_cut(int(ids[15]))
	policy_evidence.deferred={"before":deferred_before,"receipt":deferred,"after":tool_snapshot()}
	if not check(not deferred.get("accepted",true) and not workshop._renaissance_queue.has_work(),
		"uncaptured connected source remains explicit deferred custody"): return
	if not policy_cut_route(int(ids[2]),"first-automatic-native"): return
	workshop._set_renaissance_rest_policy(true)
	policy_evidence.enabled_state=workshop._representation_policy.status()
	if not check(int(policy_evidence.enabled_state.completed_tick)==-1 and policy_evidence.enabled_state.slots.is_empty(),
		"enabling while paused grants no observed residence or rest history"): return
	if not paused_policy_probe("initial-paused-frontier"): return
	workshop._toggle_pause()
	var resting_probe: bool=false
	var successful_retirement: bool=false
	var retained_refusal: bool=false
	var saved_frontiers: Array[Dictionary]=[]
	for interval: int in range(420):
		if interval==8:
			if not policy_cut_route(int(ids[3]),"continuing-automatic-native"): return
			workshop._toggle_pause()
		if not check(workshop._step(),"automatic policy follows one completed owner interval"): return
		var sample: Dictionary=policy_sample()
		policy_evidence.samples.append(sample)
		if sample.frontier.get("ok",false): saved_frontiers.append(sample.frontier.duplicate(true))
		if not sample.pending and not resting_probe:
			for slot: Dictionary in sample.compact:
				if slot.active and slot.observation.sleeping:
					workshop._toggle_pause()
					if not paused_policy_probe("naturally-resting-paused-frontier"): return
					workshop._toggle_pause()
					resting_probe=true
					break
		for event: Dictionary in sample.events:
			if not event.receipt.receipt.get("accepted",false): retained_refusal=true
		if workshop._retirement_pumping:
			var prepared: Dictionary=workshop._owner.m5_status().duplicate(true)
			var prepared_tick: int=workshop._world.get_tick_index()
			var prepared_step: int=workshop._owner._manual_step_count
			var was_running: bool=workshop._policy_resume_after_retirement
			var blocked: Dictionary=workshop._owner.run_material_interval(4)
			for pump: int in range(12):
				if not workshop._retirement_pumping: break
				workshop._pump_renaissance_work()
			var after: Dictionary=tool_snapshot()
			policy_evidence.retirements.append({"prepared":prepared,"blocked":blocked,"after":after,
				"was_running":was_running,"paused_after":workshop._paused,"tick":prepared_tick,"physics_step":prepared_step})
			if not check(not blocked.get("accepted",true) and not workshop._owner._m5_pending and
				after.tick==prepared_tick and after.physics_step==prepared_step and not workshop._paused,
				"automatic retirement fences time, acknowledges actual free and resumes prior running state"): return
			successful_retirement=true
		if successful_retirement and retained_refusal and resting_probe: break
	if not check(successful_retirement and retained_refusal and resting_probe,
		"actual natural retirement and conservative resting retention both execute"): return
	policy_evidence.before_reuse=tool_snapshot()
	policy_evidence.detached_controls=copied_frontier_controls(saved_frontiers)
	workshop._auto_route_after_cut=false
	workshop._paused=true
	if not tool_cut(int(ids[4]),"manual-reuse-cut") or not tool_route(int(ids[4]),true,"manual-reused-compact"): return
	policy_evidence.reused=tool_snapshot()
	for interval: int in range(12):
		if not check(workshop._step(),"fresh reused slot remains under new residence policy"): return
		policy_evidence.samples.append(policy_sample())
	policy_evidence.final=tool_snapshot()
	policy_evidence.manual_events=tool_evidence.events.duplicate(true)
	workshop._paused=true
	workshop._renaissance_timing(true)
	workshop._present()
	await process_frame
	await process_frame
	policy_evidence.final_layout=policy_layout()
	var helper: RefCounted=workshop._owner._m5_micro_destination
	var owner: RefCounted=workshop._owner
	check(workshop._retire_world(),"actual policy workshop owner shuts down normally")
	policy_evidence.disposal=owner._native_retirement_receipt.duplicate(true)
	policy_evidence.raw_resources_retired=helper._slots.is_empty() and helper._shapes.is_empty()
	workshop.queue_free()


func run() -> void:
	await actual_policy()
	print("M5_RENAISSANCE_POLICY_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":[policy_evidence]},"",true,true))
	quit(0 if failures.is_empty() else 1)
