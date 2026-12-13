extends "res://tests/test_object_shard_m5_micro_material.gd"


func close_micro(value: Dictionary, label: String) -> void:
	var owner: RefCounted = value.owner
	var before: Dictionary = owner.m5_status().duplicate(true)
	if before.get("pending",false):
		held_fixtures.append(value)
		return
	var helper: RefCounted = owner._m5_micro_destination
	var inventory: Array = before.microfragment.inventory.duplicate(true)
	var resource_id: String = str(before.microfragment.installation.resource_id)
	owner.shutdown()
	var receipt: Dictionary = owner._native_retirement_receipt.get("m5_micro_resource_retirement",{}).duplicate(true)
	check(receipt.get("body_freed",false) and str(receipt.get("resource_id","")) == resource_id,
		label + ":exact actual native-owner compact body retirement acknowledged")
	check(not receipt.get("natural_material_retirement",true),label + ":explicit disposal is not natural retirement")
	var after_physical_retirement: Dictionary = value.world.object_shard_m5_status()
	check(after_physical_retirement.get("microfragment",{}).get("inventory",[]) == inventory,
		label + ":Registry retains exact material through physical retirement until World disposal")
	var released: bool = helper != null and helper._slots.is_empty() and helper._shapes.is_empty()
	check(released,label + ":actual raw body and pooled shape resources disposed")
	check(value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
		label + ":explicit World disposal admitted after actual resource retirement")
	records.append({"case_id":label+"-disposal","retained_micro_atoms_before":inventory.size(),
		"raw_resources_empty":released,"natural_material_retirement":false,"resource_retirement":receipt,
		"inventory_after_physical_retirement":after_physical_retirement.get("microfragment",{}).get("inventory",[]),
		"scope":"actual whole-owner body retirement; exact material retained until explicit World disposal"})
	value.view.free()


func interrupted_installation() -> void:
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var id: int = cut(value,0)
	var initial: Dictionary = complete_inventory(owner)
	var before_tick: int = value.world.get_tick_index()
	var before_step: int = owner._manual_step_count
	var stopped: Dictionary = owner.request_m5_microfragment(id,"SourceGeometryInstalled")
	if not check(stopped.get("ok",false) and str(stopped.get("phase","")) == "SourceGeometryInstalled",
		"actual postdebit compact geometry interruption"):
		records.append({"case_id":"M5-supp-micro-installation-recovery-001","failure":stopped})
		close(value)
		return
	var held: Dictionary = owner.m5_status().duplicate(true)
	var captured: Array = held.capture.atoms.duplicate(true)
	check(held.held_inventory == captured and held.microfragment.inventory.is_empty()
		and not held.microfragment.active,"actual committed atoms remain exclusively held")
	check(not owner.run_material_interval(4).get("accepted",false)
		and value.world.get_tick_index() == before_tick and owner._manual_step_count == before_step,
		"pending compact material fences all native and mechanical time")
	check(not value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
		"replacement refuses while committed compact custody is pending")
	var helper: RefCounted = owner._m5_micro_destination
	var transaction: int = int(held.transaction)
	var reservation_generation: int = int(held.destination_generation)
	var installed: Dictionary = helper.install_physics(transaction,reservation_generation)
	if not check(installed.get("accepted",false),"actual raw resource installed before native material credit"):
		records.append({"case_id":"M5-supp-micro-installation-recovery-001","failure":installed,"held":held})
		close(value)
		return
	var rid: RID = helper._slots[transaction].rid
	var source: RigidBody2D = owner._material_bodies[id].node
	var wrong: Dictionary = owner._m5_operation("micro_install",source,{"transaction":transaction + 1})
	check(not wrong.get("ok",false),"stale physical credit identity refused")
	# A real installed-resource fault after actual source debit; no step occurs.
	PhysicsServer2D.body_set_collision_layer(rid,0)
	var refused: Dictionary = owner.continue_m5_transfer()
	var after_refusal: Dictionary = owner.m5_status().duplicate(true)
	check(not refused.get("accepted",false) and after_refusal.held_inventory == captured
		and after_refusal.microfragment.inventory.is_empty(),"bad installation retains complete held atoms")
	check(PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space
		and PhysicsServer2D.body_get_collision_layer(rid) == 0,"failed installed resource remains retained")
	check(value.world.get_tick_index() == before_tick and owner._manual_step_count == before_step,
		"installation refusal consumes no unknown time")
	# The refusal is attributable: held atoms, no native credit, same installed
	# RID, and no consumed time. Restore its admitted layer and re-read it.
	PhysicsServer2D.body_set_collision_layer(rid,1)
	var completed: Dictionary = owner.continue_m5_transfer()
	check(completed.get("accepted",false),"known postdebit installation refusal forward-completes")
	check(owner.m5_status().microfragment.inventory == captured and owner.m5_status().held_inventory.is_empty(),
		"forward completion credits exact atoms once")
	check(helper._slots[transaction].rid == rid and helper._slots.size() == 1,
		"forward completion preserves the same physical resource")
	check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
		"postdebit recovery exact complete per-material census")
	var duplicate: Dictionary = owner._m5_operation("micro_install",source)
	check(not duplicate.get("ok",false) and owner.m5_status().microfragment.inventory == captured,
		"duplicate installation acknowledgement refuses double credit")
	check(owner.run_material_interval(4).get("accepted",false),"recovered physical resources continue")
	var late: Dictionary = owner._m5_operation("micro_install",source)
	check(not late.get("ok",false),"late installation acknowledgement refused")
	records.append({"case_id":"M5-supp-micro-installation-recovery-001","held":held,
		"actual_installation":numeric_actual(installed),"stale":wrong,"physical_refusal":refused,
		"after_refusal":after_refusal,"forward_completed":completed,"duplicate":duplicate,"late":late,
		"initial":initial,"final":complete_inventory(owner),"resource_id":str(rid.get_id())})
	close_micro(value,"M5-supp-micro-installation-recovery-001")


