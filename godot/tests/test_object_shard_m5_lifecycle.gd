extends "res://tests/test_object_shard_m5_synthesis.gd"

# Supplementary actual-owner cases. These reuse only construction helpers from
# the critical-path specimen; each transfer still passes through the real
# Registry, actual source RID, and same selected-backend space.
var lifecycle_transfers: Array[Dictionary] = []
var native_motion_readbacks: int = 0


func complete_material_counts(owner: RefCounted) -> Array[int]:
	var counts: Array[int] = []
	counts.resize(256)
	counts.fill(0)
	var snapshot: Dictionary = owner.material_snapshot()
	if not snapshot.has("world_material_counts"):
		check(false,"complete native material counts available")
		return counts
	for index: int in range(mini(256,snapshot.world_material_counts.size())):
		counts[index] = int(snapshot.world_material_counts[index])
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				if material != 0:
					counts[material] += 1
	for atom: Dictionary in owner.m5_status().get("held_inventory",[]):
		counts[int(atom.material)] += 1
	return counts


func motion_balance(status: Dictionary, label: String) -> void:
	if not status.has("debris"):
		return
	var stats: Dictionary = status.debris
	var represented := Vector2i.ZERO
	for cell: Dictionary in status.get("motion",[]):
		represented += Vector2i(int(cell.velocity_q[0]),int(cell.velocity_q[1]))
	check(represented.x == int(stats.launch_x) + int(stats.contact_x) + int(stats.revoked_x),
		label + ": represented horizontal momentum ledger")
	check(represented.y == int(stats.launch_y) + int(stats.gravity_y) + int(stats.clamp_y)
		+ int(stats.contact_y) + int(stats.revoked_y),label + ": represented vertical momentum ledger")


func lifecycle_step(value: Dictionary, expected: Array[int], segments: int = 4) -> Dictionary:
	var before_tick: int = value.world.get_tick_index()
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = value.owner.run_material_interval(segments)
	var elapsed: int = Time.get_ticks_usec() - started
	if not check(result.get("accepted",false),"supplementary actual native/mechanical interval"):
		records.append({"case_id":"lifecycle-progression-failure","result":result,
			"status":value.owner.m5_status(),"native":value.world.mechanical_interval_status()})
		return {"ok":false}
	check(value.world.get_tick_index() == before_tick + 1,"supplementary one completed native tick")
	if not expected.is_empty():
		check(complete_material_counts(value.owner) == expected,"supplementary complete material census")
	var status: Dictionary = value.owner.m5_status()
	motion_balance(status,"completed interval")
	for claim: Dictionary in status.get("motion",[]):
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var actual: Dictionary = value.world.object_shard_inspect_cell(point)
		native_motion_readbacks += 1
		check(actual.get("ok",false) and actual.get("owner","") == "World"
			and int(actual.get("material",-1)) == 43 and int(actual.get("state_a",-1)) == 0
			and int(actual.get("state_b",-1)) == 0 and int(actual.get("temperature",-1)) == 200,
			"published claim has exact ambient RedBrick in the actual World")
		check(value.world.stored_material_at(point.x,point.y) == 43
			and value.world.rigid_body_id_at(point.x,point.y) == 0,
			"published native matter is outside derived coherent occupancy")
	return {"ok":true,"status":status,"interval_usec":elapsed}


func settle(value: Dictionary, expected: Array[int], maximum: int = 240) -> Dictionary:
	var timings: Array[int] = []
	var start: int = value.world.get_tick_index()
	var status: Dictionary = value.owner.m5_status()
	for index: int in range(maximum):
		if int(status.get("motion_active",-1)) == 0:
			break
		var advanced: Dictionary = lifecycle_step(value,expected)
		if not advanced.ok:
			return advanced
		timings.append(int(advanced.interval_usec))
		status = advanced.status
	check(int(status.get("motion_active",-1)) == 0,"bounded natural motion retirement")
	check(not status.get("motion_held",true),"natural retirement remains reusable")
	return {"ok":int(status.get("motion_active",-1)) == 0,"status":status,
		"completed_intervals":value.world.get_tick_index()-start,"interval_usec":timings}


