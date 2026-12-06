extends "res://tests/test_object_shard_m5_matched_contacts.gd"

const COVER_INPUT_PATH := "res://tests/fixtures/object_shard_m5_original_cover_followup.json"
var cover_records: Array[Dictionary] = []
var capacity_records: Array[Dictionary] = []


func cover_controls(selected: Dictionary) -> void:
	var destination: RefCounted = preload("res://scripts/object_shard_microfragment_destination.gd").new()
	for mask: int in range(1,65536):
		var occupied := PackedInt32Array()
		for at: int in range(16):
			if mask & (1 << at):
				occupied.append(at % 4)
				occupied.append(at / 4)
		check(destination._cover(occupied)==destination._cover_native_compact(occupied),"all existing 4x4 covers remain exact")
	for entry: Dictionary in selected.cases + selected.capacity_refusals:
		var occupied := PackedInt32Array()
		for point: Array in entry.input.cells:
			occupied.append_array(PackedInt32Array(point))
		var original: PackedInt32Array = destination._cover(occupied)
		var alternate: PackedInt32Array = destination._cover_native_compact(occupied)
		var positive: bool = int(entry.input.occupied_cells)==32
		check(original.size()/4==(17 if positive else 33),"original raw helper geometry remains unchanged")
		check(alternate.size()/4==(16 if positive else 33),"bounded native cover or original refusal geometry retained")
		cover_records.append({"case_id":entry.input.case_id,"occupied":occupied,
			"original_rectangles":original,"native_compact_rectangles":alternate})


func capacity_refusal(entry: Dictionary) -> void:
	var value: Dictionary = paired_fixture(entry.input)
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":entry.input.case_id,"input":entry.input,"input_sha256":entry.input_sha256,
		"preparation":value.preparation,"valid":value.valid}
	capacity_records.append(record)
	if not value.valid:
		close(value)
		return
	var source: Dictionary = owner._find_material(value.source_id)
	record["inspection"] = owner._m5_operation("inspect",owner._material_bodies[value.source_id].node,
		{"id":value.source_id,"generation":int(source.generation)})
	record["before"] = complete_inventory(owner)
	record["before_physical"] = paired_physical(owner._material_bodies[value.source_id].node.get_rid())
	record["initial"] = paired_observation(value,owner._material_bodies[value.source_id].node.get_rid(),value.source_id)
	record["refusal"] = owner.request_m5_microfragment(value.source_id)
	record["after"] = complete_inventory(owner)
	record["after_physical"] = paired_physical(owner._material_bodies[value.source_id].node.get_rid())
	check(not record.refusal.get("accepted",false) and not record.refusal.get("ok",false),"canonical cover overflow retains native admission refusal")
	var same_matter: bool = true
	for key: String in ["coherent_atoms","complete_material_counts","held_atoms","micro_atoms","tick","world_material_counts"]:
		same_matter = same_matter and record.before[key]==record.after[key]
	var inactive_roster: bool = record.before.micro_slots.is_empty() and record.after.micro_slots.size()==4
	for slot: Dictionary in record.after.micro_slots:
		inactive_roster = inactive_roster and not slot.active and slot.inventory.is_empty() and str(slot.observation.resource_id)=="0"
	check(same_matter and inactive_roster and record.before_physical==record.after_physical and not owner._m5_pending,
		"capacity refusal preserves exact matter, resource and completed motion")
	check(owner._m5_micro_destination==null,"capacity refusal allocates no compact physical helper")
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)


func run() -> void:
	var selected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COVER_INPUT_PATH))
	if not check(selected.get("schema","")=="cybersand.m5.original-cover-followup-inputs.v1"
		and selected.original_case_count==405 and selected.original_matched_executions==0
		and selected.cases.size()==2 and selected.capacity_refusals.size()==3,"predeclared original geometry follow-up"):
		quit(1)
		return
	cover_controls(selected)
	for entry: Dictionary in selected.cases:
		paired_case(entry,false)
	for entry: Dictionary in selected.cases + selected.capacity_refusals:
		capacity_refusal(entry)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all follow-up selected-space owners retired")
	print("M5_ORIGINAL_COVER_FOLLOWUP_RESULT ",JSON.stringify({"schema":"cybersand.m5.original-cover-followup.actual-engine.v2",
		"admission_contract":"canonical_row_run_contact_geometry",
		"historical_alternate_cover":"GEOMETRY_ONLY_NO_PHYSICAL_ADMISSION",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,"covers":cover_records,
		"capacity_refusals":capacity_records,"compatibility_masks":65535,"original405_matched_execution_count":0,
		"original_case_count":405,"common_registry_sha256":selected.common_registry_sha256},"",true,true))
	quit(0 if failures.is_empty() else 1)
