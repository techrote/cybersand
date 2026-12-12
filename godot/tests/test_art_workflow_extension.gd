extends "res://tests/test_art_collaboration_session.gd"
## Real native notebook reuse and finite-plan approvals; no model transport.
const Relay = preload("res://tests/support/art_relay_nine_fixture.gd")
const Notebook = preload("res://scripts/art_proposal_notebook.gd")
var captured_frames: Array[String] = []
var final_material_hash := ""
var dispatches := 0
var owner_menu_result: Dictionary = {}

func frame(name: String) -> void:
	var directory := OS.get_environment("WB_ART_WORKFLOW_EXTENSION_EVIDENCE")
	if directory.is_empty(): directory = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if directory.is_empty() or DisplayServer.get_name()=="headless": return
	DirAccess.make_dir_recursive_absolute(directory)
	for tick: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	if check(root.get_texture().get_image().save_png(directory.path_join(name+".png"))==OK,"extension graphical frame "+name):
		captured_frames.append(name+".png")

func local_packet(x: int, y: int) -> Dictionary:
	var value := packet([block(x,y,8,8)],"Finite source and cancellation control")
	value.stages.append({"id":"later","title":"Unapproved remainder control","depends_on":["structure"],"operations":[block(x+16,y,8,8)]})
	return value

