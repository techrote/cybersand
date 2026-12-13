extends "res://tests/test_art_collaboration_session.gd"
## Independent challenge of synchronous session-audit cancellation. Reuses the
## retained real Workbench/native/loopback apparatus, not a second fake executor.
var independent_requests := 0

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if not await until(func() -> bool: return not wb.applied.is_empty() and not wb.busy() and main.pending_microscenario_apply.is_empty(), "ordinary native Workbench ready"):
		finish(); return
	panel = wb._ensure_art_batches()
	session = panel.collaboration
	panel.provider.finished.connect(func(_id: int, _text: String, _response: Dictionary, _error: String) -> void: ordinary_completions += 1)
	panel.provider.request_started.connect(func(_id: int, _offset: int) -> void: independent_requests += 1)
	wb.open_art_batches()
	panel.show_collaboration(true)
	panel.focus_selection(Rect2i(0,0,128,128))
	var brief: Dictionary = session.brief.duplicate(true)
	brief.palette = [58]
	check(session.apply_brief(brief), "bounded owner policy applies")
	var server := listener()
	if not await inspect(): server.stop(); finish(); return
	check(session.admit_proposal(packet([block(8,8,8,4)]), "independent retained proposal").get("ok",false), "reusable local proposal admitted")
	if not await wait_preview(): server.stop(); finish(); return
	var original_digest: String = session.compiled.proposal_digest
	var original_source := source()
	# Preparation must not take construction custody away from this proposal.
	if not await inspect(): server.stop(); finish(); return
	var authorizations_before := FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_disclosure_authorized"')
	var armed := {"value":true, "stopped":false}
	var stop_at_disclosure := func() -> void:
		if armed.value and FileAccess.get_file_as_string(panel.provider.log_path).count('"kind":"collaboration_disclosure_authorized"') > authorizations_before:
			armed.value = false
			armed.stopped = true
			panel.stop_all("Independent owner Stop during disclosure approval audit")
	panel.provider.traffic_changed.connect(stop_at_disclosure)
	var authorized := options.duplicate(true)
	authorized.external_authorized = true
	authorized.inspected_digest = session.context.disclosure_digest
	var requests_before := independent_requests
	session.request("propose", "This explicitly approved request is cancelled during its audit.", session.brief, authorized)
	panel.provider.traffic_changed.disconnect(stop_at_disclosure)
	for _frame: int in 6: await process_frame
	check(armed.stopped, "synchronous disclosure observer actually called ordinary Stop")
	check(independent_requests == requests_before and session.model_request_count == 0 and not panel.provider.active and not server.is_connection_available(), "Stop during approval reaches zero provider dispatch and zero HTTP")
	check(not session.busy() and session._provider_id < 0 and session._pending_turn.is_empty(), "cancelled disclosure cannot resurrect a busy request or pending conversation turn")
	check(session.compiled.proposal_digest == original_digest and not session.stale and source() == original_source, "audit cancellation retains unchanged proposal capture and native source")
	server.stop()
	if session.busy(): finish(); return
	# The ordinary primary control must recover, not require a new session.
	await exchange("propose", JSON.stringify(packet([block(24,8,8,4)], "Recovered current proposal")), "Propose one bounded stage after cancellation.")
	check(http_requests == 1 and independent_requests == 1 and session.model_request_count == 1 and ordinary_completions == 0, "exactly one later explicitly authorized mock request reaches its owned consumer")
	check(session.compiled.proposal.title == "Recovered current proposal" and source() == original_source, "recovery admits geometry with zero writes before construction approval")
	if await approve():
		var actual := await observe(Rect2i(24,8,8,4))
		check(actual.materials.count(58) == 32 and session.receipts.back().verified, "separate recovered stage approval produces verified actual native material")
	# Completion automatically refreshes the future request disclosure. It must
	# still be presented for review before a different explicit Send.
	var view: Control = panel.collaboration_workspace
	view.prompt.text = "Discuss the verified native result."
	view.mode.select(0)
	view.mode.item_selected.emit(0)
	view.tabs.current_tab = 2
	var before_review_serial: int = panel.provider.serial
	view.send_button.pressed.emit()
	await until(func() -> bool: return not session.busy(), "next-request review retires without dispatch")
	check(panel.provider.serial == before_review_serial and view.tabs.current_tab == 3, "automatic disclosure refresh cannot skip the next explicit context-review step")
	view.cancel_disclosure()
	check(panel.provider.serial == before_review_serial, "cancelling reviewed next request remains zero HTTP")
	finish()

func finish() -> void:
	var result := {"checks":checks, "failures":failures, "model_calls":0,
		"http_requests":http_requests, "observed_dispatches":independent_requests, "ordinary_completions":ordinary_completions,
		"scope":"Independent actual Workbench/native and loopback audit-cancellation, recovery and disclosure review; no genuine inference"}
	var directory := OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if not directory.is_empty():
		var file := FileAccess.open(directory.path_join("art-workflow-reentrancy.json"), FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("ART_WORKFLOW_REENTRANCY_RESULT ", JSON.stringify(result))
	if main != null: main.queue_free(); await process_frame
	quit(0 if failures.is_empty() else 1)
