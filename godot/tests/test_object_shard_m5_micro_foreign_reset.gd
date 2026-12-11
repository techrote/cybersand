extends "res://tests/test_object_shard_m5_micro_lifecycle.gd"


func foreign_reset(demo: bool) -> void:
	var label: String = "M5-supp-micro-foreign-" + ("demo" if demo else "diagnostic") + "-reset-001"
	var value: Dictionary = fixture(1,1,0.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var id: int = cut(value,0)
	var transfer: Dictionary = owner.request_m5_microfragment(id)
	if not check(transfer.get("accepted",false),label + ":actual compact admission"):
		close(value)
		return
	var before: Dictionary = owner.m5_status().duplicate(true)
	var before_inventory: Dictionary = complete_inventory(owner)
	var rid: RID = owner._m5_micro_destination._slots.values()[0].rid
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var worker := Thread.new()
	var began: Error = worker.start(func() -> bool:
		return value.world.reset_demo_world(false) if demo else value.world.diagnostic_reset(
			{"extent":Vector2i(128,128),"workbench":true}))
	check(began == OK,label + ":controlled foreign request started")
	var accepted: bool = worker.wait_to_finish() if began == OK else false
	var after: Dictionary = value.world.object_shard_m5_status()
	var raw_still_in_space: bool = PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space
	check(not accepted,label + ":foreign request refused")
	check(after.get("microfragment",{}).get("inventory",[]) == before.microfragment.inventory,
		label + ":exact compact custody preserved")
	check(after.get("world_identity","") == before.world_identity
		and after.get("world_incarnation","") == before.world_incarnation,
		label + ":actual World identity preserved")
	check(raw_still_in_space,label + ":actual compact resource remains in admitted space")
	check(value.world.get_tick_index() == tick and owner._manual_step_count == step,
		label + ":refusal consumes no native or physical time")
	var after_inventory: Dictionary = complete_inventory(owner)
	check(after_inventory.complete_material_counts == before_inventory.complete_material_counts,
		label + ":complete all-material inventory preserved")
	check(owner.run_material_interval(4).get("accepted",false),label + ":actual shared progression continues")
	records.append({"case_id":label,"entry_point":"reset_demo_world" if demo else "diagnostic_reset",
		"reset_accepted":accepted,"before":before,"after":after,"transfer":transfer,
		"initial_inventory":before_inventory,"after_refusal_inventory":after_inventory,
		"raw_body_still_in_space":raw_still_in_space,"resource_id":str(rid.get_id()),
		"initial_tick":tick,"initial_physics_step":step,"final_tick":value.world.get_tick_index(),
		"final_physics_step":owner._manual_step_count})
	close_micro(value,label)


func run() -> void:
	foreign_reset(false)
	foreign_reset(true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all foreign-reset control owner leases retired")
	print("M5_MICRO_FOREIGN_RESET_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"two real foreign-thread replacement refusals with live compact custody and acknowledged Main disposal"}))
	quit(0 if failures.is_empty() else 1)
