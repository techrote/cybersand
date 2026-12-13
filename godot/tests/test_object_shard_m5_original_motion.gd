extends "res://tests/test_object_shard_m5_matched_contacts.gd"

const ORIGINAL_MOTION_PATH := "res://tests/fixtures/object_shard_m5_original_motion.json"


func run() -> void:
	var selected: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL_MOTION_PATH))
	if not check(selected is Dictionary and selected.get("schema","")=="cybersand.m5.original-motion-partial-inputs.v1"
		and selected.get("original_case_count",0)==405 and selected.get("original_matched_executions",-1)==0,
		"frozen original 405 register and explicit partial moving inputs"):
		quit(1)
		return
	check(selected.cases.size()==60 and selected.original405_admission_matrix.size()==405,
		"all declared sixty moving original identities and full admission matrix retained")
	var completed_pairs: int = 0
	for entry: Dictionary in selected.cases:
		var start: int = records.size()
		paired_case(entry,false)
		paired_case(entry,true)
		check(records.size()==start+2,"both actual representation executions recorded")
		for index: int in range(start,records.size()):
			check(records[index].has("final") and records[index].has("whole_owner_retirement")
				and records[index].get("rows",[]).size()==120,"complete original-motion partial trajectory and disposal")
		completed_pairs += 1
		# Publish each complete pair before releasing its diagnostic observations.
		# Retaining 120 full trajectories until one enormous JSON stringify can
		# exhaust the evaluator process even though physical owners are retired.
		print("M5_ORIGINAL_MOTION_PAIR_RESULT ",JSON.stringify({"case_id":entry.input.case_id,
			"records":records,"checks":checks,"failures":failures.size()},"",true,true))
		records.clear()
		print("M5_ORIGINAL_MOTION_PROGRESS ",JSON.stringify({"case_id":entry.input.case_id,
			"completed_pairs":completed_pairs,"checks":checks,"failures":failures.size()}))
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all moving partial owners retired")
	print("M5_ORIGINAL_MOTION_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"streamed_pairs":completed_pairs,"common_registry_sha256":selected.common_registry_sha256,
		"original405_admission_matrix":selected.original405_admission_matrix,
		"original405_matched_execution_count":0,"scope":"60 original moving identities; explicit partial preparations; physical equivalence INCONCLUSIVE"},"",true,true))
	quit(0 if failures.is_empty() else 1)
