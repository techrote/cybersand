extends SceneTree

# Protocol negatives supplement, and do not replace, the native and actual
# Rapier exhaustion/actor-clock witnesses in the focused resilience campaign.
const Recovery = preload("res://scripts/object_shard_motion_recovery.gd")
const Worker = preload("res://scripts/simulation_worker.gd")
var checks: int = 0
var failures: Array[String] = []

func expect(value: bool, why: String) -> void:
	checks += 1
	if not value: failures.append(why); push_error(why)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var before := {"session":3,"id":2,"generation":1,"body_generation":1,"geometry_revision":4,
		"pose_serial":18,"x":10.0,"y":20.0,"rotation":0.0,"vx":0.0,"vy":2.0,"angular_velocity":0.0,"sleeping":false}
	var attempted: Dictionary = before.duplicate(true)
	attempted.pose_serial = 19; attempted.y = 20.25
	var proof := {"schema":"objectshard-motion-rejection-v1","valid":true,"recoverable":true,
		"stage":"displacement_plan","predicate":"no_destination_within_radius",
		"precommit_refusal":true,"contact_rolled_back":true,"poses_restored":true,"occupancy_unchanged":true,
		"material_committed":false,"occupancy_committed":false,"composition_attempted":false,
		"contact_history_pending":true,"contact_history_blocked":false,"contact_history_exposures":0,
		"contact_history_fences":0,"contact_history_segments":1,"contact_history_origin_pose_serial":19,
		"material_revision_before":13,"material_revision_after":13,"semantic_tick_before":17,"semantic_tick_after":17,
		"before":before,"attempted":attempted}
	var receipt := {"ok":false,"applied":false,"outcome":"DestinationUnavailable","semantic_tick":17,"motion_diagnostic":proof}
	expect(Recovery.reversible_displacement(receipt),"complete native no-commit proof admits the narrow physical correction boundary")
	for key: String in ["valid","recoverable","precommit_refusal","contact_rolled_back","poses_restored","occupancy_unchanged"]:
		var changed: Dictionary = receipt.duplicate(true)
		changed.motion_diagnostic[key] = false
		expect(not Recovery.reversible_displacement(changed),"missing native proof refuses: "+key)
	for key: String in ["material_committed","occupancy_committed","composition_attempted"]:
		var changed: Dictionary = receipt.duplicate(true)
		changed.motion_diagnostic[key] = true
		expect(not Recovery.reversible_displacement(changed),"any attempted native mutation refuses: "+key)
	for key: String in ["material_revision_after","semantic_tick_after"]:
		var changed: Dictionary = receipt.duplicate(true)
		changed.motion_diagnostic[key] += 1
		expect(not Recovery.reversible_displacement(changed),"changed native authority refuses: "+key)
	for stage: String in ["pose_validation","fire_contact","occupancy_composition","displacement_commit"]:
		var changed: Dictionary = receipt.duplicate(true)
		changed.motion_diagnostic.stage = stage
		expect(not Recovery.reversible_displacement(changed),"non-displacement failure is fail-closed: "+stage)
	var inventory_fault: Dictionary = receipt.duplicate(true)
	inventory_fault.motion_diagnostic.predicate = "relocation_inventory_capacity"
	expect(not Recovery.reversible_displacement(inventory_fault),"unexpected relocation storage-capacity violation stays fail-closed")
	var corrected: Dictionary = before.duplicate(true)
	corrected.pose_serial = 20; corrected.vy = 0.0
	var other: Dictionary = attempted.duplicate(true)
	other.id = 6; other.x = 42.0
	var same_other: Dictionary = other.duplicate(true)
	same_other.pose_serial = 20
	var originals: Array = [attempted,other]
	var actual: Array = [corrected,same_other]
	expect(Recovery.constrained_poses(originals,actual,proof),"new actual pose serial stops only the responsible body")
	for field: String in ["x","y","rotation","vx","vy","angular_velocity","geometry_revision","body_generation","pose_serial"]:
		var changed: Array = actual.duplicate(true)
		if field == "pose_serial": changed[0][field] = 19
		else: changed[0][field] += 1
		expect(not Recovery.constrained_poses(originals,changed,proof),"unproved target correction refuses: "+field)
	for field: String in ["x","y","rotation","vx","vy","angular_velocity","id","geometry_revision"]:
		var changed: Array = actual.duplicate(true)
		changed[1][field] += 1
		expect(not Recovery.constrained_poses(originals,changed,proof),"unrelated body cannot rewind/change: "+field)
	var changed: Array = actual.duplicate(true)
	changed[0].sleeping = true
	expect(not Recovery.constrained_poses(originals,changed,proof),"constraint cannot disable the dynamic body")
	changed = actual.duplicate(true); changed[1].x = NAN
	expect(not Recovery.constrained_poses(originals,changed,proof),"nonfinite actual state cannot resolve an interval")
	changed = actual.duplicate(true); changed[0].y -= 0.5
	expect(not Recovery.constrained_poses(originals,changed,proof),"ordinary return policy cannot silently depenetrate")
	expect(Recovery.constrained_poses(originals,changed,proof,"static_terrain_monotone_upward"),"named bounded physical terrain escape admits only upward translation")
	for displacement: float in [-0.1,4.0001]:
		changed = actual.duplicate(true); changed[0].y -= displacement
		expect(not Recovery.constrained_poses(originals,changed,proof,"static_terrain_monotone_upward"),"terrain escape cannot move down or exceed native translation bound")
	expect(not Recovery.constrained_poses(originals,actual,proof,"arbitrary_depenetration"),"unknown physical correction policy stays closed")
	for field: String in ["contact_history_pending","contact_history_blocked"]:
		var bad: Dictionary = receipt.duplicate(true); bad.motion_diagnostic[field]=not bad.motion_diagnostic[field]
		expect(not Recovery.reversible_displacement(bad),"original actual contact history must remain available: "+field)
	var worker = Worker.new()
	worker._m4_live = true
	worker._m4_capabilities = {"native_attached":true,"world_generation":7,"shard_session":3,"world_incarnation":8}
	worker._m4_motion_lease = 21
	worker._m4_constraint_rejection = {"serial":33,"result":receipt,"poses":originals,"final_segment":false}
	var values := {"world_generation":7,"shard_session":3,"world_incarnation":8,"motion_lease":21,
		"rejected_control_serial":33,"final_segment":false,"poses":actual,"workbench_sample":{}}
	for command: String in ["accept_motion","complete_motion","prepare","acknowledge"]:
		expect(not worker.object_shard_submit_owner_control(command,values).get("ok",false),"unresolved interval rejects "+command)
	for key: String in ["motion_lease","rejected_control_serial","world_generation","shard_session","world_incarnation"]:
		var bad: Dictionary = values.duplicate(true); bad[key] += 1
		expect(not worker.object_shard_submit_owner_control("constrain_motion",bad).get("ok",false),"foreign constraint identity refused: "+key)
	var replay_sample: Dictionary = values.duplicate(true)
	replay_sample.workbench_sample = {"states":PackedFloat64Array([1.0])}
	expect(not worker.object_shard_submit_owner_control("constrain_motion",replay_sample).get("ok",false),"constraint cannot replay already installed actor sample")
	worker._m4_constrained_bodies[2] = true
	expect(not worker.object_shard_submit_owner_control("constrain_motion",values).get("ok",false),"one body cannot consume unbounded constraint attempts")
	worker._m4_constrained_bodies.clear()
	expect(worker._m4_control_queue.is_empty(),"all negative admissions leave the owner queue untouched")
	expect(worker.object_shard_submit_owner_control("constrain_motion",values).get("ok",false),"only exact authenticated correction is queued")
	expect(worker._m4_control_queue.size()==1 and worker._m4_motion_lease==21,"admission retains the original unresolved interval lease")
	worker._m4_control_queue.clear()
	# A physical owner may prove a connected structural group. These are still
	# only protocol values: native material and real simultaneous sweeps have
	# independent executable witnesses. Old targets come from worker-held native
	# state, never from a caller's asserted physical target dictionary.
	var native_other: Dictionary = before.duplicate(true)
	native_other.id=6; native_other.x=41.5; native_other.y=19.5
	var native_shards: Array = []
	for target: Dictionary in [before,native_other]:
		var shard: Dictionary=target.duplicate(true)
		shard.position_x=target.x; shard.position_y=target.y
		shard.geometry_pending=false
		native_shards.append(shard)
	var native_frame := {"session":3,"tick":17,"quarantined":false,"shards":native_shards}
	var outsider: Dictionary=other.duplicate(true)
	outsider.id=9; outsider.x=75.0
	var group_original: Array=[attempted,other,outsider]
	var corrected_other: Dictionary=native_other.duplicate(true)
	corrected_other.pose_serial=20; corrected_other.vx=0.0; corrected_other.vy=0.0; corrected_other.angular_velocity=0.0
	var corrected_outsider: Dictionary=outsider.duplicate(true)
	corrected_outsider.pose_serial=20
	var group_actual: Array=[corrected,corrected_other,corrected_outsider]
	var group_ids: Array=[2,6]
	var group_policy: String="previous_native_pose_group"
	expect(Recovery.constrained_poses(group_original,group_actual,proof,group_policy,group_ids,native_frame),
		"explicit pair stops at independently held exact native poses and leaves third body unchanged")
	for bad_ids: Array in [[],[2],[2,2],[6,2],[2,6,6],[6,9],[2,0],[2,6.0],[2,6,99]]:
		expect(not Recovery.constrained_poses(group_original,group_actual,proof,group_policy,bad_ids,native_frame),
			"missing, duplicate, unsorted, noninteger or foreign group identities refuse: "+str(bad_ids))
	expect(not Recovery.constrained_poses(originals,actual,proof,"previous_native_pose",[2],native_frame),
		"single-body policy cannot accept an unrecognized group field")
	for field: String in ["x","y","rotation","vx","vy","angular_velocity"]:
		var bad: Array=group_actual.duplicate(true)
		bad[1][field]+=0.01
		expect(not Recovery.constrained_poses(group_original,bad,proof,group_policy,group_ids,native_frame),
			"group member cannot choose a different target or retain velocity: "+field)
	for field: String in ["x","y","rotation","vx","vy","angular_velocity"]:
		var bad: Array=group_actual.duplicate(true)
		bad[2][field]+=0.01
		expect(not Recovery.constrained_poses(group_original,bad,proof,group_policy,group_ids,native_frame),
			"unrelated third body remains unchanged under group policy: "+field)
	for field: String in ["position_x","position_y","rotation","geometry_revision","body_generation","pose_serial"]:
		var bad: Dictionary=native_frame.duplicate(true)
		bad.shards[1][field]+=1
		expect(not Recovery.constrained_poses(group_original,group_actual,proof,group_policy,group_ids,bad),
			"group targets bind independently held native identity and pose: "+field)
	for field: String in ["session","tick"]:
		var bad: Dictionary=native_frame.duplicate(true); bad[field]+=1
		expect(not Recovery.constrained_poses(group_original,group_actual,proof,group_policy,group_ids,bad),
			"foreign native frame cannot authorize a coupled return: "+field)
	for field: String in ["quarantined","geometry_pending"]:
		var bad: Dictionary=native_frame.duplicate(true)
		if field=="quarantined": bad[field]=true
		else: bad.shards[1][field]=true
		expect(not Recovery.constrained_poses(group_original,group_actual,proof,group_policy,group_ids,bad),
			"native ownership/geometry barriers remain closed for groups: "+field)
	worker._m4_constraint_rejection.poses=group_original
	worker._m4_last_frame=native_frame
	var group_values: Dictionary=values.duplicate(true)
	group_values.poses=group_actual
	group_values.constraint_policy=group_policy
	group_values.constraint_owner_ids=group_ids
	worker._m4_constrained_bodies[6]=true
	expect(not worker.object_shard_submit_owner_control("constrain_motion",group_values).get("ok",false),
		"already constrained neighbor cannot be reprocessed through another group")
	worker._m4_constrained_bodies.clear()
	worker._m4_constraint_rejection.result.motion_diagnostic.contact_history_constrained_owners=[9]
	expect(not worker.object_shard_submit_owner_control("constrain_motion",group_values).get("ok",false),
		"native and worker cumulative constraint membership must agree")
	worker._m4_constraint_rejection.result.motion_diagnostic.contact_history_constrained_owners=[]
	var bad_group: Dictionary=group_values.duplicate(true)
	bad_group.workbench_sample={"states":PackedFloat64Array([1.0])}
	expect(not worker.object_shard_submit_owner_control("constrain_motion",bad_group).get("ok",false),
		"coupled constraint cannot replay the already applied actor sample")
	expect(worker._m4_control_queue.is_empty(),"group negative admissions preserve empty queue and original lease")
	expect(worker.object_shard_submit_owner_control("constrain_motion",group_values).get("ok",false),
		"exact explicit group with independent native target proof is admitted once")
	expect(worker._m4_control_queue.size()==1 and worker._m4_motion_lease==21,
		"coupled admission preserves the original unresolved interval rather than retrying it")
	# This is a value-admission test: no simulated native result, physics step,
	# semantic tick or material mutation is supplied as a successful witness.
	worker._m4_live = false
	worker._m4_control_queue.clear()
	print(JSON.stringify({"schema":"objectshard-m4-motion-recovery-protocol-v1","checks":checks,"failures":failures,
		"scope":"value-only negative/admission controls; actual motion and native conservation tested separately"}))
	quit(0 if failures.is_empty() else 1)
