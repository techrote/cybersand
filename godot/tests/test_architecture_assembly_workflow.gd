extends "res://tests/test_architecture_workflow_003.gd"
## Actual native three/five-part recipes, finite next-part assistance and hostile
## source controls. The original 003 comparison remains a separate fixture.
const Recipes=preload("res://scripts/batch_lab/architecture_assembly_recipes.gd")
var assembly_scenarios: Array=[]
var adversarial: Array=[]

func run() -> void:
	evidence=OS.get_environment("ARCHITECTURE_ASSEMBLY_WORKFLOW_DIR")
	if evidence.is_empty(): evidence=ProjectSettings.globalize_path("user://architecture/assembly-workflow")
	DirAccess.make_dir_recursive_absolute(evidence)
	if not await start_host() or not await reset_blank(): await finish(); return
	wb.open_architecture_lab()
	panel=wb.architecture_lab
	await process_frame
	check(panel.session.plan.is_empty() and wb.art_batches==null,"opening creates no plan, native execution or provider")
	await panel.show_assembly_recipes()
	check(panel.recipe_add_button.visible and panel.recipe_propose_button.disabled,"empty-library recipe opening exposes the required source-template action")
	await panel.add_curated_templates()
	check(panel.library.count()>=42,"original and connected source templates are discoverable")
	var art: Window=wb._ensure_art_batches()
	art.provider.request_started.connect(_provider_started)
	mode_name=OS.get_environment("ARCHITECTURE_ASSEMBLY_WORKFLOW_MODE")
	if mode_name.is_empty(): mode_name="guided"
	if not check(mode_name in ["rapid","guided","structured","advanced"],"known presentation mode"): await finish(); return
	panel.set_workflow_mode(mode_name)
	await verify_first_use_controls()
	if not await run_recipe(0): await finish(); return
	if not await run_recipe(1): await finish(); return
	await verify_next_part_route()
	await verify_native_conflicts()
	check(provider_requests==0 and not art.provider.active,"complete offline assembly campaign sends zero model requests")
	output={"format":"cybersand-architecture-assembly-workflow-v1","source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),"mode":mode_name,
		"native_active_core_capacity":int(ProjectSettings.get_setting("cybersand/native_active_core_capacity",1024)),
		"development_memory_configuration":development_core_capacity>0,"scenarios":assembly_scenarios,"adversarial":adversarial,
		"model_requests":provider_requests,"approval_policy":"each_stage",
		"scope":"Actual native material and static grid contacts. No physical support, traversal, owner preference or genuine inference claim."}
	await finish()

func verify_first_use_controls() -> void:
	var original_region: Rect2i=panel._region()
	var before: Dictionary=await wb.capture_batch_source(Rect2i(0,0,512,512))
	panel.size=Vector2i(1024,720)
	await panel.show_assembly_recipes()
	await process_frame
	check(original_region==Rect2i(16,16,128,128) and panel.recipe_propose_button.disabled,"first-use recipe reports the unfitted default foundation anchor")
	check(not panel.recipe_fit_button.disabled and not panel.recipe_resize_button.visible,"the three-stage default exposes fitting without requesting region expansion")
	var scroll:=panel.recipe_toggle.get_parent().get_parent() as ScrollContainer
	check(scroll!=null and scroll.get_global_rect().encloses(panel.recipe_fit_button.get_global_rect()),"recipe shortcut exposes its fitting action at 1024 by 720")
	panel.fit_assembly_anchor()
	check(panel._region()==original_region and panel._recipe_candidate().get("ok",false),"fitting the foundation anchor preserves the allowed region and admits a complete declared arrangement")
	check(not panel.recipe_propose_button.disabled,"fitted recipe presents the next proposal action")
	check(not panel.placement_summary.visible and panel.place_button.tooltip_text==panel.placement_summary.text,"valid recipe review keeps the independent single-part footprint scoped to its own action")
	panel.recipe_toggle.button_pressed=false
	check(panel.placement_summary.visible and panel.placement_summary.text.begins_with("Single-part proposal footprint"),"closing recipe review restores the authoritative ordinary placement warning")
	panel.recipe_toggle.button_pressed=true
	await panel._reveal_module_control(panel.recipe_toggle)
	await screenshot("00-default-region-recipe","First-use 1024 by 720 recipe review: the fitted complete arrangement keeps the originally selected region.")
	panel.recipe_selector.select(1)
	panel.recipe_selector.item_selected.emit(1)
	check(panel.recipe_fit_button.disabled and panel.recipe_resize_button.visible and panel.recipe_resize_button.text.contains("144"),"wider recipe explains the required explicit region change")
	panel.resize_assembly_region()
	check(panel._region()==Rect2i(16,16,144,128) and panel._recipe_candidate().get("ok",false),"the explicit resize action changes only the displayed required dimensions and fits the anchor")
	check(panel.session.plan.is_empty() and (await wb.capture_batch_source(Rect2i(0,0,512,512))).config.source_cells==before.config.source_cells,"first-use fitting and explicit region preparation admit no plan and write no native cells")
	panel.size=Vector2i(1160,780)

