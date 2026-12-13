extends "res://tests/test_object_shard_m5_original_native.gd"

const COMPACT_REST_PATH := "res://tests/fixtures/object_shard_m5_original_compact_rest.json"


func admission_snapshot(value: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var payload: Dictionary = full_payload(owner,int(value.source_id))
	payload.erase("owner_operation_usec")
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"source":owner._find_material(int(value.source_id)).duplicate(true),"payload":payload,
		"physical":paired_physical(owner._material_bodies[int(value.source_id)].node.get_rid()),
		"inventory":complete_inventory(owner),"status":owner.m5_status().duplicate(true),
		"world":owner.material_snapshot(true).duplicate(true),"owner_pending":owner._m5_pending,
		"helper":owner._m5_micro_destination.diagnostics() if owner._m5_micro_destination!=null else {}}


func compact_rest_preflight(entry: Dictionary, contract: Dictionary) -> Dictionary:
	var spec: Dictionary = entry.input
	var candidate_expected: bool = bool(spec.compact_expected_admitted)
	for additional: Dictionary in contract.additional_prepare_cancel_cases:
		if additional.case_id==spec.case_id:
			candidate_expected = bool(additional.candidate_expected_admitted)
	var value: Dictionary = paired_fixture(spec)
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":spec.case_id,"input_sha256":entry.input_sha256,"input":spec,
		"preparation":value.preparation,"expected_admitted":spec.compact_expected_admitted,
		"admission_contract":contract.schema,"candidate_expected_admitted":candidate_expected}
	if not value.valid:
		record["failure"] = "actual source preparation"
		close(value)
		return record
	var source: Dictionary = owner._find_material(int(value.source_id))
	record["inspection"] = owner._m5_operation("inspect",owner._material_bodies[int(value.source_id)].node,
		{"id":int(value.source_id),"generation":int(source.generation)}).duplicate(true)
	record["initial"] = admission_snapshot(value)
	var attempt: Dictionary = owner.request_m5_microfragment(int(value.source_id),"Prepared")
	record["attempt"] = attempt.duplicate(true)
	var admitted: bool = attempt.get("accepted",false)
	check(admitted==candidate_expected,str(spec.case_id)+": prescribed versioned compact admission/refusal")
	for alternate: Dictionary in contract.unsupported_alternate_cases:
		if alternate.case_id==spec.case_id:
			check(not admitted and attempt.get("reason","")=="Capacity"
				and alternate.input_sha256==entry.input_sha256
				and alternate.original_row_run_rectangles.size()==17
				and alternate.alternate_rectangles.size()==16,
				"exact alternate union remains outside admitted canonical contact geometry")
	if admitted:
		var helper: RefCounted = owner._m5_micro_destination
		var raw: RID = helper._slots[int(attempt.transaction)].rid
		record["prepared_actual"] = paired_physical(raw)
		record["prepared_helper"] = helper.diagnostics().duplicate(true)
		record["prepared_inventory"] = complete_inventory(owner)
		var cancelled: Dictionary = owner.cancel_m5_preparation()
		check(cancelled.get("accepted",false),str(spec.case_id)+": precommit cancellation closes actual reservation")
		record["cancelled"] = cancelled.duplicate(true)
		record["prepared_resource_absent"] = helper._slots.is_empty() and helper._shapes.is_empty()
		check(record.prepared_resource_absent,str(spec.case_id)+": exact temporary compact resource closure")
	record["after"] = admission_snapshot(value)
	for field: String in ["tick","physics_step","source","payload","physical"]:
		check(record.initial[field]==record.after[field],str(spec.case_id)+": admission attempt preserves "+field)
	for field: String in ["world_material_counts","complete_material_counts","coherent_atoms","held_atoms","micro_atoms"]:
		check(record.initial.inventory[field]==record.after.inventory[field],str(spec.case_id)+": conservative precommit "+field)
	check(not owner._m5_pending and int(record.after.status.get("microfragment_count",0))==0,
		str(spec.case_id)+": no material-owning compact or pending debit after preflight")
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_empty"] = helper==null or (helper._slots.is_empty() and helper._shapes.is_empty())
	return record


func run() -> void:
	var selected: Variant = JSON.parse_string(FileAccess.get_file_as_string(COMPACT_REST_PATH))
	if not check(selected is Dictionary and selected.get("schema","")=="cybersand.m5.original-compact-rest-inputs.v2"
		and selected.get("original_case_count",0)==405 and selected.get("original_matched_executions",-1)==0,
		"unchanged original405 register and explicit compact-rest scope"):
		quit(1)
		return
	check(selected.cases.size()==65 and selected.original405_admission_matrix.size()==405,"complete original65 admission population")
	check(selected.admission_contract.schema=="cybersand.m5.original-compact-rest-admission-contract.v3"
		and selected.admission_contract.fixed_paired_case_ids.size()==15
		and selected.admission_contract.additional_prepare_cancel_cases.is_empty()
		and selected.admission_contract.unsupported_alternate_cases.size()==1
		and selected.admission_contract.candidate_preparations==15
		and selected.admission_contract.geometry_policy=="canonical_row_runs_only",
		"canonical contact cover census; all65 attempts and fixed15 pairs unchanged")
	var attempts: int = 0
	var pairs: int = 0
	var limit: int = 65
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--compact-rest-probe="):
			limit = clampi(int(argument.get_slice("=",1)),1,65)
	for entry: Dictionary in selected.cases:
		if attempts==limit:
			break
		var preflight: Dictionary = compact_rest_preflight(entry,selected.admission_contract)
		attempts += 1
		print("M5_ORIGINAL_COMPACT_REST_ADMISSION ",JSON.stringify(preflight,"",true,true))
		if entry.input.compact_expected_admitted:
			paired_case(entry,false)
			paired_case(entry,true)
			check(records.size()==2,"both fixed admitted original-rest representations retained")
			for record: Dictionary in records:
				check(record.has("final") and record.has("whole_owner_retirement") and record.get("rows",[]).size()==120,
					"complete original-rest partial trajectory and actual disposal")
			pairs += 1
			print("M5_ORIGINAL_COMPACT_REST_PAIR ",JSON.stringify({"case_id":entry.input.case_id,"records":records},"",true,true))
			records.clear()
		print("M5_ORIGINAL_COMPACT_REST_PROGRESS ",JSON.stringify({"attempts":attempts,"pairs":pairs,"checks":checks,"failures":failures.size()}))
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all original-rest admission/trajectory resources retired")
	print("M5_ORIGINAL_COMPACT_REST_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"attempts":attempts,"pairs":pairs,"requested_cases":65,"original405_matched_execution_count":0,
		"common_registry_sha256":selected.common_registry_sha256,"original405_admission_matrix":selected.original405_admission_matrix,
		"admission_contract":selected.admission_contract,
		"scope":"all65 compact admission census; fixed15 prior admitted partial pairs; original405 NOT_RUN"},"",true,true))
	quit(0 if failures.is_empty() else 1)