func remember_transfer(case_id: String, receipt: Dictionary) -> void:
	if check(receipt.get("accepted",false) and str(receipt.get("phase","")) == "Complete",
		case_id + ": completed authoritative transfer"):
		lifecycle_transfers.append({"case_id":case_id,"transfer":receipt.duplicate(true)})
	else:
		records.append({"case_id":case_id+"-failed-transfer","result":receipt.duplicate(true)})


func repeated_release() -> void:
	var value: Dictionary = fixture(2,2,0.0)
	if not value.valid:
		close(value)
		return
	# This retained sequential control still waits for natural deposition.
	# Renaissance permits witnessed simultaneous admission in its separate
	# specimen; a genuinely stale source remains refused during earlier motion.
	var first: int = cut(value,0)
	var second: int = cut(value,1)
	if first == 0 or second == 0:
		close(value)
		return
	var expected: Array[int] = complete_material_counts(value.owner)
	check(expected[43] == 36,"two independent structural cuts accounted")
	var first_transfer: Dictionary = value.owner.request_m5_transfer(first,true)
	remember_transfer("synthesis-lifecycle-repeat-first",first_transfer)
	if not first_transfer.get("accepted",false):
		close(value)
		return
	var before_refusal: Dictionary = value.owner.m5_status().duplicate(true)
	var before_tick: int = value.world.get_tick_index()
	var pending_source: Dictionary = value.owner._find_material(second)
	var refused: Dictionary = value.owner._m5_operation("prepare",value.owner._material_bodies[second].node,
		{"id":second,"generation":int(pending_source.generation)+1,"dynamic":true})
	check(not refused.get("accepted",false)
		and str(refused.get("reason","")) == "Stale",
		"stale second source refuses while earlier native claims remain active")
	check(value.world.get_tick_index() == before_tick and complete_material_counts(value.owner) == expected,
		"active-motion refusal changes no material or time")
	check(value.owner.m5_status().transaction == before_refusal.transaction,
		"active-motion refusal preserves the existing transaction")
	var first_rest: Dictionary = settle(value,expected)
	if not first_rest.ok:
		close(value)
		return
	check(int(first_rest.status.debris.deposited) == 9 and int(first_rest.status.debris.revoked) == 0,
		"first nine claims naturally retire")
	# Continue idle intervals to prove that the retained lane follows the one
	# completed World frontier before a later exact credit adopts new claims.
	for index: int in range(3):
		if not lifecycle_step(value,expected,3).ok:
			close(value)
			return
	var second_shard: Dictionary = value.owner._find_material(second)
	var second_inspection: Dictionary = value.owner._m5_operation("inspect",
		value.owner._material_bodies[second].node,{"id":second,"generation":int(second_shard.generation)})
	records.append({"case_id":"synthesis-lifecycle-repeat-second-frontier",
		"inspection":second_inspection,"source":second_shard.duplicate(true),
		"native":value.world.object_shard_status(),"motion":value.owner.m5_status()})
	var second_transfer: Dictionary = value.owner.request_m5_transfer(second,true)
	remember_transfer("synthesis-lifecycle-repeat-second",second_transfer)
	if not second_transfer.get("accepted",false):
		close(value)
		return
	check(str(second_transfer.transaction) != str(first_transfer.transaction),
		"repeated release receives a fresh transaction")
	check(int(second_transfer.motion_admitted) == 9,"repeated credit adopts every new atom")
	var second_rest: Dictionary = settle(value,expected)
	if second_rest.ok:
		check(int(second_rest.status.debris.admitted) == 18
			and int(second_rest.status.debris.deposited) == 18
			and int(second_rest.status.debris.revoked) == 0,"repeated native claim lifecycle closes exactly")
		check(value.owner.roster_status().body_ids.size() == 2,"repeated release preserves full-body roster")
		records.append({"case_id":"synthesis-lifecycle-repeated-release","first_rest":first_rest,
			"second_rest":second_rest,"first_transaction":first_transfer.transaction,
			"second_transaction":second_transfer.transaction,"initial_material_counts":expected,
			"final_material_counts":complete_material_counts(value.owner),
			"refusal":refused,"refusal_scope":"stale_source_with_earlier_active_motion",
			"active_release_policy":"witnessed-simultaneous-v1","automatic_native_wake":false})
	close(value)


