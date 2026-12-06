extends "res://tests/test_object_shard_m5_synthesis.gd"

const ATOM_STATE_KEYS: Array[String] = [
	"material","state_a","state_b","temperature","role","incarnation","birth_tick","next_due_tick"
]


func completed_orientation_matches(continuous: float, principal: float) -> bool:
	# Transform2D publishes a binary32 principal angle; native keeps winding.
	# is_zero_approx keeps the old absolute local-angle floor (1e-5), while
	# avoiding a tolerance that grows with accumulated complete revolutions.
	var principal_limit: float = float(PackedFloat32Array([PI])[0])
	# Reduce the large coordinate before subtraction, so winding cannot erase
	# a small but incorrect principal phase. The absolute gate stays unchanged.
	return (is_finite(continuous) and is_finite(principal) and absf(principal)<=principal_limit
		and is_zero_approx(wrapf(fmod(continuous,TAU)-principal,-PI,PI)))


func census(owner: RefCounted) -> int:
	var total: int = super.census(owner)
	for atom: Dictionary in owner.m5_status().get("microfragment",{}).get("inventory",[]):
		total += int(int(atom.get("material",0)) == 43)
	return total


func complete_inventory(owner: RefCounted) -> Dictionary:
	var snapshot: Dictionary = owner.material_snapshot()
	var status: Dictionary = owner.m5_status()
	var totals: Array = Array(snapshot.get("world_material_counts",PackedInt64Array()))
	var world_counts: Array = totals.duplicate()
	var coherent: Array[Dictionary] = []
	for shard: Dictionary in snapshot.get("shards",[]):
		if not shard.get("owns_inventory",false):
			continue
		for index: int in range(shard.materials.size()):
			var material: int = int(shard.materials[index])
			if material == 0:
				continue
			totals[material] = int(totals[material]) + 1
			coherent.append({"source_id":str(shard.id),"local_index":index,"material":material,
				"state_a":int(shard.states_a[index]),"state_b":int(shard.states_b[index]),
				"temperature":int(shard.temperature[index]),"role":int(shard.roles[index]),
				"incarnation":int(shard.incarnations[index])})
	var held: Array = status.get("held_inventory",[]).duplicate(true)
	var micro: Array = status.get("microfragment",{}).get("inventory",[]).duplicate(true)
	for atoms: Array in [held,micro]:
		for atom: Dictionary in atoms:
			totals[int(atom.material)] = int(totals[int(atom.material)]) + 1
	return {"world_material_counts":world_counts,"coherent_atoms":coherent,"held_atoms":held,
		"micro_atoms":micro,"complete_material_counts":totals,"tick":snapshot.get("tick",-1)}


func exact_source_partition(transfer: Dictionary, label: String) -> bool:
	var before: Dictionary = {}
	var retained: Dictionary = {}
	var released: Dictionary = {}
	for atom: Dictionary in transfer.get("source_before",{}).get("atoms",[]):
		before[int(atom.source_index)] = atom
	for atom: Dictionary in transfer.get("source_after",{}).get("atoms",[]):
		retained[int(atom.source_index)] = atom
	for atom: Dictionary in transfer.get("capture",{}).get("atoms",[]):
		released[int(atom.source_index)] = atom
	var exact: bool = not released.is_empty() and before.size() == retained.size() + released.size()
	for key: int in before:
		var destination: Dictionary = retained.get(key,released.get(key,{}))
		exact = exact and not (retained.has(key) and released.has(key)) and not destination.is_empty()
		for field: String in ATOM_STATE_KEYS:
			exact = exact and str(before[key].get(field,"missing")) == str(destination.get(field,"absent"))
	for key: int in retained:
		exact = exact and before.has(key)
	for key: int in released:
		exact = exact and before.has(key)
	return check(exact,label + ":exact retained/released source tuple partition")


func actual_micro(owner: RefCounted) -> Dictionary:
	var helper: RefCounted = owner._m5_micro_destination
	if helper == null or helper._slots.size() != 1:
		return {}
	var slot: Dictionary = helper._slots.values()[0]
	return helper._read_slot(slot)


