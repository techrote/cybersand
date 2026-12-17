extends "res://tests/test_object_shard_owned_session.gd"

# Qualification-only shadow. No command submission or solver mutation from these
# helpers. Only full bodies are in scope; compact resources need a separate binding.
func witness(value: Dictionary, id: int) -> Dictionary:
	var owner = value.owner
	if not owner._material_bodies.has(id) or not owner._logical_slots.has(id):
		return {}
	var member: Dictionary = owner._material_bodies[id]
	var node: RigidBody2D = member.node
	if not member.active or not is_instance_valid(node) or node.freeze:
		return {}
	var rid: RID = node.get_rid()
	var slot: int = owner._logical_slots[id]
	if not rid.is_valid() or owner._body_rids[slot] != rid or PhysicsServer2D.body_get_space(rid) != owner._space:
		return {}
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	if not com.is_finite() or direct == null or direct.get_center_of_mass_local() != com:
		return {}
	var rects: PackedInt32Array = member.rectangles
	var masks: Dictionary = {}
	var witness_cells: Dictionary = {}
	for k: int in range(0,rects.size(),4):
		for y: int in range(rects[k+1],rects[k+1]+rects[k+3]):
			for x: int in range(rects[k],rects[k]+rects[k+2]):
				var p := Vector2i((pose * Vector2(x+0.5,y+0.5)).floor())
				var mask: int = value.world.rigid_body_id_at(p.x,p.y)
				if mask > 0:
					masks[mask] = true
					witness_cells[mask] = p
	if masks.size() != 1:
		return {}
	var native: Dictionary = member.native
	return {"id":id,"mask":int(masks.keys()[0]),"witness_cell":witness_cells[masks.keys()[0]],
		"rid":rid,"object_id":node.get_instance_id(),"space":owner._space,
		"native_generation":int(native.generation),"body_generation":int(native.body_generation),
		"geometry_revision":int(member.revision),"pose":pose,"com":com,"world_com":pose*com,
		"velocity":Vector2(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)),
		"omega":float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"sleeping":bool(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING))}

func snapshot_probe(value: Dictionary, id: int, prepared: Dictionary) -> Dictionary:
	var owner = value.owner
	var actual: Dictionary = owner.interval_status()
	if actual.phase != "prepared" or not prepared.get("accepted",false):
		return {"reason":"not_prepared"}
	if prepared.get("identity",{}) != owner._prepared_identity or prepared.get("roster_revision",-1) != actual.roster_revision:
		return {"reason":"frontier"}
	if prepared.get("segment_delta",0.0) != owner._segment_delta or not is_finite(owner._segment_delta) or owner._segment_delta <= 0.0:
		return {"reason":"duration"}
	var row: Dictionary = witness(value,id)
	if row.is_empty():
		return {"reason":"owner_unavailable"}
	for other_id: int in owner._material_bodies:
		if other_id != id:
			var other: Dictionary = witness(value,other_id)
			if other.is_empty() or other.mask == row.mask:
				return {"reason":"ambiguous_owner"}
	return {"reason":"bound","body":row,"identity":prepared.identity.duplicate(true),
		"delta":float(owner._segment_delta),"interval_delta":float(actual.interval_delta),
		"roster":int(actual.roster_revision),"native_step":value.world.get_tick_index(),
		"solver_step":owner.observe().step}

