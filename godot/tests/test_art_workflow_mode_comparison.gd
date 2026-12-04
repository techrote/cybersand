extends "res://tests/test_art_collaboration_session.gd"
## Actual same-objective native comparison through the shipped UI signals.
## Common World/provider/window/typed-proposal preparation is reported separately.
const Relay = preload("res://tests/support/art_relay_nine_fixture.gd")
const Workflow = preload("res://scripts/creative_workflow_policy.gd")
var comparison: Array = []
var provider_starts := 0
var external_approvals := 0
var stage_approval_signals := 0
var plan_approval_signals := 0
var native_events: Array = []
var active_trace := false
var action_trace: Array = []
var state_trace: Array = []
var last_state_key := ""
var screenshots: Array = []
var baseline_materials := PackedInt32Array()
var baseline_hash := ""
var observed_result_hash := ""

func sample_state() -> void:
	if not active_trace or session == null: return
	var item := {"phase":str(session.workflow_state),"stage_index":int(session.stage_index),
		"sequence":str(session.plan_sequence.snapshot().state)}
	var key := JSON.stringify(item)
	if key == last_state_key: return
	last_state_key = key
	item["ordinal"] = state_trace.size()
	state_trace.append(item)

func activate(button: Button, name: String, category: String) -> bool:
	if not check(button.visible and not button.disabled,"mode route exposes enabled "+name): return false
	action_trace.append({"ordinal":action_trace.size()+1,"action":name,"category":category,
		"control_type":"Button.pressed","physical_pointer_events":false})
	button.pressed.emit()
	sample_state()
	return true

func native_event(value: Dictionary) -> void:
	native_events.append({"status":str(value.get("status","")),"checked":int(value.get("checked",0)),
		"changed":int(value.get("changed",0)),"excluded":int(value.get("excluded",0)),
		"refused":int(value.get("refused",0)),"batch_sequence":int(panel.executor.batch_sequence)})

func capture_frame(mode: String) -> void:
	var directory := OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(directory)
	for frame: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var name := "art-mode-"+mode+"-verified.png"
	if check(root.get_texture().get_image().save_png(directory.path_join(name)) == OK,"actual "+mode+" graphical result captured"):
		screenshots.append(name)

func history_round_trip(predictions: Array, final_hash: String) -> Dictionary:
	var view: Control = panel.collaboration_workspace
	var undo_count := 0
	var redo_count := 0
	for index: int in range(predictions.size()-1,-1,-1):
		check(view.undo_button.visible and not view.undo_button.disabled,"ordinary Undo remains visible after "+str(index+1)+" stages")
		view.undo_button.pressed.emit()
		undo_count += 1
		if not await until(settled,"native stage Undo finishes"): return {"ok":false}
		var observed := await observe(Rect2i(0,0,192,160))
		if not check(Context.hash_materials(observed.materials) == predictions[index].before_materials_sha256,
				"Undo retains exact individual-stage history at "+str(index+1)): return {"ok":false}
	for index: int in predictions.size():
		check(view.redo_button.visible and not view.redo_button.disabled,"ordinary Redo remains visible")
		view.redo_button.pressed.emit()
		redo_count += 1
		if not await until(settled,"native stage Redo finishes"): return {"ok":false}
		var observed := await observe(Rect2i(0,0,192,160))
		if not check(Context.hash_materials(observed.materials) == predictions[index].after_materials_sha256,
				"Redo restores exact individual-stage history at "+str(index+1)): return {"ok":false}
	var restored := await observe(Rect2i(0,0,192,160))
	check(Context.hash_materials(restored.materials) == final_hash,"complete history round trip restores the mode's exact native result")
	return {"ok":true,"undo_control_activations":undo_count,"redo_control_activations":redo_count,
		"included_in_construction_count":false,"scope":"Separate native history verification after the measured construction route"}

func reset_geometry() -> bool:
	var view: Control = panel.collaboration_workspace
	for index: int in 3:
		view.undo_button.pressed.emit()
		if not await until(settled,"common native reset Undo finishes"): return false
	var observed := await observe(Rect2i(0,0,192,160))
	return check(observed.materials == baseline_materials,"next mode starts from byte-identical native materials")

