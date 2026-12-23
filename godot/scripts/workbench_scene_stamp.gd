extends RefCounted

# A paused, value-only placement proposal. The Workbench still owns every
# roster change, including aircraft pause/adoption and native refusals.
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const ActorCopy = preload("res://scripts/workbench_actor_copy.gd")

var snap: int = 1
var angle: float = 0.0
var model: String = ""
var clone_id: int = 0
var error: String = ""
var _wb: Control
var _epoch := -1
var _generation := -1
var _tick := -1
var _source := {}
var _spec := {}
var _peers: Array[Dictionary] = []
var _last := {}


func mount(wb: Control) -> void:
	cancel()
	_wb = wb


func cancel() -> void:
	model = ""
	clone_id = 0
	angle = 0.0
	error = ""
	_source = {}
	_spec = {}
	_peers.clear()
	_last = {}


func _guard() -> String:
	if not is_instance_valid(_wb) or not is_instance_valid(_wb.host) or _wb.applied.is_empty():
		return "Open a Workbench canvas first."
	var reason: String = _wb.strata_play_edit_reason()
	if not reason.is_empty(): return reason
	if _wb.host.workbench_mechanical_active() or _wb._mechanical_owner_retired():
		return "End Structures and restore the start before placing actors."
	if not _wb.host.paused or _wb.step_requested or _wb.busy() or _wb.host.latest_snapshot == null \
			or not _wb.host.latest_snapshot.paused:
		return "Pause and finish the current operation before placing actors."
	if _wb.paint_editor != null and (_wb.paint_editor.dragging or _wb.paint_editor.recovery_required()):
		return "Finish or recover the active paint edit first."
	var session: Node = _wb.host.physical_actor_session
	if session != null and session.has_tracked_cargo(): return "Empty the bucket before placing actors."
	return _wb.authored_world_change_block_reason()


func _reject(reason: String) -> bool:
	error = reason
	if is_instance_valid(_wb): _wb.refuse(reason)
	return false


func arm(requested_model: String, source_id: int = 0) -> bool:
	cancel()
	var reason := _guard()
	if not reason.is_empty(): return _reject(reason)
	var id := int(_wb.applied.next_id)
	if id > 2147483646: return _reject("No fresh actor IDs remain in this document.")
	if source_id != 0:
		var actor: Dictionary = _wb.actor(_wb.applied,source_id)
		if actor.is_empty() or source_id != _wb.selected_id() \
				or (not requested_model.is_empty() and actor.model != requested_model):
			return _reject("Inspect the actor to duplicate first.")
		requested_model = actor.model
		_source = actor.duplicate(true)
	else:
		if not Catalog.has_model(requested_model): return _reject("Choose an available actor.")
		_source = Setup.instance(requested_model,id,Vector2.ZERO)
	var actors: Array = _wb.applied.actors.duplicate()
	actors.append(_source)
	reason = Catalog.capacity_error(actors,_wb.applied.get("sandbox_capacity",{}))
	if not reason.is_empty(): return _reject(reason)
	_spec = Catalog.definition(requested_model,_source.get("pixelflyers",{}))
	if _spec.is_empty(): return _reject("This model has no placeable physical definition.")
	if not _arm_scene(requested_model): return false
	clone_id = source_id
	angle = float(_source.get("spawn_rotation_degrees",0.0))
	return true


func _arm_scene(requested_model: String) -> bool:
	var reason := _cache_peers()
	if not reason.is_empty(): return _reject(reason)
	model = requested_model
	_epoch = _wb.host._physical_epoch
	_generation = _wb.host.last_uploaded_world_generation
	_tick = int(_wb.host.latest_snapshot.tick_index)
	return true


# Capture once while paused. Cursor motion never queries live bodies or
# reconstructs peer definitions. Commit repeats the authoritative guard.
func _cache_peers() -> String:
	var session: Node = _wb.host.physical_actor_session
	for actor: Dictionary in _wb.applied.actors:
		if session == null: return "Wait for the installed actors."
		var pose: Dictionary = session.capture_workbench_assembly(int(actor.id))
		if pose.is_empty() or pose.epoch != session.epoch or pose.run_id != session.run_id \
				or pose.model != actor.model or pose.geometry.size() != pose.parts.size():
			return "Actor #%d changed. Try placing again." % actor.id
		if not str(pose.pose_error).is_empty(): return "Cannot retain #%d. %s" % [actor.id,pose.pose_error]
		var spec := Catalog.definition(actor.model,actor.get("pixelflyers",{}))
		if spec.is_empty(): return "Unavailable physical definition for #%d." % actor.id
		var live: Array[Dictionary] = []
		for i: int in pose.parts.size():
			var part: Dictionary = pose.parts[i]
			ActorCopy._append_masks(live,Transform2D(part.rotation,part.position),pose.geometry[i].rectangles)
		if live.is_empty(): return "No physical footprint for #%d." % actor.id
		_peers.append({"id":actor.id,"spawn":ActorCopy._authored_masks(actor,spec),"live":live})
	return ""