func prepare_local(value: Dictionary) -> bool:
	if not await inspect(): return false
	if not check(session.admit_proposal(value,"deterministic extension fixture").ok,"fresh local typed geometry admitted"): return false
	return await wait_preview()

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if not await until(func() -> bool: return not wb.applied.is_empty() and not wb.busy() and main.pending_microscenario_apply.is_empty(),"extension native Workbench ready"): finish(); return
	panel = wb._ensure_art_batches()
	session = panel.collaboration
	wb.open_art_batches()
	panel.show_collaboration(true)
	panel.focus_selection(Rect2i(0,0,192,160))
	var view: Control = panel.collaboration_workspace
	view.set_workflow_mode("guided")
	session.notebook.path = "user://art-workflow-extension-notebook.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.notebook.path))
	var brief: Dictionary = session.brief.duplicate(true)
	brief.palette = [58]
	brief.preserve = [[0,144,192,16]]
	check(session.apply_brief(brief),"extension owner palette and protected passage applied")
	var server := listener()
	panel.provider.request_started.connect(func(_provider_id: int,_offset: int) -> void: dispatches += 1)
	if not await prepare_local(Relay.proposal(false)): finish(); return
	var initial_source := source()
	var initial_capture: String = session.proposal_context.digest
	var initial_digest: String = session.compiled.proposal_digest
	var initial_executable: String = session.preview_result.executable_fingerprint
	options.native = false
	options.knowledge = false
	if not await inspect(): finish(); return
	check(session.context.digest!=initial_capture and session.proposal_context.digest==initial_capture,"later disclosure preparation changes its own packet while retaining the admitted proposal capture")
	check(session.preview_result.executable_fingerprint==initial_executable and session.preview.matches_compiled(session.compiled),"omitting native and knowledge disclosure preserves the exact proposal-bound executable projection")
	check(source()==initial_source and dispatches==0 and not server.is_connection_available(),"benign disclosure reinspection grants neither model dispatch nor native construction")
	check(view.plan_review_button.visible and not view.plan_review_button.disabled,"Guided exposes finite plan review beside the current proposal")
	view.stage_toggle.button_pressed = true
	view.stages.select(1)
	view.stages.item_selected.emit(1)
	view.stage_preview_button.pressed.emit()
	check(session.stage_index==0 and session.overlay.enabled and view.preview_caption.text.contains("Stage 2 prediction"),"selected-stage lens shows its prediction without changing native execution order")
	check(source()==initial_source and dispatches==0,"selected-stage lens has zero native writes and no model request")
	for stage: int in 3:
		var difference: Dictionary = session.preview.stage_difference(stage)
		check(difference.get("ok",false) and Context.hash_materials(difference.before)==session.preview_result.stages[stage].before_materials_sha256 and Context.hash_materials(difference.after)==session.preview_result.stages[stage].after_materials_sha256,"stage lens copied planes match exact ordered preview hashes")
	var detached: Dictionary = session.preview.stage_difference(1)
	detached.after[0] = 999
	check(Context.hash_materials(session.preview.stage_difference(1).after)==session.preview_result.stages[1].after_materials_sha256,"returned stage planes are detached from retained preview evidence")
	check(session.preview.visual_cache_bytes()<=9*Context.MAX_CAPTURE_CELLS*4,"stage visual cache remains within its explicit nine-plane native-region bound")
	await frame("00-art-selected-stage-preview")
	view.next_stage_inspect.pressed.emit()
	check(view.stages.get_selected_items()==PackedInt32Array([0]) and session.stage_index==0,"Inspect next stage returns to the applicable native stage without approval")
	view.whole_preview_button.pressed.emit()
	check(view.preview_caption.text.begins_with("Whole-plan") and source()==initial_source,"whole-plan lens restores original prediction without native mutation")
	view.stage_toggle.button_pressed = false
	check(view._selected_stage_id.is_empty() and view._proposal_text.contains("ordered native stages"),"collapsing stage inspection returns to the readable complete proposal")
	view.notebook_button.pressed.emit()
	view.notebook_name.text = "Relay Nine reusable geometry"
	view.notebook_save.pressed.emit()
	var saved: Dictionary = session.notebook.read()
	if not check(saved.ok and saved.entries.size()==1,"explicit notebook save closes and reloads one geometry entry"): finish(); return
	var entry_id: String = saved.entries[0].id
	var forbidden: Dictionary = session.compiled.proposal.duplicate(true)
	forbidden["approval"] = {"source":source(),"execute":true}
	check(not Notebook.payload(forbidden).ok,"saved geometry refuses an injected top-level authority field")
	forbidden = session.compiled.proposal.duplicate(true)
	forbidden.stages[0]["receipt"] = {"verified":true}
	check(not Notebook.payload(forbidden).ok,"saved stage refuses an injected native receipt")
	forbidden = session.compiled.proposal.duplicate(true)
	forbidden.stages[0].operations[0]["command"] = "untrusted instruction"
	check(not Notebook.payload(forbidden).ok,"saved operation refuses executable or unknown instructions")
	var bytes_before_empty_name := FileAccess.get_file_as_bytes(session.notebook.path)
	check(not session.notebook.save_proposal(session.compiled.proposal,"").ok,"empty notebook names refuse")
	check(FileAccess.get_file_as_bytes(session.notebook.path)==bytes_before_empty_name,"invalid notebook edit preserves prior verified bytes")
	var independent := Notebook.new()
	independent.path = session.notebook.path
	check(independent.find(entry_id).ok,"fresh notebook instance reads saved geometry without session state")
	# Every native scalar keeps its value and content identity through JSON.
	# Rectangles alone cannot expose width/radius/seed Variant-type drift.
	var scalar_proposal := packet([
		{"shape":"line","x0":8,"y0":8,"x1":24,"y1":16,"width":3,"material":58},
		{"shape":"disc","x":48,"y":16,"radius":5,"material":58},
		{"shape":"polyline","points":[[64,8],[72,16],[80,8]],"width":2,"material":58},
		{"shape":"airbrush","x":104,"y":16,"radius":4,"density":1,"hardness":0,"seed":19,"material":58}
	],"Notebook native scalar roundtrip")
	scalar_proposal.region = [0,0,192,160]
	var scalar_payload: Dictionary = Notebook.payload(scalar_proposal)
	if not check(scalar_payload.ok,"line, disc, polyline and seeded airbrush are accepted typed notebook values"): finish(); return
	var scalar_wire: Variant = JSON.parse_string(JSON.stringify(scalar_payload.proposal,"",true,true))
	check(scalar_wire.stages[0].operations[0].width is float,"roundtrip control exercises Godot JSON's floating numeric representation")
	var scalar_roundtrip: Dictionary = Notebook.payload(scalar_wire)
	check(scalar_roundtrip.ok and scalar_roundtrip.id==scalar_payload.id,"all integer and continuous primitive scalars retain exact notebook identity after JSON parse")
	check(scalar_roundtrip.proposal.stages[0].operations[0].width is int and scalar_roundtrip.proposal.stages[0].operations[1].radius is int and scalar_roundtrip.proposal.stages[0].operations[3].seed is int,"width, radius and seed are restored as validated integer values without truncation")
	check(scalar_roundtrip.proposal.stages[0].operations[3].density is float and scalar_roundtrip.proposal.stages[0].operations[3].hardness is float,"integer airbrush endpoints retain their continuous native semantics after reload")
	var scalar_book := Notebook.new()
	scalar_book.path = "user://art-workflow-extension-numeric.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scalar_book.path))
	var scalar_saved: Dictionary = scalar_book.save_proposal(scalar_proposal,"Native scalar values")
	var scalar_loaded: Dictionary = scalar_book.read()
	check(scalar_saved.ok and scalar_loaded.ok and scalar_loaded.entries.size()==1 and scalar_loaded.entries[0].id==scalar_payload.id,"closed notebook bytes durably reload the same width, radius and procedural seed identity")
	var scalar_reused: Dictionary = scalar_book.for_region(str(scalar_payload.id),Rect2i(0,0,192,160),false)
	check(scalar_reused.ok and Notebook.payload(scalar_reused.proposal).id==scalar_payload.id,"fresh notebook reuse preserves the exact normalized primitive values without native authority")
	var precise_proposal: Dictionary = scalar_proposal.duplicate(true)
	precise_proposal.stages[0].operations[3].density = 0.37500000000000006
	var precise_payload: Dictionary = Notebook.payload(precise_proposal)
	var precise_saved: Dictionary = scalar_book.save_proposal(precise_proposal,"Full-precision airbrush parameter")
	var precise_read: Dictionary = scalar_book.find(str(precise_payload.get("id","")))
	check(precise_payload.ok and precise_saved.ok and precise_read.ok,"full-precision continuous values survive a separate durable notebook entry")
	check(precise_read.ok and precise_read.entry.proposal.stages[0].operations[3].density==precise_proposal.stages[0].operations[3].density,"saved scalar precision does not silently change seeded procedural geometry")
	var bad_scalar: Dictionary = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[0].width = 1.25
	check(not Notebook.payload(bad_scalar).ok,"fractional width refuses before integer canonicalization")
	bad_scalar = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[1].radius = INF
	check(not Notebook.payload(bad_scalar).ok,"nonfinite radius refuses before integer canonicalization")
	bad_scalar = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[3].seed = 2147483648
	check(not Notebook.payload(bad_scalar).ok,"seed outside the native integer bound refuses rather than changing procedural geometry")
	bad_scalar = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[3].density = 1.25
	check(not Notebook.payload(bad_scalar).ok,"out-of-range continuous parameters retain the native primitive refusal")
	bad_scalar = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[3].hardness = true
	check(not Notebook.payload(bad_scalar).ok,"boolean continuous parameters are not silently coerced into native scalars")
	bad_scalar = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[0].width = 0
	check(not Notebook.payload(bad_scalar).ok,"zero line width uses the existing native primitive refusal")
	bad_scalar = scalar_proposal.duplicate(true)
	bad_scalar.stages[0].operations[1].radius = -1
	check(not Notebook.payload(bad_scalar).ok,"negative circle radius uses the existing native primitive refusal")
	bad_scalar = scalar_proposal.duplicate(true)
	var excessive_points: Array = []
	for index: int in 70: excessive_points.append([index,8])
	bad_scalar.stages[0].operations[2].points = excessive_points
	check(not Notebook.payload(bad_scalar).ok,"notebook keeps the ordinary expanded native-operation budget for polylines")
	var raw_saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(session.notebook.path))
	check(raw_saved.keys().size()==2 and raw_saved.entries[0].keys().size()==4,"persisted notebook envelope has no capture, receipt or permission fields")
	check(not raw_saved.entries[0].proposal.has("source") and not raw_saved.entries[0].proposal.has("policy_digest") and not raw_saved.entries[0].proposal.has("approval"),"saved payload cannot restore native or external authority")
	check(source()==initial_source and dispatches==0 and not server.is_connection_available(),"saving and opening notebook cause zero native writes and zero HTTP")
	await frame("01-art-notebook")
	view.notebook_dialog.hide()
	check(not session.approve_reviewed_plan("unreviewed").ok and source()==initial_source,"finite plan cannot be approved without a matching explicit review")
	view.plan_review_button.pressed.emit()
	check(view.plan_dialog.visible and session.plan_sequence.snapshot().state=="reviewed","plan review is visible and not yet authorized")
	var shown_fingerprint: String = session.plan_sequence.snapshot().fingerprint
	check(view.plan_review_text.text.contains("Bearing foundation") and view.plan_review_text.text.contains("Footprint:") and not view.plan_review_text.text.contains(shown_fingerprint),"finite review defaults to readable stage titles, cell counts and bounds")
	view.plan_exact_details.button_pressed = true
	check(view.plan_review_text.text.contains(shown_fingerprint) and session.plan_sequence.snapshot().fingerprint==shown_fingerprint,"optional exact detail discloses immutable identities without changing approval")
	view.plan_exact_details.button_pressed = false
	check(session.running_batch<0 and source()==initial_source and not session.busy(),"reviewing the full plan has zero execution authority")
	await frame("02-art-finite-plan-review")
	view.plan_dialog.canceled.emit()
	check(session.plan_sequence.snapshot().state=="revoked" and source()==initial_source,"cancelled review submits no native work")
	var review: Dictionary = session.review_remaining_plan()
	if not check(review.get("ok",false),"unchanged proposal can be reviewed again after cancellation"): finish(); return
	var retire_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_plan_retired"')
	var retire_armed := {"value":true}
	var cancel_manual_after_review := func() -> void:
		if retire_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_plan_retired"') > retire_count:
			retire_armed.value = false
			session.stop("Owner cancelled while switching from reviewed plan to single-stage approval")
	panel.provider.traffic_changed.connect(cancel_manual_after_review)
	var manual_batch: int = panel.executor.batch_sequence
	view.approve_button.pressed.emit()
	panel.provider.traffic_changed.disconnect(cancel_manual_after_review)
	check(not retire_armed.value and not session.busy() and panel.executor.batch_sequence==manual_batch and source()==initial_source,"Stop during plan-retirement audit prevents a separate stage from resuming after cancellation")
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"separate-stage cancellation retains a reusable finite plan"): finish(); return
	# Switching from a reviewed native plan to a model request retires that
	# review first. Stop in that audit must not restart context capture afterward.
	var request_retire_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_plan_retired"')
	var request_retire_armed := {"value":true}
	var stop_request_retirement := func() -> void:
		if request_retire_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_plan_retired"') > request_retire_count:
			request_retire_armed.value = false
			session.stop("Owner cancelled while retiring a plan for model-request preparation")
	panel.provider.traffic_changed.connect(stop_request_retirement)
	var request_native_before: int = panel.executor.batch_sequence
	session.request("discuss","This cancelled preflight must not restart observation.",session.brief,view.context_options())
	panel.provider.traffic_changed.disconnect(stop_request_retirement)
	for tick: int in 3: await process_frame
	check(not request_retire_armed.value and session.workflow_state=="cancelled" and session.capture_id<0 and not session.busy(),"Stop during request preflight remains Cancelled without restarting native context capture")
	check(panel.executor.batch_sequence==request_native_before and source()==initial_source and dispatches==0 and not server.is_connection_available(),"cancelled request retirement grants no provider or native work")
	check(session.compiled.proposal_digest==initial_digest and not session.stale,"cancelled request preflight retains reusable prior geometry")
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"finite review recovers after cancelled model-request preflight"): finish(); return
	var count_before := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_plan_authorized"')
	var cancel_armed := {"value":true}
	var cancel_audit := func() -> void:
		if cancel_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_plan_authorized"') > count_before:
			cancel_armed.value = false
			session.stop("Owner cancelled synchronously during finite-plan authorization")
	panel.provider.traffic_changed.connect(cancel_audit)
	var cancelled: Dictionary = session.approve_reviewed_plan(review.fingerprint)
	panel.provider.traffic_changed.disconnect(cancel_audit)
	check(not cancelled.ok and not cancel_armed.value and not session.busy() and source()==initial_source,"synchronous cancellation at plan authorization leaves no stuck grant or native write")
	check(session.compiled.proposal_digest==initial_digest and not session.stale,"cancelled preflight retains reusable admitted geometry")
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"finite plan recovers with a fresh review"): finish(); return
	view.plan_dialog.confirmed.emit()
	check(session.plan_sequence.snapshot().active and session.running_batch<0,"explicit plan approval schedules but does not recursively submit")
	check(not session.approve_reviewed_plan(review.fingerprint).ok,"duplicate plan approval cannot dispatch an extra sequence")
	await until(settled,"one finite approval completes three separately verified native stages")
	check(session.stage_index==3 and session.plan_sequence.snapshot().state=="completed","finite plan terminates after its immutable three-stage order")
	check(session.receipts.size()==3,"finite construction retains three separate native receipts")
	for receipt: Dictionary in session.receipts:
		check(receipt.get("verified",false) and int(receipt.get("excluded",-1))==0 and int(receipt.get("refused",-1))==0,"each finite-plan receipt is independently native-verified")
	var built := await observe(Rect2i(0,0,192,160))
	final_material_hash = Context.hash_materials(built.materials)
	check(final_material_hash==session.preview_result.predicted_materials_sha256,"finite-plan final native material plane equals the complete zero-write preview")
	check(dispatches==0 and session.model_request_count==0 and not server.is_connection_available(),"whole native sequence grants no model disclosure or provider traffic")
	await frame("03-art-finite-plan-verified")
	view.undo_button.pressed.emit()
	await until(settled,"finite-plan last stage Undo completes")
	var undone := await observe(Rect2i(48,24,80,8))
	check(undone.materials.count(0)==640,"native Undo removes only the final stage's roof")
	check(session.stale and view.notice.text.contains("Readback: not verified"),"Undo retires current-source verification without promoting retained receipts into present material proof")
	check(session.receipts.size()==3 and session.receipts.back().verified and view.notice.text.contains("Native changed: 3840"),"Undo preserves the actual acknowledged construction receipts and change counts")
	view.redo_button.pressed.emit()
	await until(settled,"finite-plan last stage Redo completes")
	var restored := await observe(Rect2i(0,0,192,160))
	check(Context.hash_materials(restored.materials)==final_material_hash,"native Redo restores the exact verified finite-plan geometry")
	check(view.notice.text.contains("Readback: not verified"),"matching material after Redo does not silently restore the earlier source identity or approval")
	var before_reuse := source()
	check(session.reuse_notebook_proposal(entry_id).ok,"saved geometry starts a fresh local native capture")
	await until(func() -> bool: return not session.busy(),"saved geometry fresh admission and preview complete")
	check(session.proposal_context.digest!=initial_capture and session.compiled.source==before_reuse,"notebook reuse binds a new actual source rather than restoring old capture identity")
	check(session.stage_index==0 and session.preview_result.ok and session.preview_result.predicted_changed==0,"already-installed geometry is an unapproved zero-change proposal")
	check(not session.plan_sequence.snapshot().active and view._proposal.native_results.is_empty(),"same-geometry reuse restores no grant and shows no prior admission's receipts as current proof")
	check(view.notice.text.contains("Native changed: 0") and view.notice.text.contains("Readback: not verified"),"fresh reuse lifecycle facts do not promote historical native receipts into current evidence")
	check(source()==before_reuse and dispatches==0,"fresh notebook admission and zero-write preview do not construct or call a model")
	check(not session.show_stage_prediction(0,session.proposal_generation-1).ok,"earlier admission generation cannot request a current native stage lens")
	view.revision_history.select(1)
	view.revision_history.item_selected.emit(1)
	check(view.stage_preview_button.disabled and view.whole_preview_button.disabled and not session.overlay.enabled,"historical revision inspection clears current overlay and disables stage lenses")
	view.revision_history.select(0)
	view.revision_history.item_selected.emit(0)
	check(view.notice.text.contains("Readback: not verified"),"returning to Current clears obsolete historical-view notices and restores current evidence")
	var retained: String = session.compiled.proposal_digest
	var bad_palette: Dictionary = session.brief.duplicate(true)
	bad_palette.palette = [0]
	check(session.apply_brief(bad_palette),"owner may choose a different valid palette")
	check(session.reuse_notebook_proposal(entry_id).ok,"palette mismatch is checked on the fresh local admission path")
	await until(func() -> bool: return not session.busy(),"palette-refused notebook capture retires")
	check(session.compiled.proposal_digest==retained and session.status.contains("58"),"invalid reuse identifies the material and retains earlier admitted geometry")
	check(source()==before_reuse,"palette-refused notebook reuse causes zero native writes")
	check(session.apply_brief(brief),"original explicit owner palette restored")
	panel.focus_selection(Rect2i(256,0,192,160))
	check(not session.reuse_notebook_proposal(entry_id,false).ok,"original coordinates outside the current region refuse without expanding authority")
	check(session.reuse_notebook_proposal(entry_id,true).ok,"explicit alignment translates the saved footprint into the selected region")
	await until(func() -> bool: return not session.busy(),"translated notebook geometry previews")
	check(session.preview_result.ok and session.compiled.proposal.region==[256,0,192,160],"translation preserves footprint size and fresh admission bounds")
	check(session.compiled.stages[0].operations[0].x0==288 and source()==before_reuse,"explicit translation moves geometry only in preview; it does not write")
	view.notebook_button.pressed.emit()
	panel.size = Vector2i(640,520)
	await frame("04-art-notebook-compact")
	view.notebook_dialog.hide()
	# A malformed local notebook must survive failed writes byte-for-byte.
	var valid_bytes := FileAccess.get_file_as_bytes(session.notebook.path)
	var corrupt := FileAccess.open(session.notebook.path,FileAccess.WRITE)
	corrupt.store_string('{"schema":"cybersand-art-proposal-notebook-v1","entries":[{"approval":true}]}')
	corrupt.close()
	var corrupt_bytes := FileAccess.get_file_as_bytes(session.notebook.path)
	check(not session.notebook.read().ok,"forged notebook authority envelope is rejected")
	check(not session.save_proposal_to_notebook(session.compiled.proposal_digest,"Must not overwrite").ok,"corrupt notebook refuses save rather than silently resetting")
	check(FileAccess.get_file_as_bytes(session.notebook.path)==corrupt_bytes,"failed notebook save preserves the corrupt original bytes")
	var repair := FileAccess.open(session.notebook.path,FileAccess.WRITE)
	repair.store_buffer(valid_bytes)
	repair.close()
	check(session.notebook.read().ok,"restoring the original verified bytes recovers notebook access")
	# No previous projection exists on the first admission audit. Pin the
	# compiler output before observers can edit its executable dictionary.
	if not await inspect(): finish(); return
	var first_packet := local_packet(352,88)
	var first_source := source()
	var first_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_proposal"')
	var first_armed := {"value":true}
	var mutate_first_admission := func() -> void:
		if first_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_proposal"') > first_count:
			first_armed.value = false
			session.compiled.stages[0].operations[0].x0 += 1
	panel.provider.traffic_changed.connect(mutate_first_admission)
	var first_answer: Dictionary = session.admit_proposal(first_packet,"first-admission executable identity challenge")
	panel.provider.traffic_changed.disconnect(mutate_first_admission)
	check(not first_armed.value and not first_answer.ok and session.stale and session.preview_result.is_empty(),"first-admission audit mutation is refused before a trusted preview can be minted")
	session.refresh_preview()
	check(not session.preview.active and source()==first_source and not session.review_remaining_plan().ok,"Refresh and finite review cannot bless changed commands when there was no previous preview")
	check(session.correct_proposal(JSON.stringify(first_packet)).ok,"explicit local recompile recovers a first-admission mutation")
	if not await wait_preview(): finish(); return
	check(session.preview.matches_compiled(session.compiled) and source()==first_source,"recompiled first admission has a matching zero-write projection and no authority")
	# A synchronous Stop during the observable preview-completion audit must
	# keep Cancelled and its cleared overlay after the old callback returns.
	var preview_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_preview"')
	var preview_stop_armed := {"value":true}
	var stop_preview_audit := func() -> void:
		if preview_stop_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_preview"') > preview_count:
			preview_stop_armed.value = false
			session.stop("Owner cancelled during preview completion audit")
	panel.provider.traffic_changed.connect(stop_preview_audit)
	check(session.admit_proposal(local_packet(352,104),"preview-completion cancellation challenge").ok,"preview cancellation control admits only local typed geometry")
	await until(func() -> bool: return not session.busy(),"preview-completion Stop settles without a resurrected continuation")
	panel.provider.traffic_changed.disconnect(stop_preview_audit)
	for tick: int in 3: await process_frame
	check(not preview_stop_armed.value and session.workflow_state=="cancelled" and not session.overlay.enabled,"Stop in preview audit remains Cancelled with its prediction cleared")
	check(not session.compiled.is_empty() and not session.stale and source()==first_source,"cancelled preview retains reusable geometry without native writes")
	# A replacement proposal starts its own preview in that same observable
	# boundary; old completion must not paint or publish into the replacement.
	var replacement_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_preview"')
	var replacement_armed := {"value":true,"ok":false}
	var replacement := local_packet(384,104)
	replacement.title = "Replacement owns its own projection"
	var replace_preview_audit := func() -> void:
		if replacement_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_preview"') > replacement_count:
			replacement_armed.value = false
			replacement_armed.ok = session.admit_proposal(replacement,"explicit replacement during preview audit").ok
	panel.provider.traffic_changed.connect(replace_preview_audit)
	var before_replacement: int = session.proposal_generation
	check(session.admit_proposal(local_packet(352,120),"old preview replacement challenge").ok,"old preview begins before its explicit replacement")
	await until(func() -> bool: return not session.busy(),"replacement's own finite preview completes")
	panel.provider.traffic_changed.disconnect(replace_preview_audit)
	check(not replacement_armed.value and replacement_armed.ok and session.proposal_generation==before_replacement+2,"preview audit replacement keeps a distinct new admission generation")
	check(session.compiled.proposal.title==replacement.title and session.preview_result.proposal_digest==session.compiled.proposal_digest and session.preview.matches_compiled(session.compiled),"only the replacement's compiled input and projection are presented after the old callback retires")
	check(session.workflow_state=="construction_approval" and session.overlay.enabled and source()==first_source,"replacement preview awaits fresh approval with zero native changes")
	# Stop after actual native acknowledgement: never submit the second stage.
	if not await prepare_local(local_packet(272,16)): finish(); return
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"cancellation control finite plan reviews"): finish(); return
	var receipts_before: int = session.receipts.size()
	stop_after_receipt = true
	panel.executor.native_receipt.connect(native_receipt)
	check(session.approve_reviewed_plan(review.fingerprint).ok,"cancellation control explicitly approves its finite plan")
	await until(settled,"Stop after actual native acknowledgement retires sequence")
	panel.executor.native_receipt.disconnect(native_receipt)
	check(session.plan_sequence.snapshot().state=="revoked" and session.workflow_state=="cancelled","native cancellation retires the finite grant and reports cancelled")
	check(session.receipts.size()==receipts_before+1 and not session.receipts.back().verified,"interrupted construction retains only its unverified acknowledged prefix")
	var stopped := await observe(Rect2i(272,16,24,8))
	check(stopped.materials.count(58)==64 and stopped.materials.count(0)==128,"cancelled finite plan preserves first-stage native prefix and leaves later geometry untouched")
	# Plan operation mutation from a synchronous audit observer must be caught
	# after the one-shot grant is consumed, before any guarded submission.
	if not await prepare_local(local_packet(272,40)): finish(); return
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"mutation control reviews exact current plan"): finish(); return
	var approvals_before := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"')
	var mutation_armed := {"value":true}
	var pristine_mutation_proposal: Dictionary = session.compiled.proposal.duplicate(true)
	var mutation := func() -> void:
		if mutation_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"') > approvals_before:
			mutation_armed.value = false
			session.compiled.stages[0].operations[0].x0 += 1
	panel.provider.traffic_changed.connect(mutation)
	var before_mutation := source()
	check(session.approve_reviewed_plan(review.fingerprint).ok,"mutation control approval starts only its reviewed sequence")
	await until(func() -> bool: return not session.busy(),"mutated finite plan stops before native admission")
	panel.provider.traffic_changed.disconnect(mutation)
	check(not mutation_armed.value and source()==before_mutation and session.running_batch<0,"post-audit immutable plan check refuses changed geometry before any native write")
	check(session.plan_sequence.snapshot().state=="revoked","mutation retires all remaining finite authority")
	check(not session.preview.matches_compiled(session.compiled) and not session.review_remaining_plan().ok,"a fresh review cannot combine changed compiled geometry with an old material projection")
	session.approve_next()
	session.refresh_preview()
	check(source()==before_mutation and session.stale and not session.preview.active and session._last_refusal.code=="preview_commands_changed","ordinary approval and Refresh cannot bless changed executable input or write native material")
	check(session.correct_proposal(JSON.stringify(pristine_mutation_proposal)).ok,"explicit local typed-proposal revalidation recompiles the original geometry")
	if not await wait_preview(): finish(); return
	check(session.preview.matches_compiled(session.compiled) and not session.stale and source()==before_mutation,"safe recompilation restores a fresh matching zero-write projection before authority")
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"recompiled geometry receives a fresh finite review"): finish(); return
	check(session.approve_reviewed_plan(review.fingerprint).ok,"recovered geometry requires a separate fresh construction approval")
	await until(settled,"recompiled recovery completes actual guarded stages and readback")
	check(session.stage_index==2 and session.receipts.back().verified,"recovered projection verifies actual native material through the original construction path")
	var recovered := await observe(Rect2i(272,40,24,8))
	check(recovered.materials.count(58)==128 and recovered.materials.count(0)==64,"safe recovery installs the two original blocks rather than the audit-mutated footprint")
	# The retained individual-stage route obeys the same post-audit executable
	# projection identity; finite-plan authority is not its only safety fence.
	if not await prepare_local(local_packet(368,40)): finish(); return
	var individual_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"')
	var individual_armed := {"value":true}
	var individual_mutation := func() -> void:
		if individual_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"') > individual_count:
			individual_armed.value = false
			session.compiled.stages[0].operations[0].x0 += 1
	panel.provider.traffic_changed.connect(individual_mutation)
	var individual_source := source()
	var individual_batch: int = panel.executor.batch_sequence
	view.approve_button.pressed.emit()
	panel.provider.traffic_changed.disconnect(individual_mutation)
	check(not individual_armed.value and session.stale and panel.executor.batch_sequence==individual_batch and source()==individual_source,"individual-stage post-audit guard refuses changed commands before any native submission")
	# Equal material hashes cannot authorize a cursor change after review.
	panel.focus_selection(Rect2i(0,0,192,160))
	var zero_change := packet([block(32,128,8,8)],"Zero-change cursor control")
	zero_change.stages.append({"id":"same","title":"Same installed material","depends_on":["structure"],"operations":[block(32,128,8,8)]})
	if not await prepare_local(zero_change): finish(); return
	check(session.preview_result.predicted_changed==0,"cursor control uses two genuinely zero-change native projections")
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"zero-change sequence has a valid finite review"): finish(); return
	var cursor_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"')
	var cursor_armed := {"value":true}
	var cursor_mutation := func() -> void:
		if cursor_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"') > cursor_count:
			cursor_armed.value = false
			session.stage_index += 1
	panel.provider.traffic_changed.connect(cursor_mutation)
	var prior_batch: int = panel.executor.batch_sequence
	check(session.approve_reviewed_plan(review.fingerprint).ok,"zero-change cursor control approves its exact initial order")
	await until(func() -> bool: return not session.busy(),"changed stage cursor retires before admission")
	panel.provider.traffic_changed.disconnect(cursor_mutation)
	check(not cursor_armed.value and panel.executor.batch_sequence==prior_batch,"exact admission fingerprint rejects a changed cursor even when projected materials are identical")
	# Revoke-only observers do not change the source or session generation.
	if not await prepare_local(zero_change): finish(); return
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"revoke-only control prepares a fresh review"): finish(); return
	var revoke_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"')
	var revoke_armed := {"value":true}
	var revoke_only := func() -> void:
		if revoke_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_stage_approval"') > revoke_count:
			revoke_armed.value = false
			session.plan_sequence.revoke("Independent audit observer retired this grant")
	panel.provider.traffic_changed.connect(revoke_only)
	prior_batch = panel.executor.batch_sequence
	var revoke_source := source()
	var revoke_generation: int = session.generation
	check(session.approve_reviewed_plan(review.fingerprint).ok,"revoke-only control schedules the reviewed plan")
	await until(func() -> bool: return not session.busy(),"revoke-only callback retires before native admission")
	panel.provider.traffic_changed.disconnect(revoke_only)
	check(not revoke_armed.value and session.generation==revoke_generation and source()==revoke_source,"revoke-only challenge changes no generation or native source")
	check(panel.executor.batch_sequence==prior_batch and session.running_batch<0,"post-audit active/deadline check prevents execution after grant-only revocation")
	# A real source edit queued after a verified receipt prevents later stages.
	panel.focus_selection(Rect2i(256,0,192,160))
	if not await prepare_local(local_packet(304,64)): finish(); return
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"real source-drift control reviews finite plan"): finish(); return
	var results_before := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_verified_result"')
	var drift_armed := {"value":true,"queued":false}
	var drift_batch_before: int = panel.executor.batch_sequence
	var drift_receipt_before: int = session.receipts.size()
	var real_drift := func() -> void:
		if drift_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_verified_result"') > results_before:
			drift_armed.value = false
			drift_armed.queued = main.simulation_worker.queue_emit_disc(420,100,0,58)
	panel.provider.traffic_changed.connect(real_drift)
	check(session.approve_reviewed_plan(review.fingerprint).ok,"source-drift control explicitly approves the reviewed sequence")
	# Native paint completion and the Art session's next poll are separate frame
	# consumers. A process_frame waiter can observe the completed edit before
	# Art has retired its old source. Wait for both original requirements; the
	# bounded wait still fails if the session never observes the source change.
	await until(func() -> bool: return settled() and session.stale,"real source change retires the finite remainder")
	panel.provider.traffic_changed.disconnect(real_drift)
	var drift_retired: bool = not drift_armed.value and drift_armed.queued and session.stale and not session.plan_sequence.snapshot().active
	if not drift_retired:
		print("ART_WORKFLOW_DRIFT_STATE ",JSON.stringify({"armed":drift_armed,"stale":session.stale,"sequence":session.plan_sequence.snapshot(),
			"phase":session.workflow_state,"status":session.status,"actual_source":source(),"expected_source":session.execution_context.get("source",{}),"last_refusal":session._last_refusal}))
	check(drift_retired,"actual native source drift retires remaining finite authority")
	check(view.notice.text.contains("Readback: not verified"),"real source drift retires current-source proof while preserving the verified prefix receipt")
	check(session.stage_index==1 and panel.executor.batch_sequence==drift_batch_before+1,"competing human authoring admits no successor native Art batch")
	check(session.receipts.size()==mini(drift_receipt_before+1,session.MAX_RECEIPTS) and session.receipts.back().verified and session.receipts.back().stage=="structure","competing human authoring preserves the acknowledged verified prefix as historical evidence")
	var future_cells := await observe(Rect2i(320,64,8,8))
	check(future_cells.materials.count(0)==64,"native source drift leaves the second planned stage entirely untouched")
	var drift_cell := await observe(Rect2i(420,100,1,1))
	check(drift_cell.materials[0]==58,"source-drift challenge used an actual acknowledged native edit")
	check(not session.show_stage_prediction(1,session.proposal_generation).ok and not session.overlay.enabled,"a genuine source change prevents stale stage projections from being presented as current")
	# Stop inside a multi-chunk stage, not merely between complete stages.
	var partial_plan := packet([block(264,8,160,120)],"Finite interrupted large-stage control")
	partial_plan.stages.append({"id":"after_partial","title":"Must remain untouched","depends_on":["structure"],"operations":[block(432,132,8,8)]})
	if not await prepare_local(partial_plan): finish(); return
	var predicted_first: int = session.preview_result.stages[0].predicted_changed
	var occupied_before: int = session.proposal_context._capture.materials.count(58)
	check(predicted_first>4096,"partial control contains genuine multi-chunk native work")
	review = session.review_remaining_plan()
	if not check(review.get("ok",false),"partial native stage receives a finite review"): finish(); return
	var partial_receipts: int = session.receipts.size()
	stop_after_receipt = true
	panel.executor.native_receipt.connect(native_receipt)
	check(session.approve_reviewed_plan(review.fingerprint).ok,"partial native stage receives explicit finite-plan approval")
	await until(settled,"Stop inside large native stage retires pending geometry")
	panel.executor.native_receipt.disconnect(native_receipt)
	var prefix: Dictionary = session.receipts.back()
	check(session.receipts.size()==partial_receipts+1 and int(prefix.changed)>0 and int(prefix.changed)<predicted_first,"finite plan retains one genuine partial acknowledged stage, not the full predicted result")
	check(not prefix.verified and session.stage_index==0 and session.plan_sequence.snapshot().state=="revoked","partial execution never satisfies a dependency or retains remaining approval")
	var partial_readback := await observe(Rect2i(256,0,192,160))
	check(partial_readback.materials.count(58)-occupied_before==int(prefix.changed),"independent native readback matches the acknowledged partial cell count")
	var untouched := await observe(Rect2i(432,132,8,8))
	check(untouched.materials.count(0)==64,"interrupted first stage never begins the later finite stage")
	view.set_workflow_mode("structured")
	check(not view.plan_review_button.visible,"Structured retains deliberate per-stage presentation")
	# Owner first-use route through the real Offline examples control, not
	# manual fixture admission: example -> save -> review -> approve -> verify.
	check(view.workflow_picker.is_visible_in_tree() and not view.workflow_picker.disabled,"owner-menu workflow selector is actually visible and enabled")
	view.workflow_picker.select(1)
	view.workflow_picker.item_selected.emit(1)
	var menu_region := Rect2i(512,0,192,160)
	var world_extent: Vector2i = wb.paint_editor.art_context_state().extent
	if not check(Rect2i(Vector2i.ZERO,world_extent).encloses(menu_region),"owner-menu fixture fits a fresh bounded native region"): finish(); return
	panel.focus_selection(menu_region)
	# Frame the actual specimen with the existing presentation-only camera API.
	# Selecting an authorization region does not itself pan the Workbench camera.
	var framing_source := source()
	wb._set_view(Vector2(menu_region.position)-Vector2(16,0),Vector2i(480,270))
	await process_frame
	check(source()==framing_source and panel.rectangle(panel.fields)==menu_region,"specimen framing changes neither native source nor the selected authorization region")
	check(Rect2i(Vector2i(main.camera_origin),main.current_view_size).encloses(menu_region),"actual camera frames the complete owner-menu specimen for graphical inspection")
	var menu_index := -1
	for index: int in view.examples.item_count:
		if str(view.examples.get_item_metadata(index))=="revised_arcology": menu_index = index
	if not check(menu_index>0 and view.examples.get_item_text(menu_index)=="Terraced arcology study","owner-menu route discovers the shipped Terraced arcology example"): finish(); return
	check(view.examples.is_visible_in_tree() and not view.examples.disabled,"Offline examples selector is visible and enabled for the owner")
	var menu_source := source()
	var menu_generation: int = session.proposal_generation
	view.examples.select(menu_index)
	view.examples.item_selected.emit(menu_index)
	await until(func() -> bool: return not session.busy(),"actual Offline examples control captures and previews the arcology")
	if not check(session.compiled.proposal.title=="Terraced arcology study" and session.proposal_generation==menu_generation+1 and session.preview_result.ok,"actual menu selection admits its own three-stage zero-write proposal"): finish(); return
	check(session.compiled.stages.size()==3 and session.compiled.proposal.region==[512,0,192,160],"menu proposal retains its selected native region and ordered three-stage plan")
	check(source()==menu_source and dispatches==0 and not server.is_connection_available(),"example discovery, capture and preview create zero native writes and zero model traffic")
	view.notebook_button.pressed.emit()
	view.notebook_name.text = "Terraced arcology owner-route geometry"
	check(view.notebook_save.is_visible_in_tree() and not view.notebook_save.disabled,"owner-menu notebook Save control is visible and enabled")
	view.notebook_save.pressed.emit()
	var menu_saved: Dictionary = session.notebook.read()
	var menu_entry := ""
	for entry: Dictionary in menu_saved.get("entries",[]):
		if str(entry.label)=="Terraced arcology owner-route geometry": menu_entry = str(entry.id)
	if not menu_saved.ok or menu_entry.is_empty():
		var failed_labels: Array[String] = []
		for entry: Dictionary in menu_saved.get("entries",[]): failed_labels.append(str(entry.label))
		print("ART_NOTEBOOK_SAVE_STATE ",JSON.stringify({"read_error":menu_saved.get("error",""),"message":view.notebook_message.text,
			"save_disabled":view.notebook_save.disabled,"displayed_digest":view._displayed_digest,"current_digest":session.compiled.proposal_digest,
			"entry_labels":failed_labels}))
	check(menu_saved.ok and not menu_entry.is_empty() and source()==menu_source,"actual Save displayed proposal control stores reusable arcology geometry before construction")
	view.notebook_dialog.get_ok_button().pressed.emit()
	check(view.plan_review_button.is_visible_in_tree() and not view.plan_review_button.disabled,"owner-menu finite review control is visible and enabled")
	view.plan_review_button.pressed.emit()
	check(view.plan_dialog.visible and session.plan_sequence.snapshot().state=="reviewed" and source()==menu_source,"actual remaining-plan review presents the example without native authority")
	check(view.plan_review_text.text.contains("Build three receding terraces") and view.plan_review_text.text.contains("Connect terraces with visible supports") and view.plan_review_text.text.contains("Give the upper tier a distinct profile"),"first-use finite review shows all three meaningful arcology stage titles")
	await frame("05-art-menu-arcology-review")
	var menu_receipts: int = session.receipts.size()
	check(view.plan_dialog.get_ok_button().is_visible_in_tree() and not view.plan_dialog.get_ok_button().disabled,"owner-menu finite approval is a visible enabled confirmation control")
	view.plan_dialog.get_ok_button().pressed.emit()
	check(session.plan_sequence.snapshot().active and session.running_batch<0,"actual finite-dialog confirmation grants only its bounded remaining arcology plan")
	await until(settled,"actual-menu arcology completes three guarded stages and native readbacks")
	check(session.stage_index==3 and session.plan_sequence.snapshot().state=="completed" and session.receipts.size()==menu_receipts+3,"actual first-use route retains three separate completed native receipts")
	var menu_stage_ids: Array[String] = []
	for index: int in range(menu_receipts,session.receipts.size()):
		var receipt: Dictionary = session.receipts[index]
		menu_stage_ids.append(str(receipt.stage))
		check(receipt.verified and int(receipt.get("excluded",-1))==0 and int(receipt.get("refused",-1))==0,"each actual-menu arcology stage has independent native verification")
	check(menu_stage_ids==["terraces","supports","crown"],"native receipts preserve the menu proposal's actual ordered stage identities")
	var menu_installed := await observe(menu_region)
	var menu_hash := Context.hash_materials(menu_installed.materials)
	check(menu_hash==session.preview_result.predicted_materials_sha256 and view.notice.text.contains("Readback: verified"),"actual menu geometry matches the complete preview and reports current-source verification")
	check(view.preview_caption.text.contains("All 3 native stages verified") and not view.preview_caption.text.contains("during native construction") and view.notice.text.contains("Preview: original prediction retained") and not session.overlay.enabled,"actual verified menu result labels its retained original prediction without restoring an overlay or an execution-only note")
	var menu_changes: Array[int] = []
	var menu_total_changed := 0
	for index: int in range(menu_receipts,session.receipts.size()):
		menu_changes.append(int(session.receipts[index].changed))
		menu_total_changed += int(session.receipts[index].changed)
	owner_menu_result = {"menu_label":"Terraced arcology study","id":"revised_arcology","region":[512,0,192,160],
		"stage_ids":menu_stage_ids.duplicate(),"verified_receipts":session.receipts.size()-menu_receipts,"material_sha256":menu_hash,
		"changed_by_stage":menu_changes,"total_acknowledged_changed":menu_total_changed,"model_requests":dispatches,
		"evidence_kind":"actual shipped control signals, native capture, native admissions and per-stage readback; no model inference"}
	var checked_passages := 0
	for guard: Rect2i in session.proposal_policy.protected:
		var inside := menu_region.intersection(guard)
		if inside.has_area():
			checked_passages += 1
			var passage := await observe(inside)
			check(passage.materials.count(0)==passage.materials.size(),"actual menu construction leaves its declared protected passage empty")
	check(checked_passages>0,"actual owner-menu proposal supplies at least one in-region protected passage for readback")
	owner_menu_result.protected_regions_checked = checked_passages
	if DisplayServer.get_name() != "headless":
		# Move only the existing floating window for the evidence portrait.
		# The prior review frame keeps its ordinary workflow presentation.
		var verified_pose: Vector2i = panel.position
		var verified_camera: Vector2 = main.camera_origin
		var verified_view: Vector2i = main.current_view_size
		var verified_region: Rect2i = panel.rectangle(panel.fields)
		var verified_source := source()
		var frame_bounds := Rect2i(Vector2i.ZERO,Vector2i(root.get_visible_rect().size))
		panel.position = Vector2i(maxi(0,frame_bounds.size.x-panel.size.x-16),clampi(verified_pose.y,0,maxi(0,frame_bounds.size.y-panel.size.y)))
		await process_frame
		check(frame_bounds.encloses(Rect2i(panel.position,panel.size)),"verified evidence window stays inside the current root bounds")
		await frame("06-art-menu-arcology-verified")
		panel.position = verified_pose
		await process_frame
		check(panel.position==verified_pose and main.camera_origin==verified_camera and main.current_view_size==verified_view and panel.rectangle(panel.fields)==verified_region and source()==verified_source,"verified evidence window pose restores without changing camera, authorization region or native source")
		if captured_frames.has("06-art-menu-arcology-verified.png"):
			owner_menu_result.verified_frame_caption = "Art window repositioned to the right to expose verified native geometry, then restored; camera, authorization region and native source unchanged."
	view.undo_button.pressed.emit()
	await until(settled,"owner-menu final-stage Undo retires")
	var menu_undo := await observe(menu_region)
	check(Context.hash_materials(menu_undo.materials)==session.preview_result.stages[2].before_materials_sha256,"owner-menu Undo restores the actual plane preceding the crown stage")
	view.redo_button.pressed.emit()
	await until(settled,"owner-menu final-stage Redo retires")
	var menu_redo := await observe(menu_region)
	check(Context.hash_materials(menu_redo.materials)==menu_hash,"owner-menu Redo restores the exact arcology material plane")
	view.notebook_button.pressed.emit()
	var saved_index := -1
	for index: int in view._notebook_entries.size():
		if str(view._notebook_entries[index].id)==menu_entry: saved_index = index
	if not check(saved_index>=0,"owner-menu saved arcology remains discoverable beside other notebook entries"): finish(); return
	view.notebook_list.select(saved_index)
	view.notebook_list.item_selected.emit(saved_index)
	view.notebook_alignment.select(0)
	var menu_reuse_source := source()
	check(view.notebook_reuse.is_visible_in_tree() and not view.notebook_reuse.disabled,"owner-menu notebook Reuse control is visible and enabled")
	view.notebook_reuse.pressed.emit()
	await until(func() -> bool: return not session.busy(),"actual notebook Reuse control observes and previews the installed arcology")
	check(session.stage_index==0 and session.preview_result.ok and session.preview_result.predicted_changed==0 and source()==menu_reuse_source,"owner-menu saved reuse is a fresh zero-change proposal with no native write")
	check(view._proposal.native_results.is_empty() and not session.plan_sequence.snapshot().active and view.notice.text.contains("Readback: not verified"),"actual notebook control restores neither former receipt proof nor native approval")
	view.notebook_dialog.get_ok_button().pressed.emit()
	check(dispatches==0 and session.model_request_count==0 and not server.is_connection_available(),"all notebook and sequence recovery paths used zero model requests and zero HTTP")
	server.stop()
	finish()

func finish() -> void:
	print("ART_WORKFLOW_EXTENSION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"model_requests":dispatches,"final_material_sha256":final_material_hash,"owner_first_use":owner_menu_result,
		"final_material_scope":"Relay Nine finite-plan completion, before independent history/reuse/cancellation/mutation controls",
		"frames":captured_frames,"display":DisplayServer.get_name(),"evidence_kind":"actual native Workbench; deterministic local typed proposals; no model transport"}))
	if main!=null: main.queue_free(); await process_frame
	quit(0 if failures.is_empty() else 1)