func configure_recipe(index: int, anchor:=Vector2i(200,250), region:=Rect2i(128,128,256,256)) -> void:
	for field: int in 4:
		panel.area_fields[field].value=Compiler.rect_array(region)[field]
		action("Set allowed region "+["X","Y","W","H"][field])
	panel.origin_fields[0].value=anchor.x
	action("Set foundation anchor X")
	panel.origin_fields[1].value=anchor.y
	action("Set foundation anchor Y")
	panel.recipe_selector.select(index)
	panel.recipe_selector.item_selected.emit(index)
	panel.recipe_toggle.button_pressed=true
	action("Choose multipart recipe "+Recipes.IDS[index])

func outside_unchanged(before: PackedByteArray, after: PackedByteArray, region: Rect2i) -> bool:
	if before.size()!=512*512*2 or after.size()!=before.size(): return false
	for y: int in 512:
		for x: int in 512:
			if not region.has_point(Vector2i(x,y)) and before.decode_u16((y*512+x)*2)!=after.decode_u16((y*512+x)*2): return false
	return true

func run_recipe(index: int) -> bool:
	if not await reset_blank(): return false
	actions.clear()
	approvals=0
	configure_recipe(index)
	var region:=Rect2i(128,128,256,256)
	var whole_before: Dictionary=await wb.capture_batch_source(Rect2i(0,0,512,512))
	var before: Dictionary=await wb.capture_batch_source(region)
	panel._update_assembly_recipe()
	check(not panel.recipe_propose_button.disabled and panel.recipe_summary.text.contains("DECLARED ARRANGEMENT"),"recipe has an explicit non-native arrangement review")
	check((await wb.capture_batch_source(region)).config.source_cells==before.config.source_cells,"recipe selection and arrangement drawing write no native cells")
	if index==0:
		panel.tabs.current_tab=0
		await process_frame
		var scroll:=panel.recipe_view.get_parent().get_parent().get_parent() as ScrollContainer
		if scroll!=null: scroll.ensure_control_visible(panel.recipe_view)
		await screenshot("01-declared-gallery-recipe","Declared three-part arrangement; no native inspection or construction is implied.")
	panel.propose_assembly_recipe()
	action("Propose ordered assembly stages")
	var count: int=[3,5][index]
	if not check(panel.session.plan.stages.size()==count and panel.tabs.current_tab==1,"finite recipe opens ordinary Construction"): return false
	check((await wb.capture_batch_source(region)).config.source_cells==before.config.source_cells,"admitting the recipe performs no construction")
	var changed: Array=[]
	var contacts: Array=[]
	var prefix_before_last:=PackedByteArray()
	var completed_before:=0
	for record: Dictionary in panel.session.records:
		if record.get("kind")=="native-stage": completed_before+=1
	for stage_index: int in count:
		if stage_index>0:
			panel._select_next_stage()
			action("Inspect next ordered stage")
		if not check(panel.session.selected==stage_index,"next action selects the correct stage"): return false
		if index==1 and stage_index==count-1 and panel.stage_list.visible:
			await process_frame
			check(panel.stage_list.get_selected_items()==PackedInt32Array([stage_index]),"explicit Next-stage navigation selects the later stage")
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var drawn_row: Rect2=panel.stage_list.get_item_rect(stage_index)
				var stage_style: StyleBox=panel.stage_list.get_theme_stylebox("panel")
				var row_top: float=drawn_row.position.y-stage_style.get_offset().y
				var page_start: float=panel.stage_list.get_v_scroll_bar().value
				var page_size: float=panel.stage_list.get_v_scroll_bar().page
				check(drawn_row.size.y>0.0 and page_size>0.0 and row_top>=page_start and row_top+drawn_row.size.y<=page_start+page_size,"rendered later-stage row is inside the actual scroll page")
			var explicit_stage_scroll: float=panel.stage_list.get_v_scroll_bar().value
			panel._refresh_session()
			await process_frame
			if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
			check(is_equal_approx(panel.stage_list.get_v_scroll_bar().value,explicit_stage_scroll) and panel.session.selected==stage_index,"passive refresh preserves the inspected stage and stored scroll position")
		check(not panel.stage_list.get_item_text(stage_index).begins_with("assembly-"),"ordered stage review presents a human-readable action")
		if stage_index==count-1:
			prefix_before_last=(await wb.capture_batch_source(region)).config.source_cells
		if index==0 and stage_index==2:
			await verify_cancelled_approval(region)
		if not await preview_and_construct(Recipes.IDS[index]+" stage "+str(stage_index+1)): return false
		var record: Dictionary=panel.session.records.back()
		var expected: Array=[624,928,934] if index==0 else [624,624,928,928,1877]
		check(record.changed_cells==expected[stage_index],"actual changed-cell count for "+str(record.stage_id))
		var total_contact:=0
		for contact: Dictionary in record.get("module_contact_result",{}).get("contacts",[]):
			if contact.a.instance==record.stage.modules[0].instance_id or contact.b.instance==record.stage.modules[0].instance_id:
				total_contact+=int(contact.cell_count)
				check(contact.cell_count==24 and contact.contract=="face-adjacent-grid-v2","actual stage carries exact complete 24-cell contact")
		check(total_contact==([0,24,24] if index==0 else [0,0,24,24,48])[stage_index],"expected required contact total for "+str(record.stage_id))
		changed.append(record.changed_cells)
		contacts.append(total_contact)
		if index==1 and stage_index==2:
			await verify_missing_second_bearing(region)
	var result: Dictionary=await wb.capture_batch_source(region)
	var whole_after: Dictionary=await wb.capture_batch_source(Rect2i(0,0,512,512))
	check(outside_unchanged(whole_before.config.source_cells,whole_after.config.source_cells,region),"every cell outside the allowed recipe region is unchanged")
	check(approvals==count,"one successful native approval per recipe stage")
	check(panel._next_action=="continue_native" and panel.next_action_button.text.contains("installed parts"),"completed finite recipe offers fresh native contact inspection for continuation")
	if index==0:
		await screenshot("03-native-bearing-gallery","Three individually verified native parts with two admitted full bearing contacts.")
	else:
		await screenshot("05-native-twin-bearing-span","Two foundations, two piers and a span with both native required bearings verified.")
		panel.size=Vector2i(900,620)
		await screenshot("06-native-twin-bearing-compact","Compact five-part native result with stage status, next action and native history.")
		panel.size=Vector2i(1160,780)
	var completed_after:=0
	for record: Dictionary in panel.session.records:
		if record.get("kind")=="native-stage": completed_after+=1
	check(completed_after-completed_before==count,"inspection, negative previews and cancelled approval add no phantom native stage")
	panel._history(false)
	action("Undo last native part")
	if not await until(func() -> bool: return not wb.paint_editor.busy() and not host.simulation_worker.paint_state().get("legacy_busy",false),"native Undo retires"): return false
	check((await wb.capture_batch_source(region)).config.source_cells==prefix_before_last,"Undo restores the exact verified assembly prefix")
	panel._history(true)
	action("Redo last native part")
	if not await until(func() -> bool: return not wb.paint_editor.busy() and not host.simulation_worker.paint_state().get("legacy_busy",false),"native Redo retires"): return false
	check((await wb.capture_batch_source(region)).config.source_cells==result.config.source_cells,"Redo restores every exact native assembly cell")
	check(panel._next_action=="continue_native" and panel.workflow_heading.text.contains("Earlier native result retained"),"history recovery distinguishes retained evidence and offers fresh native inspection")
	assembly_scenarios.append({"recipe":Recipes.IDS[index],"changed_cells":changed,"contact_cells":contacts,
		"construction_approvals":approvals,"model_requests":provider_requests,"native_result_sha256":Module.digest(result.config.source_cells),
		"scripted_route_actions":actions.duplicate(),"recorded_actions":actions.size(),
		"action_scope":"Recorded recipe controls and committed field edits; common opening/templates and deliberate adversarial probes are separate. Not a minimum click count."})
	return true