func compare_mode(mode: String, server: TCPServer) -> bool:
	var view: Control = panel.collaboration_workspace
	# The mode is selected through its real OptionButton signal. Report it as
	# setup, separate from the construction route, and do not count a no-op.
	var selection_actions := 0
	var desired: int = Workflow.MODE_IDS.find(mode)
	if view.workflow_picker.selected != desired:
		view.workflow_picker.select(desired)
		view.workflow_picker.item_selected.emit(desired)
		selection_actions = 1
	check(session.workflow_mode == mode,"actual workflow picker selects "+mode)
	if not await inspect(): return false
	if not check(session.admit_proposal(Relay.proposal(false),"same-objective native mode comparison").ok,
			mode+" admits the same deterministic three-stage objective"): return false
	if not await wait_preview(): return false
	var before := source()
	var preview_hash: String = session.preview_result.predicted_materials_sha256
	var predictions: Array = session.preview_result.stages.duplicate(true)
	var first_batch: int = panel.executor.batch_sequence
	var first_receipt: int = session.receipts.size()
	var first_events := native_events.size()
	var first_provider := provider_starts
	var first_external := external_approvals
	var first_single := stage_approval_signals
	var first_plan := plan_approval_signals
	action_trace = []
	state_trace = []
	last_state_key = ""
	active_trace = true
	sample_state()
	check(source() == before and session.running_batch < 0,"ready "+mode+" proposal has zero unapproved native writes")
	if mode in ["rapid","guided"]:
		if not activate(view.plan_review_button,"Review remaining plan","review"): return false
		check(view.plan_dialog.visible and session.plan_sequence.snapshot().state == "reviewed",
			mode+" review is explicit and unapproved")
		check(source() == before and panel.executor.batch_sequence == first_batch,
			mode+" complete-plan review submits no native stage")
		if not activate(view.plan_dialog.get_ok_button(),"Approve reviewed finite plan","native_plan_approval"): return false
		check(session.plan_sequence.snapshot().active,"real confirmation button authorizes the finite "+mode+" sequence")
		if not await until(settled,mode+" finishes all separately verified native stages",120000): return false
	else:
		check(not view.plan_review_button.visible,"Structured presents individual-stage construction")
		for index: int in 3:
			if not activate(view.approve_button,"Approve stage "+str(index+1),"native_stage_approval"): return false
			if not await until(settled,"Structured stage "+str(index+1)+" verifies"): return false
			check(session.stage_index == index+1,"Structured advances only after stage "+str(index+1)+" readback")
	sample_state()
	active_trace = false
	if not check(session.stage_index == 3 and session.workflow_state == "verified",mode+" reaches actual verified completion"): return false
	var current_receipts: Array = session.receipts.slice(first_receipt)
	var unique_batches := {}
	var native_checked := 0
	var native_changed := 0
	for result: Dictionary in current_receipts:
		check(result.get("verified",false) and result.get("status","") == "completed"
			and int(result.get("excluded",-1)) == 0 and int(result.get("refused",-1)) == 0,
			mode+" retains independently completed native readback")
		check(int(result.get("proposal_generation",-1)) == int(session.proposal_generation),
			mode+" result belongs to this admission rather than a previous identical proposal")
		unique_batches[int(result.batch_sequence)] = true
		native_checked += int(result.get("checked",0))
		native_changed += int(result.get("changed",0))
	var observed_native: Array = native_events.slice(first_events)
	var event_batches := {}
	for event: Dictionary in observed_native: event_batches[int(event.batch_sequence)] = true
	check(observed_native.size() >= 3 and event_batches.size() == 3,
		mode+" observes actual native receipt callbacks for each admitted stage")
	for batch: int in unique_batches:
		check(event_batches.has(batch),mode+" verified receipt is linked to an observed native batch")
	var actual_order: Array = []
	for result: Dictionary in current_receipts: actual_order.append(str(result.stage))
	var reviewed_order: Array = []
	for prediction: Dictionary in predictions: reviewed_order.append(str(prediction.id))
	check(actual_order == reviewed_order,mode+" actual native receipt order matches the reviewed stage order")
	var admissions := int(panel.executor.batch_sequence)-first_batch
	check(admissions == 3 and current_receipts.size() == 3 and unique_batches.size() == 3,
		mode+" uses three actual native admissions and three verified readbacks")
	var observed := await observe(Rect2i(0,0,192,160))
	var actual_hash := Context.hash_materials(observed.materials)
	check(actual_hash == preview_hash,mode+" native final material plane equals its complete zero-write prediction")
	if observed_result_hash.is_empty(): observed_result_hash = actual_hash
	check(actual_hash == observed_result_hash,mode+" produces the same native geometry as every other mode")
	check(native_changed == 3840,mode+" constructs all three Relay Nine parts with actual changed accounting")
	check(provider_starts == first_provider and external_approvals == first_external
			and not server.is_connection_available(),mode+" construction authorizes no HTTP or provider request")
	var single_count := stage_approval_signals-first_single
	var plan_count := plan_approval_signals-first_plan
	check(single_count == (3 if mode == "structured" else 0) and plan_count == (0 if mode == "structured" else 1),
		mode+" measures human native approvals separately from stage admissions")
	check(action_trace.size() == (3 if mode == "structured" else 2),
		mode+" records exactly its executed construction control activations")
	await capture_frame(mode)
	var route := {"mode":mode,"objective":"Relay Nine three-stage Hard Wall structure",
		"measurement_start":"Admitted, complete zero-write proposal ready for review",
		"measurement_end":"Three actual native stages independently verified",
		"construction_control_activations":action_trace.size(),
		"mode_selection_control_activations":selection_actions,
		"human_native_approvals":single_count+plan_count,"human_stage_approvals":single_count,
		"human_finite_plan_approvals":plan_count,"external_disclosure_approvals":external_approvals-first_external,
		"native_stage_admissions":admissions,"verified_stage_readbacks":current_receipts.size(),
		"native_receipt_events":observed_native,"observed_native_receipt_events":observed_native.size(),
		"model_requests":provider_starts-first_provider,"genuine_model_calls":0,"recovery_control_activations":0,
		"observed_state_transitions":maxi(0,state_trace.size()-1),"state_trace":state_trace.duplicate(true),
		"actions":action_trace.duplicate(true),"actual_native_checked":native_checked,
		"actual_native_changed":native_changed,"actual_materials_sha256":actual_hash,
		"preview_materials_sha256":preview_hash,"source_after":observed.get("source",Context.source_of(observed)),
		"state_trace_definition":"Owning session phase, stage cursor and grant state sampled every process frame and at control actions; consecutive duplicates removed.",
		"interaction_definition":"Executed shipped widget signals, not measured human clicks or minimum-click claims; mode selection reported separately.",
		"excluded_common_setup":"Workbench/window startup, region and palette setup, fresh native capture and deterministic fixture admission; no provider setup or inference.",
		"approval_difference":"Rapid/Guided explicitly approve one immutable finite suffix; Structured approves each stage. Native checks and history remain separate."}
	route["history"] = await history_round_trip(predictions,actual_hash)
	comparison.append(route)
	return bool(route.history.get("ok",false))

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if not await until(func() -> bool: return not wb.applied.is_empty() and not wb.busy() and main.pending_microscenario_apply.is_empty(),"mode comparison native Workbench ready"): finish(); return
	panel = wb._ensure_art_batches()
	session = panel.collaboration
	wb.open_art_batches()
	panel.show_collaboration(true)
	panel.size = Vector2i(900,680)
	panel.focus_selection(Rect2i(0,0,192,160))
	var brief: Dictionary = session.brief.duplicate(true)
	brief.palette = [58]
	brief.preserve = [[0,144,192,16]]
	if not check(session.apply_brief(brief),"common native owner palette and preserved passage applied"): finish(); return
	var view: Control = panel.collaboration_workspace
	view.request_submitted.connect(func(_mode: String,_prompt: String,_brief: Dictionary,request_options: Dictionary) -> void:
		if request_options.get("external_authorized",false): external_approvals += 1)
	view.approve_requested.connect(func() -> void: stage_approval_signals += 1)
	view.plan_approval_requested.connect(func(_fingerprint: String) -> void: plan_approval_signals += 1)
	panel.provider.request_started.connect(func(_id: int,_offset: int) -> void: provider_starts += 1)
	panel.executor.native_receipt.connect(native_event)
	process_frame.connect(sample_state)
	var server := listener()
	var baseline := await observe(Rect2i(0,0,192,160))
	baseline_materials = baseline.materials.duplicate()
	baseline_hash = Context.hash_materials(baseline_materials)
	check(baseline_materials.count(0) == baseline_materials.size(),"common construction region starts empty")
	var modes := ["rapid","guided","structured"]
	for index: int in modes.size():
		if not await compare_mode(modes[index],server): break
		if index+1 < modes.size() and not await reset_geometry(): break
	active_trace = false
	check(comparison.size() == 3,"all three modes complete the same actual native objective")
	check(provider_starts == 0 and external_approvals == 0 and not server.is_connection_available(),
		"entire mode comparison has zero HTTP, external approvals and genuine model inference")
	server.stop()
	process_frame.disconnect(sample_state)
	finish()

func finish() -> void:
	active_trace = false
	var report := {"checks":checks,"failures":failures,"modes":comparison,"model_calls":0,
		"provider_requests":provider_starts,"external_disclosure_approvals":external_approvals,
		"baseline_materials_sha256":baseline_hash,"identical_native_result_sha256":observed_result_hash,
		"frames":screenshots,"display":DisplayServer.get_name(),
		"scope":"Actual native Workbench and shipped control signals; deterministic typed geometry; no human timing or minimum-click claim."}
	var directory := OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if not directory.is_empty():
		DirAccess.make_dir_recursive_absolute(directory)
		var file := FileAccess.open(directory.path_join("art-workflow-mode-comparison.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report,"\t"))
			file.close()
		else: failures.append("Could not retain mode comparison record")
	print("ART_WORKFLOW_MODE_COMPARISON_RESULT "+JSON.stringify(report))
	if main != null: main.queue_free(); await process_frame
	quit(0 if failures.is_empty() else 1)
