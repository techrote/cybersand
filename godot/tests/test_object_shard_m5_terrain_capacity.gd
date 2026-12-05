extends "res://tests/test_object_shard_m5_micro_material.gd"


func actual_terrain(owner: RefCounted) -> Array:
	var rows: Array = []
	for id: Variant in owner._material_terrain:
		var node: StaticBody2D = owner._material_terrain[id].node
		var rid: RID = node.get_rid()
		var shapes: Array = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
			shapes.append({"resource":str(shape.get_id()),"data":str(PhysicsServer2D.shape_get_data(shape)),
				"transform":str(PhysicsServer2D.body_get_shape_transform(rid,index))})
		rows.append({"id":str(id),"body_resource":str(rid.get_id()),
			"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"layer":PhysicsServer2D.body_get_collision_layer(rid),"mask":PhysicsServer2D.body_get_collision_mask(rid),
			"shapes":shapes})
	return rows


func run() -> void:
	var value: Dictionary = fixture(16,1,0.0)
	var result: Dictionary = {}
	if value.valid:
		var owner: RefCounted = value.owner
		var before: Array = actual_terrain(owner)
		var material_before: Dictionary = complete_inventory(owner)
		var original: Array = owner._material_frame.terrain_chunks
		var oversized: Array = []
		for chunk_index: int in range(9):
			var rectangles := PackedInt32Array()
			for index: int in range(4096):
				rectangles.append_array(PackedInt32Array([index % 64,index / 64,1,1]))
			oversized.append({"id":chunk_index + 1,"revision":100,"digest":"capacity-control","rectangles":rectangles})
		owner._material_frame.terrain_chunks = oversized
		var refused: Dictionary = owner._install_material_terrain()
		var after: Array = actual_terrain(owner)
		owner._material_frame.terrain_chunks = original
		check(not refused.get("accepted",false),"global terrain capacity refuses")
		check(str(refused.get("reason","")) == "material_terrain_global_capacity","specific preserved global limit")
		check(before == after and not before.is_empty(),"complete installed terrain resources survive refusal unchanged")
		check(complete_inventory(owner).complete_material_counts == material_before.complete_material_counts,
			"terrain refusal changes no authoritative material")
		check(owner._material_bodies.size() == 16,"terrain refusal preserves sixteen full physical bodies")
		result = {"case_id":"M5-supp-terrain-global-capacity-001","attempted_rectangles":36864,
			"global_limit":32768,"maximum_per_chunk":4096,"refusal":refused,
			"before":before,"after":after,"complete_material_before":material_before.complete_material_counts,
			"complete_material_after":complete_inventory(owner).complete_material_counts,
			"physical_roster":value.physical}
	close(value)
	print("M5_TERRAIN_CAPACITY_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"record":result,"scope":"actual installed resource preservation at refused global admission; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
