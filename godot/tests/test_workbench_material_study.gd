extends "res://tests/test_workbench_session_lifetime.gd"

const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")

# Compare independently captured bytes before the study, after the study,
# inside the stored file, then on a freshly installed World via Load start.
func _read_plane() -> Dictionary:
	var worker: Variant = host.simulation_worker
	var state: Dictionary = worker.paint_state()
	var admission: Dictionary = worker.material_capture_request(int(state.generation))
	if not check(admission.get("ok",false),"read-only comparison admitted"): return {}
	var token := int(admission.token)
	var capture_row: Dictionary = {}
	var deadline := Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while capture_row.is_empty() and Time.get_ticks_msec()<deadline:
		capture_row = worker.material_capture_poll(token)
		if capture_row.is_empty(): await process_frame
	var released: Dictionary = worker.material_capture_finish(token,false)
	if not check(released.get("ok",false) and capture_row.get("ok",false),"read-only capture released"): return {}
	return capture_row

func _state() -> Dictionary:
	var edit: Control = ui.paint_editor
	var row: Dictionary = host.simulation_worker.paint_state()
	return {"setup":ui.applied.duplicate(true),"name":ui._name.text,"identity":identity(),
		"tick":native_tick(),"physical_tick":physical_tick(),"revision":row.revision,
		"authoring":row.authoring_generation,"epoch":row.epoch,"baseline":ui._material_baseline.duplicate(true),
		"undo":edit._undo_stack.duplicate(true),"redo":edit._redo_stack.duplicate(true),
		"fence":edit._history_fence.duplicate(true),
		"layers":ui.strata.document() if is_instance_valid(ui.strata) else {},
		"layer_generation":ui.strata.layer_owner.generation() if is_instance_valid(ui.strata) else -1}

func _roundtrip(layered: bool) -> bool:
	var edit: Control = ui.paint_editor
	var study: RefCounted = ui.study
	var original := "before-study-"+Crypto.new().generate_random_bytes(6).hex_encode()
	ui._name.text = original
	if not check(ui.save_setup(),"authored start saved independently / "+str(ui.message)): return false
	var digest := FileAccess.get_sha256(Setup._path(original))
	var before := await _read_plane()
	if before.is_empty(): return false
	var source := _state()
	if not check(not source.undo.is_empty(),"nonempty Undo history before study"): return false
	var prior: String = study.last_name
	if not layered:
		if not check(ui.actions.invoke("study.save"),"Commands admits capture / "+str(ui.message)): return false
		check(not study.request() and ui.is_flatten_pending(),"duplicate cannot supersede token")
		check(ui.actions.invoke("study.cancel") and not ui.is_flatten_pending(),"cancel before adoption")
		if not await until(paused_publication,"capture drains after cancellation"): return false
		check(study.status.status=="cancelled" and study.last_name==prior and _state()==source,
			"cancel retains source and produces no study")
		if not check(study.request(),"start stale-name control / "+str(ui.message)): return false
		ui._name.text = "changed-name"
		if not await until(paused_publication,"stale capture disposed"): return false
		check(study.status.status=="failed" and study.last_name==prior and ui._name.text=="changed-name",
			"changed source refused without resetting current name")
		ui._name.text = original
	if not check(ui.actions.invoke("study.save"),"study accepted / "+str(ui.message)): return false
	if not await until(paused_publication,"separate study written"): return false
	if not check(study.status.status=="saved","successful study / "+str(ui.message)): return false
	var label: String = study.last_name
	check(label.begins_with("study-%d-"%before.tick) and label!=original and label!=prior,
		"acknowledged tick and unique independent name")
	check(study.status.layered==layered and study.status.sha256==before.sha256,
		"receipt identifies exact plane and layer mode")
	check(ui.actions.invoke("study.last") and label in ui.message,"study path and reopen name available")
	check(_state()==source and digest.length()==64 and FileAccess.get_sha256(Setup._path(original))==digest,
		"original file, setup, name, native and actor owners, history and layers unchanged")
	var after := await _read_plane()
	if not check(after.get("cells")==before.cells and after.get("revision")==before.revision,
			"live material readback unchanged"): return false
	var record := Layers.read_named(label) if layered else Baseline.read_named(label)
	if not check(record.get("baseline",{}).get("cells")==before.cells,
			"stored material bytes exact / "+str(record.get("error",""))): return false
	check(record.setup.edits.is_empty() and record.setup.actors==source.setup.actors,
		"study includes authored spawns without prior edit replay")
	if layered: check(record.document==source.layers,"decorative cells and presentation stored exactly")
	evidence.append(study.status.duplicate(true))
	await capture("material-study-layered" if layered else "material-study")
	if not check(edit.undo(),"previous edit can still be undone"): return false
	if not await until(func() -> bool: return paused_publication() and edit.history_available("redo"),"Undo acknowledged"): return false
	if not check(edit.redo(),"previous edit can still be redone"): return false
	if not await until(func() -> bool: return paused_publication() and edit.history_available("undo"),"Redo acknowledged"): return false
	ui._name.text = label
	if not check(ui.load_setup(),"Load start from study name / "+str(ui.message)): return false
	if not await until(func() -> bool: return paused_publication() and host.last_uploaded_world_generation>source.identity.generation,
			"fresh World installed"): return false
	var reopened := await _read_plane()
	check(reopened.get("cells")==before.cells and ui.applied.actors==source.setup.actors,
		"Load start reconstructed exact Play IDs and authored actors")
	if layered: check(ui.strata.document()==source.layers,"Load start reconstructed decorative layers")
	return true

func exercise() -> bool:
	if not await until(paused_publication,"inlet paused"): return false
	check(not ui.study.request() and not ui.is_flatten_pending(),"boat equipment custody refused")
	var setup := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
	setup.edits = [[0,400,512,6,Setup.WALL],[80,100,12,7,Setup.SAND]]
	setup.actors = [Setup.instance(Setup.BARREL,1,Vector2(340,60))]
	setup.next_id = 2
	if not check(ui.apply(setup),"ordinary material start / "+str(ui.message)): return false
	if not await until(paused_publication,"ordinary paused"): return false
	var initial := await _read_plane()
	if initial.is_empty(): return false
	if not check(ui.toggle_pause() and not ui.study.request(),"running capture refused"): return false
	if not await advance("falling Sand and barrel",6): return false
	if not check(ui.toggle_pause(),"pause after evolution"): return false
	if not await until(paused_publication,"native tick acknowledged"): return false
	var evolved := await _read_plane()
	check(evolved.get("cells")!=initial.cells,"evolved material differs from original start")
	for layered: bool in [false,true]:
		var edit: Control = ui.paint_editor
		var x := 97 if layered else 96
		if not check(edit.commit_cells(PackedInt32Array([x,370,Setup.WALL]),"study mark"),
				"native edit admitted / "+str(ui.message)): return false
		if not await until(func() -> bool: return paused_publication() and edit.history_available("undo"),
				"native edit acknowledged"): return false
		if layered:
			var strata: Node = ui.ensure_strata()
			if not check(strata.set_presentation({"enabled":true,"active":"background"}),"enable decoration"): return false
			if not check(strata.edit_cells("background",PackedInt32Array([65,65,Setup.BASALT])),"decorative mark"): return false
			check(not ui.study.request(),"explicit Play selection required")
			if not check(strata.select_layer("play"),"return to Play"): return false
		if not await _roundtrip(layered): return false
	print("WB_MATERIAL_STUDY ",JSON.stringify(evidence))
	return true
