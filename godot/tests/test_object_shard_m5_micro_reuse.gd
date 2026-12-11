extends "res://tests/test_object_shard_m5_micro_roster.gd"

## Actual natural settling, bounded native projection, prefix credit, installed
## terrain, raw-resource retirement and a later generation in the same slot.


func reuse_specimen() -> void:
	var label := "M5-R4-resting-compact-native-retirement-reuse-001"
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var parents: Array[int] = []
	for index: int in range(5):
		parents.append(cut(value,index))
	if parents.has(0):
		close(value)
		return
	var evidence: Dictionary = {"case_id":label,"initial":complete_inventory(owner),"transfers":[]}
	for index: int in range(4):
		var admitted: Dictionary = owner.request_m5_microfragment(parents[index])
		if not check(admitted.get("accepted",false),label + ":four actual material-owning fragments"):
			evidence["failure"] = admitted
			records.append(evidence)
			close(value)
			return
		evidence.transfers.append(admitted.duplicate(true))
	evidence["initial_actual"] = actual_roster(owner)
	evidence["settling_rows"] = []
	evidence["retirement_refusals"] = []
	evidence["settling_interval_usec"] = []
	var prepared: Dictionary = {}
	var completed: int = 0
	for interval: int in range(600):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(4)
		evidence.settling_interval_usec.append(Time.get_ticks_usec() - started)
		if not check(advanced.get("accepted",false),label + ":actual fall and same-space continuation"):
			evidence["failure"] = advanced
			records.append(evidence)
			close(value)
			return
		completed += 1
		var compact: Dictionary = owner.m5_status().microfragments[0]
		if interval % 12 == 0 or compact.observation.sleeping:
			evidence.settling_rows.append({"native_tick":value.world.get_tick_index(),
				"physics_step":owner._manual_step_count,"observation":compact.observation.duplicate(true),
				"actual_physical":actual_roster(owner),"material_counts":complete_inventory(owner).complete_material_counts})
		if interval >= 120 and interval % 12 == 0:
			prepared = owner.request_m5_micro_retirement(0,"Prepared")
			if prepared.get("accepted",false):
				break
			evidence.retirement_refusals.append({"interval":interval,"result":prepared.duplicate(true),
				"observation":compact.observation.duplicate(true)})
	evidence["settling_intervals"] = completed
	if not check(prepared.get("accepted",false),label + ":supported natural rest qualifies for bounded projection"):
		evidence["failure"] = prepared
		evidence["status"] = owner.m5_status()
		records.append(evidence)
		close(value)
		return
	evidence["prepared"] = prepared.duplicate(true)
	evidence["before_retirement"] = complete_inventory(owner)
	var retirement: Dictionary = prepared.retirement
	var tx: int = int(retirement.transaction)
	var original_tx: int = int(retirement.original_transaction)
	var generation: int = int(retirement.destination_generation)
	var old_resource: String = str(retirement.source_observation.resource_id)
	var before_tick: int = value.world.get_tick_index()
	evidence["refused_interval"] = owner.run_material_interval(4)
	evidence["wrong_transaction"] = owner._m5_operation("micro_retire_freeze",null,{"retirement_transaction":tx+1})
	evidence["early_helper"] = owner._m5_micro_destination.release_acknowledged(original_tx,generation)
	check(not evidence.refused_interval.get("accepted",false) and not evidence.wrong_transaction.get("accepted",false)
		and not evidence.early_helper.get("accepted",false),label + ":pending time stale identity and early retirement refuse")
	check(not value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
		label + ":prepared custody fences World replacement")
	check(value.world.get_tick_index() == before_tick
		and complete_inventory(owner).complete_material_counts == evidence.initial.complete_material_counts,
		label + ":refusal preserves time and complete material")
	var frozen: Dictionary = owner.continue_m5_micro_retirement("Frozen")
	evidence["frozen"] = frozen.duplicate(true)
	if not check(frozen.get("accepted",false),label + ":actual raw body frozen and detached"):
		evidence["failure"] = frozen
		records.append(evidence)
		close(value)
		return
	evidence["frozen_interval_refusal"] = owner.run_material_interval(4)
	check(not evidence.frozen_interval_refusal.get("accepted",false)
		and str(owner._m5_micro_destination.diagnostics().fault).is_empty(),
		label + ":frozen pending interval refusal does not quarantine valid detached resource")
	var prefix: Dictionary = owner._m5_operation("micro_retire_credit",null,
		{"retirement_transaction":tx,"expected_credited":0,"max_additional":4})
	evidence["prefix"] = prefix.duplicate(true)
	if not check(prefix.get("accepted",false),label + ":known native credit prefix"):
		evidence["failure"] = prefix
		records.append(evidence)
		close(value)
		return
	evidence["prefix_inventory"] = complete_inventory(owner)
	evidence["prefix_interval_refusal"] = owner.run_material_interval(4)
	check(not evidence.prefix_interval_refusal.get("accepted",false)
		and str(owner._m5_micro_destination.diagnostics().fault).is_empty(),
		label + ":partial-credit pending interval refusal preserves forward completion")
	check(int(prefix.retirement.world_credited_atoms) == 4 and prefix.microfragments[0].inventory.size() == 5
		and prefix.microfragments[0].active,label + ":four native plus five compact atoms with slot held")
	check(evidence.prefix_inventory.complete_material_counts == evidence.initial.complete_material_counts,
		label + ":known prefix exact global custody")
	evidence["stale_cursor"] = owner._m5_operation("micro_retire_credit",null,
		{"retirement_transaction":tx,"expected_credited":0,"max_additional":4})
	evidence["capacity_while_pending"] = owner.request_m5_microfragment(parents[4])
	check(not evidence.stale_cursor.get("accepted",false) and not evidence.capacity_while_pending.get("accepted",false),
		label + ":stale prefix and unretired slot reuse refuse")
	check(owner.m5_status().microfragments[0].inventory.size() == 5
		and complete_inventory(owner).complete_material_counts == evidence.initial.complete_material_counts,
		label + ":refused prefix retains the exact suffix")
	var credited: Dictionary = owner.continue_m5_micro_retirement("WorldCommitted")
	evidence["credited"] = credited.duplicate(true)
	if not check(credited.get("accepted",false),label + ":remaining native material suffix credited"):
		evidence["failure"] = credited
		records.append(evidence)
		close(value)
		return
	evidence["credited_inventory"] = complete_inventory(owner)
	check(credited.microfragments[0].active and credited.microfragments[0].inventory.is_empty()
		and int(credited.microfragment_count) == 4 and owner._m5_micro_destination._slots.size() == 4,
		label + ":complete native credit retains unretired slot and raw resource")
	evidence["premature_resource"] = owner._m5_operation("micro_retire_resource",null,{"retirement_transaction":tx})
	check(not evidence.premature_resource.get("accepted",false),label + ":actual terrain ack must precede resource free")
	_finish_reuse(value,parents,evidence,tx,original_tx,generation,old_resource,before_tick)