func verify_cancelled_approval(region: Rect2i) -> void:
	await panel.preview_stage()
	if not check(not panel.session.preview.is_empty(),"gallery native zero-write preview exists before cancellation"): return
	await screenshot("02-gallery-zero-write-preview","The gallery is projected above its real pier; native construction still awaits separate approval.")
	var before: Dictionary=await wb.capture_batch_source(region)
	var completed: Array=[false]
	var pending:=func() -> void:
		await panel.approve_stage()
		completed[0]=true
	pending.call()
	panel.stop_all()
	await until(func() -> bool: return completed[0] and not panel.session.busy(),"cancellation during source recheck retires")
	check((await wb.capture_batch_source(region)).config.source_cells==before.config.source_cells,"cancelled approval sends no native suffix")
	check(panel.session.stage_state()!="completed","cancelled stage is not represented as native completion")
	adversarial.append({"case":"cancel-during-native-approval","native_suffix_writes":0,"recovery":"fresh preview and explicit stage approval"})

func verify_missing_second_bearing(region: Rect2i) -> void:
	var before: Dictionary=await wb.capture_batch_source(region)
	var original: Dictionary=panel.session.plan.stages[4].duplicate(true)
	check(panel._actions().select(4).ok,"inspect final span before its second pier")
	var hostile: Dictionary=original.duplicate(true)
	hostile.depends_on=hostile.depends_on.slice(0,3)
	hostile.module_bindings=[hostile.module_bindings[0]]
	check(panel._actions().revise(hostile).ok,"reviewable negative proposal omits the second binding and dependency")
	await panel.preview_stage()
	check(panel.session.preview.is_empty() and panel.session.stage_state()=="refused","actual native preview refuses the absent second bearing")
	check(panel.session.message.to_lower().contains("required") and panel.session.message.contains("east-bearing"),"secondary required-contact refusal identifies the missing bearing")
	check((await wb.capture_batch_source(region)).config.source_cells==before.config.source_cells,"missing secondary contact produces zero native writes")
	check(panel._actions().revise(original).ok,"restore the original reviewed span recipe")
	check(panel._actions().select(2).ok,"return to the actually verified western pier")
	panel._refresh_session()
	adversarial.append({"case":"missing-second-native-bearing","native_writes":0,"recovery":"restore bounded stage, verify eastern pier, then preview span again"})

