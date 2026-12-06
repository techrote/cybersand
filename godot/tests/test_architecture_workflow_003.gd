extends "res://tests/test_architecture_gameplay.gd"
## Actual shipped controls and native material readback. Scripted control actions
## are measured explicitly; this is not a human usability or physical-support study.
const Compiler=preload("res://scripts/batch_lab/architecture_stage_plan.gd")
var panel: Window
var captures: Array=[]
var comparisons: Array=[]
var actions: Array=[]
var transitions: Array=[]
var approvals:=0
var recovery_actions:=0
var mode_name:="guided"
var last_transition:=""
var baseline_only:=false
var provider_requests:=0
var conversation_before: Array=[]

func run() -> void:
	evidence=OS.get_environment("ARCHITECTURE_WORKFLOW_003_DIR")
	if evidence.is_empty(): evidence=ProjectSettings.globalize_path("user://architecture/workflow-003")
	DirAccess.make_dir_recursive_absolute(evidence)
	baseline_only=OS.get_environment("ARCHITECTURE_WORKFLOW_BASELINE_ONLY")=="1"
	if not await start_host(): await finish(); return
	if not await reset_blank(): await finish(); return
	wb.open_architecture_lab(); panel=wb.architecture_lab
	await process_frame
	if not check(panel.visible,"ordinary Architecture window is open"): await finish(); return
	if not baseline_only: check(panel.session.plan.is_empty() and panel.session.records.is_empty() and wb.art_batches==null,"opening admits no proposal, provider request or native completion")
	await panel.add_curated_templates()
	panel.search.clear(); panel.part_filter.select(0); panel._refresh_modules()
	for frame: int in 45: await process_frame
	check(panel.module_ids.size()>=40,"forty curated templates are discoverable without native construction")
	check(wb.art_batches==null,"opening Architecture and adding templates makes no model request")
	if baseline_only:
		select_module("stepped-foundation")
		await screenshot("before-modules-expanded","Accepted-main module discovery and placement controls.")
		panel.size=Vector2i(900,620)
		await screenshot("before-modules-compact","Accepted-main routine compact window.")
		panel.size=Vector2i(1160,780)
		for index: int in 4: panel.area_fields[index].value=[128,128,256,256][index]
		panel.origin_fields[0].value=200; panel.origin_fields[1].value=250
		panel.propose_placement()
		await screenshot("before-proposed-construction","Accepted-main proposal before inspection; no writes.")
		await finish(); return
	check(panel.has_method("set_workflow_mode"),"shared presentation profiles are mounted in ordinary Architecture")
	panel.session.changed.connect(record_transition)
	var requested:=OS.get_environment("ARCHITECTURE_WORKFLOW_MODES")
	var modes:=requested.split(",",false) if not requested.is_empty() else PackedStringArray(["guided"])
	for requested_mode: String in modes:
		if not check(requested_mode in ["rapid","guided","structured","advanced"],"known comparison mode "+requested_mode): continue
		mode_name=requested_mode
		if not await reset_blank(): break
		actions.clear(); transitions.clear(); approvals=0; recovery_actions=0; last_transition=""
		var art: Window=wb._ensure_art_batches()
		if not art.provider.request_started.is_connected(_provider_started): art.provider.request_started.connect(_provider_started)
		conversation_before=art.conversation.duplicate(true)
		panel.set_workflow_mode(mode_name); action("Select workflow mode")
		check(panel.workflow_mode==mode_name,"requested mode is presented")
		check(panel.advanced_tools.button_pressed==(mode_name=="advanced"),"routine mode folds specialist tools")
		check(panel._show_stage_details.button_pressed==(mode_name in ["structured","advanced"]),"stage-detail default follows mode")
		if not await assemble(): break
		check(transitions.size()<=128 and not transitions.is_empty(),"complete bounded observed state trace retained")
		comparisons.append({"mode":mode_name,"scripted_control_actions":actions.duplicate(),"interaction_count":actions.size(),
			"state_transitions":transitions.duplicate(),"state_transition_count":transitions.size(),"construction_approvals":approvals,
			"external_disclosure_approvals":0,"model_requests":provider_requests,"recovery_actions":recovery_actions,
			"native_result_sha256":Module.digest((await wb.capture_batch_source(Rect2i(128,128,256,256))).config.source_cells),
			"approval_policy":"each_stage","scope":"Same foundation, snapped pier and adjacent gallery. Native gates are identical; navigation and detail disclosure differ."})
	check(comparisons.size()==modes.size(),"each requested workflow completed the representative objective")
	if comparisons.size()>1:
		for comparison: Dictionary in comparisons:
			check(comparison.native_result_sha256==comparisons[0].native_result_sha256,"mode preserves identical final native material plane: "+str(comparison.mode))
	output={"format":"cybersand-architecture-workflow-003-v1","source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),"native_active_core_capacity":int(ProjectSettings.get_setting("cybersand/native_active_core_capacity",1024)),
		"development_memory_configuration":development_core_capacity>0,"comparisons":comparisons,"captures":captures,
		"interaction_count_definition":"One recorded user-facing control activation or one field edit. Automatic navigation and native async transitions are not counted as clicks. Programmatic replay is not a human timing study.",
		"scope":"Actual native material, UI lifecycle, refusal and history qualification. No inference, physical stability, visual preference or owner acceptance claimed."}
	await finish()