func numeric_actual(actual: Dictionary) -> Dictionary:
	if actual.is_empty():
		return {}
	var evidence: Dictionary = actual.physical_evidence.duplicate(true)
	for key: String in ["resource_id","space_id","owner_generation","destination_generation","geometry_revision"]:
		evidence[key] = str(evidence.get(key,0))
	var contacts: Array[String] = []
	for resource: int in actual.get("contact_resource_ids",[]):
		contacts.append(str(resource))
	evidence["contacts"] = contacts
	return evidence


func close_micro(value: Dictionary, label: String) -> void:
	var helper: RefCounted = value.owner._m5_micro_destination
	var retained: int = value.owner.m5_status().get("microfragment",{}).get("inventory",[]).size()
	super.close(value)
	var released: bool = helper != null and helper._slots.is_empty() and helper._shapes.is_empty()
	check(released,label + ":actual whole-owner raw resource disposal")
	records.append({"case_id":label+"-disposal","retained_micro_atoms_before":retained,
		"raw_resources_empty":released,"natural_material_retirement":false,
		"scope":"explicit whole-owner disposal and fresh World replacement"})



func micro_specimen(mixed: bool, segments: int = 4) -> void:
	var label: String = "M5-supp-actual-micro-native-mixed-001" if mixed else "M5-supp-actual-micro-material-001"
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid or not check(owner.has_method("request_m5_microfragment"),label + ":actual micro owner API"):
		close(value)
		return
	# Actual off-centre native support induces rotation without a scripted pose.
	for y: int in range(208,220):
		check(value.world.object_shard_edit_cell(Vector2i(24,y),1,0,0,200).get("ok",false),
			label + ":native off-centre support authored")
	check(owner.synchronize_population(false).get("accepted",false),label + ":native support installed")
	var micro_id: int = cut(value,0)
	var native_id: int = cut(value,1)
	if micro_id == 0 or native_id == 0:
		close(value)
		return
	var initial: Dictionary = complete_inventory(owner)
	check(census(owner) == 302,label + ":two exact authored bridge cuts")
	var ordinary: Dictionary = value.world.object_shard_prepare_next()
	for shard: Dictionary in owner.material_snapshot().shards:
		if int(shard.id) in [micro_id,native_id]:
			check(shard.fragment_deferred and shard.split_pending,label + ":ordinary full-rigid capacity refusal")
	var before_tick: int = value.world.get_tick_index()
	var transfer: Dictionary = owner.request_m5_microfragment(micro_id)
	if not check(transfer.get("accepted",false),label + ":actual Registry-to-raw-RID admission"):
		records.append({"case_id":label,"failure":transfer,"status":owner.m5_status(),"initial":initial})
		close(value)
		return
	transfer = transfer.duplicate(true)
	var admitted: Dictionary = owner.m5_status().get("microfragment",{}).duplicate(true)
	var captured: Array = transfer.get("capture",{}).get("atoms",[]).duplicate(true)
	check(admitted.get("active",false) and captured.size() == 9 and admitted.get("inventory",[]) == captured,
		label + ":canonical atoms credited exactly once to Registry micro custody")
	exact_source_partition(transfer,label)
	check(owner.m5_status().get("held_inventory",[]).is_empty(),label + ":temporary transfer custody cleared")
	check(census(owner) == 302 and value.world.get_tick_index() == before_tick,
		label + ":admission preserves inventory and consumes no native tick")
	var first_actual: Dictionary = actual_micro(owner)
	if not check(not first_actual.is_empty(),label + ":independent actual compact resource readback"):
		records.append({"case_id":label,"failure":"actual_readback","transfer":transfer})
		close_micro(value,label)
		return
	check(int(first_actual.space_id) == value.view.world_2d.space.get_id(),
		label + ":identical admitted mechanical space")
	check(int(first_actual.resource_id) != 0 and is_equal_approx(float(first_actual.mass),9.0),
		label + ":actual occupied-cell unit mass")
	for full: Dictionary in value.physical:
		check(str(first_actual.resource_id) != str(full.rid),label + ":compact resource distinct from full bodies")
	# H's one-slot capacity result is retained at its immutable source. The
	# successor has a separate 2/4/fifth-slot fixture; keep this matched physical
	# trajectory at one compact and refuse a genuinely missing source instead.
	var capacity: Dictionary = owner.request_m5_microfragment(-1)
	check(not capacity.get("accepted",false),label + ":missing source refused before debit")
	check(owner.m5_status().get("microfragment",{}).get("inventory",[]) == captured and census(owner) == 302,
		label + ":refusal retains source and admitted compact custody")
	check(not value.world.object_shard_edit_cell(Vector2i(480,180),43,0,0,200).get("ok",false),
		label + ":active-micro authored edits explicitly fenced")
	var native_transfer: Dictionary = {}
	if mixed:
		native_transfer = owner.request_m5_transfer(native_id,true)
		if not check(native_transfer.get("accepted",false),label + ":second parent releases moving native debris"):
			records.append({"case_id":label,"failure":native_transfer,"micro_transfer":transfer,
				"status":owner.m5_status(),"initial":initial})
			close_micro(value,label)
			return
		native_transfer = native_transfer.duplicate(true)
		check(int(native_transfer.get("motion_admitted",0)) == 9,label + ":nine actual native motion claims")
		exact_source_partition(native_transfer,label+"-native")
		check(owner.m5_status().get("microfragment",{}).get("inventory",[]) == captured,
			label + ":native release preserves compact custody")
	var installed: Dictionary = complete_inventory(owner)
	check(installed.complete_material_counts == initial.complete_material_counts,
		label + ":all material identities conserved across destinations")
	var initial_pose: Transform2D = first_actual.transform
	var translated: bool = false
	var rotated: bool = false
	var terrain_contact: bool = false
	var full_contact: bool = false
	var sampled_contacts: int = 0
	var completed: int = 0
	var rows: Array[Dictionary] = []
	var interval_usec: Array[int] = []
	var observation_usec: Array[int] = []
	var final_actual: Dictionary = first_actual
	for interval: int in range(180):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(segments)
		var elapsed: int = Time.get_ticks_usec() - started
		if not check(advanced.get("accepted",false),label + ":completed same-frontier physical/native interval"):
			records.append({"case_id":label+"-continuation-failure","interval":interval,
				"result":advanced,"native":value.world.mechanical_interval_status(),"status":owner.m5_status()})
			break
		completed += 1
		interval_usec.append(elapsed)
		started = Time.get_ticks_usec()
		var actual: Dictionary = actual_micro(owner)
		var status: Dictionary = owner.m5_status()
		var micro: Dictionary = status.get("microfragment",{})
		if not check(not actual.is_empty(),label + ":completed compact geometry readback"):
			break
		final_actual = actual
		var pose: Transform2D = actual.transform
		translated = translated or pose.origin.distance_to(initial_pose.origin) > 2.0
		rotated = rotated or absf(wrapf(pose.get_rotation() - initial_pose.get_rotation(),-PI,PI)) > 0.03
		var terrain_ids: Dictionary = {}
		for record: Dictionary in owner._material_terrain.values():
			terrain_ids[str(record.node.get_rid().get_id())] = true
		var full_ids: Dictionary = {}
		for record: Dictionary in owner._material_bodies.values():
			full_ids[str(record.node.get_rid().get_id())] = true
		for contact: int in actual.get("contact_resource_ids",[]):
			sampled_contacts += 1
			terrain_contact = terrain_contact or terrain_ids.has(str(contact))
			full_contact = full_contact or full_ids.has(str(contact))
		check(micro.get("active",false) and not micro.get("quarantined",false)
			and micro.get("inventory",[]) == captured,label + ":exact continuing compact custody")
		check(census(owner) == 302 and owner.roster_status().body_ids.size() == 16,
			label + ":complete census and unchanged full roster")
		var native_pose: Array = Array(micro.get("observation",{}).get("pose",[]))
		check(native_pose.size() == 6
			and Vector2(float(native_pose[0]),float(native_pose[1])).is_equal_approx(pose.origin)
			and completed_orientation_matches(float(native_pose[2]),pose.get_rotation()),
			label + ":native committed pose matches independent backend readback")
		rows.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"pose":[pose.origin.x,pose.origin.y,pose.get_rotation()],
			"native_pose":native_pose.duplicate(),
			"velocity":[actual.velocity.x,actual.velocity.y,actual.angular_velocity],
			"sleeping":actual.sleeping,"contacts":actual.get("contact_resource_ids",[]).size(),
			"native_motion_active":int(status.get("motion_active",0))})
		observation_usec.append(Time.get_ticks_usec() - started)
	var final: Dictionary = owner.m5_status().duplicate(true)
	var final_inventory: Dictionary = complete_inventory(owner)
	check(completed == 180 and value.world.get_tick_index() == before_tick + completed,
		label + ":one native semantic interval per completed owner interval")
	check(translated and rotated,label + ":actual translation and contact-induced rotation")
	check(terrain_contact,label + ":actual authoritative native terrain contact")
	check(final_inventory.complete_material_counts == initial.complete_material_counts,
		label + ":final complete per-material census")
	if mixed:
		check(int(final.get("debris",{}).get("relocations",0)) > 0,
			label + ":moving native material continues alongside compact mechanics")
	check(final.get("microfragment",{}).get("active",false),label + ":live compact custody explicitly retained")
	records.append({"case_id":label,"micro_transfer":transfer,"micro_initial":admitted,
		"native_transfer":native_transfer,"native_capacity_refusal":capacity,"ordinary_refusal":ordinary,
		"initial":initial,"installed":installed,"final_inventory":final_inventory,"final_status":final,
		"initial_actual_physical":numeric_actual(first_actual),"final_actual_physical":numeric_actual(final_actual),
		"physical_full_roster":value.physical,"rows":rows,"completed_intervals":completed,"segments":segments,
		"translated":translated,"rotated":rotated,"actual_terrain_contact":terrain_contact,
		"actual_full_body_contact":full_contact,"cumulative_contact_samples":sampled_contacts,
		"interval_usec":interval_usec,"observation_usec":observation_usec,
		"mass_policy":"unit occupied square cells; no calibrated SI claim",
		"scope":"one Registry micro slot; ambient zero-state RedBrick; same mechanical space; active custody retained"})
	close_micro(value,label)


func run() -> void:
	check(completed_orientation_matches(0.25+TAU,0.25)
		and completed_orientation_matches(0.25-2.0*TAU,0.25),"completed orientation accepts only equivalent winding")
	check(not completed_orientation_matches(0.125,0.0)
		and not completed_orientation_matches(0.0,TAU)
		and not completed_orientation_matches(NAN,0.0)
		and not completed_orientation_matches(0.0,INF),"completed orientation rejects wrong phase and invalid backend angles")
	var huge_winding: float = pow(2.0,54.0)*TAU
	check(completed_orientation_matches(huge_winding,0.0)
		and completed_orientation_matches(-huge_winding,0.0)
		and not completed_orientation_matches(huge_winding,0.125)
		and not completed_orientation_matches(-huge_winding,-0.125),"large finite winding retains principal phase errors")
	micro_specimen(false)
	micro_specimen(true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all completed compact/material mechanical leases retired")
	print("M5_MICRO_MATERIAL_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual authoritative compact material and mixed dry destruction; Draft/HOLD",
		"orientation_readback_contract":"periodic-principal-v1",
		"natural_material_retirement":false,"initial_parent_motion":"stationary release; subsequent rotation arises from actual contact"}))
	quit(0 if failures.is_empty() else 1)

