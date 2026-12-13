extends "res://tests/test_object_shard_m5_micro_contacts.gd"

## Diagnostic timing around the existing admitted owner sequence only.
## No solver step, World tick, body pose or contact is synthesized.

# Instrument the same admitted public owner sequence as run_material_interval.
# No additional step, native tick, private solver or pose integration is used.
func measured_interval(owner: RefCounted, segments: int) -> Dictionary:
	var start: int = Time.get_ticks_usec()
	var at: int = start
	var row: Dictionary = {"accepted":false,"segments":segments,"prepare_usec":0,"advance_usec":0,
		"rapier_space_step_usec":0.0,"query_flush_usec":0.0,"pose_publication_usec":0,"command_latency_usec":0}
	var value: Dictionary = owner._m5_micro_destination.validate_before_interval()
	row["compact_validation_usec"] = Time.get_ticks_usec() - at
	if not value.get("accepted",false):
		row["failure"] = value
		return row
	at = Time.get_ticks_usec()
	value = owner.synchronize_population()
	row["population_before_usec"] = Time.get_ticks_usec() - at
	if not value.get("accepted",false):
		row["failure"] = value
		return row
	at = Time.get_ticks_usec()
	value = owner.begin_interval(segments)
	row["begin_usec"] = Time.get_ticks_usec() - at
	if not value.get("accepted",false):
		row["failure"] = value
		return row
	for segment: int in range(segments):
		at = Time.get_ticks_usec()
		value = owner.prepare_segment()
		row.prepare_usec += Time.get_ticks_usec() - at
		if not value.get("accepted",false):
			row["failure"] = value
			return row
		at = Time.get_ticks_usec()
		value = owner.advance_segment()
		row.advance_usec += Time.get_ticks_usec() - at
		if not value.get("accepted",false):
			row["failure"] = value
			return row
		row.rapier_space_step_usec += owner.last_step_time_ms() * 1000.0
		row.query_flush_usec += owner.last_flush_time_ms() * 1000.0
		row.pose_publication_usec += int(owner._last_outcome.get("publication_usec",0))
		row.command_latency_usec += int(owner._last_outcome.get("command_latency_usec",0))
	at = Time.get_ticks_usec()
	value = owner.complete_interval()
	row["complete_native_boundary_usec"] = Time.get_ticks_usec() - at
	row["native_owner_tick_usec"] = owner._native_world.get_simulation_time_ms() * 1000.0
	if not value.get("accepted",false):
		row["failure"] = value
		return row
	at = Time.get_ticks_usec()
	value = owner.synchronize_population()
	row["population_after_usec"] = Time.get_ticks_usec() - at
	row["total_owner_sequence_usec"] = Time.get_ticks_usec() - start
	row.accepted = value.get("accepted",false)
	return row




func cost_actual_roster(owner: RefCounted) -> Array[Dictionary]:
	# Sleep is read directly from each actual helper resource. Keep this observer
	# compatible with the earlier source whose physical_evidence omitted sleep.
	var result: Array[Dictionary] = []
	var ids: Array = owner._m5_micro_destination._slots.keys()
	ids.sort()
	for transaction: int in ids:
		var observed: Dictionary = owner._m5_micro_destination._read_slot(
			owner._m5_micro_destination._slots[transaction])
		if observed.is_empty():
			return []
		var physical: Dictionary = numeric_actual(observed)
		physical["sleeping"] = observed.sleeping
		result.append(physical)
	return result


