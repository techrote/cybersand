extends "res://tests/test_pixelboats_checkpoint.gd"

# Reuse the original real prepared-World fixture. An unpaired nonzero adjunct
# cannot manufacture Water after preparation; only the paired private native
# checkpoint may restore compartment custody. The earlier commit-boundary
# witness remains in the c37/d974 qualification receipt and source history.
var flood_settings := {"version":1,"valve_mask":0,"bilge":false,
	"ingress_per_second":32.0,"bilge_per_second":64.0}
var records: Array[Dictionary] = []

func reservoir_inventory(state: Dictionary) -> Dictionary:
	# A new owner has a new generation and no previous per-tick impulse receipt.
	# Compare every stored cell, property, fractional credit and transfer ledger;
	# generation fencing and completed native time are asserted separately.
	var result := {"version":state.version,"cell_count":state.cell_count,"quantity":state.quantity,"owners":[]}
	for owner: Dictionary in state.owners:
		var copied := {}
		for name: String in ["instance_id","cells","quantity_per_cell","quantity","mass","inertia",
			"center_of_mass_local","water_density","compartment_quantities","revision",
			"cumulative_ingress","cumulative_discharge","transfer_ledger","tank_credit",
			"ingress_credit","bilge_credit","breach_credit"]:
			copied[name] = owner[name]
		result.owners.append(copied)
	return result

func body_sample(serial: int = 0, center: Vector2 = Vector2(192,300),
		velocity: Vector2 = Vector2.ZERO, angle: float = 0.0) -> Dictionary:
	var sample := super.body_sample(serial,center,velocity,angle)
	sample.bodies[0].merge({"dynamic_mass":true,"hydromechanical_com_offset":Vector2.ZERO,
		"hydromechanics":{"density":0.02,"drag":1.0,"slam":1.0},
		"hydromechanical_probe":Vector2(-17,3),"pixelboat_flood":flood_settings.duplicate(true)},true)
	return sample