func active_resource_mutation() -> void:
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var id: int = cut(value,0)
	var transfer: Dictionary = owner.request_m5_microfragment(id)
	if not check(transfer.get("accepted",false),"active mutation control actual compact admission"):
		records.append({"case_id":"M5-supp-micro-active-mutation-001","failure":transfer})
		close(value)
		return
	var helper: RefCounted = owner._m5_micro_destination
	var slot: Dictionary = helper._slots.values()[0]
	var rid: RID = slot.rid
	var before: Dictionary = complete_inventory(owner)
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var rebind: Dictionary = value.world.mechanical_owner_bind({"generation":owner._generation + 1})
	var stale_retire: Dictionary = value.world.mechanical_owner_retire({"generation":owner._generation + 1})
	check(not rebind.get("accepted",false) and not stale_retire.get("accepted",false),
		"active rebind and stale owner retirement refused before resource mutation")
	check(PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space,
		"refused owner requests preserve the actual active compact body")
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_MASS,10.0)
	check(is_equal_approx(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)),10.0),
		"actual admitted raw mass mutated for negative control")
	var refused: Dictionary = owner.run_material_interval(4)
	var retained: Dictionary = owner.m5_status().duplicate(true)
	check(not refused.get("accepted",false),"live physical property mutation refused")
	check(value.world.get_tick_index() == tick and owner._manual_step_count == step,
		"live resource mutation refused before any physical or native time")
	check(retained.microfragment.active and retained.microfragment.inventory.size() == 9
		and complete_inventory(owner).complete_material_counts == before.complete_material_counts,
		"derived physical mutation cannot erase or duplicate material")
	var replacement_accepted: bool = value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true})
	check(not replacement_accepted,"active compact owner prevents unacknowledged World replacement")
	var demo_replacement_accepted: bool = value.world.reset_demo_world(false)
	check(not demo_replacement_accepted,"active compact owner prevents ordinary demo replacement")
	check(owner.m5_status().get("microfragment",{}).get("inventory",[]) == retained.microfragment.inventory,
		"refused replacement retains the exact active compact inventory")
	records.append({"case_id":"M5-supp-micro-active-mutation-001","transfer":transfer,
		"actual_mutated_mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"refusal":refused,"retained":retained,"helper":helper.diagnostics(),"inventory":before,
		"replacement_accepted":replacement_accepted,
		"demo_replacement_accepted":demo_replacement_accepted,
		"rebind_refusal":rebind,"stale_retirement_refusal":stale_retire,
		"scope":"quarantined physical helper; native material retained until explicit whole-owner disposal"})
	close_micro(value,"M5-supp-micro-active-mutation-001")


func run() -> void:
	interrupted_installation()
	active_resource_mutation()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all completed micro lifecycle owner leases retired")
	print("M5_MICRO_LIFECYCLE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual compact physical refusal, postdebit forward completion, duplicates and replacement; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
