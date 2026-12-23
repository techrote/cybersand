extends "res://scripts/workbench_scene_stamp.gd"

const Kit = preload("res://scripts/workbench_cast_kit.gd")

var title := ""
var _kit := {}
var _anchor := Vector2.ZERO
var _members: Array[Dictionary] = []
var _first_id := 0


func cancel() -> void:
	super.cancel()
	title = ""
	_kit = {}
	_members.clear()
	_first_id = 0


func arm_kit(kit_title: String, kit: Dictionary) -> bool:
	cancel()
	var reason := _guard()
	if not reason.is_empty(): return _reject(reason)
	reason = Kit.valid(kit)
	if not reason.is_empty(): return _reject(reason)
	var first := int(_wb.applied.next_id)
	if first+kit.actors.size()>2147483647: return _reject("Not enough fresh actor IDs for this kit.")
	var combined: Array = _wb.applied.actors.duplicate()
	combined.append_array(kit.actors)
	reason = Catalog.capacity_error(combined,_wb.applied.get("sandbox_capacity",{}))
	if not reason.is_empty(): return _reject(reason)

	# Check different members in the source frame once. The whole kit moves
	# rigidly, so rotating an edge contact cannot turn it into an overlap
	# through rounding. Parts of the same assembly may intersect by design.
	var previous: Array[Array] = []
	for actor: Dictionary in kit.actors:
		var spec := Catalog.definition(actor.model,actor.get("pixelflyers",{}))
		if spec.is_empty(): return _reject("Unavailable kit model "+str(actor.model)+".")
		var masks := ActorCopy._authored_masks(actor,spec)
		if masks.is_empty(): return _reject("A kit actor has no physical footprint.")
		for i: int in previous.size():
			if ActorCopy._overlap(masks,previous[i]):
				return _reject("Kit actors #%d and #%d overlap. Separate their saved spawns." % [kit.actors[i].id,actor.id])
		previous.append(masks)
		_members.append(spec)
	if not _arm_scene(kit.actors[0].model): return false
	title = kit_title
	_first_id = first
	_kit = kit.duplicate(true)
	_anchor = Setup.point(_kit.actors[0].spawn)
	return true


func _masks_at(point: Vector2) -> Array[Dictionary]:
	if _kit.is_empty(): return super._masks_at(point)
	var masks: Array[Dictionary] = []
	for i: int in _members.size():
		var pose := Kit.pose(_kit.actors[i],_anchor,point,angle)
		var actor := {"spawn":[pose.position.x,pose.position.y],"spawn_rotation_degrees":pose.rotation_degrees}
		masks.append_array(ActorCopy._authored_masks(actor,_members[i]))
	return masks


func commit(pos: Vector2) -> bool:
	if _kit.is_empty(): return super.commit(pos)
	var proposal := preview(pos)
	if proposal.is_empty() or not proposal.valid: return _reject(error)
	if not _wb._editable_authored_world(): return _reject(_wb.message.trim_prefix("Refused · "))
	if _wb.applied.next_id!=_first_id: return _reject("The cast changed. Choose the kit again.")
	var actors := Kit.stamp(_kit,proposal.position,_first_id,angle)
	if actors.size()!=_members.size(): return _reject("Could not prepare the complete cast kit.")

	# Appending keeps existing roster slots and ID references intact. Validate
	# the destination's full capacity, controller, spawn and response rules.
	var next: Dictionary = _wb.applied.duplicate()
	next.actors = _wb.applied.actors.duplicate(true)
	next.actors.append_array(actors)
	next.selected = _first_id
	next.next_id = _first_id+actors.size()
	var reason := Setup.validate(next,false)
	if not reason.is_empty(): return _reject(reason)
	var masks: Array[Dictionary] = []
	for i: int in actors.size():
		masks.append_array(ActorCopy._authored_masks(actors[i],_members[i]))
	reason = ActorCopy.overlap_error(_wb,masks)
	if not reason.is_empty(): return _reject(reason)
	# One retained transaction owns native admission and any aircraft fence.
	if not _wb._change_actor(next,_first_id,"Placed "+title):
		error = str(_wb.message).trim_prefix("Refused · ")
		return false
	cancel()
	return true