func finish_admission() -> void:
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"ok":failures.is_empty(),
		"checks":checks,"failures":failures,"records":records,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"scope":"actual private preparation, unpaired compartment refusal, token preservation, paired wet checkpoint and conservative bilge recovery"}
	var output := OS.get_environment("CYBERSAND_COUPLED_VEHICLES_OUTPUT")
	if not output.is_empty():
		if DirAccess.make_dir_recursive_absolute(output) != OK:
			push_error("Vehicle native admission could not create its observation directory")
			quit(1); return
		var file := FileAccess.open(output.path_join("cumulative-vehicle-native-admission.json"),FileAccess.WRITE)
		if file == null:
			push_error("Vehicle native admission could not open its observation file")
			quit(1); return
		file.store_string(JSON.stringify(result,"\t")); file.close()
	print("CUMULATIVE_VEHICLE_NATIVE_ADMISSION ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld"),"source-matched native runtime available"):
		finish_admission(); return
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	var source: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(source.has_method(&"get_pixelboat_flooding_state"),"native compartment API is available"):
		finish_admission(); return
	var token := prepare(source,options())
	if not check(token > 0 and bridge.commit_liquid_world(source,token),"original native pool and compartment owner prepared: "+str(bridge.get_last_error())):
		finish_admission(); return
	var external_before: int = int(source.get_wave_flow_status().water_quantity)
	flood_settings.valve_mask = 3
	for serial: int in range(1,25):
		if not check(publish(source,body_sample(serial),false) and source.simulation_tick(),"actual Water ingress tick "+str(serial)):
			finish_admission(); return
	var wet: Dictionary = source.get_pixelboat_flooding_state()
	if not check(int(wet.quantity) > 0 and int(source.get_wave_flow_status().water_quantity)+int(wet.quantity) == external_before,
		"late adjunct comes from conservative native ingress, with measured external plus internal Water"):
		finish_admission(); return
	flood_settings.valve_mask = 0
	token = prepare(target,options())
	if not check(token > 0 and bridge.commit_liquid_world(target,token),"fresh target has matched dry physical owners"):
		finish_admission(); return
	var retained := options()
	retained.workbench_retain_cells = true
	token = prepare(target,retained)
	check(token > 0 and bridge.commit_liquid_world(target,token),"dry retained Apply positive control commits")
	token = prepare(target,retained)
	if not check(token > 0,"real private retained candidate prepared before the late adjunct"):
		finish_admission(); return
	var before := {"hash":target.get_physical_state_hash(),"generation":target.get_liquid_policy_session_generation(),
		"tick":target.get_tick_index(),"external":int(target.get_wave_flow_status().water_quantity),
		"mask":local_mask(target),"identity":target.get_instance_id(),"flooding":target.get_pixelboat_flooding_state()}
	# Deliberate direct-API boundary counterexample, not a valid voyage restore:
	# native cells cannot be held fixed while importing someone else's reservoir.
	# This is refused before either owner changes, not accepted then repaired.
	var restored: Dictionary = target.restore_pixelboat_flooding_state(wet)
	check(not restored.get("accepted",true),"unpaired nonzero compartment adjunct is refused before mutation")
	var refusal: String = restored.get("refusal","")
	check(refusal.contains("paired native checkpoint"),"refusal identifies the required paired native checkpoint")
	check(target.get_instance_id() == before.identity and target.get_physical_state_hash() == before.hash \
		and target.get_liquid_policy_session_generation() == before.generation and target.get_tick_index() == before.tick \
		and int(target.get_wave_flow_status().water_quantity) == before.external and local_mask(target) == before.mask \
		and target.get_pixelboat_flooding_state() == before.flooding,"refused adjunct preserves native cells, clock, generation, masks and exact dry reservoir ledger")
	var prepared: Dictionary = bridge.prepared_liquid_run_capture(target,token)
	check(prepared.get("token",0) == token and prepared.get("lifecycle","") == "prepared","adjunct refusal leaves the same private candidate token intact")
	records.append({"phase":"unpaired-adjunct-refusal","token":token,"refused_quantity":wet.quantity,
		"native_hash":before.hash,"native_generation":before.generation,"native_tick":before.tick,"reason":refusal})
	check(bridge.commit_liquid_world(target,token),"unchanged dry candidate still commits after refused foreign inventory")
	check(int(target.get_pixelboat_flooding_state().quantity) == 0 and int(target.get_wave_flow_status().water_quantity) == before.external,
		"positive dry commit preserves the exact existing Water quantity")
	var captured: Dictionary = source.capture_pixelboats_checkpoint()
	if not check(captured.get("ok",false),"real wet native World and compartment ledger capture together"):
		finish_admission(); return
	var paired := options()
	paired.workbench_checkpoint = captured.capsule
	token = prepare(target,paired)
	if not check(token > 0 and bridge.commit_liquid_world(target,token),"paired private wet checkpoint restores through the authorized transaction: "+str(bridge.get_last_error())):
		finish_admission(); return
	var paired_flooding: Dictionary = target.get_pixelboat_flooding_state()
	check(target.get_physical_state_hash() == source.get_physical_state_hash() \
		and reservoir_inventory(paired_flooding) == reservoir_inventory(wet) and target.get_tick_index() == source.get_tick_index(),
		"paired restore preserves exact native Water, compartment ledger and completed clock")
	check(target.get_liquid_policy_session_generation() > before.generation \
		and paired_flooding.generation == target.get_liquid_policy_session_generation(),"paired restore acquires a fresh native generation")
	for owner: Dictionary in paired_flooding.owners:
		check(owner.generation == paired_flooding.generation,"restored compartment belongs to the fresh native generation")
	check(int(target.get_wave_flow_status().water_quantity)+int(target.get_pixelboat_flooding_state().quantity) == external_before,
		"paired wet restore keeps conserved external plus internal Water")
	var paired_hash: String = target.get_physical_state_hash()
	check(prepare(target,retained) == 0,"retained Apply refuses real paired compartment custody until bilged")
	check(target.get_physical_state_hash() == paired_hash and target.get_pixelboat_flooding_state() == paired_flooding,
		"refused wet preparation preserves both actual material owners")
	records.append({"phase":"paired-wet-restore","quantity":wet.quantity,
		"external":target.get_wave_flow_status().water_quantity,"native_hash":paired_hash,"native_tick":target.get_tick_index()})
	flood_settings.bilge = true
	var recovery_steps := 0
	var recovered_center := Vector2(192,260)
	for serial: int in range(1,241):
		if int(target.get_pixelboat_flooding_state().quantity) == 0: break
		if not check(publish(target,body_sample(serial,recovered_center),false) and target.simulation_tick(),"actual conservative bilge recovery tick "+str(serial)):
			finish_admission(); return
		recovery_steps += 1
	var recovered: Dictionary = target.get_pixelboat_flooding_state()
	check(int(recovered.quantity) == 0 and int(target.get_wave_flow_status().water_quantity) == external_before,
		"existing bilge returns all paired owned Water to actual native cells")
	flood_settings.bilge = false
	retained = options()
	retained.workbench_retain_cells = true
	retained.workbench_sample = body_sample(0,recovered_center)
	retained.initial_bodies = PackedFloat32Array([1,recovered_center.x,recovered_center.y,0,28,8,0,0,0,1,0])
	var recovered_quantity: int = int(target.get_wave_flow_status().water_quantity)
	token = prepare(target,retained)
	check(token > 0 and bridge.commit_liquid_world(target,token),"ordinary retained replacement succeeds after actual conservative recovery")
	check(int(target.get_pixelboat_flooding_state().quantity) == 0 and int(target.get_wave_flow_status().water_quantity) == recovered_quantity,
		"successful dry replacement preserves recovered native Water")
	records.append({"phase":"conservative-recovery","native_steps":recovery_steps,
		"remaining_internal":recovered.quantity,"recovered_external":recovered_quantity})
	source = null
	target = null
	finish_admission()
