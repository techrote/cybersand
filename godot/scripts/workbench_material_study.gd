extends RefCounted

# A saved, independent material start. Share Flatten's exclusive native capture
# and validators, but never acknowledge authoring adoption or replace the editor.
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Paths = preload("res://scripts/export_path_actions.gd")
const SCOPE := "Play material IDs + authored actor starts. No live poses, heat, liquid fill or simulation continuity."

var wb: Control
var _pending: Dictionary = {}
var status: Dictionary = {"status":"idle"}
var last_name := ""

func mount(bench: Control) -> void:
	wb = bench
	wb.actions.register_action("study.save","Save material study",
		"Save a separate paused start. Keep this name, history and layers. "+SCOPE,request,reason)
	wb.actions.register_action("study.cancel","Cancel material study",
		"Release the pending material capture without saving.",cancel,
		func() -> String: return "No material study pending." if _pending.is_empty() else "")
	wb.actions.register_action("study.last","Show last study name",
		"Show its path and the name for Load start. Keeps the current start selected.",show_last,
		func() -> String: return "Save a material study first." if last_name.is_empty() else "")

func _custody_reason() -> String:
	var session: Node = wb.host.physical_actor_session
	if session == null:
		return "" if wb.applied.actors.is_empty() else "Wait for the authored actors."
	if not session._suspended or session._rigs.size() != wb.applied.actors.size():
		return "Wait for the physical session to pause."
	if session.has_tracked_cargo(): return "Deposit tracked cargo before saving a study."
	for actor: Dictionary in wb.applied.actors:
		var slot: int = session.slot_for_instance(actor.id)
		if slot < 0: return "An authored actor is unavailable."
		var rig: Variant = session._rigs[slot]
		if rig.has_method("pixelboat_owns_water") and rig.pixelboat_owns_water():
			return "Drain the boat compartments before saving a study."
		var boat: Dictionary = rig.observation().get("boat",{})
		if rig.has_method("pixelboat_state") and rig._boat_runtime != null:
			boat = rig._boat_runtime.equipment.observation()
		if int(boat.get("cargo_target",-1)) >= 0 or int(boat.get("payload_releases",0)) > 0 \
				or int(boat.get("payload_count",0)) > 0 or session.pixelboat_tow_state(actor.id).get("state","")=="attached":
			return "This boat's cargo, releases or tow need a vessel checkpoint."
		var aircraft: Dictionary = session.capture_aircraft_state(actor.id)
		if aircraft.is_empty(): continue
		var cargo: Dictionary = aircraft.get("payload",{})
		if int(cargo.get("stock",0)) > 0 or int(cargo.get("collected",0)) > 0 \
				or int(cargo.get("released",0)) > 0 or int(actor.get("pixelflyers",{}).get("payload",{}).get("stock",0)) > 0 \
				or not rig.structure.pending_parcels(1).is_empty():
			return "Aircraft payloads or pending debris cannot be saved in a material study."
	return ""

func reason() -> String:
	if not _pending.is_empty(): return "A material study is already pending."
	var blocked: String = wb._save_block_reason()
	if not blocked.is_empty(): return blocked
	if wb.busy(): return "Wait for a healthy, idle Workbench."
	if is_instance_valid(wb.test_play) and (wb.test_play.child or wb.test_play.running()):
		return "Return to the editor before saving a study."
	if wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired():
		return "Structures inventory cannot be stored in a material study."
	if wb.applied.has(Setup.EQUIPMENT_KEY): return "A study cannot store live pipe or supply inventories."
	if wb.paint_editor.recovery_required(): return "Undo the partial edit or Restore start first."
	if wb._camera_gesture_active() or wb._pan or wb._stream.button_pressed or wb.paint_editor.dragging \
			or (wb.actor_interaction != null and wb.actor_interaction.actively_manipulating()):
		return "Finish the gesture or stop the source first."
	if is_instance_valid(wb.strata) and (wb.strata.authoring_busy() or not wb.strata._pending.is_empty() \
			or not wb.strata._gesture.is_empty() or wb.strata._apply_serial > 0):
		return "Finish the current layer operation first."
	blocked = wb.authored_world_change_block_reason()
	if not blocked.is_empty(): return blocked
	blocked = wb.strata_play_edit_reason()
	if not blocked.is_empty(): return blocked
	var state: Dictionary = wb.host.simulation_worker.paint_state()
	var snap: Variant = wb.host.latest_snapshot
	if not wb.host.paused or snap == null or not snap.paused or not state.get("paused",false) \
			or int(state.get("tick",-1)) != int(snap.tick_index) \
			or int(state.get("generation",-1)) != int(wb.host.last_uploaded_world_generation):
		return "Pause and wait for the native tick to be displayed."
	if not str(state.get("error","")).is_empty(): return str(state.error)
	return _custody_reason()