func is_armed() -> bool:
	if model.is_empty(): return false
	if not is_instance_valid(_wb) or not is_instance_valid(_wb.host) or not _wb.host.paused \
			or _wb.host._physical_epoch != _epoch or _wb.host.last_uploaded_world_generation != _generation \
			or _wb.step_requested or _wb.step_pending or _wb.host.latest_snapshot == null \
			or _wb.host.latest_snapshot.tick_index != _tick \
			or (clone_id != 0 and (_wb.selected_id() != clone_id or _wb.actor(_wb.applied,clone_id) != _source)):
		cancel()
		error = "The paused scene or inspected actor changed. Choose the stamp again."
		return false
	return true


func rotate(delta_deg: float) -> void:
	if not is_armed() or clone_id != 0 or not is_finite(delta_deg): return
	angle = wrapf(angle+delta_deg,-180.0,180.0)
	_last = {}


func _geometry_error(masks: Array[Dictionary]) -> String:
	if masks.is_empty(): return "The actor has no physical footprint."
	var canvas := Rect2(Vector2.ZERO,Vector2(Setup.extent_of(_wb.applied)))
	for mask: Dictionary in masks:
		if not canvas.encloses(mask.bounds): return "Place the whole body inside the canvas."
	for peer: Dictionary in _peers:
		if ActorCopy._overlap(masks,peer.spawn): return "Placement overlaps the saved spawn of #%d." % peer.id
		if ActorCopy._overlap(masks,peer.live): return "Placement overlaps the current pose of #%d." % peer.id
	return ""


func _masks_at(point: Vector2) -> Array[Dictionary]:
	return ActorCopy._authored_masks({"spawn":[point.x,point.y],"spawn_rotation_degrees":angle},_spec)


func preview(pos: Vector2) -> Dictionary:
	if not is_armed(): return {}
	error = _guard()
	if not error.is_empty(): return {}
	if clone_id != 0: angle = float(_source.get("spawn_rotation_degrees",0.0))
	if not pos.is_finite() or not is_finite(angle) or absf(angle)>180.0:
		error = "Choose a finite position and a rotation between -180° and 180°."
		return {}
	var point := pos.snappedf(maxi(1,snap))
	if not _last.is_empty() and point == _last.position and angle == _last.rotation_degrees:
		error = _last.error
		return _last
	var masks := _masks_at(point)
	error = _geometry_error(masks)
	var polygons: Array[Dictionary] = []
	for mask: Dictionary in masks:
		var x: Vector2 = mask.x*mask.half.x
		var y: Vector2 = mask.y*mask.half.y
		var c: Vector2 = mask.center
		polygons.append({"polygon":PackedVector2Array([c-x-y,c+x-y,c+x+y,c-x+y])})
	_last = {"position":point,"rotation":deg_to_rad(angle),"rotation_degrees":angle,
		"valid":error.is_empty(),"error":error,"polygons":polygons}
	return _last


func commit(pos: Vector2) -> bool:
	var proposed := preview(pos)
	if proposed.is_empty(): return _reject(error if not error.is_empty() else "Choose a stamp first.")
	if not proposed.valid: return _reject(error)
	var point: Vector2 = proposed.position
	var accepted: bool
	if clone_id != 0:
		# Duplicate rechecks source authority, capacity, bounds and live poses.
		accepted = _wb.duplicate_selected(point)
	else:
		if not _wb._editable_authored_world(): return _reject(_wb.message.trim_prefix("Refused · "))
		if not Setup.spawn_inside(model,point,proposed.rotation,Setup.extent_of(_wb.applied),_source.get("pixelflyers",{})):
			return _reject("Place the whole body inside the canvas.")
		var masks := ActorCopy._authored_masks({"spawn":[point.x,point.y],"spawn_rotation_degrees":angle},_spec)
		var reason := ActorCopy.overlap_error(_wb,masks)
		if not reason.is_empty(): return _reject(reason)
		accepted = _wb.place(model,point,angle)
	if accepted: cancel()
	else: error = str(_wb.message).trim_prefix("Refused · ")
	return accepted