func shadow(value: Dictionary, id: int, expected: Dictionary, prepared: Dictionary, contact: Vector2, impulse: Vector2) -> Dictionary:
	var now: Dictionary = snapshot_probe(value,id,prepared)
	if now.reason != "bound":
		return now
	if expected.get("reason") != "bound":
		return {"reason":"missing_expected"}
	for k: String in ["identity","delta","interval_delta","roster","native_step","solver_step"]:
		if now.get(k) != expected.get(k):
			return {"reason":"epoch_" + k}
	var owner: Dictionary = now.body
	var before: Dictionary = expected.body
	for k: String in ["id","mask","rid","object_id","space","native_generation","body_generation","geometry_revision","world_com","com","pose","witness_cell","sleeping","velocity","omega"]:
		if owner.get(k) != before.get(k):
			return {"reason":"stale_" + k}
	if owner.velocity.length_squared() > 0.25 or absf(owner.omega) > 0.01:
		return {"reason":"moving_owner"}
	if not contact.is_finite() or not impulse.is_finite():
		return {"reason":"nonfinite"}
	var j: Vector2 = impulse * (now.delta / now.interval_delta)
	return {"reason":"shadow_only","impulse":j,"moment":Vector2(contact-owner.world_com).cross(j)}

func verify_frontier(value: Dictionary, ids: Array[int], segments: int, stale: Dictionary = {}) -> void:
	var owner = value.owner
	var native_tick: int = value.world.get_tick_index()
	var step: int = owner.observe().step
	var before_status: Dictionary = owner.roster_status()
	var result: Dictionary = owner.begin_interval(segments)
	if not check(result.get("accepted",false),"admitted an actual %d-segment interval" % segments):
		return
	check(snapshot_probe(value,ids[0],{}).reason == "not_prepared","ready is not a dispatch frontier")
	var prior: Dictionary = {}
	var duration_sum: float = 0.0
	var impulse_sum: float = 0.0
	var plus_sum: float = 0.0
	var minus_sum: float = 0.0
	for j: int in range(segments):
		var prepared: Dictionary = owner.prepare_segment()
		if not check(prepared.get("accepted",false),"actual native segment prepared"):
			return
		var a: Dictionary = snapshot_probe(value,ids[0],prepared)
		var b: Dictionary = snapshot_probe(value,ids[1],prepared)
		if not check(a.reason == "bound" and b.reason == "bound","actual coherent owners bound by native occupancy and real RID"):
			records.append({"case":"binding_refusal","a":a.reason,"b":b.reason})
			return
		check(a.body.mask != b.body.mask and a.body.rid != b.body.rid and a.body.id != b.body.id,
			"real masks, RIDs and logical IDs are all distinct")
		check(a.delta > 0 and a.identity.segment_index == j and a.identity.physics_step == step+j+1,
			"matching exact native segment index and next solver step")
		var center: Vector2 = a.body.world_com
		var load := Vector2(0,4)
		if j == 0:
			for key: String in ["id","mask","rid","geometry_revision","com","world_com","space","body_generation"]:
				var swapped: Dictionary = a.duplicate(true)
				swapped.body[key] = b.body[key] if a.body[key] != b.body[key] else null
				check(shadow(value,ids[0],swapped,prepared,center,load).reason == "stale_" + key,
					"refuses mismatched " + key)
			var wrong_time: Dictionary = prepared.duplicate(true)
			wrong_time.segment_delta *= 2.0
			check(shadow(value,ids[0],a,wrong_time,center,load).reason == "duration","refuses forged segment duration")
			check(shadow(value,-88,a,prepared,center,load).reason == "owner_unavailable","refuses missing owner")
			if not stale.is_empty():
				check(shadow(value,ids[0],stale,prepared,center,load).reason == "epoch_identity",
					"refuses previous real interval after actual geometry edit")
				var replay: Dictionary = a.duplicate(true)
				replay.body = stale.body
				check(shadow(value,ids[0],replay,prepared,center,load).reason == "stale_geometry_revision",
					"even with a fresh dispatch epoch, refuses actual pre-edit geometry")
				check(a.body.rid == stale.body.rid and a.body.geometry_revision > stale.body.geometry_revision
					and a.body.com != stale.body.com,
					"actual same-RID edit bumps geometry and changes COM")
		else:
			check(shadow(value,ids[0],a,prior,center,load).reason == "frontier",
				"refuses previous prepared segment in same interval")
		var l: Dictionary = shadow(value,ids[0],a,prepared,center+Vector2(-2,0),load)
		var r: Dictionary = shadow(value,ids[0],a,prepared,center+Vector2(2,0),load)
		var c: Dictionary = shadow(value,ids[0],a,prepared,center,load)
		if not check(l.reason == "shadow_only" and r.reason == "shadow_only" and c.reason == "shadow_only",
			"stable body yields no-dispatch shadow"):
			records.append({"case":"shadow_refusal","reasons":[l.reason,r.reason,c.reason],"speed":a.body.velocity.length(),"omega":a.body.omega})
			return
		check(l.impulse == r.impulse and l.moment < 0 and r.moment > 0 and c.moment == 0,
			"same possible load flips moment across actual COM")
		check(snapshot_probe(value,ids[0],prepared) == a and snapshot_probe(value,ids[1],prepared) == b,
			"shadow calls leave both live RIDs, transforms, velocity, sleeping and counters identical")
		duration_sum += a.delta
		impulse_sum += r.impulse.y
		plus_sum += r.moment
		minus_sum += l.moment
		prior = prepared
		if j == 0:
			records.append({"case":"actual_binding","segments":segments,"mask_ids":[a.body.mask,b.body.mask],
				"logical_ids":ids,"geometry_revision":a.body.geometry_revision,
				"local_com":[a.body.com.x,a.body.com.y],"world_com":[a.body.world_com.x,a.body.world_com.y],
				"same_actual_rid_after_edit":not stale.is_empty() and a.body.rid == stale.body.rid,
				"segment_delta":a.delta,"sleeping":a.body.sleeping})
		if not check(owner.advance_segment(false).get("accepted",false),"ordinary unforced solver advance"):
			return
	check(owner.complete_interval().get("accepted",false),"ordinary no-load interval completes")
	check(value.world.get_tick_index() == native_tick+1 and owner.observe().step == step+segments,
		"only the explicitly advanced unforced interval consumed time")
	check(is_equal_approx(duration_sum,1.0/60.0) and is_equal_approx(impulse_sum,4.0)
		and is_equal_approx(plus_sum,8.0) and is_equal_approx(minus_sum,-8.0),
		"actual segment deltas conserve both shadow impulse and moments")
	records.append({"case":"partition","segments":segments,"delta_total":duration_sum,
		"virtual_impulse_y":impulse_sum,"virtual_moment_mirror":[minus_sum,plus_sum]})

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		print("OBJECT_SHARD_NO_DISPATCH_BIND {\"ok\":false,\"reason\":\"missing pinned native extension\"}")
		quit(2)
		return
	var value: Dictionary = fixture()
	var owner = value.owner
	author(value,Vector2i(50,160),Vector2i(9,3))
	author(value,Vector2i(122,160),Vector2i(9,3))
	if not check(owner.synchronize_population().get("accepted",false),"actual Wood bodies admitted"):
		finish(value)
		return
	for i: int in range(180):
		if not check(owner.run_material_interval(4).get("accepted",false),"unforced settle"):
			finish(value)
			return
	var ids: Array[int] = []
	var settled: Dictionary = owner.material_snapshot()
	for shard: Dictionary in settled.shards:
		ids.append(int(shard.id))
	if not check(ids.size() == 2 and wood_census(settled) == 54,"two stable full-body recipients"):
		finish(value)
		return
	for segments: int in [1,4,8]:
		verify_frontier(value,ids,segments)
		if not failures.is_empty():
			finish(value)
			return
	# Read a stale-but-real witness, close its unforced interval, then cut one corner.
	owner.begin_interval(1)
	var prepared: Dictionary = owner.prepare_segment()
	var stale: Dictionary = snapshot_probe(value,ids[0],prepared)
	owner.advance_segment(false)
	owner.complete_interval()
	if not check(stale.reason == "bound","captured real pre-edit body epoch"):
		finish(value)
		return
	var corner: int = -1
	for shard: Dictionary in owner.material_snapshot().shards:
		if int(shard.id) == ids[0]:
			for cell: int in range(shard.roles.size()):
				if int(shard.roles[cell]) == 1:
					corner = cell
					break
	if not check(corner >= 0,"native frame identifies an occupied corner"):
		finish(value)
		return
	var edited: Dictionary = owner.request_material_action(ids[0],corner,"erase")
	if not check(edited.get("ok",false) and owner.synchronize_population().get("accepted",false),
		"actual native corner edit and geometry synchronization"):
		records.append({"case":"edit_refusal","receipt":edited})
		finish(value)
		return
	for i: int in range(60):
		if not check(owner.run_material_interval(4).get("accepted",false),"post-edit settle"):
			finish(value)
			return
	check(wood_census(owner.material_snapshot()) == 53,"only the edited Wood cell left custody")
	verify_frontier(value,ids,4,stale)
	if failures.is_empty():
		moving_support_control(value,ids)
	finish(value)

