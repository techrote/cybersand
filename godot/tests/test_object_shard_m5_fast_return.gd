extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

# Exercise the opt-in successful-response projection through actual ownership,
# physical resources and known-prefix native material commitment. The original
# partial-credit, lifecycle and adverse reducers remain separate obligations.
func full_evidence(result: Dictionary, owner: RefCounted, label: String) -> void:
	var actual: Dictionary = owner.m5_status()
	for field: Variant in actual:
		if field == "ok":
			continue
		check(result.has(field) and result[field] == actual[field],label+": exact full "+str(field))
	check(not result.has("observation_scope"),label+": full observation reconstructed")


func run() -> void:
	var value: Dictionary = fixture(16,2,156.0)
	if value.valid:
		var owner: RefCounted = value.owner
		var id: int = cut(value)
		if id != 0:
			var initial: Dictionary = complete_inventory(owner)
			var initial_step: int = owner._manual_step_count
			var prepared: Dictionary = owner.request_m5_transfer(id,true,"Prepared")
			if check(prepared.get("accepted",false) and prepared.get("phase","") == "Prepared",
				"actual prepared source before bounded response orchestration"):
				full_evidence(prepared,owner,"explicit prepared interruption")
				var source: RigidBody2D = owner._material_bodies[id].node
				var prepared_observation: Dictionary = observe_prefix(value,source)
				for phase: String in ["CommittedHeld","SourceGeometryInstalled","DestinationReserved"]:
					var result: Dictionary = owner.continue_m5_transfer("",1)
					check(not result.get("accepted",false) and result.get("reason","") == "m5_forward_completion_deferred",
						phase+": bounded operation budget yields explicit continuation")
					var custody: Dictionary = result.get("custody",{})
					check(custody.get("phase","") == phase,phase+": actual expected custody frontier")
					full_evidence(custody,owner,phase+" deferred external response")
					check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
						phase+": complete material inventory preserved")
					records.append({"stage":phase,"result":result,"actual":observe_prefix(value,source),
						"operation_budget":1,"stop_after":""})
				var partial: Dictionary = owner._m5_operation("commit_placement",source,
					{"expected_credited":0,"max_additional":4},false)
				check(partial.get("ok",false) and partial.get("phase","") == "WorldPartiallyCommitted",
					"opt-in bounded return cannot abbreviate partial commitment")
				full_evidence(partial,owner,"known four-atom prefix")
				check(partial.get("world_credited_atoms",0) == 4 and partial.get("held_inventory",[]).size() == 5
					and partial.get("native_credit",[]).size() == 4,"exact native prefix and held suffix exposed")
				var partial_observation: Dictionary = observe_prefix(value,source)
				var before_refusal: Dictionary = observe_prefix(value,source)
				var stale: Dictionary = owner._m5_operation("commit_placement",source,
					{"expected_credited":0,"max_additional":4},false)
				check(not stale.get("ok",true),"stale prefix refuses through bounded caller")
				full_evidence(stale,owner,"bounded caller native refusal")
				var after_refusal: Dictionary = observe_prefix(value,source)
				unchanged_prefix(before_refusal,after_refusal,"stale bounded caller preserves custody")
				var mass: float = PhysicsServer2D.body_get_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)
				PhysicsServer2D.body_set_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS,mass+1.0)
				var invalid_before: Dictionary = observe_prefix(value,source)
				var invalid: Dictionary = owner.continue_m5_transfer("",1)
				check(not invalid.get("ok",true) and invalid.get("reason","") == "actual_frozen_credit_source_readback",
					"actual changed physical source refuses fast continuation")
				full_evidence(invalid.get("custody",{}),owner,"failed actual resource external response")
				var invalid_after: Dictionary = observe_prefix(value,source)
				unchanged_prefix(invalid_before,invalid_after,"invalid actual resource preserves committed prefix")
				PhysicsServer2D.body_set_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS,mass)
				var completed: Dictionary = owner.continue_m5_transfer()
				check(completed.get("accepted",false) and completed.get("phase","") == "Complete",
					"restored source forward-completes through successful bounded intermediate returns")
				full_evidence(completed,owner,"completed external response")
				check(completed.get("native_credit",[]).size() == 9 and completed.get("held_inventory",[]).is_empty()
					and completed.get("last_credit_progress",{}).get("credited_before",-1) == 4,
					"final full receipt exposes exact suffix without duplicate credit")
				check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
					"exact complete material census after interrupted forward completion")
				check(value.world.get_tick_index() == int(prepared.tick) and owner._manual_step_count == initial_step,
					"bounded responses and material transfer advance neither simulation clock")
				records.append({"stage":"partial-refusal-recovery","prepared":prepared,"partial":partial,
					"stale":stale,"invalid_resource":invalid,"completed":completed,
					"inventory_before":initial,"inventory_after":complete_inventory(owner),
					"prepared_observation":prepared_observation,"partial_observation":partial_observation,
					"stale_before":before_refusal,"stale_after":after_refusal,
					"invalid_before":invalid_before,"invalid_after":invalid_after,
					"completed_observation":observe_prefix(value,source),"physical_roster":value.physical,
					"bounded_full_evidence_requested":false,"initial_physics_step":initial_step})
	close(value)
	print("M5_FAST_RETURN_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