func choose_gallery_match() -> bool:
	for index: int in panel._next_part_result.get("matches",[]).size():
		var match_value: Dictionary=panel._next_part_result.matches[index]
		if match_value.module_id=="asymmetric-cable-gallery" and match_value.source_connector=="west-deck" and match_value.candidate.placement.transform=="identity":
			panel.next_parts.select(index)
			panel.next_parts.item_selected.emit(index)
			panel.next_parts.ensure_current_is_visible()
			return true
	return check(false,"finite next-part search discovers the compatible identity gallery extension")

func wait_paint(point: Vector2i, material: int) -> bool:
	return await until(func() -> bool: return not wb.paint_editor.busy() and not host.simulation_worker.paint_state().get("legacy_busy",false) and host.image.get_pixel(point.x,point.y).r8==material,"ordinary native edit acknowledged")

func edit_cell(point: Vector2i, material: int, label: String) -> bool:
	var before:=int(wb.paint_editor.completed_actions)
	if not check(wb.paint_editor.commit_cells(PackedInt32Array([point.x,point.y,material]),label),label+" admitted through ordinary manual history"): return false
	if not await wait_paint(point,material): return false
	return check(wb.paint_editor.completed_actions==before+1 and wb.paint_editor.last_receipt.get("status")=="completed",label+" has an acknowledged native edit receipt")

