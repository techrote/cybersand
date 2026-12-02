extends "res://tests/test_art_collaboration_session.gd"
## Real mounted Workbench + one explicitly authorized mocked loopback response.
## Every constructor and history operation uses the existing native owners.
const Relay = preload("res://tests/support/art_relay_nine_fixture.gd")
const PreviewProbe = preload("res://scripts/art_authoring_preview.gd")
var final_material_hash := ""
var captured_frames: Array[String] = []

func frame(name: String, tab: int = 2) -> void:
	var directory := OS.get_environment("WB_ART_WORKFLOW_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(directory)
	panel.show_collaboration(true)
	panel.collaboration_workspace.tabs.current_tab = tab
	panel.show()
	for tick: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path := directory.path_join(name+".png")
	if check(root.get_texture().get_image().save_png(path)==OK,"graphical workflow frame "+name): captured_frames.append(name+".png")

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if not await until(func() -> bool: return not wb.applied.is_empty() and not wb.busy() and main.pending_microscenario_apply.is_empty(),"Relay Nine native Workbench ready"): finish(); return
	panel = wb._ensure_art_batches()
	session = panel.collaboration
	panel.provider.finished.connect(func(_id: int,_text: String,_response: Dictionary,_error: String) -> void: ordinary_completions += 1)
	wb.open_art_batches()
	panel.show_collaboration(true)
	panel.focus_selection(Rect2i(0,0,192,160))
	var view: Control = panel.collaboration_workspace
	var brief: Dictionary = session.brief.duplicate(true)
	brief.palette = [58]
	brief.preserve = [[0,144,192,16]]
	check(session.apply_brief(brief),"owner scoped Hard Wall brief with protected lower passage")
	var original := source()
	var server := listener()
	options.native = false
	options.knowledge = false
	await inspect()
	check(not session.context.wire_model.has("material_distribution"),"omitted native observations are disclosed while private capture remains")
	check(session.context.disclosure.model == panel.model.text and session.context.disclosure.endpoint == panel.endpoint.text,"review identifies exact endpoint and model")
	var unauthorized := options.duplicate(true)
	unauthorized.inspected_digest = session.context.disclosure_digest
	session.request("propose","Relay Nine",session.brief,unauthorized)
	check(panel.provider.serial==0 and not server.is_connection_available(),"unauthorized loopback request emits zero HTTP")
	unauthorized.external_authorized = true
	unauthorized.inspected_digest = "wrong-digest"
	session.request("propose","Relay Nine",session.brief,unauthorized)
	check(panel.provider.serial==0 and not server.is_connection_available(),"wrong disclosure digest emits zero HTTP")
	view.context_cancel.pressed.emit()
	check(http_requests==0 and not server.is_connection_available() and source()==original and not view._disclosure_ready,"cancelled disclosure emits no HTTP and clears its one-shot action")
	await inspect()
	var reusable := Relay.proposal(false)
	reusable.title = "Reusable local seed before cancelled dispatch"
	check(session.admit_proposal(reusable,"explicit local specimen seed").ok,"reusable seed admitted without HTTP")
	if not await wait_preview(): finish(); return
	var retained_id: String = session.compiled.proposal_digest
	await inspect()
	var authorization_count := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_disclosure_authorized"')
	var armed := {"value":true}
	var cancel_during_authorization := func() -> void:
		if armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_disclosure_authorized"') > authorization_count:
			armed.value = false
			session.stop("Owner cancelled synchronously at disclosure authorization")
	panel.provider.traffic_changed.connect(cancel_during_authorization)
	view.prompt.text = "This authorization is cancelled before dispatch."
	view.send_button.pressed.emit()
	panel.provider.traffic_changed.disconnect(cancel_during_authorization)
	check(not armed.value and not session.busy() and not panel.provider.active and not server.is_connection_available(),"Stop during authorization audit leaves zero HTTP and no stuck request")
	check(session.compiled.proposal_digest==retained_id and not session.stale,"pre-dispatch cancellation preserves the reusable proposal")
	await inspect()
	view.mode.select(1)
	view.mode.item_selected.emit(1)
	view.prompt.text = "Propose Relay Nine at three architectural levels."
	var transport := {"finished":false}
	var dispatch_serial: int = panel.provider.serial
	serve.call_deferred(server,JSON.stringify(Relay.proposal()),transport)
	view.send_button.pressed.emit()
	view.send_button.pressed.emit()
	await until(func() -> bool: return transport.finished and not session.busy() and not panel.provider.active,"one explicitly authorized response and preview complete",20000)
	check(http_requests==1 and panel.provider.serial==dispatch_serial+1 and session.model_request_count==1,"duplicate click cannot dispatch a second request")
	check(ordinary_completions==0 and not session.compiled.is_empty(),"only proposal consumer admits the mocked response")
	if session.compiled.is_empty(): finish(); return
	check(source()==original and bool(session.preview_result.zero_native_writes),"conversation, admission and preview produce no native writes")
	check(session.preview_result.geometry_ok and not session.preview_result.ok and session.preview_result.conflict_count==0,"harmless uncertainty is distinguished from a hard native conflict")
	check(view.tabs.current_tab==2 and not view.proposal_navigation.disabled and not view.resolve_button.disabled,"admitted proposal and its recovery action are conspicuous")
	check(not view._disclosure_ready and view.send_button.text=="Review context","automatic proposal disclosure refresh never pretends its new context was reviewed")
	await frame("01-relay-questions")
	var proposal_id: String = session.compiled.proposal_digest
	var captured_id: String = session.proposal_context.digest
	options.native = true
	options.knowledge = true
	await inspect()
	check(session.context.wire_model.has("material_distribution"),"new request can include native observations")
	check(session.context.digest!=captured_id and session.compiled.proposal_digest==proposal_id and session.proposal_context.digest==captured_id,"reinspection changes disclosure but preserves admitted geometry and capture")
	var old_coupling := PreviewProbe.new()
	check(not old_coupling.configure(session.compiled,session.context) and old_coupling.result.identity_differences.context,"old exact-digest coupling is reproducible with diagnostic identity differences")
	session.refresh_preview()
	await until(func() -> bool: return not session.preview.active,"proposal-bound refreshed preview completes")
	check(session.preview_result.geometry_ok and source()==original,"proposal-bound capture permits benign reinspection without native writes")
	view.resolve_button.pressed.emit()
	if not await wait_preview(): finish(); return
	check(not session.compiled.requires_resolution and session.compiled.proposal.assumptions.has("Actor traversal has not been evaluated."),"explicit owner disposition preserves uncertainty as an assumption, never a native fact")
	check(http_requests==1 and source()==original,"local question resolution requests no inference and approves no construction")
	var valid_id: String = session.compiled.proposal_digest
	var invalid := Relay.proposal(false)
	invalid.stages[1].operations[0].material = 999
	check(not session.correct_proposal(JSON.stringify(invalid)).ok,"invalid local material correction refuses")
	check(session.compiled.proposal_digest==valid_id and view.recovery_label.text.contains("piers") and view.recovery_label.text.contains("999"),"invalid correction identifies stage/material and retains valid proposal")
	check(session.correct_proposal(JSON.stringify(Relay.proposal(false))).ok,"bounded local correction recovers without another model request")
	if not await wait_preview(): finish(); return
	view.stage_toggle.button_pressed = true
	view.stages.select(1)
	view.stages.item_selected.emit(1)
	session._publish()
	check(view.stages.get_selected_items()==PackedInt32Array([1]) and view._selected_stage_id=="piers","status updates retain selected stage")
	view.revision_history.select(1)
	view.revision_history.item_selected.emit(1)
	var historical_title: String = view.proposal_title.text
	session._publish()
	check(view.revision_history.selected==1 and view.proposal_title.text==historical_title and view.approve_button.disabled,"status updates retain read-only historical revision")
	view.revision_history.select(0)
	view.revision_history.item_selected.emit(0)
	for stage: int in 3:
		check(not view.approve_button.disabled,"next stage has an obvious explicit construction approval")
		view.approve_button.pressed.emit()
		await until(settled,"separate native stage and readback finish")
		check(session.stage_index==stage+1 and session.receipts.back().verified,"stage %d verified from actual native material readback" % (stage+1))
		check(http_requests==1,"stage continuation never calls a model")
		check(not view._disclosure_ready,"automatic native-result disclosure refresh requires a new explicit review")
		if stage == 0:
			view.send_button.pressed.emit()
			await until(func() -> bool: return not session.busy(),"future request review after stage 1 finishes")
			check(http_requests==1 and view.tabs.current_tab==3 and view._disclosure_ready,"first future-request click reviews updated context without HTTP")
			view.proposal_navigation.pressed.emit()
			check(not session.stale and session.stage_index==1,"benign context preparation preserves verified continuation")
	var built := await observe(Rect2i(0,0,192,160))
	final_material_hash = Context.hash_materials(built.materials)
	check(final_material_hash==session.preview_result.predicted_materials_sha256 and session.workflow_state=="verified","whole three-stage native result equals prediction and is explicitly verified")
	await frame("02-relay-verified-expanded")
	panel.size = Vector2i(640,520)
	await frame("03-relay-verified-compact")
	view.undo_button.pressed.emit()
	await until(settled,"visible Undo completes through existing history")
	var undone := await observe(Rect2i(48,24,80,8))
	check(undone.materials.count(0)==640,"Undo removes final-stage native roof")
	view.redo_button.pressed.emit()
	await until(settled,"visible Redo completes through existing history")
	var restored := await observe(Rect2i(0,0,192,160))
	check(Context.hash_materials(restored.materials)==final_material_hash,"Redo restores exact completed native geometry")
	options.recent = false
	await inspect()
	check(not session.context.wire_model.has("recent_acknowledged_decisions") and session.context.wire_receipts.is_empty() and session._wire_context.is_empty(),"Session decisions OFF omits actual decisions, conversation and receipts from the wire")
	var conflict := packet([block(8,148,8,4)],"Protected passage conflict")
	check(session.admit_proposal(conflict).ok,"hard conflict remains inspectable")
	await until(func() -> bool: return not session.preview.active,"hard conflict preview finishes")
	var before_conflict := source()
	check(not session.preview_result.ok and not session.preview_result.geometry_ok and session.preview_result.conflict_count==32,"protected region remains a hard native conflict")
	check(not session.resolve_questions_as_assumptions().ok,"owner uncertainty action cannot dismiss a native conflict")
	session.approve_next()
	check(source()==before_conflict and session.running_batch<0,"hard conflict causes zero native writes")
	var drift_control := packet([block(160,16,8,8)],"Two-stage fresh-source control")
	drift_control.stages.append({"id":"continuation","title":"Must refuse after external drift","depends_on":["structure"],"operations":[block(160,32,8,8)]})
	check(session.admit_proposal(drift_control).ok,"fresh source control admits")
	if not await wait_preview(): finish(); return
	session.approve_next()
	await until(settled,"drift control first stage completes with native readback")
	check(session.stage_index==1 and session.receipts.back().verified,"drift challenge begins with one verified stage and a pending continuation")
	var before_edit := source()
	check(main.simulation_worker.queue_emit_disc(180,120,0,58),"ordinary native source modification admitted")
	await until(func() -> bool: return source()!=before_edit and session.stale,"real source drift invalidates the reusable proposal")
	var after_edit := source()
	var original_capture_id: String = session.proposal_context.digest
	await inspect()
	check(session.context.source==after_edit and session.stale and session.proposal_context.digest==original_capture_id,"fresh context after real source drift cannot rebind or revive the old proposal")
	session.refresh_preview()
	session.approve_next()
	check(session.running_batch<0 and source()==after_edit,"stale proposal cannot acquire construction authority")
	var unbuilt := await observe(Rect2i(160,32,8,8))
	check(unbuilt.materials.count(0)==64,"pending stage stays entirely untouched after stale-source reinspection")
	var audit := FileAccess.get_file_as_string(panel.provider.log_path)
	check(audit.contains("collaboration_refusal") and audit.contains("disclosure_not_authorized") and audit.contains("proposal_compile"),"session traffic records actionable safe refusal codes")
	check(http_requests==1 and ordinary_completions==0,"entire recovery specimen used exactly one mocked HTTP and no ordinary paint consumer")
	finish()

func finish() -> void:
	print("ART_WORKFLOW_RECOVERY_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"http_requests":http_requests,
		"model_calls":0,"ordinary_completions":ordinary_completions,"final_material_sha256":final_material_hash,
		"final_material_scope":"Relay Nine region at verified completion, before separate history/conflict/drift controls",
		"frames":captured_frames,"display":DisplayServer.get_name(),"evidence_kind":"actual native Workbench, one explicitly authorized deterministic loopback response"}))
	if main!=null: main.queue_free(); await process_frame
	quit(0 if failures.is_empty() else 1)