func precommit_cancellation_and_source_readback() -> void:
	var value: Dictionary = fixture(1,1,0.0)
	if not value.valid:
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var owner: RefCounted = value.owner
	var node: RigidBody2D = owner._material_bodies[id].node
	var shard: Dictionary = owner._find_material(id)
	var expected: Array[int] = complete_material_counts(owner)
	var before_tick: int = value.world.get_tick_index()
	var stale: Dictionary = owner._m5_operation("inspect",node,
		{"id":id,"generation":int(shard.generation)+1})
	check(not stale.get("ok",false),"stale source generation refuses before preparation")
	var shape: CollisionShape2D = null
	for child: Node in node.get_children():
		if child is CollisionShape2D:
			shape = child
			break
	if check(shape != null,"actual source scene collision shape available"):
		shape.disabled = true
		var disabled: Dictionary = owner._m5_operation("inspect",node,
			{"id":id,"generation":int(shard.generation)})
		check(not disabled.get("ok",false),"disabled actual source shape cannot authenticate installation")
		shape.disabled = false
		shape.one_way_collision = true
		var one_way: Dictionary = owner._m5_operation("inspect",node,
			{"id":id,"generation":int(shard.generation)})
		check(not one_way.get("ok",false),"unsupported one-way source geometry cannot authenticate installation")
		shape.one_way_collision = false
	check(not value.world.object_shard_edit_cell(Vector2i(24,40),1,0,0,200).get("ok",false),
		"protected coherent occupancy refuses native destination painting")
	var admitted_interval: Dictionary = owner.begin_interval(4)
	if check(admitted_interval.get("accepted",false),"actual unconsumed mechanical interval admitted"):
		var during_interval: Dictionary = owner.request_m5_transfer(id,false)
		check(not during_interval.get("accepted",false),"Ready mechanical interval refuses representation preparation")
		check(owner.cancel_interval().get("accepted",false),"unconsumed mechanical interval cancels")
	var prepared: Dictionary = owner.request_m5_transfer(id,true,"Prepared")
	if not check(prepared.get("ok",false) and str(prepared.get("phase","")) == "Prepared",
		"actual reversible preparation"):
		records.append({"case_id":"synthesis-lifecycle-preparation-failure","result":prepared})
		close(value)
		return
	check(int(prepared.held_atoms) == 0,"prepared destination owns no authoritative atoms")
	check(not value.world.object_shard_edit_cell(Vector2i(24,40),1,0,0,200).get("ok",false),
		"pending preparation refuses native occupancy mutation")
	check(not owner.run_material_interval(4).get("accepted",false),"prepared transfer fences Pause and stepping")
	var direct_interval: Dictionary = value.world.mechanical_interval_begin({
		"generation":owner._generation,"physics_step":owner._manual_step_count,
		"interval_id":owner._interval_id+1,"interval_delta":1.0/60.0,"segment_count":4})
	check(not direct_interval.get("accepted",false),"native boundary also refuses stepping pending preparation")
	var cancelled: Dictionary = owner.cancel_m5_preparation()
	check(cancelled.get("ok",false) and str(cancelled.get("phase","")) == "Cancelled",
		"precommit cancellation succeeds")
	check(complete_material_counts(owner) == expected and value.world.get_tick_index() == before_tick,
		"precommit cancellation changes no material or semantic time")
	check(PhysicsServer2D.body_get_space(node.get_rid()) == value.view.world_2d.space
		and PhysicsServer2D.body_get_mode(node.get_rid()) == PhysicsServer2D.BODY_MODE_RIGID,
		"precommit cancellation retains the actual source resource")
	var complete: Dictionary = owner.request_m5_transfer(id,false)
	remember_transfer("synthesis-lifecycle-after-cancellation",complete)
	if complete.get("accepted",false):
		check(str(complete.transaction) != str(prepared.transaction),"cancelled reservation identity not reused")
		check(complete_material_counts(owner) == expected,"post-cancellation transfer exact complete census")
		records.append({"case_id":"synthesis-lifecycle-precommit-cancellation","preparation":prepared,
			"cancellation":cancelled,"stale_source":stale,"initial_material_counts":expected,
			"final_material_counts":complete_material_counts(owner)})
	close(value)


