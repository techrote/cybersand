extends "res://tests/test_object_shard_m5_micro_roster.gd"

## Four material-owning compacts share real contacts with each other, ordinary
## full bodies, and authoritative native terrain in one selected-owner space.


func contact_fixture() -> Dictionary:
	var value: Dictionary = fixture(0,1,156.0)
	if not value.valid:
		return value
	var origins: Array[Vector2i] = [Vector2i(20,40),Vector2i(20,60),Vector2i(24,100),Vector2i(28,130)]
	for index: int in range(12):
		origins.append(Vector2i(100 + index * 28,40))
	for origin: Vector2i in origins:
		for y: int in range(3):
			for x: int in [0,1,2,4,5,6]:
				check(value.world.object_shard_edit_cell(origin + Vector2i(x,y),43,0,0,200).get("ok",false),
					"contact fixture actual structural material authoring")
		check(value.world.object_shard_edit_cell(origin + Vector2i(3,1),43,0,0,200).get("ok",false),
			"contact fixture actual structural bridge")
	var synchronized: Dictionary = value.owner.synchronize_population()
	value.valid = check(synchronized.get("accepted",false)
		and value.owner.roster_status().body_ids.size() == 16,"contact fixture sixteen actual full bodies")
	value["origins"] = origins
	value["physical"] = []
	for id: Variant in value.owner._material_bodies:
		var node: RigidBody2D = value.owner._material_bodies[id].node
		value.physical.append({"id":int(id),"rid":str(node.get_rid().get_id()),
			"space":str(PhysicsServer2D.body_get_space(node.get_rid()).get_id()),
			"shapes":PhysicsServer2D.body_get_shape_count(node.get_rid()),"installed":true})
	return value


func cut_at(value: Dictionary, position: Vector2i) -> int:
	for shard: Dictionary in value.owner.material_snapshot().shards:
		var local := position - Vector2i(int(shard.position_x),int(shard.position_y))
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var cell: int = local.y * int(shard.width) + local.x
		if int(shard.materials[cell]) != 43:
			continue
		if not check(value.owner.request_material_action(int(shard.id),cell,"erase").get("ok",false),
			"contact fixture actual structural cut"):
			return 0
		if not check(value.owner.synchronize_population(false).get("accepted",false),"contact fixture parent geometry installed"):
			return 0
		return int(shard.id)
	return 0


func run() -> void:
	var label := "M5-R9-four-compact-contact-rich-shared-space-001"
	var value: Dictionary = contact_fixture()
	var owner: RefCounted = value.owner
	var evidence: Dictionary = {"case_id":label,"transfers":[],"rows":[]}
	var parents: Array[int] = []
	if value.valid:
		for index: int in range(4):
			parents.append(cut_at(value,value.origins[index] + Vector2i(3,1)))
	evidence["initial"] = complete_inventory(owner)
	if value.valid and not parents.has(0):
		for parent: int in parents:
			var admitted: Dictionary = owner.request_m5_microfragment(parent)
			evidence.transfers.append(admitted.duplicate(true))
			if not check(admitted.get("accepted",false),label + ":actual authoritative compact admission"):
				evidence["failure"] = admitted
				break
	var ready: bool = evidence.transfers.size() == 4 and failures.is_empty()
	var compact_contacts: int = 0
	var full_contacts: int = 0
	var terrain_contacts: int = 0
	var interval_usec: Array[int] = []
	evidence["installed"] = complete_inventory(owner)
	evidence["actual_installed"] = actual_roster(owner)
	evidence["physical_full_roster"] = value.physical
	if ready:
		for interval: int in range(360):
			var started: int = Time.get_ticks_usec()
			var advanced: Dictionary = owner.run_material_interval(4)
			interval_usec.append(Time.get_ticks_usec() - started)
			if not check(advanced.get("accepted",false),label + ":actual contact-rich full and compact cohort"):
				evidence["failure"] = advanced
				break
			var actual: Array[Dictionary] = actual_roster(owner)
			var compacts: Dictionary = {}
			var full: Dictionary = {}
			var terrain: Dictionary = {}
			for row: Dictionary in actual:
				compacts[str(row.resource_id)] = true
			for record: Dictionary in owner._material_bodies.values():
				full[str(record.node.get_rid().get_id())] = true
			for record: Dictionary in owner._material_terrain.values():
				terrain[str(record.node.get_rid().get_id())] = true
			for row: Dictionary in actual:
				for resource: String in row.contacts:
					compact_contacts += int(compacts.has(resource))
					full_contacts += int(full.has(resource))
					terrain_contacts += int(terrain.has(resource))
			check(complete_inventory(owner).complete_material_counts == evidence.initial.complete_material_counts,
				label + ":contact-rich complete material census")
			evidence.rows.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
				"actual_physical":actual,"compact_observations":owner.m5_status().microfragments,
				"full_resources":full.keys(),"terrain_resources":terrain.keys()})
		check(evidence.rows.size() == 360 and compact_contacts > 0 and full_contacts > 0 and terrain_contacts > 0,
			label + ":independent compact compact/full/native-terrain contact identities")
	evidence["final"] = complete_inventory(owner)
	evidence["contact_samples"] = {"compact":compact_contacts,"full":full_contacts,"terrain":terrain_contacts}
	evidence["interval_usec"] = interval_usec
	evidence["scope"] = "actual same-space multiscale contacts; no matched full-body physical-equivalence claim"
	close(value)
	records.append(evidence)
	print("M5_RENAISSANCE_CONTACT_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":evidence.scope}))
	quit(0 if failures.is_empty() else 1)
