extends "res://tests/test_object_shard_m5_micro_lifecycle.gd"


func erase_world_cell(owner: RefCounted, position: Vector2i) -> bool:
	for shard: Dictionary in owner.material_snapshot().shards:
		var local := position - Vector2i(int(shard.position_x),int(shard.position_y))
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var index: int = local.y * int(shard.width) + local.x
		if int(shard.materials[index]) != 43:
			continue
		var edited: Dictionary = owner.request_material_action(int(shard.id),index,"erase")
		if not check(edited.get("ok",false),"actual sparse component structural edit"):
			records.append({"case_id":"M5-supp-micro-exact-l-geometry-001-edit",
				"position":[position.x,position.y],"refusal":edited})
			return false
		return check(owner.synchronize_population(false).get("accepted",false),
			"each actual sparse edit geometry acknowledged before the next")
	return check(false,"sparse component edit target found")


func query_rids(space: RID, point: Vector2) -> Array[String]:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var result: Array[String] = []
	for hit: Dictionary in PhysicsServer2D.space_get_direct_state(space).intersect_point(query,32):
		result.append(str((hit.rid as RID).get_id()))
	return result


func exact_geometry() -> void:
	var label: String = "M5-supp-micro-exact-l-geometry-001"
	var value: Dictionary = fixture(16,1,0.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	# The right 3x3 component becomes an L of five actual RedBrick cells.
	# Empty storage remains around it, and four removed cells leave a true hole.
	for position: Vector2i in [Vector2i(25,40),Vector2i(26,40),Vector2i(25,41),Vector2i(26,41)]:
		if not erase_world_cell(owner,position):
			close(value)
			return
	check(owner.synchronize_population(false).get("accepted",false),"actual sparse parent geometry installed")
	var id: int = cut(value,0)
	var initial: Dictionary = complete_inventory(owner)
	var transfer: Dictionary = owner.request_m5_microfragment(id)
	if not check(transfer.get("accepted",false),"actual exact sparse compact admission"):
		records.append({"case_id":label,"failure":transfer})
		close(value)
		return
	exact_source_partition(transfer,label)
	var actual: Dictionary = numeric_actual(actual_micro(owner))
	var capture: Dictionary = transfer.capture
	check(capture.atoms.size() == 5 and int(transfer.full_body_count) == 16,
		"five real cells transferred without another full-body slot")
	check(census(owner) == 299,"all RedBrick retained after five explicit structural erasures")
	check(actual.shapes.size() == 2,"actual L shape uses two exact rectangles")
	check(abs(float(actual.mass) - 5.0) < 1e-6,"actual mass excludes empty storage extent")
	check(Vector2(actual.com[0],actual.com[1]).distance_to(Vector2(2.1,2.9)) < 1e-5,
		"actual physical COM follows five occupied unit squares")
	check(abs(float(actual.inertia) - (6.4 + 5.0 / 6.0)) < 1e-5,
		"actual physical inertia follows exact occupied geometry")
	check(owner.run_material_interval(4).get("accepted",false),"exact sparse compact shares completed physical frontier")
	var rid: String = str(actual.resource_id)
	var occupied_query: Array[String] = query_rids(value.view.world_2d.space,Vector2(24.5,40.5))
	var empty_query: Array[String] = query_rids(value.view.world_2d.space,Vector2(25.5,40.5))
	check(occupied_query.has(rid),"actual backend query hits occupied L geometry")
	check(not empty_query.has(rid),"actual backend query rejects phantom bounding rectangle geometry")
	check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
		"exact sparse compact complete all-material inventory")
	records.append({"case_id":label,"physical_full_roster":value.physical,"transfer":transfer,
		"actual_installed":actual,"initial":initial,"final":complete_inventory(owner),
		"occupied_point":[24.5,40.5],"occupied_query_rids":occupied_query,
		"empty_point":[25.5,40.5],"empty_query_rids":empty_query,
		"mass_policy":"unit occupied square; no mass or collision geometry from empty storage extent"})
	close_micro(value,label)


func run() -> void:
	exact_geometry()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"exact geometry owner lease retired")
	print("M5_MICRO_EXACT_GEOMETRY_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual sparse geometry and same-space query control; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
