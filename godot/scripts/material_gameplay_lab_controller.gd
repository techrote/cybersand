extends RefCounted

# Main-thread values and existing PAINT actions only; no live native World is
# exposed, reset or advanced by this controller.
const Scenes = preload("res://scripts/material_gameplay_lab_scenes.gd")
var _owner: WeakRef
var _pending_load: Dictionary = {}
var _last_load: Dictionary = {}
var _scene_id := ""
var _generation := -1
var _pending_action: Dictionary = {}
var _last_action: Dictionary = {}
var _next_action_token := 0

func bind(workbench: Control) -> void:
	_owner = weakref(workbench)

func note_load(scene_id: String,result: Dictionary,previous_generation: int) -> void:
	if not result.get("ok",false): return
	var bench: Variant = _owner.get_ref() if _owner != null else null
	if bench == null or not is_instance_valid(bench.host) or bench.host.simulation_worker == null: return
	# Ordinary non-gallery replacements also invalidate this binding when their
	# generation actually changes. Admission alone is not a completed reset.
	if not Scenes.has_scene(scene_id): return
	_pending_load = {"scene_id":scene_id,
		"previous_generation":previous_generation,
		"request_serial":int(bench.host.pending_microscenario_apply.get("serial",-1))}
	_last_load = {"scene_id":scene_id,"status":"pending","request_serial":_pending_load.request_serial}

func state() -> Dictionary:
	var bench: Variant = _owner.get_ref() if _owner != null else null
	if bench == null or not is_instance_valid(bench.host) or bench.host.simulation_worker == null:
		return {"ok":false,"status":"unavailable","error":"Open this gallery from the ordinary Workbench."}
	# Restore the worker's declared Boolean/Dictionary contract at the dynamic
	# Workbench boundary; no Variant inference participates in acknowledgement.
	var worker: CyberSimulationWorker = bench.host.simulation_worker
	var native: Dictionary = worker.paint_state()
	var generation: int = int(native.get("generation",-1))
	if not _pending_load.is_empty() and bench.host.pending_microscenario_apply.is_empty() \
		and (not bool(bench.busy()) or worker.has_failed()):
		var snapshot: CyberSimulationSnapshot = bench.host.latest_snapshot
		var context: Dictionary = snapshot.lab_context if snapshot != null else {}
		var acknowledged: bool = snapshot != null \
			and int(_pending_load.previous_generation) >= 0 \
			and generation > int(_pending_load.previous_generation) \
			and snapshot.physics_world_generation == generation \
			and int(_pending_load.request_serial) > 0 \
			and bool(context.get("scenario_request_applied",false)) \
			and int(context.get("scenario_request_serial",-1)) == int(_pending_load.request_serial) \
			and not worker.has_failed() \
			and str(bench.host.microscenario_error).is_empty()
		_last_load = _pending_load.duplicate(true)
		_last_load["generation"] = generation
		_last_load["status"] = "completed" if acknowledged else "refused"
		if acknowledged:
			_scene_id = str(_pending_load.scene_id)
			_generation = generation
			_pending_action.clear()
			_last_action.clear()
		else:
			# A refused replacement can leave the previous healthy World alive.
			# Do not discard that binding or present the proposed recipe as active.
			_last_load["reason"] = str(bench.message)
		_pending_load.clear()
	if _generation != generation:
		_scene_id = ""
		_generation = -1
		_pending_action.clear()
		_last_action.clear()
		if _last_load.get("status","") == "completed": _last_load.clear()
	if not _pending_action.is_empty() and bench.paint_editor != null and not bench.paint_editor.busy():
		# Never reuse paint_editor.last_receipt: a planner cancellation has no
		# native receipt and may leave that field describing an earlier edit.
		_last_action = _pending_action.duplicate(true)
		_last_action["receipt"] = {"status":"unacknowledged","changed":0,
			"reason":"No completion for this intervention was received. "+str(bench.message)}
		_last_action["completed_tick"] = int(native.get("tick",-1))
		_last_action["same_generation"] = generation == int(_pending_action.generation)
		_pending_action.clear()
	var paused: bool = bool(bench.host.paused) and bool(native.get("paused",false))
	var busy: bool = bench.busy() or (bench.paint_editor != null and bench.paint_editor.busy()) or not _pending_load.is_empty()
	return {"ok":true,"status":"loading" if not _pending_load.is_empty() else ("editing" if not _pending_action.is_empty() else "ready"),
		"scene_id":_scene_id,"generation":generation,"tick":int(native.get("tick",-1)),
		"paused":paused,"busy":busy,"can_intervene":not _scene_id.is_empty() and paused and not busy,
		"last_load":_last_load.duplicate(true),"last_intervention":_last_action.duplicate(true),"message":str(bench.message)}

func _action_finished(token: int, receipt: Dictionary) -> void:
	if _pending_action.is_empty() or token != int(_pending_action.completion_token): return
	var bench: Variant = _owner.get_ref() if _owner != null else null
	if bench == null or not is_instance_valid(bench.host) or bench.host.simulation_worker == null:
		_pending_action.clear()
		return
	var native: Dictionary = bench.host.simulation_worker.paint_state()
	_last_action = _pending_action.duplicate(true)
	_last_action["receipt"] = receipt.duplicate(true)
	_last_action["completed_tick"] = int(native.get("tick",-1))
	_last_action["same_generation"] = int(native.get("generation",-1)) == int(_pending_action.generation)
	if not _last_action.same_generation:
		_last_action.receipt.status = "invalidated"
		_last_action.receipt.reason = "The World changed before this intervention completed."
	_pending_action.clear()

func intervene(scene_id: String,index: int) -> Dictionary:
	var current := state()
	if not current.get("ok",false): return current
	if current.get("scene_id","") != scene_id:
		return {"ok":false,"error":"Load this environment before applying its intervention."}
	if not current.get("can_intervene",false):
		return {"ok":false,"error":"Pause the World and wait for its current operation before intervening."}
	var bench: Variant = _owner.get_ref()
	var extent := Vector2i(int(bench.applied.extent[0]),int(bench.applied.extent[1]))
	var prepared := Scenes.intervention_cells(scene_id,index,extent)
	if not prepared.get("ok",false): return prepared
	if bench.paint_editor == null:
		return {"ok":false,"error":"The ordinary PAINT owner is unavailable."}
	if not bench.paint_editor.cells_operation_finished.is_connected(_action_finished):
		bench.paint_editor.cells_operation_finished.connect(_action_finished)
	_next_action_token += 1
	_pending_action = {"scene_id":scene_id,"intervention_id":str(prepared.intervention.id),
		"generation":int(current.generation),"requested_tick":int(current.tick),
		"requested_cells":prepared.cells.size()/3,"completion_token":_next_action_token}
	if not bench.paint_editor.commit_cells(prepared.cells,"Material lab: "+str(prepared.intervention.title),_next_action_token):
		_pending_action.clear()
		return {"ok":false,"error":"The ordinary PAINT owner refused this intervention. "+str(bench.message)}
	return {"ok":true,"status":"pending","intervention_id":str(prepared.intervention.id)}
