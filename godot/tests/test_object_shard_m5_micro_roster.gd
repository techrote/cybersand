extends "res://tests/test_object_shard_m5_micro_material.gd"

## Actual Registry slots and raw selected-backend resources. Physical-only
## helper capacity is deliberately not used as a material-authority oracle.


func census(owner: RefCounted) -> int:
	var snapshot: Dictionary = complete_inventory(owner)
	var counts: Array = snapshot.get("complete_material_counts",[])
	return int(counts[43]) if counts.size() > 43 else -1


func complete_inventory(owner: RefCounted) -> Dictionary:
	var result: Dictionary = super.complete_inventory(owner)
	# The preserved helper counts the first-live compact for H comparability.
	# Replace that view with the complete authoritative roster exactly once.
	for atom: Dictionary in result.micro_atoms:
		result.complete_material_counts[int(atom.material)] -= 1
	var compact_atoms: Array[Dictionary] = []
	var compact_rows: Array[Dictionary] = []
	var status: Dictionary = owner.m5_status()
	for compact: Dictionary in status.get("microfragments",[]):
		compact_rows.append(compact.duplicate(true))
		for atom: Dictionary in compact.get("inventory",[]):
			compact_atoms.append(atom.duplicate(true))
			result.complete_material_counts[int(atom.material)] += 1
	result["micro_atoms"] = compact_atoms
	result["micro_slots"] = compact_rows
	result["m5_enabled"] = bool(status.get("enabled",false))
	return result


func actual_roster(owner: RefCounted) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if owner._m5_micro_destination == null:
		return rows
	var ids: Array = owner._m5_micro_destination._slots.keys()
	ids.sort()
	for id: int in ids:
		var actual: Dictionary = owner._m5_micro_destination._read_slot(owner._m5_micro_destination._slots[id])
		if not actual.is_empty():
			rows.append(numeric_actual(actual))
	return rows


func roster_specimen(population: int, segments: int) -> void:
	var label := "M5-R2-authoritative-compact-%d-s%d-001" % [population,segments]
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var parents: Array[int] = []
	for index: int in range(population + 1):
		parents.append(cut(value,index))
	if parents.has(0):
		close(value)
		return
	var initial: Dictionary = complete_inventory(owner)
	var initial_tick: int = value.world.get_tick_index()
	var transfers: Array[Dictionary] = []
	var admission_usec: Array[int] = []
	for index: int in range(population):
		var started: int = Time.get_ticks_usec()
		var admitted: Dictionary = owner.request_m5_microfragment(parents[index])
		admission_usec.append(Time.get_ticks_usec() - started)
		if not check(admitted.get("accepted",false),label + ":individual actual source debit and compact credit"):
			records.append({"case_id":label,"failure":admitted,"initial":initial,"transfers":transfers})
			close(value)
			return
		transfers.append(admitted.duplicate(true))
		exact_source_partition(admitted,label + ":item-%d" % index)
		check(int(admitted.get("microfragment_count",0)) == index + 1,label + ":all material-owning slots observed")
		check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
			label + ":complete material census after individual commitment")
		check(value.world.get_tick_index() == initial_tick,label + ":admission consumes no semantic time")
	var installed: Dictionary = complete_inventory(owner)
	var actual: Array[Dictionary] = actual_roster(owner)
	var resources: Dictionary = {}
	var generations: Dictionary = {}
	var compact_slots: Dictionary = {}
	for compact: Dictionary in installed.micro_slots:
		if not compact.get("active",false):
			continue
		var observation: Dictionary = compact.observation
		resources[str(observation.resource_id)] = true
		generations[str(observation.destination_generation)] = true
		compact_slots[int(compact.slot)] = true
		check(compact.inventory.size() == 9,label + ":nine exact authoritative atoms per slot")
		check(str(observation.space_id) == str(value.view.world_2d.space.get_id()),label + ":one actual space")
		for full: Dictionary in value.physical:
			check(str(full.rid) != str(observation.resource_id),label + ":resource distinct from every full body")
	check(resources.size() == population and generations.size() == population and compact_slots.size() == population,
		label + ":unique resources slots and generations")
	check(actual.size() == population,label + ":independent actual installed resource count")
	check(owner._m5_micro_destination._shapes.size() == 1
		and int(owner._m5_micro_destination.diagnostics().pooled_shape_references) == population,
		label + ":immutable exact rectangle pooled with one reference per resource")
	var refusal: Dictionary = {}
	if population == 4:
		refusal = owner.request_m5_microfragment(parents[4])
		check(not refusal.get("accepted",false),label + ":fifth material slot refuses before debit")
		check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
			label + ":capacity refusal preserves all matter")
		check(actual_roster(owner) == actual,label + ":capacity refusal preserves every actual physical resource")
	var rows: Array[Dictionary] = []
	var interval_usec: Array[int] = []
	var completed: int = 0
	for interval: int in range(180):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(segments)
		interval_usec.append(Time.get_ticks_usec() - started)
		if not check(advanced.get("accepted",false),label + ":complete selected-backend compact/full cohort"):
			records.append({"case_id":label + "-interval-failure","interval":interval,"result":advanced,
				"status":owner.m5_status(),"native":value.world.mechanical_interval_status()})
			break
		completed += 1
		var status: Dictionary = owner.m5_status()
		var current: Dictionary = complete_inventory(owner)
		check(current.complete_material_counts == initial.complete_material_counts,label + ":continuing complete census")
		check(owner.roster_status().body_ids.size() == 16,label + ":ordinary coherent capacity unchanged")
		var observations: Array[Dictionary] = []
		for compact: Dictionary in status.microfragments:
			if not compact.active:
				continue
			check(int(compact.completed_native_tick) == value.world.get_tick_index()
				and int(compact.observation.physics_step) == owner._manual_step_count,
				label + ":one accepted completed physical/native cohort")
			observations.append(compact.observation.duplicate(true))
		rows.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"compact_observations":observations,"actual_physical":actual_roster(owner)})
	check(completed == 180 and value.world.get_tick_index() == initial_tick + completed,
		label + ":exactly one native interval for each completed owner interval")
	var final: Dictionary = complete_inventory(owner)
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	check(helper._slots.is_empty() and helper._shapes.is_empty(),label + ":complete actual multi-resource disposal")
	records.append({"case_id":label,"population":population,"segments":segments,"initial":initial,
		"transfers":transfers,"installed":installed,"actual_installed":actual,"capacity_refusal":refusal,
		"rows":rows,"final":final,"completed_intervals":completed,"admission_usec":admission_usec,
		"interval_usec":interval_usec,"physical_full_roster":value.physical,
		"whole_owner_retirement":owner._native_retirement_receipt.duplicate(true),
		"helper_resources_retired":helper._slots.is_empty() and helper._shapes.is_empty(),
		"mass_policy":"unit occupied square cells; no calibrated SI claim"})


func run() -> void:
	roster_specimen(2,1)
	roster_specimen(4,4)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all actual multi-slot mechanical leases retired")
	print("M5_RENAISSANCE_COMPACT_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual four-slot Registry/selected-space compact roster; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