func moving_support_control(value: Dictionary, ids: Array[int]) -> void:
	var owner = value.owner
	var points: Array[Vector2i] = []
	for y: int in range(200,208):
		for x: int in range(42,66):
			points.append(Vector2i(x,y))
	var removal: Dictionary = owner.request_world_support_removal(points)
	if not check(removal.get("accepted",false) and removal.get("removed_cells",0) == 192
			and removal.get("woken_bodies",[]).has(ids[0]),
			"actual terrain withdrawal wakes the selected recipient"):
		records.append({"case":"withdrawal_refusal","receipt":removal})
		return
	if not check(owner.run_material_interval(4).get("accepted",false),"actual unforced fall"):
		return
	if not check(owner.begin_interval(4).get("accepted",false),"moving discrimination interval admitted"):
		return
	var prepared: Dictionary = owner.prepare_segment()
	var a: Dictionary = snapshot_probe(value,ids[0],prepared)
	var b: Dictionary = snapshot_probe(value,ids[1],prepared)
	if not check(a.reason == "bound" and b.reason == "bound","can identify both actual owners after withdrawal"):
		records.append({"case":"withdrawal_bind_refusal","a":a.reason,"b":b.reason})
		return
	var a_answer: Dictionary = shadow(value,ids[0],a,prepared,a.body.world_com,Vector2(0,4))
	var b_answer: Dictionary = shadow(value,ids[1],b,prepared,b.body.world_com,Vector2(0,4))
	check(a_answer.reason == "moving_owner" and not a.body.sleeping
		and b_answer.reason == "shadow_only" and b.body.velocity.length_squared() <= 0.25,
		"actual motion refuses fallen owner but not the still-supported quiet neighbor")
	check(snapshot_probe(value,ids[0],prepared) == a and snapshot_probe(value,ids[1],prepared) == b,
		"moving and quiet controls leave both selected bodies untouched")
	records.append({"case":"real_withdrawal","moved_speed":a.body.velocity.length(),
		"moved_sleeping":a.body.sleeping,"moved_result":a_answer.reason,
		"untouched_speed":b.body.velocity.length(),"untouched_sleeping":b.body.sleeping,
		"untouched_result":b_answer.reason,"withdrawal_woken_logical_ids":removal.woken_bodies})
	for index: int in range(4):
		if index > 0 and not check(owner.prepare_segment().get("accepted",false),"prepare remaining unforced segment"):
			return
		if not check(owner.advance_segment(false).get("accepted",false),"advance remaining unforced segment"):
			return
	check(owner.complete_interval().get("accepted",false),"moving-control interval completes with no load")

func finish(value: Dictionary) -> void:
	close(value)
	print("OBJECT_SHARD_NO_DISPATCH_BIND ",JSON.stringify({"ok":failures.is_empty(),
		"checks":checks,"failures":failures,"records":records,"scope":"full owners; no shadow load dispatched"}))
	quit(0 if failures.is_empty() else 1)

