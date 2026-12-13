extends "res://tests/test_object_shard_m5_micro_roster.gd"

## Independent caller of the principal's bounded value queue. No alternative
## material owner, physical step or transaction acknowledgement is fabricated.
const TransitionQueue = preload("res://scripts/object_shard_m5_transition_queue.gd")


func queue_full_resources(owner: RefCounted) -> Array[String]:
	var result: Array[String] = []
	for body: Dictionary in owner._material_bodies.values():
		result.append(str(body.node.get_rid().get_id()))
	return result


func queue_live_native(value: Dictionary, status: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
		result.append({"serial":str(claim.serial),"x":at.x,"y":at.y,
			"actual":value.world.object_shard_inspect_cell(at),
			"mask":value.world.rigid_body_id_at(at.x,at.y),
			"stored_material":value.world.stored_material_at(at.x,at.y)})
	return result


func queue_snapshot(value: Dictionary, queue: RefCounted) -> Dictionary:
	var owner: RefCounted = value.owner
	var state: Dictionary = owner.m5_status()
	var qstate: Dictionary = queue.status()
	var credited: Dictionary = {}
	for outcome: Dictionary in queue.results():
		if outcome.get("accepted",false) and str(outcome.destination) == "native":
			var receipt: Dictionary = outcome.receipt
			credited[str(receipt.transaction)] = receipt.get("native_credit",[])
	if not qstate.current.is_empty() and str(qstate.current.destination) == "native" and owner._m5_pending:
		credited[str(state.get("transaction","0"))] = state.get("native_credit",[])
	var actual_native: Array[Dictionary] = []
	for transaction: String in credited:
		for row: Dictionary in credited[transaction]:
			var at := Vector2i(int(row.x),int(row.y))
			actual_native.append({"transaction":transaction,"x":at.x,"y":at.y,
				"source_index":row.source_index,"actual":value.world.object_shard_inspect_cell(at),
				"mask":value.world.rigid_body_id_at(at.x,at.y),
				"stored_material":value.world.stored_material_at(at.x,at.y)})
	return {"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"inventory":complete_inventory(owner),"m5_status":state.duplicate(true),
		"queue":qstate,"results":queue.results(),"owner_pending":owner._m5_pending,"actual_physical":actual_roster(owner),
		"native_readback":actual_native,"live_native_readback":queue_live_native(value,state),
		"full_resources":queue_full_resources(owner),"full_body_count":owner.roster_status().body_ids.size()}


func drain_queue(value: Dictionary, queue: RefCounted, evidence: Dictionary, budget: int) -> void:
	var owner: RefCounted = value.owner
	var original_tick: int = value.world.get_tick_index()
	var original_step: int = owner._manual_step_count
	owner._m5_record_timings = true
	for attempt: int in range(96):
		if not queue.has_work() or queue.status().stalled:
			break
		owner._m5_stage_timings.clear()
		var started: int = Time.get_ticks_usec()
		var pumped: Dictionary = queue.pump(budget)
		var measured: int = Time.get_ticks_usec()-started
		var row: Dictionary = queue_snapshot(value,queue)
		row["pump"] = pumped.duplicate(true)
		row["external_pump_usec"] = measured
		row["requested_budget_usec"] = budget
		row["native_stages"] = owner._m5_stage_timings.duplicate(true)
		evidence.pumps.append(row)
		check(row.native_tick==original_tick and row.physics_step==original_step,
			evidence.case_id+":queue admission consumes no native or mechanical time")
		check(row.inventory.complete_material_counts==evidence.before_batch.inventory.complete_material_counts,
			evidence.case_id+":every prepared/held/credited boundary has complete material custody")
		check(row.full_resources.size()==16 and row.full_body_count in [15,16],
			evidence.case_id+":sixteen full resources retained across bounded source freeze")
		check(not pumped.atomic and not pumped.individual_stage_budget_guaranteed,
			evidence.case_id+":individual outcomes and measured budget limitations stay explicit")
	owner._m5_record_timings = false
	check(not queue.has_work() and not queue.status().stalled,evidence.case_id+":bounded queue reaches all individual outcomes")
	evidence["after_batch"] = queue_snapshot(value,queue)
	evidence["results"] = queue.results()
	evidence["queue_final"] = queue.status()


func queue_specimen(kind: String) -> void:
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	var evidence: Dictionary = {"case_id":"M5-R8-queue-"+kind+"-001","kind":kind,
		"pumps":[],"seed_transfers":[],"intervals":[],"physical_full_roster":value.physical,
		"owns_material":false,"atomic":false,"ordinary_capacity":16}
	if not value.valid:
		evidence["failure"] = value.get("failure",{})
		records.append(evidence)
		close(value)
		return
	for physical: Dictionary in owner._material_bodies.values():
		physical.node.gravity_scale = 0.0
	var source_count: int = 6 if kind=="capacity-after-success" else (1 if kind=="stale-capture" else 4)
	var parents: Array[int] = []
	for index: int in range(source_count):
		parents.append(cut(value,index))
	if parents.has(0):
		evidence["failure"] = {"reason":"initial_actual_cut"}
		records.append(evidence)
		close(value)
		return
	evidence["initial"] = complete_inventory(owner)
	evidence["authored_initial_cuts"] = source_count
	if kind=="capacity-after-success":
		for index: int in range(3):
			var seed: Dictionary = owner.request_m5_microfragment(parents[index])
			evidence.seed_transfers.append(seed.duplicate(true))
			if not check(seed.get("accepted",false),evidence.case_id+":three actual material-owning seed compacts"):
				evidence["failure"] = seed
				records.append(evidence)
				close(value)
				return
	var queue: RefCounted = TransitionQueue.new()
	check(queue.initialize(owner),evidence.case_id+":one existing material owner bound")
	var input: Array[Dictionary] = []
	if kind=="capacity-after-success":
		input = [{"id":parents[5],"destination":"native"},{"id":parents[4],"destination":"compact"},
			{"id":parents[3],"destination":"compact"}]
	elif kind=="stale-capture":
		input = [{"id":parents[0],"destination":"native"}]
	else:
		input = [{"id":parents[3],"destination":"native"},{"id":parents[2],"destination":"compact"},
			{"id":parents[1],"destination":"native"},{"id":parents[0],"destination":"compact"}]
	evidence["requested"] = input.duplicate(true)
	evidence["duplicate_parent_refusal"] = queue.enqueue([input[0],input[0]])
	check(not evidence.duplicate_parent_refusal.get("accepted",false),
		evidence.case_id+":duplicate source rejected before batch publication")
	var enqueue_started: int = Time.get_ticks_usec()
	var enqueued: Dictionary = queue.enqueue(input)
	evidence["enqueue_usec"] = Time.get_ticks_usec()-enqueue_started
	evidence["enqueue"] = enqueued.duplicate(true)
	if not check(enqueued.get("accepted",false),evidence.case_id+":bounded distinct-parent value capture"):
		evidence["failure"] = enqueued
		records.append(evidence)
		close(value)
		return
	evidence["after_enqueue"] = queue_snapshot(value,queue)
	evidence["busy_enqueue_refusal"] = queue.enqueue(input)
	check(not evidence.busy_enqueue_refusal.get("accepted",false),
		evidence.case_id+":a live value batch cannot be replaced")
	if kind=="stale-capture":
		var shard: Dictionary = owner._find_material(parents[0])
		var selected_cell: int = -1
		for cell: int in range(shard.materials.size()):
			if int(shard.materials[cell]) == 43:
				selected_cell = cell
				break
		var erased: Dictionary = owner.request_material_action(parents[0],selected_cell,"erase")
		var installed: Dictionary = owner.synchronize_population(false)
		evidence["external_edit"] = {"source_id":parents[0],"cell":selected_cell,
			"receipt":erased.duplicate(true),"installed":installed.duplicate(true)}
		check(erased.get("ok",false) and installed.get("accepted",false),
			evidence.case_id+":actual source changes after queued value capture")
	evidence["before_batch"] = queue_snapshot(value,queue)
	var budget: int = 1 if kind=="capacity-after-success" else 8000
	drain_queue(value,queue,evidence,budget)
	var outcomes: Array = evidence.results
	var expected: Array = [true,false,true] if kind=="capacity-after-success" else ([false] if kind=="stale-capture" else [true,true,true,true])
	check(outcomes.size()==expected.size(),evidence.case_id+":each request has its own result")
	for index: int in range(mini(outcomes.size(),expected.size())):
		check(bool(outcomes[index].accepted)==bool(expected[index]),evidence.case_id+":actual ordered individual disposition")
		if outcomes[index].accepted:
			exact_source_partition(outcomes[index].receipt,evidence.case_id+":successful item")
	evidence["idle_pump"] = queue.pump()
	evidence["capacity_enqueue_refusal"] = queue.enqueue([input[0],input[0],input[0],input[0],input[0]])
	check(not evidence.capacity_enqueue_refusal.get("accepted",false),
		evidence.case_id+":the value request envelope remains bounded at four")
	evidence["after_refusals"] = queue_snapshot(value,queue)

	var final_tick: int = value.world.get_tick_index()
	var final_step: int = owner._manual_step_count
	for interval: int in range(12):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(4)
		var elapsed: int = Time.get_ticks_usec()-started
		if not check(advanced.get("accepted",false),evidence.case_id+":all retained successful outcomes continue together"):
			evidence["failure"] = advanced
			break
		var inventory: Dictionary = complete_inventory(owner)
		var status: Dictionary = owner.m5_status()
		evidence.intervals.append({"native_tick":value.world.get_tick_index(),
			"physics_step":owner._manual_step_count,"segments":4,"owner_usec":elapsed,
			"inventory":inventory,"m5_status":status.duplicate(true),"actual_physical":actual_roster(owner),
			"live_native_readback":queue_live_native(value,status),"full_resources":queue_full_resources(owner)})
		check(value.world.get_tick_index()==final_tick+interval+1
			and owner._manual_step_count==final_step+(interval+1)*4,evidence.case_id+":one shared completed frontier")
		check(inventory.complete_material_counts==evidence.before_batch.inventory.complete_material_counts,
			evidence.case_id+":subsequent intervals preserve the complete successful partition")
	evidence["final"] = complete_inventory(owner)
	evidence["final_status"] = owner.m5_status().duplicate(true)
	evidence["final_actual"] = actual_roster(owner)
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	evidence["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	evidence["helper_resources_retired"] = helper==null or (helper._slots.is_empty() and helper._shapes.is_empty())
	check(evidence.helper_resources_retired,evidence.case_id+":all actual raw compact resources disposed at owner close")
	evidence["scope"] = "individually attributed sequential owner stages; exact custody; measured indivisible work; no atomic rollback or 8ms guarantee"
	records.append(evidence)


func run() -> void:
	queue_specimen("four-distinct")
	queue_specimen("stale-capture")
	queue_specimen("capacity-after-success")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all actual queue qualification owners and mechanical leases retired")
	print("M5_RENAISSANCE_BATCH_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,
		"scope":"actual bounded batch preparation, partial outcomes, source staleness and complete material custody"}, "", true, true))
	quit(0 if failures.is_empty() else 1)