func _finish_reuse(value: Dictionary, parents: Array[int], evidence: Dictionary, tx: int,
		original_tx: int, generation: int, old_resource: String, before_tick: int) -> void:
	var owner: RefCounted = value.owner
	var label: String = evidence.case_id
	var terrain: Dictionary = owner.continue_m5_micro_retirement("TerrainInstalled")
	evidence["terrain"] = terrain.duplicate(true)
	if not check(terrain.get("accepted",false),label + ":actual native terrain installed and acknowledged"):
		evidence["failure"] = terrain
		records.append(evidence)
		close(value)
		return
	evidence["unretired_helper"] = owner._m5_micro_destination.release_acknowledged(original_tx,generation)
	check(not evidence.unretired_helper.get("accepted",false),label + ":terrain ack does not free physical capacity")
	var retired: Dictionary = owner.continue_m5_micro_retirement()
	evidence["retired"] = retired.duplicate(true)
	if not check(retired.get("accepted",false),label + ":actual raw resource retired and exact slot released"):
		evidence["failure"] = retired
		records.append(evidence)
		close(value)
		return
	evidence["after_retirement"] = complete_inventory(owner)
	check(int(retired.microfragment_count) == 3 and not retired.microfragments[0].active
		and owner._m5_micro_destination._slots.size() == 3
		and int(owner._m5_micro_destination.diagnostics().pooled_shape_references) == 3,
		label + ":acknowledged authoritative and derived capacities reusable")
	check(evidence.after_retirement.complete_material_counts == evidence.initial.complete_material_counts
		and value.world.get_tick_index() == before_tick,label + ":deposition preserves material and semantic frontier")
	evidence["late_ack"] = owner._m5_operation("micro_retire_resource",null,{"retirement_transaction":tx})
	check(not evidence.late_ack.get("accepted",false),label + ":duplicate physical retirement refuses")
	var reused: Dictionary = owner.request_m5_microfragment(parents[4])
	evidence["reused"] = reused.duplicate(true)
	if not check(reused.get("accepted",false),label + ":later component reuses released compact slot"):
		evidence["failure"] = reused
		records.append(evidence)
		close(value)
		return
	check(int(reused.micro_slot) == 0 and int(reused.destination_generation) != generation
		and str(reused.microfragments[0].observation.resource_id) != old_resource
		and int(reused.microfragment_count) == 4,label + ":new slot generation and actual resource identity")
	exact_source_partition(reused,label + ":reused component")
	evidence["reused_inventory"] = complete_inventory(owner)
	check(evidence.reused_inventory.complete_material_counts == evidence.initial.complete_material_counts,
		label + ":reuse preserves deposited native rubble and earlier compact matter")
	evidence["continued"] = []
	for interval: int in range(12):
		var advanced: Dictionary = owner.run_material_interval(4)
		if not check(advanced.get("accepted",false),label + ":new generation advances with existing representations"):
			evidence["failure"] = advanced
			break
		evidence.continued.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"status":owner.m5_status().duplicate(true),"actual_physical":actual_roster(owner)})
	evidence["final"] = complete_inventory(owner)
	check(evidence.continued.size() == 12 and evidence.final.complete_material_counts == evidence.initial.complete_material_counts,
		label + ":complete continuing reused lifecycle inventory")
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	evidence["normal_final_disposal"] = helper._slots.is_empty() and helper._shapes.is_empty()
	check(evidence.normal_final_disposal,label + ":normal final actual multi-resource disposal")
	evidence["mass_policy"] = "unit occupied square cells; bounded <=0.05-cell resting projection residual"
	evidence["scope"] = "one supported native retirement and acknowledged live reuse among four authoritative compact slots"
	records.append(evidence)


func run() -> void:
	reuse_specimen()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all compact retirement/reuse mechanical leases retired")
	print("M5_RENAISSANCE_REUSE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual compact-native credit retirement and slot reuse; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