func credited_terrain_failure_and_replacement() -> void:
	var value: Dictionary = fixture(1,1,0.0)
	if not value.valid:
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var owner: RefCounted = value.owner
	var expected: Array[int] = complete_material_counts(owner)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(bridge != null,"existing construction adapter available"):
		close(value)
		return
	# Prepare a real non-retaining replacement before the transfer. Commit must
	# preserve this token and the live Registry while committed custody is pending.
	# The replacement candidate has the existing default-demo extent and an
	# explicit finite final region. The running owner keeps its admitted region.
	var token: int = bridge.prepare_liquid_default_demo(value.world,bridge.default_liquid_policy(),
		{"region":PackedInt32Array([0,0,1024,1024]),"simulation_window_enabled":false})
	if not check(token > 0,"actual replacement candidate prepared"):
		records.append({"case_id":"synthesis-lifecycle-replacement-preparation-failure",
			"reason":bridge.get_last_error()})
		close(value)
		return
	var interrupted: Dictionary = owner.request_m5_transfer(id,false,"WorldCommitted")
	if not check(interrupted.get("ok",false) and str(interrupted.get("phase","")) == "WorldCommitted",
		"actual native credit completed before physical terrain installation"):
		bridge.discard_liquid_world(value.world,token)
		close(value)
		return
	check(int(interrupted.held_atoms) == 0 and interrupted.native_credit.size() == 9,
		"credited material is not double-counted as held payload")
	var pending_source: RigidBody2D = owner._material_bodies[id].node
	var pending_rid: RID = pending_source.get_rid()
	var retire_refusal: Dictionary = value.world.mechanical_owner_retire({"generation":owner._generation})
	check(not retire_refusal.get("accepted",false),"native owner retirement refuses pending M5 custody")
	owner.shutdown()
	check(owner._material_retirement_pending,"pending shutdown reports retention to the scene owner")
	var retained: bool = (owner._native_world == value.world and owner._initialized
		and is_instance_valid(pending_source) and pending_source.is_inside_tree()
		and pending_source.get_rid() == pending_rid
		and PhysicsServer2D.body_get_shape_count(pending_rid) > 0)
	if not check(retained,"pending shutdown retains actual source RID and native owner"):
		records.append({"case_id":"synthesis-lifecycle-pending-shutdown-failure",
			"native":value.world.object_shard_m5_status(),"retirement":retire_refusal})
		bridge.discard_liquid_world(value.world,token)
		held_fixtures.append(value)
		return
	check(owner.m5_status().get("pending",false),"refused shutdown leaves forward completion available")
	var world_identity: String = str(interrupted.world_identity)
	var before_hash: String = value.world.get_physical_state_hash()
	var generation: int = value.world.get_liquid_policy_session_generation()
	check(not bridge.commit_liquid_world(value.world,token),"prepared replacement refuses pending committed custody")
	check(not bridge.prepared_liquid_world_values(value.world,token).is_empty(),
		"refused replacement preserves the prepared token")
	var direct_replacement: bool = bridge.build_world(value.world,PackedInt32Array())
	check(not direct_replacement,"direct construction replacement refuses pending committed custody")
	check(str(owner.m5_status().world_identity) == world_identity
		and value.world.get_liquid_policy_session_generation() == generation
		and value.world.get_physical_state_hash() == before_hash,
		"both replacement refusals preserve actual World and generation")
	bridge.discard_liquid_world(value.world,token)
	if not check(owner._read_material_frame(),"credited native frame available"):
		close(value)
		return
	if not check(owner._install_material_terrain().get("accepted",false),"actual destination terrain built"):
		close(value)
		return
	var disabled: CollisionShape2D = null
	for record: Dictionary in owner._material_terrain.values():
		for child: Node in record.node.get_children():
			var collision := child as CollisionShape2D
			if collision != null and collision.shape is RectangleShape2D:
				var rectangle := collision.shape as RectangleShape2D
				var size: Vector2 = rectangle.size
				if Rect2(collision.position-size*.5,size).has_point(Vector2(24.5,40.5)):
					disabled = collision
					break
		if disabled != null:
			break
	if not check(disabled != null,"actual credited terrain collision shape located"):
		close(value)
		return
	disabled.disabled = true
	var source: RigidBody2D = owner._material_bodies[id].node
	var failed: Dictionary = owner._m5_operation("terrain",source)
	check(not failed.get("ok",false),"disabled installed terrain cannot acknowledge native credit")
	check(str(owner.m5_status().phase) == "WorldCommitted"
		and complete_material_counts(owner) == expected,"failed physical acknowledgement preserves actual credit")
	check(not owner.cancel_m5_preparation().get("accepted",false),"postcommit cancellation never invents rollback")
	disabled.disabled = false
	var completed: Dictionary = owner.continue_m5_transfer()
	remember_transfer("synthesis-lifecycle-terrain-forward-completion",completed)
	if completed.get("accepted",false):
		var duplicate: Dictionary = owner._m5_operation("terrain",source)
		check(not duplicate.get("ok",false),"duplicate final physical acknowledgement refuses")
		check(complete_material_counts(owner) == expected,"forward completion exact complete material census")
		records.append({"case_id":"synthesis-lifecycle-postcredit-forward-completion",
			"interruption":interrupted,"failed_physical_acknowledgement":failed,
			"replacement_refused":true,"pending_shutdown_retained_source":retained,
			"native_retirement_refusal":retire_refusal,"initial_material_counts":expected,
			"final_material_counts":complete_material_counts(owner)})
	close(value)


