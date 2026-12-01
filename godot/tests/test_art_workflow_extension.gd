extends "res://tests/test_art_collaboration_session.gd"
## Real native notebook reuse and finite-plan approvals; no model transport.
const Relay = preload("res://tests/support/art_relay_nine_fixture.gd")
const Notebook = preload("res://scripts/art_proposal_notebook.gd")
var captured_frames: Array[String] = []
var final_material_hash := ""
var dispatches := 0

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
	check(view.plan_review_button.visible and not view.plan_review_button.disabled,"Guided exposes finite plan review beside the current proposal")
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
	var raw_saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(session.notebook.path))
	check(raw_saved.keys().size()==2 and raw_saved.entries[0].keys().size()==4,"persisted notebook envelope has no capture, receipt or permission fields")
	check(not raw_saved.entries[0].proposal.has("source") and not raw_saved.entries[0].proposal.has("policy_digest") and not raw_saved.entries[0].proposal.has("approval"),"saved payload cannot restore native or external authority")
	check(source()==initial_source and dispatches==0 and not server.is_connection_available(),"saving and opening notebook cause zero native writes and zero HTTP")
	await frame("01-art-notebook")
	view.notebook_dialog.hide()
	check(not session.approve_reviewed_plan("unreviewed").ok and source()==initial_source,"finite plan cannot be approved without a matching explicit review")
	view.plan_review_button.pressed.emit()
	check(view.plan_dialog.visible and session.plan_sequence.snapshot().state=="reviewed","plan review is visible and not yet authorized")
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
	view.redo_button.pressed.emit()
	await until(settled,"finite-plan last stage Redo completes")
	var restored := await observe(Rect2i(0,0,192,160))
	check(Context.hash_materials(restored.materials)==final_material_hash,"native Redo restores the exact verified finite-plan geometry")
	var before_reuse := source()
	check(session.reuse_notebook_proposal(entry_id).ok,"saved geometry starts a fresh local native capture")
	await until(func() -> bool: return not session.busy(),"saved geometry fresh admission and preview complete")
	check(session.proposal_context.digest!=initial_capture and session.compiled.source==before_reuse,"notebook reuse binds a new actual source rather than restoring old capture identity")
	check(session.stage_index==0 and session.preview_result.ok and session.preview_result.predicted_changed==0,"already-installed geometry is an unapproved zero-change proposal")
	check(not session.plan_sequence.snapshot().active and view._proposal.native_results.is_empty(),"same-geometry reuse restores no grant and shows no prior admission's receipts as current proof")
	check(source()==before_reuse and dispatches==0,"fresh notebook admission and zero-write preview do not construct or call a model")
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
	var real_drift := func() -> void:
		if drift_armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_verified_result"') > results_before:
			drift_armed.value = false
			drift_armed.queued = main.simulation_worker.queue_emit_disc(420,100,0,58)
	panel.provider.traffic_changed.connect(real_drift)
	check(session.approve_reviewed_plan(review.fingerprint).ok,"source-drift control explicitly approves the reviewed sequence")
	await until(settled,"real source change retires the finite remainder")
	panel.provider.traffic_changed.disconnect(real_drift)
	check(not drift_armed.value and drift_armed.queued and session.stale and not session.plan_sequence.snapshot().active,"actual native source drift retires remaining finite authority")
	var future_cells := await observe(Rect2i(320,64,8,8))
	check(future_cells.materials.count(0)==64,"native source drift leaves the second planned stage entirely untouched")
	var drift_cell := await observe(Rect2i(420,100,1,1))
	check(drift_cell.materials[0]==58,"source-drift challenge used an actual acknowledged native edit")
	view.set_workflow_mode("structured")
	check(not view.plan_review_button.visible,"Structured retains deliberate per-stage presentation")
	check(dispatches==0 and session.model_request_count==0 and not server.is_connection_available(),"all notebook and sequence recovery paths used zero model requests and zero HTTP")
	server.stop()
	finish()

func finish() -> void:
	print("ART_WORKFLOW_EXTENSION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"model_requests":dispatches,"final_material_sha256":final_material_hash,
		"final_material_scope":"Relay Nine finite-plan completion, before independent history/reuse/cancellation/mutation controls",
		"frames":captured_frames,"display":DisplayServer.get_name(),"evidence_kind":"actual native Workbench; deterministic local typed proposals; no model transport"}))
	if main!=null: main.queue_free(); await process_frame
	quit(0 if failures.is_empty() else 1)
