extends "res://tests/test_object_shard_m5_receipt_isolation.gd"

# A bounded synchronization read must never become a stale public carrier cache.
# Every witness comes from actual native/selected-backend ownership boundaries.
const SYNC_OMITTED: Array[String] = ["world_material_counts", "accounting", "metrics",
	"metrics_scope", "lifetime_metrics", "lifetime_metrics_scope"]
const SYNC_CARRIERS: Array[String] = ["materials", "rgba", "render_cells", "states_a",
	"states_b", "temperature", "roles", "incarnations"]


func stable_fields(frame: Dictionary) -> Dictionary:
	var result: Dictionary = frame.duplicate(true)
	# Snapshot timing counters legitimately advance during fresh readback.
	for field: String in ["metrics", "lifetime_metrics"]:
		result.erase(field)
	return result


func expected_projection(frame: Dictionary) -> Dictionary:
	var result: Dictionary = frame.duplicate(true)
	for field: String in SYNC_OMITTED:
		result.erase(field)
	for shard: Dictionary in result.shards:
		for field: String in SYNC_CARRIERS:
			shard.erase(field)
	result["evidence_scope"] = "synchronization"
	return result


func plain(value: Variant) -> Variant:
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[key] = plain(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value:
			result.append(plain(item))
		return result
	if typeof(value) in [TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY,
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY]:
		return Array(value)
	return value


func projection(value: Dictionary, label: String, forced_full: bool = false) -> void:
	var full: Dictionary = value.owner.material_snapshot()
	var tick: int = value.world.get_tick_index()
	var step: int = value.owner.manual_step_count()
	var world_hash: String = str(value.world.get_physical_state_hash())
	var observation: Dictionary = value.owner.observe()
	var counts: int = census(value.owner)
	var actual: Dictionary = value.world.object_shard_snapshot(false, false)
	check(value.owner._read_material_frame(false), label + ": actual private synchronization read")
	var lookup: Dictionary = value.owner._find_material(int(full.shards[0].id)) if not full.shards.is_empty() else value.owner._find_material(-1)
	check(lookup == (full.shards[0] if not full.shards.is_empty() else {}),
		label + ": retained authoring/policy lookup restores the complete current native row")
	var expected: Dictionary = full if forced_full else expected_projection(full)
	check(stable_fields(actual) == stable_fields(expected), label + ": exact current native projection")
	check(actual.has("evidence_scope") != forced_full, label + ": complete custody overrides projection")
	for shard: Dictionary in full.shards:
		for field: String in SYNC_CARRIERS:
			check(shard.has(field), label + ": public full carrier " + field)
	if value.world.has_method("object_shard_sync_snapshot"):
		var sync: Dictionary = value.world.object_shard_sync_snapshot()
		# A pause for the owner's own reshaping is not custody: its frozen read stays
		# small, while everybody else's read of the same moment is complete.
		var custody: bool = forced_full and label != "geometry-install-pending"
		check(stable_fields(sync) == stable_fields(full if custody else expected_projection(full)), label + ": frozen read agrees with detached evidence")
		check(sync.terrain_chunks.is_read_only() != custody, label + ": custody requests detached terrain")
	var returned: Dictionary = plain(actual)
	var before: Dictionary = plain(stable_fields(full))
	# Existing native adapter foreign-thread refusal contract; the worker only
	# calls this fenced value API. Scene-tree/PhysicsServer work stays here.
	var worker := Thread.new()
	var started: Error = worker.start(func() -> Dictionary:
		return value.world.object_shard_snapshot(false, false))
	check(started == OK, label + ": foreign snapshot request started")
	var foreign_result: Dictionary = worker.wait_to_finish() if started == OK else {"not_started":true}
	check(foreign_result.is_empty(), label + ": foreign snapshot refused before mutable pending-state inspection")
	corrupt(actual)
	var after: Dictionary = value.owner.material_snapshot()
	check(plain(stable_fields(after)) == before, label + ": bounded mutation cannot corrupt public material or terrain")
	check(value.world.get_tick_index() == tick and value.owner.manual_step_count() == step,
		label + ": neither authority clock advances during observation")
	check(str(value.world.get_physical_state_hash()) == world_hash and value.owner.observe() == observation,
		label + ": actual native and mechanical state unchanged")
	check(census(value.owner) == counts, label + ": exact material census unchanged")
	records.append({"kind":"projection", "label":label, "forced_full":forced_full,
		"full_before":before, "returned":returned, "full_after":plain(stable_fields(after)),
		"foreign_started":started == OK, "foreign_result":foreign_result,
		"complete_lookup":plain(lookup),
		"tick":tick, "tick_after":value.world.get_tick_index(), "step":step,
		"step_after":value.owner.manual_step_count(), "world_hash":world_hash,
		"world_hash_after":str(value.world.get_physical_state_hash()), "census":counts,
		"census_after":census(value.owner), "m5_phase":value.owner.m5_status().get("phase", "")})


func stable_population(count: int, mixed: bool) -> void:
	var value: Dictionary = fixture(count, 1, 0.0)
	if not value.valid:
		close(value)
		return
	if mixed:
		check(value.owner.request_m5_transfer(cut(value,0),true).get("accepted",false), "snapshot native admission")
		check(value.owner.request_m5_microfragment(cut(value,1)).get("accepted",false), "snapshot compact admission")
	var label: String = "mixed" if mixed else "coherent-%d" % count
	projection(value, label + ":initial")
	check(value.owner._read_material_frame(), label + ": explicit full internal read remains available")
	check(value.owner._material_frame.has("accounting"), label + ": default internal read is full")
	check(value.owner.synchronize_population(false).get("accepted",false), label + ": actual bounded synchronization")
	check(value.owner._material_frame.get("evidence_scope", "") == "synchronization", label + ": private sync uses bounded export")
	for segments: int in [1,4]:
		check(value.owner.run_material_interval(segments).get("accepted",false), label + ": actual continued mixed ownership")
		projection(value,label + ":completed-%d" % segments)
	close(value)


func changed_payload() -> void:
	var value: Dictionary = fixture(0,1,0.0)
	if value.valid:
		for x: int in range(3):
			check(value.world.object_shard_edit_cell(Vector2i(60+x,31),7,71,0,900).get("ok",false), "stateful Wood authored")
		check(value.owner.synchronize_population().get("accepted",false), "stateful Wood admitted")
		var before: Dictionary = value.owner.material_snapshot().shards[0]
		var cell: int = before.materials.find(7)
		check(value.owner.request_material_action(int(before.id),cell,"ignite").get("ok",false), "actual Wood ignition changes payload")
		check(value.owner.synchronize_population(false).get("accepted",false), "bounded sync follows payload change")
		projection(value,"changed-payload")
		var after: Dictionary = value.owner.material_snapshot().shards[0]
		check(before.material_revision != after.material_revision and before.states_b != after.states_b,
			"later full read rebuilds changed native payload carriers")
		check(before.geometry_revision == after.geometry_revision and before.rectangles == after.rectangles,
			"payload-only witness retains exact occupied geometry")
		records.append({"kind":"changed-payload", "cell":cell, "before":plain(before), "after":plain(after)})
	close(value)


func changed_geometry() -> void:
	var value: Dictionary = fixture(2,1,0.0)
	if value.valid:
		var before: Dictionary = value.owner.material_snapshot().shards[0]
		var cell: int = before.materials.find(43)
		check(value.owner.request_material_action(int(before.id),cell,"erase").get("ok",false), "actual geometric debit")
		projection(value,"geometry-install-pending",true)
		check(value.owner.synchronize_population(false).get("accepted",false), "actual geometry installed after forced full snapshot")
		projection(value,"changed-geometry")
		var after: Dictionary = value.owner.material_snapshot().shards[0]
		check(before.geometry_revision != after.geometry_revision and before.rectangles != after.rectangles,
			"later public geometry observes actual new occupied shape")
		check(before.materials != after.materials and before.payload_digest != after.payload_digest,
			"later public payload corresponds to changed shape")
		records.append({"kind":"changed-geometry", "cell":cell, "before":plain(before), "after":plain(after)})
	close(value)


func interrupted_transfer() -> void:
	var value: Dictionary = fixture(2,1,0.0)
	if value.valid:
		var owner: RefCounted = value.owner
		var id: int = cut(value)
		if id != 0:
			check(owner.request_m5_transfer(id,true,"Prepared").get("accepted",false), "actual paused transfer")
			projection(value,"transfer-prepared",true)
			for phase: String in ["CommittedHeld","SourceGeometryInstalled","DestinationReserved"]:
				var continued: Dictionary = owner.continue_m5_transfer("",1)
				check(continued.get("custody",{}).get("phase","") == phase, "actual interruption " + phase)
				projection(value,phase,true)
			var partial: Dictionary = owner._m5_operation("commit_placement",owner._material_bodies[id].node,
				{"expected_credited":0,"max_additional":4},false)
			check(partial.get("phase","") == "WorldPartiallyCommitted", "actual four-atom known prefix")
			projection(value,"native-partial-credit",true)
			check(owner.continue_m5_transfer().get("accepted",false), "exact pending suffix forward completion")
			projection(value,"transfer-completed")
	close(value)


func terrain_reuse() -> void:
	var value: Dictionary = fixture(0,1,0.0)
	if not value.valid or not value.world.has_method("object_shard_sync_snapshot"):
		close(value)
		return
	var owner: RefCounted = value.owner
	var old: Array = value.world.object_shard_sync_snapshot().terrain_chunks
	var original: Array = old.duplicate(true)
	check(old.is_read_only() and old[0].is_read_only(), "private grid and rows are frozen")
	check(is_same(old,value.world.object_shard_sync_snapshot().terrain_chunks), "unchanged native grid reused")
	var independent: Array = value.world.object_shard_snapshot(false,false).terrain_chunks
	independent[0].revision = -1
	independent.clear()
	check(old == original, "private grid isolated from caller mutation")
	check(value.world.object_shard_edit_cell(Vector2i(20,220),0,0,0,0).get("ok",false), "edit real terrain")
	check(owner.synchronize_population(false).get("accepted",false), "install revised grid")
	var fresh: Array = owner._material_frame.terrain_chunks
	check(not is_same(old,fresh) and old == original and old != fresh, "previous view survives terrain edit")
	check(fresh == value.world.object_shard_snapshot(false,false).terrain_chunks, "revised grid agrees with public terrain")
	check(owner.synchronize_population(false).get("accepted",false) and is_same(fresh,owner._installed_grid), "reuse installed grid")
	for row: Dictionary in fresh:
		if row.rectangles.is_empty(): continue
		var rid: RID = owner._material_terrain[int(row.id)].node.get_rid()
		var pose := PhysicsServer2D.body_get_shape_transform(rid,0)
		pose.origin.x += 1.0
		PhysicsServer2D.body_set_shape_transform(rid,0,pose)
		break
	var tick: int = value.world.get_tick_index()
	var held: Dictionary = owner.synchronize_population(false)
	check(held.get("reason","") == "material_terrain_current_readback" and value.world.get_tick_index() == tick,
		"live shape drift holds even on a frozen grid hit")
	close(value)


func run() -> void:
	terrain_reuse()
	stable_population(0,false)
	stable_population(2,false)
	stable_population(16,true)
	changed_payload()
	changed_geometry()
	interrupted_transfer()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(), "all actual snapshot owner leases retired")
	print("M5_SYNC_SNAPSHOT_RESULT ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