func controlled_motion_revocation() -> void:
	var value: Dictionary = fixture(1,1,0.0)
	if not value.valid:
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var owner: RefCounted = value.owner
	var expected: Array[int] = complete_material_counts(owner)
	var transfer: Dictionary = owner.request_m5_transfer(id,true)
	remember_transfer("synthesis-lifecycle-controlled-revocation",transfer)
	if not transfer.get("accepted",false) or not lifecycle_step(value,expected).ok:
		close(value)
		return
	var before: Dictionary = owner.m5_status().duplicate(true)
	var before_hash: String = value.world.get_physical_state_hash()
	check(not value.world.diagnostic_fill_rect(Vector2i(24,40),Vector2i.ONE,43),
		"unmediated identical-payload edit refuses while native claim active")
	check(value.world.get_physical_state_hash() == before_hash,"refused native edit leaves exact state")
	var barrier: Dictionary = owner._m5_operation("revoke_motion",null)
	check(barrier.get("ok",false) and int(barrier.get("motion_active",-1)) == 0,
		"explicit owner revocation control revokes motion claims")
	check(int(barrier.debris.revoked) == 9 and complete_material_counts(owner) == expected,
		"motion revocation destroys no native material")
	motion_balance(barrier,"explicit edit barrier")
	for index: int in range(4):
		if not lifecycle_step(value,expected).ok:
			close(value)
			return
	var after: Dictionary = owner.m5_status()
	check(int(after.debris.admitted) == 9 and int(after.motion_active) == 0,
		"revoked native matter receives no automatic fresh claim")
	records.append({"case_id":"synthesis-lifecycle-controlled-motion-revocation",
		"before":before,"barrier":barrier,"after":after,
		"initial_material_counts":expected,"final_material_counts":complete_material_counts(owner),
		"motion_loss":"explicitly recorded q256 claim revocation"})
	close(value)


