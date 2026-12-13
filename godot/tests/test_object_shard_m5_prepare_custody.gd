extends "res://tests/test_object_shard_m5_fast_return.gd"


func completed_preparation(compact: bool) -> void:
	var value: Dictionary = fixture(16,2,156.0)
	if value.valid:
		var owner: RefCounted = value.owner
		var id: int = cut(value)
		if id != 0:
			var before: Dictionary = complete_inventory(owner)
			var step: int = owner._manual_step_count
			var result: Dictionary = owner.request_m5_microfragment(id) if compact else owner.request_m5_transfer(id,true)
			check(result.get("accepted",false) and result.get("phase","") == "Complete",
				"implicit preparation reaches actual complete destination")
			full_evidence(result,owner,"implicit preparation external receipt")
			exact_source_partition(result,"implicit preparation")
			var after: Dictionary = complete_inventory(owner)
			check(after.complete_material_counts == before.complete_material_counts,
				"implicit preparation preserves complete material census")
			check(after.tick == before.tick and owner._manual_step_count == step,
				"implicit preparation consumes neither simulation clock")
			records.append({"case":"compact_complete" if compact else "native_complete",
				"result":result,"actual":owner.m5_status(),"before":before,"after":after,
				"compact_physical":numeric_actual(actual_micro(owner)) if compact else {},
				"physics_step_before":step,"physics_step_after":owner._manual_step_count})
	close(value)


func refused_preparation() -> void:
	var value: Dictionary = fixture(16,2,156.0)
	if value.valid:
		var owner: RefCounted = value.owner
		var id: int = cut(value)
		if id != 0:
			var source: RigidBody2D = owner._material_bodies[id].node
			var mass: float = PhysicsServer2D.body_get_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)
			PhysicsServer2D.body_set_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS,mass+1.0)
			var before: Dictionary = complete_inventory(owner)
			var resource_before: Dictionary = source_resource(source)
			var hash_before: String = str(value.world.get_physical_state_hash())
			var step: int = owner._manual_step_count
			var refused: Dictionary = owner.request_m5_transfer(id,true)
			check(not refused.get("ok",true) and refused.get("reason","") == "actual_source_installation_readback",
				"implicit native preparation refuses changed actual source mass")
			full_evidence(refused,owner,"implicit preparation refusal")
			var actual: Dictionary = owner.m5_status()
			var after: Dictionary = complete_inventory(owner)
			var resource_after: Dictionary = source_resource(source)
			check(before == after and resource_before == resource_after and
				hash_before == str(value.world.get_physical_state_hash()) and owner._manual_step_count == step,
				"refused preparation changes no material resource or clock")
			PhysicsServer2D.body_set_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS,mass)
			var retry: Dictionary = owner.request_m5_transfer(id,true)
			check(retry.get("accepted",false) and retry.get("phase","") == "Complete",
				"actual source repair permits explicit fresh retry")
			full_evidence(retry,owner,"fresh retry complete receipt")
			records.append({"case":"native_refusal_retry","result":refused,"actual":actual,
				"before":before,"after":after,"resource_before":resource_before,"resource_after":resource_after,
				"physics_step_before":step,"physics_step_after":owner._manual_step_count,
				"original_mass":mass,"retry":retry,"retry_actual":owner.m5_status(),
				"retry_inventory":complete_inventory(owner)})
	close(value)


func run() -> void:
	completed_preparation(false)
	completed_preparation(true)
	refused_preparation()
	print("M5_PREPARE_CUSTODY_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