func verify_next_part_route() -> void:
	var region:=Rect2i(64,64,384,384)
	for index: int in 4: panel.area_fields[index].value=Compiler.rect_array(region)[index]
	panel.origin_fields[0].value=332
	panel.origin_fields[1].value=150
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	var inspection_before: Dictionary=await wb.capture_batch_source(region)
	var inspection_plan: String=Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())
	var inspection_done: Array=[false]
	var original_inspection_target: int=panel.target_connector.selected
	if not check(panel.target_connector.item_count>1,"native next-part inspection exposes distinct selectable targets"): return
	var later_inspection_target: int=(original_inspection_target+1)%panel.target_connector.item_count
	var interrupted_inspection:=func() -> void:
		await panel.inspect_next_parts()
		inspection_done[0]=true
	interrupted_inspection.call()
	panel.target_connector.select(later_inspection_target)
	panel.target_connector.item_selected.emit(later_inspection_target)
	panel.origin_fields[0].value=333
	panel.tabs.current_tab=1
	await until(func() -> bool: return inspection_done[0] and not panel.authoring_busy(),"changed target inspection retires")
	check(panel.target_connector.selected==later_inspection_target and int(panel.origin_fields[0].value)==333 and panel.tabs.current_tab==1 and panel._next_part_result.is_empty(),"completed target inspection preserves newer target, destination and workspace choices")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==inspection_plan and (await wb.capture_batch_source(region)).config.source_cells==inspection_before.config.source_cells,"interrupted target inspection preserves the admitted plan and every native cell")
	panel.origin_fields[0].value=332
	panel.target_connector.select(original_inspection_target)
	panel.target_connector.item_selected.emit(original_inspection_target)
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	adversarial.append({"case":"target-inspection-choices-changed","native_writes":0,"recovery":"retain newer workspace, target and destination; explicitly inspect again"})
	await panel.review_next_part_match()
	if not check(not panel.snap_list.get_selected_items().is_empty(),"real match review provides a selected candidate pose for the inspection challenge"): return
	await screenshot("04-compatible-next-part","Fresh native target and an unapproved fitting library match; existing source/target/pose controls remain inspectable.")
	var poses_before_inspection: Array=panel._snap_candidates.duplicate(true)
	var pose_request_before_inspection: Dictionary=panel._snap_request.duplicate(true)
	var candidate_inspection_done: Array=[false]
	var candidate_inspection:=func() -> void:
		await panel.inspect_next_parts()
		candidate_inspection_done[0]=true
	candidate_inspection.call()
	panel.snap_list.deselect_all()
	await until(func() -> bool: return candidate_inspection_done[0] and not panel.authoring_busy(),"changed candidate inspection retires")
	check(panel.snap_list.get_selected_items().is_empty() and panel._snap_candidates==poses_before_inspection and panel._snap_request==pose_request_before_inspection and panel._next_part_result.is_empty(),"target inspection preserves the owner's later candidate deselection and existing pose controls")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==inspection_plan and (await wb.capture_batch_source(region)).config.source_cells==inspection_before.config.source_cells,"candidate-selection recovery preserves the admitted plan and every native cell")
	panel.search.text=""
	panel._refresh_modules()
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	adversarial.append({"case":"candidate-selection-changed-during-inspection","native_writes":0,"recovery":"retain candidate controls and later selection; explicitly inspect again"})
	check(panel._next_part_result.scan_cells<=262144 and panel._next_part_result.attempts<=32,"next-part matching stays within its finite scan envelope")
	check(panel.next_parts_summary.text.contains("UNAPPROVED"),"library suggestions explicitly carry no native approval")
	var before_review: Dictionary=await wb.capture_batch_source(region)
	var review_done: Array=[false]
	var review:=func() -> void:
		await panel.review_next_part_match()
		review_done[0]=true
	review.call()
	check(panel.authoring_busy() and panel.workflow_heading.text.contains("Rechecking"),"explicit match review exposes its native recapture state")
	panel.stop_all()
	await until(func() -> bool: return review_done[0] and not panel.authoring_busy(),"cancelled match inspection retires")
	check(panel._next_part_result.is_empty() and (await wb.capture_batch_source(region)).config.source_cells==before_review.config.source_cells,"cancelled match recapture retires suggestions with zero native writes")
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	var plan_hash:=Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())
	var selection_done: Array=[false]
	var selection_review:=func() -> void:
		await panel.review_next_part_match()
		selection_done[0]=true
	selection_review.call()
	var different: int=panel.module_ids.find("tapered-pier" if panel._selected_module().get("id")!="tapered-pier" else "stepped-foundation")
	if not check(different>=0,"another source module remains selectable during native review"): return
	panel.modules.select(different)
	panel._select_module(different)
	var owner_choice: String=panel._selected_content
	await until(func() -> bool: return selection_done[0] and not panel.authoring_busy(),"changed-selection review retires")
	check(panel._selected_content==owner_choice and panel._next_part_result.is_empty(),"match completion preserves the owner's intervening source-module selection")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==plan_hash and (await wb.capture_batch_source(region)).config.source_cells==before_review.config.source_cells,"selection-change recovery preserves the existing proposal and every native cell")
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	adversarial.append({"case":"selection-changed-during-match-review","native_writes":0,"recovery":"retain current library choice; explicitly search/review again"})
	var navigation_done: Array=[false]
	var navigation_review:=func() -> void:
		await panel.review_next_part_match()
		navigation_done[0]=true
	var previous_module: String=panel._selected_content
	var previous_stage: int=panel.session.selected
	navigation_review.call()
	panel.tabs.current_tab=1
	await until(func() -> bool: return navigation_done[0] and not panel.authoring_busy(),"changed-workspace review retires")
	check(panel.tabs.current_tab==1 and panel._selected_content==previous_module and panel.session.selected==previous_stage and panel._next_part_result.is_empty(),"match completion preserves intervening workspace navigation and inspected stage")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==plan_hash and (await wb.capture_batch_source(region)).config.source_cells==before_review.config.source_cells,"workspace navigation during review changes neither the admitted proposal nor native material")
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	adversarial.append({"case":"workspace-changed-during-match-review","native_writes":0,"recovery":"retain selected workspace and stage; explicitly inspect/search again"})
	var pose_done: Array=[false]
	var pose_review:=func() -> void:
		await panel.review_next_part_match()
		pose_done[0]=true
	pose_review.call()
	var original_target: int=panel.target_connector.selected
	var alternate_target: int=(original_target+1)%panel.target_connector.item_count
	panel.target_connector.select(alternate_target)
	panel.target_connector.item_selected.emit(alternate_target)
	panel.origin_fields[0].value+=1
	var chosen_origin: int=int(panel.origin_fields[0].value)
	await until(func() -> bool: return pose_done[0] and not panel.authoring_busy(),"changed-target and pose review retires")
	check(panel.target_connector.selected==alternate_target and int(panel.origin_fields[0].value)==chosen_origin and panel._next_part_result.is_empty(),"match completion preserves intervening target and destination choices")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==plan_hash and (await wb.capture_batch_source(region)).config.source_cells==before_review.config.source_cells,"target and pose recovery preserves the proposal and every native cell")
	panel.target_connector.select(original_target)
	panel.target_connector.item_selected.emit(original_target)
	await panel.inspect_next_parts()
	if not choose_gallery_match(): return
	adversarial.append({"case":"target-and-pose-changed-during-match-review","native_writes":0,"recovery":"retain current target and destination; explicitly inspect/search again"})
	if not await edit_cell(Vector2i(70,70),58,"separate deliberate native edit challenges the inspected suggestions"): return
	await panel.review_next_part_match()
	check(panel._next_part_result.is_empty(),"stale suggested source cannot silently become a snap proposal")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==plan_hash,"stale match does not replace the reusable plan")
	check(wb.paint_editor.undo(),"ordinary Undo reverses the deliberate source challenge")
	await wait_paint(Vector2i(70,70),0)
	await panel.inspect_next_parts()
	var restored: PackedInt32Array=panel.next_parts.get_selected_items()
	check(not restored.is_empty() and panel._next_part_result.matches[restored[0]].module_id=="asymmetric-cable-gallery" and panel._next_part_result.matches[restored[0]].source_connector=="west-deck","fresh search restores the owner's selected compatible part without preserving old authority")
	if not choose_gallery_match(): return
	var before: Dictionary=await wb.capture_batch_source(region)
	await panel.review_next_part_match()
	check(not panel._snap_candidates.is_empty() and not panel.snap_button.disabled,"reviewed next-part suggestion fills the existing exact snap route")
	check((await wb.capture_batch_source(region)).config.source_cells==before.config.source_cells,"match discovery and review perform zero native writes")
	check(Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==plan_hash,"reviewing a library match admits no construction plan")
	panel.propose_snap()
	if not await preview_and_construct("compatible gallery continuation"): return
	var last: Dictionary=panel.session.records.back()
	var found:=false
	for contact: Dictionary in last.module_contact_result.contacts:
		if contact.cell_count==4 and (contact.a.connector=="west-deck" or contact.b.connector=="west-deck"): found=true
	check(found and last.changed_cells==838,"native continuation verifies the existing gallery's four-cell deck connector and 838 changes")
	assembly_scenarios.append({"recipe":"native-next-part-gallery","construction_approvals":1,"changed_cells":[last.changed_cells],
		"contact_cells":[4],"model_requests":provider_requests,"native_result_sha256":last.result_sha256})
	adversarial.append({"case":"stale-next-part-inspection","native_writes_from_match":0,"recovery":"Undo deliberate edit, inspect fresh native targets and review again"})
	await panel.inspect_snap_targets()
	var west:=-1
	for index: int in panel._snap_inventory.get("targets",[]).size():
		var target: Dictionary=panel._snap_inventory.targets[index]
		if target.get("module_id")=="twin-bearing-truss" and target.id=="west-deck": west=index; break
	if not check(west>=0,"fresh inspection retains the span's unused western continuation face"): return
	panel.target_connector.select(west)
	panel._describe_snap_target()
	await panel.find_next_parts()
	if not check(not panel._next_part_result.get("matches",[]).is_empty(),"unused native face offers another fitting continuation"): return
	var actions_before:=int(wb.paint_editor.completed_actions)
	var plan_before:=Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())
	wb.applied.brush=0
	if not check(wb.paint(Vector2i(70,72),58),"legacy native mutation deliberately challenges the lightweight inspection fence"): return
	if not await wait_paint(Vector2i(70,72),58): return
	check(wb.paint_editor.completed_actions==actions_before,"legacy mutation is outside ordinary manual-action observation")
	check(panel.session.inspection_view().get("stale",false),"native revision fence labels legacy-mutated inspection as stale")
	await panel.review_next_part_match()
	check(panel._next_part_result.is_empty() and Compiler.digest(Compiler.canonical(panel.session.plan).to_utf8_buffer())==plan_before,"actual review recapture refuses a legacy source change without replacing the retained proposal")
	adversarial.append({"case":"legacy-native-source-change","native_writes_from_match":0,"recovery":"fresh native inspection required; no manual Undo history is invented"})

