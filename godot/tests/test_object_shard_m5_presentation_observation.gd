extends "res://tests/test_object_shard_m5_synthesis.gd"

# Presentation reads retain completed material values without historical source
# snapshots or repeat live-resource checks. Full evidence remains m5_status().
func observe(value: Dictionary, label: String) -> void:
	var owner: RefCounted = value.owner
	var before: Dictionary = owner.m5_status()
	var world_hash: String = str(value.world.get_physical_state_hash())
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var plain: Dictionary = owner.m5_presentation_status(false)
	var with_motion: Dictionary = owner.m5_presentation_status(true)
	check(plain.get("ok",false) and with_motion.get("ok",false),label+": actual owner presentation available")
	for field: String in ["phase","pending","tick","world_identity","native_instance_id","held_atoms","held_inventory",
		"microfragment_count","microfragment_atoms","transaction","destination_generation","world_credited_atoms",
		"motion_active","debris","motion_held","motion_storage_lower_bound","continuing_geometry_pending"]:
		if before.has(field): check(plain.get(field)==before[field],label+": exact completed "+field)
	for field: String in ["capture","source_before","source_after","physical_before","physical_after","native_credit","installed_terrain","motion"]:
		check(not plain.has(field),label+": unrequested full evidence absent "+field)
	if before.has("motion"):
		check(with_motion.get("motion",[])==before.motion,label+": explicitly requested motion exact")
	var rows: Array = plain.get("microfragments",[])
	for index: int in range(rows.size()):
		for field: String in ["slot","active","quarantined","inventory","bounds","observation","completed_native_tick","retirement_pending","world_credited_atoms"]:
			check(rows[index].get(field)==before.microfragments[index].get(field),label+": exact compact "+field)
		check(not rows[index].has("physical") and not rows[index].has("installation"),label+": compact physical evidence omitted")
	var timings: Dictionary = {}
	for full: bool in [true,false]:
		var samples: Array[int] = []
		for sample: int in range(32):
			var started: int = Time.get_ticks_usec()
			for repeat: int in range(8):
				var observed: Dictionary = owner.m5_status() if full else owner.m5_presentation_status(false)
				check(observed.get("ok",false),label+": repeated observation succeeds")
			samples.append(Time.get_ticks_usec()-started)
		timings["full" if full else "presentation"] = samples
	var after: Dictionary = owner.m5_status()
	check(before==after,label+": all full evidence unchanged after presentation reads")
	check(str(value.world.get_physical_state_hash())==world_hash and value.world.get_tick_index()==tick and owner._manual_step_count==step,
		label+": native payload and both simulation clocks unchanged")
	if not rows.is_empty():
		rows[0]["active"] = not rows[0].active
		if not rows[0].inventory.is_empty(): rows[0].inventory[0]["material"] = -7
	check(owner.m5_status()==before,label+": detached presentation mutation cannot alter authority")
	records.append({"label":label,"before":before,"after":after,"plain":owner.m5_presentation_status(false),
		"with_motion":with_motion,"full_bytes":JSON.stringify(before).to_utf8_buffer().size(),
		"presentation_bytes":JSON.stringify(owner.m5_presentation_status(false)).to_utf8_buffer().size(),
		"query_batches_usec":timings,"reads_per_batch":8,"scope":"observation only, no frame-rate claim"})


func run() -> void:
	var value: Dictionary = fixture(16)
	if value.valid:
		var native_parent: int = cut(value,0)
		var compact_parent: int = cut(value,1)
		var released: Dictionary = value.owner.request_m5_transfer(native_parent,true)
		check(released.get("accepted",false),"actual native claim transfer")
		var compact: Dictionary = value.owner.request_m5_microfragment(compact_parent)
		check(compact.get("accepted",false),"actual compact material transfer")
		observe(value,"mixed-native-and-compact")
		for interval: int in range(8):
			check(value.owner.run_material_interval(4).get("accepted",false),"actual continuing interval")
		observe(value,"completed-moving-population")
	close(value)
	print("M5_PRESENTATION_OBSERVATION_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