func _source() -> Dictionary:
	var state: Dictionary = wb.host.simulation_worker.paint_state()
	var session: Node = wb.host.physical_actor_session
	var doc: Dictionary = {}
	if is_instance_valid(wb.strata) and wb.strata.has_document():
		doc = wb.strata.layer_owner.document()
	return {"worker":wb.host.simulation_worker.get_instance_id(),"generation":state.generation,
		"revision":state.revision,"tick":state.tick,"authoring_generation":state.authoring_generation,
		"settings":state.settings_revision,"epoch":state.epoch,"name":wb._name.text,
		"actors":[session.get_instance_id(),session.epoch,session.tick] if session != null else [],
		"baseline":wb._material_baseline.get("sha256",""),"document":doc,"setup":wb.applied.duplicate(true)}

func request() -> bool:
	var blocked := reason()
	if not blocked.is_empty(): return wb.refuse(blocked)
	var source := _source()
	var admitted: Dictionary = wb.request_flatten()
	if not admitted.get("ok",false): return false
	wb._flatten_request.study = true
	_pending = {"token":admitted.token,"source":source}
	status = {"status":"pending","token":admitted.token,"tick":source.tick}
	if wb._flatten_button != null: wb._flatten_button.text = "Cancel study"
	wb.message = "Saving a separate study of tick %d… %s" % [source.tick,SCOPE]
	return true

func cancel() -> void:
	if not _pending.is_empty() and wb._flatten_request.get("study",false):
		wb.cancel_flatten("Material study cancelled. History retained.")

func cancelled(message: String) -> void:
	_pending = {}
	status = {"status":"cancelled","reason":message}

func _fail(message: String) -> void:
	status = {"status":"failed","reason":message}
	wb._flatten_status = status.duplicate()
	wb.refuse("Material study refused · "+message)

func _unique_label(tick: int) -> String:
	var crypto := Crypto.new()
	for attempt: int in 4:
		var suffix := crypto.generate_random_bytes(6)
		if suffix.size() != 6: return ""
		var label := "study-%d-%s" % [tick,suffix.hex_encode()]
		var path := Setup._path(label)
		if not path.is_empty() and label.nocasecmp_to(wb._name.text) != 0 \
				and not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
			return label
	return ""

func complete(captured: Dictionary, baseline: Dictionary, candidate: Dictionary) -> void:
	# Read-only completion releases the lease. Acknowledge exactly once even
	# when validation fails below. No await between revalidation and file write.
	var token: int = wb._flatten_request.token
	var finished: Dictionary = wb.host.simulation_worker.material_capture_finish(token,false)
	wb._flatten_request = {}
	if wb._flatten_button != null: wb._flatten_button.text = "Flatten / Bake History…"
	var pending := _pending
	_pending = {}
	if not finished.get("ok",false) or token != pending.get("token",-1):
		_fail("The capture owner changed.")
		return
	var blocked := reason()
	if not blocked.is_empty():
		_fail(blocked)
		return
	var source: Dictionary = pending.source
	if source != _source() or finished.authoring_generation != source.authoring_generation:
		_fail("The start, tick, layers or editor changed during capture. Try again.")
		return
	for key: String in ["generation","revision","tick","authoring_generation"]:
		if captured.get(key,-1) != source[key]:
			_fail("Native capture changed at "+key+". Try again.")
			return
	var label := _unique_label(int(captured.tick))
	if label.is_empty():
		_fail("Could not reserve a separate study name.")
		return
	var layered: bool = not source.document.is_empty()
	var error := Layers.write_named(label,candidate,{},baseline,source.document) if layered \
		else Baseline.write_named(label,candidate,baseline)
	if not error.is_empty():
		_fail(error)
		return
	last_name = label
	status = {"status":"saved","name":label,"tick":captured.tick,"revision":captured.revision,
		"generation":captured.generation,"sha256":baseline.sha256,"layered":layered}
	wb._flatten_status = {"status":"study_saved","name":label}
	show_last()

func show_last() -> void:
	if last_name.is_empty(): return
	Paths.show_for(wb._status,Setup._path(last_name))
	wb.message = "Study · enter %s in Paint & save → Load start. %s Current name and Undo retained." % [last_name,SCOPE]