func verify_native_conflicts() -> void:
	if not await reset_blank(): return
	configure_recipe(0)
	panel.propose_assembly_recipe()
	if not await preview_and_construct("dependency challenge foundation"): return
	if not await edit_cell(Vector2i(212,250),0,"deliberate native edit removes a verified dependency cell"): return
	panel._select_next_stage()
	var before: Dictionary=await wb.capture_batch_source(Rect2i(128,128,256,256))
	await panel.preview_stage()
	check(panel.session.preview.is_empty() and panel.session.message.to_lower().contains("dependency"),"fresh inspection does not revive a changed native dependency")
	check((await wb.capture_batch_source(Rect2i(128,128,256,256))).config.source_cells==before.config.source_cells,"dependency refusal writes no pier cells")
	adversarial.append({"case":"changed-completed-dependency","native_suffix_writes":0,"recovery":"explicit replan or reconstruction required"})
	if not await reset_blank(): return
	configure_recipe(0)
	panel.propose_assembly_recipe()
	var stage: Dictionary=panel.session.stage().duplicate(true)
	stage.protected=[[212,250,1,1]]
	check(panel._actions().revise(stage).ok,"explicit protected-cell refusal control admitted as a proposal")
	before=await wb.capture_batch_source(Rect2i(128,128,256,256))
	await panel.preview_stage()
	check(panel.session.preview.is_empty() and panel.session.message.to_lower().contains("protect"),"real native preview refuses protected placement")
	check((await wb.capture_batch_source(Rect2i(128,128,256,256))).config.source_cells==before.config.source_cells,"protected refusal has zero writes")
	stage.protected=[]
	stage.materials=[9999]
	check(panel._actions().revise(stage).ok,"invalid-material proposal remains a reviewable negative control")
	await panel.preview_stage()
	check(panel.session.preview.is_empty() and panel.session.message.to_lower().contains("material"),"invalid native material is refused before construction")
	stage.materials=[28,58]
	check(panel._actions().revise(stage).ok,"valid material policy restored for occupancy challenge")
	if not await edit_cell(Vector2i(212,250),28,"ordinary owner edit installs the occupied Metal control"): return
	before=await wb.capture_batch_source(Rect2i(128,128,256,256))
	await panel.preview_stage()
	check(panel.session.preview.is_empty() and panel.session.stage_state()=="refused","occupied nonreplaceable native material refuses the recipe")
	check((await wb.capture_batch_source(Rect2i(128,128,256,256))).config.source_cells==before.config.source_cells,"occupied-material refusal preserves every source cell")
	adversarial.append({"case":"protected-invalid-material-and-occupied-source","native_writes_from_proposals":0})

func finish() -> void:
	output["checks"]=checks
	output["failures"]=failures
	output["passed"]=failures.is_empty()
	output["captures"]=captures
	output["scenarios"]=assembly_scenarios
	output["adversarial"]=adversarial
	if not evidence.is_empty():
		var file:=FileAccess.open(evidence.path_join("architecture-assembly-workflow.json"),FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(output,"",true,true)); file.close()
	print("ARCHITECTURE_ASSEMBLY_WORKFLOW: %d checks, %d failures" % [checks,failures.size()])
	if is_instance_valid(host): host.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