func native_positions(value: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(40,47):
		for x: int in range(24,27):
			if value.world.stored_material_at(x,y) == 43:
				result.append(Vector2i(x,y))
	return result


func rest_wake_and_acid() -> void:
	var value: Dictionary = fixture(1,1,0.0)
	if not value.valid:
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var owner: RefCounted = value.owner
	for x: int in range(24,27):
		check(value.world.object_shard_edit_cell(Vector2i(x,46),1,0,0,200).get("ok",false),
			"authored short native support")
	check(owner.synchronize_population(false).get("accepted",false),"short support installed in same mechanical space")
	var expected: Array[int] = complete_material_counts(owner)
	var transfer: Dictionary = owner.request_m5_transfer(id,true)
	remember_transfer("synthesis-lifecycle-native-chemistry",transfer)
	if not transfer.get("accepted",false):
		close(value)
		return
	var resting: Dictionary = settle(value,expected,120)
	if not resting.ok:
		close(value)
		return
	var positions: Array[Vector2i] = native_positions(value)
	check(positions.size() == 9,"nine admitted RedBrick cells rest on actual native support")
	check(owner._m5_operation("edit_barrier",null).get("ok",false),"settled support edit admitted")
	for x: int in range(24,27):
		check(value.world.object_shard_edit_cell(Vector2i(x,46),0,0,0,200).get("ok",false),
			"actual mutable native support removal")
	var unsupported: Array[int] = complete_material_counts(owner)
	for index: int in range(8):
		if not lifecycle_step(value,unsupported).ok:
			close(value)
			return
	check(native_positions(value) == positions and int(owner.m5_status().motion_active) == 0,
		"support removal does not fabricate automatic structural wake")
	# Existing Acid chemistry is observed separately from the closed material
	# transfer oracle. No transformation is added to that reducer by this case.
	for y: int in range(40,47):
		for x: int in [23,27]:
			check(value.world.object_shard_edit_cell(Vector2i(x,y),1,0,0,200).get("ok",false),
				"native chemical enclosure authored")
	for x: int in range(24,27):
		check(value.world.object_shard_edit_cell(Vector2i(x,46),1,0,0,200).get("ok",false),
			"native chemical support restored")
	var acid_inputs: Array[Dictionary] = []
	for x: int in range(24,27):
		var top: int = 47
		for position: Vector2i in positions:
			if position.x == x:
				top = mini(top,position.y)
		var point := Vector2i(x,top-1)
		check(value.world.stored_material_at(point.x,point.y) == 0,"Acid admission target is empty")
		var authored: Dictionary = value.world.object_shard_edit_cell(point,12,255,0,200)
		check(authored.get("ok",false),"existing native Acid admitted above deposited RedBrick")
		acid_inputs.append({"position":[point.x,point.y],"material":12,"state_a":255,"state_b":0,"temperature":200})
	var chemical_initial: Array[int] = complete_material_counts(owner)
	var chemical_ticks: int = 0
	var empty_expected: Array[int] = []
	for index: int in range(90):
		if not lifecycle_step(value,empty_expected).ok:
			break
		chemical_ticks += 1
	var final: Array[int] = complete_material_counts(owner)
	check(chemical_ticks == 90,"continued actual native chemical intervals")
	check(final[43] < chemical_initial[43] and final[43] >= 9,
		"actual Acid removes admitted native RedBrick while retained parent remains")
	check(int(owner.m5_status().motion_active) == 0,"native chemistry does not re-admit retired motion")
	records.append({"case_id":"synthesis-lifecycle-native-rest-support-acid","transfer_material_counts":expected,
		"rest_positions":positions,"unsupported_material_counts":unsupported,"automatic_native_wake":false,
		"authored_acid":acid_inputs,"chemical_initial_material_counts":chemical_initial,
		"chemical_final_material_counts":final,"chemical_intervals":chemical_ticks,
		"chemical_scope":"existing actual World material-law observation",
		"closed_inventory_transformation_extension":"NOT_IMPLEMENTED",
		"fidelity":"INCONCLUSIVE"})
	close(value)


func run() -> void:
	precommit_cancellation_and_source_readback()
	credited_terrain_failure_and_replacement()
	repeated_release()
	controlled_motion_revocation()
	rest_wake_and_acid()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"supplementary completed mechanical leases retired")
	print("M5_SYNTHESIS_LIFECYCLE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"completed_transfers":lifecycle_transfers,
		"independent_native_motion_readbacks":native_motion_readbacks,
		"scope":"supplementary actual same-World owner lifecycle; stationary ambient RedBrick",
		"chemical_transformations_are_separate_observations":true,
		"canonical_405_matched_cases":"NOT_RUN","disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
