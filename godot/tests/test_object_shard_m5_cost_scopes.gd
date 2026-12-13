extends "res://tests/test_object_shard_m5_micro_material.gd"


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
		return row
	at = Time.get_ticks_usec()
	value = owner.synchronize_population()
	row["population_before_usec"] = Time.get_ticks_usec() - at
	if not value.get("accepted",false):
		return row
	at = Time.get_ticks_usec()
	value = owner.begin_interval(segments)
	row["begin_usec"] = Time.get_ticks_usec() - at
	if not value.get("accepted",false):
		return row
	for segment: int in range(segments):
		at = Time.get_ticks_usec()
		value = owner.prepare_segment()
		row.prepare_usec += Time.get_ticks_usec() - at
		if not value.get("accepted",false):
			return row
		at = Time.get_ticks_usec()
		value = owner.advance_segment()
		row.advance_usec += Time.get_ticks_usec() - at
		if not value.get("accepted",false):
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
		return row
	at = Time.get_ticks_usec()
	value = owner.synchronize_population()
	row["population_after_usec"] = Time.get_ticks_usec() - at
	row["total_owner_sequence_usec"] = Time.get_ticks_usec() - start
	row.accepted = value.get("accepted",false)
	return row


func cost_specimen(segments: int) -> void:
	var label: String = "M5-supp-mixed-cost-scopes-segments-%d" % segments
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var micro_id: int = cut(value,0)
	var native_id: int = cut(value,1)
	var initial: Dictionary = complete_inventory(owner)
	var at: int = Time.get_ticks_usec()
	var micro_transfer: Dictionary = owner.request_m5_microfragment(micro_id)
	var micro_admission_usec: int = Time.get_ticks_usec() - at
	at = Time.get_ticks_usec()
	var native_transfer: Dictionary = owner.request_m5_transfer(native_id,true)
	var native_admission_usec: int = Time.get_ticks_usec() - at
	if not check(micro_transfer.get("accepted",false) and native_transfer.get("accepted",false),label+":actual mixed admission"):
		records.append({"case_id":label,"micro_transfer":micro_transfer,"native_transfer":native_transfer})
		close_micro(value,label)
		return
	var before_tick: int = value.world.get_tick_index()
	var before_step: int = owner._manual_step_count
	var rows: Array[Dictionary] = []
	for interval: int in range(180):
		var row: Dictionary = measured_interval(owner,segments)
		if not check(row.accepted,label+":actual measured owner interval"):
			break
		at = Time.get_ticks_usec()
		var status: Dictionary = owner.m5_status()
		var actual: Dictionary = actual_micro(owner)
		var debris: Dictionary = status.get("debris",{})
		row["native_tick"] = value.world.get_tick_index()
		row["physics_step"] = owner._manual_step_count
		row["native_motion_active"] = int(debris.get("active",0))
		row["micro_active"] = not actual.get("sleeping",true)
		row["micro_contacts"] = actual.get("contact_resource_ids",[]).size()
		row["backend_active_bodies"] = owner.last_active_body_count()
		row["native_motion_usec"] = float(debris.get("motion_ns",0)) / 1000.0
		row["world_tick_usec"] = float(debris.get("native_ns",0)) / 1000.0
		row["motion_publication_usec"] = float(debris.get("publication_ns",0)) / 1000.0
		row["independent_observation_usec"] = Time.get_ticks_usec() - at
		check(row.native_tick == before_tick + interval + 1 and row.physics_step == before_step + (interval + 1) * segments,
			label+":one shared completed frontier")
		check(row.world_tick_usec > 0.0 and row.native_owner_tick_usec >= row.world_tick_usec,
			label+":actual nested World timer is distinct from outer native owner")
		check(status.get("microfragment",{}).get("inventory",[]) == micro_transfer.capture.atoms,
			label+":exact active compact custody during measurement")
		rows.append(row)
	var final_inventory: Dictionary = complete_inventory(owner)
	check(rows.size() == 180 and initial.complete_material_counts == final_inventory.complete_material_counts,
		label+":completed population and complete inventory")
	records.append({"case_id":label,"segments":segments,"full_bodies":16,"microfragments":1,
		"initial_native_claims":9,"initial":initial,"final_inventory":final_inventory,
		"micro_transfer":micro_transfer,"native_transfer":native_transfer,
		"micro_admission_usec":micro_admission_usec,"native_admission_usec":native_admission_usec,
		"rows":rows,"native_tick_before":before_tick,"physics_step_before":before_step,
		"scope":"timed existing owner sequence; test observation excluded; no rendering; no cross-thread queue",
		"overlap":"space step, flush and pose publication are subsets of advance; native owner and World tick are subsets of completion; motion/publication are subsets of native owner"})
	close_micro(value,label)


func run() -> void:
	cost_specimen(1)
	cost_specimen(4)
	print("M5_COST_SCOPES_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"scope":"bounded integrated diagnostic; not production throughput or calibrated hardware performance"}))
	quit(0 if failures.is_empty() else 1)