func _provider_started(_id: int, _offset: int) -> void:
	provider_requests+=1

func action(label: String) -> void:
	actions.append({"index":actions.size()+1,"control":label})

func record_transition() -> void:
	var value:="%s/%s/%s" % [panel.session.plan.get("id",""),panel.session.stage().get("id",""),panel.session.stage_state()]
	if value!=last_transition:
		transitions.append({"stage":panel.session.stage().get("id",""),"state":panel.session.stage_state()})
		last_transition=value

func reset_blank() -> bool:
	var blank:=Setup.fresh(PackedInt32Array(wb.applied.liquid_policy),Vector2i(512,512))
	if not check(wb.apply(blank),"fresh blank native World admitted"): return false
	return await until(installed,"fresh blank native World installed")

func select_module(identity: String) -> void:
	panel.search.text=identity
	panel.part_filter.select(0)
	panel._refresh_modules()
	action("Search and select part: "+identity)
	check(panel.module_ids.size()==1 and panel.module_ids[0]==identity,"exact source module selected: "+identity)

func assemble() -> bool:
	var region:=Rect2i(128,128,256,256)
	for index: int in 4:
		panel.area_fields[index].value=[128,128,256,256][index]
		action("Set allowed region "+["X","Y","W","H"][index])
	panel.columns.value=1; panel.rows.value=1
	select_module("stepped-foundation")
	panel.origin_fields[0].value=200; action("Set destination X")
	panel.origin_fields[1].value=250; action("Set destination Y")
	panel.tabs.current_tab=0
	if mode_name=="guided":
		await screenshot("after-modules-expanded","Routine library, allowed region, destination and prominent placement action.")
		panel.size=Vector2i(900,620)
		await screenshot("after-modules-compact","Compact ordinary window with persistent next action and optional sections folded.")
		panel.size=Vector2i(1160,780)
	var blank: Dictionary=await wb.capture_batch_source(region)
	check(blank.ok,"initial native comparison capture available")
	# Canvas picking is a bounded coordinate operation, never authority expansion.
	await panel.inspect_placement_region(); action("Inspect placement region")
	panel._pick_placement_cell(Vector2i(72,122)); action("Pick destination on inspected canvas")
	check(int(panel.origin_fields[0].value)==200 and int(panel.origin_fields[1].value)==250,"canvas local coordinates map to absolute World destination")
	check((await wb.capture_batch_source(region)).config.source_cells==blank.config.source_cells,"canvas inspection and destination selection write no cells")
	panel.propose_placement(); action("Propose foundation placement")
	check(panel.tabs.current_tab==1 and panel._next_action=="preview" and panel.approve_button.disabled,"proposal automatically presents inspection and explains why approval is unavailable")
	if mode_name=="guided": await screenshot("after-proposed-construction","Admitted foundation proposal with an unmistakable next preview action.")
	if not await preview_and_construct("foundation"): return false
	var foundation: Dictionary=await wb.capture_batch_source(region)
	check(panel.session.records.back().changed_cells==624,"foundation actual native receipt confirms 624 changed cells")
	panel.continue_assembly(); action("Choose next part")
	select_module("tapered-pier")
	panel.origin_fields[0].value=212; action("Set preferred snap X")
	panel.origin_fields[1].value=186; action("Set preferred snap Y")
	panel._snap_toggle.button_pressed=true; action("Expand Connect to an installed part")
	select_source("foot")
	await panel.inspect_snap_targets(); action("Inspect native target connectors")
	var target_index:=-1
	for index: int in panel._snap_inventory.get("targets",[]).size():
		if panel._snap_inventory.targets[index].id=="bearing": target_index=index
	if not check(target_index>=0,"completed foundation exposes freshly rechecked bearing target"): return false
	panel.target_connector.select(target_index); panel._describe_snap_target(); action("Choose installed foundation bearing")
	check(panel.snap_status.text.contains("Matching declared tags"),"compatible declared tag match is visible without treating it as native admission")
	panel.find_snap_poses(); action("Find bounded snap poses")
	var chosen:=-1
	for index: int in panel._snap_candidates.size():
		var candidate: Dictionary=panel._snap_candidates[index]
		if candidate.placement.origin==[212,186] and candidate.placement.transform=="identity": chosen=index
	if not check(chosen>=0,"bounded native-contact search finds the exact twenty-four-cell pier pose"): return false
	panel.snap_list.select(chosen); panel._describe_snap_candidate(chosen); action("Inspect the identity snap pose")
	check(panel.snap_detail.text.contains("24 contact cells") and panel.snap_detail.text.contains("24 × 64"),"selected candidate states contact length and whole footprint")
	check((await wb.capture_batch_source(region)).config.source_cells==foundation.config.source_cells,"connector inspection and search remain zero-write")
	var retained_poses: int=panel._snap_candidates.size()
	panel._refresh_modules()
	check(panel._snap_candidates.size()==retained_poses and not panel._snap_request.is_empty(),"benign module-browser refresh preserves reviewed snap pose and source identity")
	if mode_name=="guided": await screenshot("after-snap-discovery","Selected declared source, inspected native bearing and bounded pose; no new native writes.")
	panel.propose_snap(); action("Propose selected snapped placement")
	if not check(panel.session.stage().get("module_bindings",[]).size()==1,"pier proposal retains explicit content-pinned connector binding / "+str(panel.status.text)): return false
	if not await preview_and_construct("snapped pier"): return false
	var pier: Dictionary=await wb.capture_batch_source(region)
	check(panel.session.records.back().changed_cells==928,"pier actual native receipt confirms 928 changed cells")
	# The corpus deliberately has no bearing-24 gallery socket. Do not invent one.
	panel.continue_assembly(); action("Choose next part")
	select_module("asymmetric-cable-gallery")
	select_source("west-deck")
	await panel.inspect_snap_targets(); action("Inspect native targets for gallery")
	var pier_head:=-1
	for index: int in panel._snap_inventory.get("targets",[]).size():
		if panel._snap_inventory.targets[index].id=="head": pier_head=index
	if not check(pier_head>=0,"completed pier exposes its own native head face"): return false
	panel.target_connector.select(pier_head); panel._describe_snap_target(); action("Inspect gallery-to-pier incompatibility")
	panel.find_snap_poses(); action("Challenge incompatible declared connectors")
	check(panel._snap_candidates.is_empty() and panel.snap_button.disabled,"deck-4 gallery and bearing-24 pier cannot produce a forged compatible snap")
	check((await wb.capture_batch_source(region)).config.source_cells==pier.config.source_cells,"incompatible snap rejection preserves all native cells")
	recovery_actions+=1
	panel.origin_fields[0].value=176; action("Set adjacent gallery X")
	panel.origin_fields[1].value=154; action("Set adjacent gallery Y")
	panel.propose_placement(); action("Propose adjacent gallery without a connector claim")
	check(not panel.session.stage().has("module_bindings") or panel.session.stage().module_bindings.is_empty(),"adjacent placement does not manufacture a declared gallery support binding")
	if not await preview_and_construct("adjacent gallery"): return false
	var final: Dictionary=await wb.capture_batch_source(region)
	var cell_x:=212-region.position.x
	var upper_y:=185-region.position.y
	var lower_y:=186-region.position.y
	var touching:=true
	for offset: int in 24:
		if final.config.source_cells.decode_u16((upper_y*region.size.x+cell_x+offset)*2)!=58 or final.config.source_cells.decode_u16((lower_y*region.size.x+cell_x+offset)*2)!=58: touching=false
	check(touching,"twenty-four adjacent gallery/pier material pairs are verified by native readback; no stability claim")
	check(panel.workflow_heading.text.contains("verified") and panel._next_action=="choose_part","final result offers continued assembly and retains Undo/Redo")
	if mode_name=="guided":
		await screenshot("after-verified-assembly","Actual native foundation, snapped pier and adjacent gallery, independently read back.")
		panel.size=Vector2i(900,620)
		await screenshot("after-verified-compact","Compact verified construction result with next part and Undo/Redo discoverable.")
		panel.size=Vector2i(1160,780)
	check(wb.art_batches.conversation==conversation_before,"native Architecture construction preserves prior Art conversation exactly")
	# Actual history operations, checked by native source equality after ack.
	panel._history(false); action("Undo last native placement")
	if not await until(func() -> bool: return not wb.paint_editor.busy(),"native Undo retires"): return false
	check((await wb.capture_batch_source(region)).config.source_cells==pier.config.source_cells,"Undo restores the exact preceding foundation/pier native plane")
	check(panel.session.stage_state()!="completed" and panel.session.preview.is_empty(),"Undo leaves old receipts historical and removes construction readiness")
	panel._history(true); action("Redo last native placement")
	if not await until(func() -> bool: return not wb.paint_editor.busy(),"native Redo retires"): return false
	check((await wb.capture_batch_source(region)).config.source_cells==final.config.source_cells,"Redo restores every exact final native cell")
	check(approvals==3,"three placements each required distinct native construction approval")
	check(is_instance_valid(wb.art_batches) and not wb.art_batches.provider.active and provider_requests==0,"construction and history dispatch zero model requests")
	var history_turns: Array=wb.art_batches.conversation.slice(conversation_before.size())
	check(history_turns.size()==2 and history_turns.all(func(turn: Dictionary) -> bool: return turn.get("role")=="user" and (str(turn.get("content","")).contains("Human undo:") or str(turn.get("content","")).contains("Human redo:"))),"only truthful human Undo/Redo receipts are appended to Art history")
	return true

