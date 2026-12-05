extends "res://tests/test_object_shard_m5_synthesis.gd"

# Exercise the real selected-backend owner while a caller corrupts every
# returned nested value. Private retention of a fresh native receipt must not
# weaken the detached public observation contract.
func census(owner: RefCounted) -> int:
	var total: int = super.census(owner)
	for fragment: Dictionary in owner.m5_status().get("microfragments",[]):
		if fragment.get("active",false):
			for atom: Dictionary in fragment.get("inventory",[]):
				if int(atom.material) == 43:
					total += 1
	return total


func corrupt(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			for key: Variant in value.keys():
				value[key] = corrupt(value[key])
			value["caller_corruption"] = true
		TYPE_ARRAY:
			for index: int in range(value.size()):
				value[index] = corrupt(value[index])
			value.clear()
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			value.fill(0)
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			value.fill(-999.0)
		TYPE_INT:
			return int(value) + 999
		TYPE_FLOAT:
			return float(value) + 999.0
		TYPE_BOOL:
			return not value
		TYPE_STRING:
			return "caller-corruption"
	return value


func inventory(value: Dictionary) -> Array:
	var result: Array = []
	for shard: Dictionary in value.owner.material_snapshot().shards:
		result.append([shard.id,shard.generation,shard.payload_digest,shard.mass,shard.owns_inventory])
	return result


func carriers(value: Dictionary) -> Array:
	var result: Array = []
	for shard: Dictionary in value.owner.material_snapshot().shards:
		var row: Dictionary = {"id":shard.id,"generation":shard.generation}
		for field: String in ["materials","rgba","render_cells","states_a","states_b","temperature","roles","incarnations"]:
			# Plain scalar arrays form an independent witness, including when a
			# deliberately tested old bridge exposes a mutable packed wrapper.
			row[field] = Array(shard[field])
		result.append(row)
	return result


func isolated(value: Dictionary, returned: Dictionary, label: String) -> void:
	var owner: RefCounted = value.owner
	var status: Dictionary = owner.interval_status()
	var native: Dictionary = value.world.mechanical_interval_status()
	var material: Array = inventory(value)
	var carrier_values: Array = carriers(value)
	var observation: Dictionary = owner.observe()
	var tick: int = value.world.get_tick_index()
	var step: int = owner.manual_step_count()
	var census_before: int = census(owner)
	var world_hash: String = str(value.world.get_physical_state_hash())
	corrupt(returned)
	check(owner.interval_status() == status,label+": caller cannot mutate retained native receipt")
	check(value.world.mechanical_interval_status() == native,label+": actual native lease and cohort unchanged")
	check(inventory(value) == material,label+": native material and ownership unchanged")
	check(carriers(value) == carrier_values,label+": all eight published material carrier arrays unchanged")
	check(owner.observe() == observation,label+": detached completed mechanical observation unchanged")
	check(value.world.get_tick_index() == tick and owner.manual_step_count() == step,label+": observation consumes no native or mechanical time")
	check(census(owner) == census_before,label+": exact material census unchanged")
	check(str(value.world.get_physical_state_hash()) == world_hash,label+": actual native World unchanged")
	records.append({"label":label,"native":native,"native_after":value.world.mechanical_interval_status(),
		"status":status,"status_after":owner.interval_status(),"inventory":material,
		"inventory_after":inventory(value),"census":census_before,"census_after":census(owner),
		"carriers":carrier_values,"carriers_after":carriers(value),
		"world_hash":world_hash,"world_hash_after":str(value.world.get_physical_state_hash()),
		"observation":observation,"observation_after":owner.observe(),
		"tick":tick,"tick_after":value.world.get_tick_index(),"step":step,"step_after":owner.manual_step_count()})


func specimen_isolation(mixed: bool) -> void:
	var value: Dictionary = fixture(16 if mixed else 2)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var prefix: String = "mixed" if mixed else "coherent"
	if mixed:
		check(owner.request_m5_transfer(cut(value,0),true).get("accepted",false),"actual native claim admission")
		check(owner.request_m5_microfragment(cut(value,1)).get("accepted",false),"actual compact admission")
	check(owner.synchronize_population(false).get("accepted",false),"actual synchronized material ownership")
	isolated(value,owner.material_snapshot(),prefix+":material-snapshot")
	var tick: int = value.world.get_tick_index()
	var step: int = owner.manual_step_count()
	var atoms: int = census(owner)
	for segments: int in [1,4,16]:
		var begin: Dictionary = owner.begin_interval(segments)
		if not check(begin.get("accepted",false),prefix+": actual begin"):
			break
		isolated(value,begin,prefix+":begin-%d"%segments)
		for segment: int in range(segments):
			var prepared: Dictionary = owner.prepare_segment()
			if not check(prepared.get("accepted",false),prefix+": actual ordered preparation"):
				break
			isolated(value,prepared,prefix+":prepared-%d-%d"%[segments,segment])
			# This independently returned native status includes the exact prepared
			# cohort. Its mutation must not change the private cohort commit guard.
			isolated(value,value.world.mechanical_interval_status(),prefix+":native-prepared-%d-%d"%[segments,segment])
			var advanced: Dictionary = owner.advance_segment()
			if not check(advanced.get("accepted",false),prefix+": actual solver and native commit after mutated observations"):
				break
			isolated(value,advanced,prefix+":advance-%d-%d"%[segments,segment])
			isolated(value,owner.interval_status(),prefix+":public-status-%d-%d"%[segments,segment])
		var completed: Dictionary = owner.complete_interval()
		if not check(completed.get("accepted",false),prefix+": actual native semantic completion"):
			break
		isolated(value,completed,prefix+":complete-%d"%segments)
		check(owner.synchronize_population(false).get("accepted",false),prefix+": actual post-completion synchronized material")
	check(value.world.get_tick_index() == tick+3 and owner.manual_step_count() == step+21,prefix+": exact completed native and mechanical clocks")
	check(census(owner) == atoms,prefix+": exact material through three intervals")
	check(owner.begin_interval(4).get("accepted",false) and owner.prepare_segment().get("accepted",false),prefix+": actual reversible preparation")
	var cancelled: Dictionary = owner.cancel_interval()
	check(cancelled.get("accepted",false),prefix+": actual unconsumed cancellation")
	isolated(value,cancelled,prefix+":cancel")
	check(owner.run_material_interval(4).get("accepted",false),prefix+": continuation after cancelled receipt mutation")
	close(value)


func run() -> void:
	specimen_isolation(false)
	specimen_isolation(true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all actual owner leases retired")
	print("M5_RECEIPT_ISOLATION_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