func compact_cost_specimen(population: int, segments: int, contacting: bool) -> void:
	var layout: String = "contact" if contacting else "separated"
	var label: String = "M5-R12-compact-%d-%s-s%d-001" % [population,layout,segments]
	var value: Dictionary = contact_fixture() if contacting else fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	var evidence: Dictionary = {"case_id":label,"population":population,"segments":segments,
		"layout":layout,"transfers":[],"admission_usec":[],"admission_stages":[],"rows":[]}
	if not value.valid:
		evidence["failure"] = value.get("failure",{})
		records.append(evidence)
		close(value)
		return
	var parents: Array[int] = []
	var cut_count: int = population if contacting else population+1
	for index: int in range(cut_count):
		parents.append(cut_at(value,value.origins[index]+Vector2i(3,1)) if contacting else cut(value,index))
	evidence["authored_cut_count"] = cut_count
	evidence["initial"] = complete_inventory(owner)
	if parents.has(0):
		records.append(evidence)
		close(value)
		return
	owner._m5_record_timings = true
	for index: int in range(population):
		owner._m5_stage_timings.clear()
		var started: int = Time.get_ticks_usec()
		var transfer: Dictionary = owner.request_m5_microfragment(parents[index])
		evidence.admission_usec.append(Time.get_ticks_usec()-started)
		evidence.admission_stages.append(owner._m5_stage_timings.duplicate(true))
		evidence.transfers.append(transfer.duplicate(true))
		if not check(transfer.get("accepted",false),label+":actual bounded compact admission"):
			evidence["failure"] = transfer
			owner._m5_record_timings = false
			records.append(evidence)
			close(value)
			return
	owner._m5_record_timings = false
	evidence["installed"] = complete_inventory(owner)
	evidence["actual_installed"] = cost_actual_roster(owner)
	evidence["physical_full_roster"] = value.physical
	evidence["native_tick_before"] = value.world.get_tick_index()
	evidence["physics_step_before"] = owner._manual_step_count
	var previous_compact_active: int = population
	var previous_backend_active: int = 16+population
	var intervals: int = 360 if contacting else 180
	var contacts: Dictionary = {"compact":0,"full":0,"terrain":0}
	for interval: int in range(intervals):
		var row: Dictionary = measured_interval(owner,segments)
		if not check(row.get("accepted",false),label+":actual measured owner interval"):
			evidence["failure"] = row
			break
		var observation_started: int = Time.get_ticks_usec()
		var status: Dictionary = owner.m5_status()
		var actual: Array[Dictionary] = cost_actual_roster(owner)
		var observations: Array[Dictionary] = []
		var active: int = 0
		for compact: Dictionary in status.get("microfragments",[]):
			if compact.get("active",false):
				observations.append(compact.observation.duplicate(true))
				active += int(not compact.observation.sleeping)
		var compact_resources: Dictionary = {}
		var full_resources: Dictionary = {}
		var terrain_resources: Dictionary = {}
		for physical: Dictionary in actual:
			compact_resources[str(physical.resource_id)] = true
		for body: Dictionary in owner._material_bodies.values():
			full_resources[str(body.node.get_rid().get_id())] = true
		for terrain: Dictionary in owner._material_terrain.values():
			terrain_resources[str(terrain.node.get_rid().get_id())] = true
		for physical: Dictionary in actual:
			for resource: String in physical.contacts:
				contacts.compact += int(compact_resources.has(resource))
				contacts.full += int(full_resources.has(resource))
				contacts.terrain += int(terrain_resources.has(resource))
		row["native_tick"] = value.world.get_tick_index()
		row["physics_step"] = owner._manual_step_count
		row["compact_active_at_entry"] = previous_compact_active
		row["compact_active_at_end"] = active
		row["backend_active_at_entry"] = previous_backend_active
		row["backend_active_at_end"] = owner.last_active_body_count()
		row["compact_observations"] = observations
		row["actual_physical"] = actual
		row["full_resources"] = full_resources.keys()
		row["terrain_resources"] = terrain_resources.keys()
		row["complete_material_counts"] = complete_inventory(owner).complete_material_counts
		row["independent_observation_usec"] = Time.get_ticks_usec()-observation_started
		check(row.native_tick==int(evidence.native_tick_before)+interval+1
			and row.physics_step==int(evidence.physics_step_before)+(interval+1)*segments,
			label+":one native interval and one shared mechanical cohort")
		check(row.complete_material_counts==evidence.initial.complete_material_counts
			and observations.size()==population and actual.size()==population,
			label+":complete material census and retained authoritative population")
		evidence.rows.append(row)
		previous_compact_active = active
		previous_backend_active = row.backend_active_at_end
	evidence["final"] = complete_inventory(owner)
	evidence["contact_samples"] = contacts
	evidence["completed_intervals"] = evidence.rows.size()
	check(evidence.rows.size()==intervals,label+":all declared loaded and resting intervals")
	if contacting:
		check(contacts.compact>0 and contacts.full>0 and contacts.terrain>0,
			label+":actual compact full and native terrain contact identities")
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	evidence["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	evidence["helper_resources_retired"] = helper._slots.is_empty() and helper._shapes.is_empty()
	evidence["scope"] = "observed existing owner stages; exact custody and same-space physical resources; no rendering or cross-thread queue"
	records.append(evidence)


func run() -> void:
	compact_cost_specimen(2,1,false)
	compact_cost_specimen(4,4,false)
	compact_cost_specimen(2,4,true)
	compact_cost_specimen(4,4,true)
	print("M5_RENAISSANCE_COMPACT_COST_RESULT ",JSON.stringify({"ok":failures.is_empty(),
		"checks":checks,"failures":failures,"records":records,
		"nested_scopes":"Rapier step, flush and pose publication are inside advance; native timer is inside completion; observer is outside total owner sequence",
		"scope":"actual research populations; no calibrated owner hardware, production throughput or before-after speedup claim"}))
	quit(0 if failures.is_empty() else 1)