func select_source(identity: String) -> void:
	for index: int in panel.source_connector.item_count:
		if panel.source_connector.get_item_metadata(index)==identity:
			panel.source_connector.select(index)
			panel.source_connector.item_selected.emit(index)
			action("Choose source connector: "+identity)
			return
	check(false,"source connector exists: "+identity)

func preview_and_construct(label: String) -> bool:
	var region:=Compiler.rect(panel.session.stage().region)
	var before: Dictionary=await wb.capture_batch_source(region)
	if mode_name in ["rapid","guided"]:
		await panel._perform_next_action(); action("Next action: inspect "+label)
	else:
		if panel.tabs.current_tab!=1:
			panel.tabs.current_tab=1; action("Open Construction")
		await panel.preview_stage(); action("Inspect + zero-write preview: "+label)
	if not check(not panel.session.preview.is_empty(),label+" preview admitted / "+str(panel.session.message)): return false
	var preview: Dictionary=panel.session.preview.duplicate(true)
	check((await wb.capture_batch_source(region)).config.source_cells==before.config.source_cells,label+" preview made no native writes")
	check(panel._next_action=="approve" and not panel.approve_button.disabled,label+" offers a separate native approval after preview")
	var selected:int=panel.session.selected
	var result_tab:int=panel.result_tabs.current_tab
	panel._refresh_session(); panel._refresh_session()
	check(panel.session.selected==selected and panel.result_tabs.current_tab==result_tab,label+" repeated status refresh preserves inspected stage and result view")
	if mode_name=="guided" and label=="snapped pier": await screenshot("after-zero-write-preview","Projected native geometry awaits a distinct construction approval.")
	if mode_name in ["rapid","guided"]: await panel._perform_next_action(); action("Next action: approve "+label)
	else: await panel.approve_stage(); action("Approve stage: "+label)
	approvals+=1
	if not await until(func() -> bool: return not panel.session.busy(),label+" native receipts and readback retire"): return false
	if not check(panel.session.stage_state()=="completed",label+" verified completed / "+str(panel.session.message)): return false
	panel._refresh_session()
	var actual: Dictionary=await wb.capture_batch_source(region)
	check(actual.config.source_cells==preview.projected_cells,label+" actual native material plane matches every projected cell")
	check(panel.result_tabs.current_tab==2 and panel.native_label.text.contains("RETAINED"),mode_name+" / "+label+" automatically presents verified native result")
	return true

func screenshot(identity: String,caption: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	var frame:=panel.get_texture().get_image()
	var path:=evidence.path_join(identity+".png")
	if check(frame!=null and not frame.is_empty() and frame.save_png(path)==OK,"actual Window capture: "+identity):
		captures.append({"id":identity,"path":identity+".png","sha256":FileAccess.get_sha256(path),"extent":[frame.get_width(),frame.get_height()],"caption":caption,"kind":"actual-godot-window-framebuffer"})

func finish() -> void:
	output["checks"]=checks; output["failures"]=failures; output["passed"]=failures.is_empty()
	output["captures"]=captures; output["baseline_only"]=baseline_only
	if not evidence.is_empty():
		var file:=FileAccess.open(evidence.path_join("architecture-workflow-003.json"),FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(output,"",true,true)); file.close()
	print("ARCHITECTURE_WORKFLOW_003: %d checks, %d failures" % [checks,failures.size()])
	if is_instance_valid(host): host.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
