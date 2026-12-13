extends "res://tests/test_object_shard_m5_compact_recut.gd"

## Each owner operation may install at most one physical child. The native
## acknowledgement is a later operation, after both actual installations exist.


func budget_state(value: Dictionary) -> Dictionary:
	var state: Dictionary = recut_snapshot(value)
	state["owner_pending"] = value.owner._m5_pending
	state["split_pending"] = value.owner._m5_split_pending
	return state


func budget_installed(state: Dictionary) -> Dictionary:
	var installed: Dictionary = {}
	for raw: Dictionary in state.raw_resources:
		if raw.installed:
			installed[str(raw.transaction)] = true
	return installed


func budget_case(budget: int) -> void:
	var value: Dictionary = recut_fixture()
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R3-compact-step-budget-%d" % budget,"budget":budget,
		"preparation":value.preparation,"steps":[]}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["initial"] = budget_state(value)
	var source: Dictionary = record.initial.m5.microfragments[0]
	record["prepared_receipt"] = owner.request_m5_micro_split(0,int(source.inventory[7].local_index),"Prepared",
		source.observation,source.inventory[7]).duplicate(true)
	record["prepared"] = budget_state(value)
	check(record.prepared_receipt.get("accepted",false),"budget actual native split preparation")
	for index: int in range(12):
		if not owner._m5_split_pending:
			break
		var before: Dictionary = budget_state(value)
		var installed_before: Dictionary = budget_installed(before)
		var started: int = Time.get_ticks_usec()
		var receipt: Dictionary = owner.continue_m5_micro_split("",budget)
		var elapsed: int = Time.get_ticks_usec()-started
		var after: Dictionary = budget_state(value)
		var additions: int = 0
		for transaction: String in budget_installed(after):
			if not installed_before.has(transaction):
				additions += 1
		record.steps.append({"before":before,"receipt":receipt.duplicate(true),"after":after,
			"elapsed_usec":elapsed,"new_installed_children":additions})
		check(additions<=budget,"bounded continuation installs at most one child per requested operation")
		check(after.tick==record.initial.tick and after.physics_step==record.initial.physics_step,
			"bounded recut continuation cannot advance native or mechanical time")
		check(receipt.get("accepted",false) or (receipt.get("deferred",false)
			and receipt.get("reason","")=="micro_split_forward_completion_deferred"),"bounded continuation keeps explicit accepted/deferred result")
	check(not owner._m5_pending and not owner._m5_split_pending,"bounded recut reaches acknowledged resource completion")
	record["final"] = budget_state(value)
	check(record.final.m5.compact_split.phase=="Complete" and record.final.m5.microfragment_count==2,
		"bounded recut installs both children in the existing four slots")
	check(record.final.inventory.complete_material_counts[43]==record.initial.inventory.complete_material_counts[43]-1,
		"bounded recut has exactly one authored material sink")
	var helper: RefCounted = owner._m5_micro_destination
	if owner._m5_pending:
		record["pending_failure_custody"] = owner.m5_status().duplicate(true)
		held_fixtures.append(value)
	else:
		close(value)
		record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
		record["helper_empty"] = helper._slots.is_empty() and helper._shapes.is_empty()
		check(record.helper_empty,"bounded recut witness retires every actual resource")
	records.append(record)


func run() -> void:
	for budget: int in [1,2,10]:
		budget_case(budget)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"budget witness retires all actual owner leases")
	print("M5_COMPACT_STEP_BUDGET_RESULT ",JSON.stringify({"schema":"cybersand.m5.compact-step-budget.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"scope":"actual child installation bounded per owner operation; unchanged four-slot material domain"},"",true,true))
	quit(0 if failures.is_empty() else 1)
