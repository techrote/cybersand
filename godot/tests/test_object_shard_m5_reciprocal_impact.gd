extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

func impact_cells(value: Dictionary) -> Dictionary:
	var state: Dictionary = value.owner.m5_status()
	var cells: Array[Dictionary] = []
	for claim: Dictionary in state.get("motion",[]):
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var payload: Dictionary = value.world.object_shard_inspect_cell(point)
		var mask: int = value.world.rigid_body_id_at(point.x,point.y)
		check(mask == 0 and int(payload.get("material",-1)) == 43,"every impact claim retains unprotected actual material")
		cells.append({"claim":claim,"payload":payload,"mask":mask})
	check(state.get("motion",[]).size() == int(state.get("motion_active",-1)),"complete current impact claim observation")
	return {"status":state,"cells":cells,"inventory":complete_inventory(value.owner),
		"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count}

func impact_specimen(count: int, segments: int, blocked: bool, workers: int) -> void:
	var value: Dictionary = fixture(0,workers,0.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	if blocked:
		for y: int in range(41,220):
			check(value.world.object_shard_edit_cell(Vector2i(25+count,y),1,0,0,200).get("ok",false),"impact anchored terminal barrier")
	for y: int in range(40,43):
		for x: int in range(20,23):
			check(value.world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"impact retained source")
	for x: int in range(23,24+count):
		check(value.world.object_shard_edit_cell(Vector2i(x,41),43,0,0,200).get("ok",false),"impact bridge and release chain")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size() == 1,"impact one connected source"):
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var source: RigidBody2D = owner._material_bodies[id].node
	source.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	source.linear_damp = 0.0
	source.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	source.angular_damp = 0.0
	var transfer: Dictionary = owner.request_m5_transfer(id,true)
	if not check(transfer.get("accepted",false) and int(transfer.get("motion_admitted",0)) == count,"impact actual native release"):
		records.append({"count":count,"segments":segments,"blocked":blocked,"failure":transfer})
		close(value)
		return
	var initial: Dictionary = impact_cells(value)
	var expected: Array = initial.inventory.complete_material_counts
	var samples: Array[Dictionary] = []
	var response_count: int = 0
	var hold: Dictionary = {}
	var started: int = Time.get_ticks_usec()
	for interval: int in range(6):
		check(owner.synchronize_population(false).get("accepted",false),"impact completed owner synchronization")
		if interval == 0:
			var submitted: Dictionary = owner.submit_commands({"generation":owner._generation,"roster_revision":owner._roster_revision,
				"sequence":owner._accepted_sequence+1,"target_step":owner._manual_step_count+1,
				"commands":[{"kind":"velocity","body_id":id,"linear":Vector2(120.0,0.0),"angular":0.0}]})
			check(submitted.get("accepted",false),"impact one finite owner velocity command")
		if not check(owner.begin_interval(segments).get("accepted",false),"impact actual interval admission"):
			break
		for segment: int in range(segments):
			if not check(owner.prepare_segment().get("accepted",false),"impact actual segment preparation"):
				break
			var before: Dictionary = source_resource(source)
			var result: Dictionary = owner.advance_segment(true)
			var after: Dictionary = source_resource(source)
			var native_receipt: Dictionary = result.get("native_receipt",{})
			var responses: Array = native_receipt.get("contact_responses",[])
			response_count += responses.size()
			var snapshot: Dictionary = impact_cells(value)
			samples.append({"interval":interval+1,"segment":segment,"before":before,"after":after,
				"receipt":result,"observation":snapshot})
			if not result.get("accepted",false):
				hold = result
				break
			check(snapshot.inventory.complete_material_counts == expected,"impact exact material custody across segment")
			for response: Dictionary in responses:
				check(float(response.x) == float(after.pose[0]) and float(response.y) == float(after.pose[1]),"contact response retains actual consumed transform")
				check(float(response.vx) == float(after.pose[3]) and float(response.vy) == float(after.pose[4])
					and float(response.angular_velocity) == float(after.pose[5]),"actual backend receives reciprocal velocity")
		if not hold.is_empty():
			break
		if not check(owner.complete_interval().get("accepted",false),"impact one native interval completed"):
			break
	check(response_count > 0,"selected engine executes at least one reciprocal native contact")
	if blocked:
		check(not hold.is_empty(),"blocked impact explicitly holds when no destination remains")
	else:
		check(hold.is_empty(),"unblocked impact completes without physical refusal")
	var final: Dictionary = impact_cells(value)
	check(final.inventory.complete_material_counts == expected,"impact final exact material census")
	check(int(final.status.debris.revoked) == 0,"impact never hides a collision by revoking live claims")
	records.append({"case_id":"M5-v4-reciprocal-impact-n%d-s%d-w%d-%s" % [count,segments,workers,"blocked" if blocked else "open"],
		"count":count,"segments":segments,"workers":workers,"blocked":blocked,"initial":initial,"samples":samples,"final":final,
		"response_count":response_count,"hold":hold,"wall_usec":Time.get_ticks_usec()-started,
		"source":"actual selected engine finite-mass contact; no scripted transform"})
	close(value)

func run() -> void:
	for workers: int in [1,2]:
		for segments: int in [1,2,4,8,16]:
			impact_specimen(1,segments,false,workers)
			impact_specimen(6,segments,false,workers)
		impact_specimen(6,4,true,workers)
	print("M5_RECIPROCAL_IMPACT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
