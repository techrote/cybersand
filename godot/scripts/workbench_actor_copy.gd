extends RefCounted

# Duplicate the authored recipe only. A new owner gets its own catalogue
# joints, controller and resources through the normal retained edit path.
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")


static func duplicate_selected(wb: Control, pos: Vector2) -> bool:
	if not wb._editable_authored_world(): return false
	if not wb.host.paused: return wb.refuse("Pause before duplicating an actor.")
	if not pos.is_finite(): return wb.refuse("Enter finite X and Y coordinates.")
	var session = wb.host.physical_actor_session
	var source: Dictionary = wb.actor(wb.applied,wb.selected_id())
	if source.is_empty() or session == null: return wb.refuse("Inspect an installed actor first.")
	var id := int(wb.applied.next_id)
	if id > 2147483646: return wb.refuse("No fresh actor IDs remain in this document.")
	var config := Catalog.control_for(source)
	var error := Catalog.control_error(str(source.model),config)
	if not error.is_empty(): return wb.refuse(error)
	var live_control: Dictionary = session.workbench_control(int(source.id))
	for key: String in config:
		if not live_control.has(key) or live_control[key] != config[key]:
			return wb.refuse("Controller or equipment changed. Inspect the installed actor again.")
	var copy := source.duplicate(true)
	copy.id = id
	copy.spawn = [pos.x,pos.y]
	copy.erase("pixelflyers_motion")
	# Keep stamps and immutable setup data shared until the existing Apply
	# boundary. Neither a rejected candidate nor a queued one consumes an ID.
	var next: Dictionary = wb.applied.duplicate()
	next.actors = wb.applied.actors.duplicate(true)
	next.actors.append(copy)
	next.selected = id
	next.next_id = id + 1
	error = Setup.validate(next,false)
	if not error.is_empty(): return wb.refuse(error)
	var spec := Catalog.definition(str(copy.model),copy.get("pixelflyers",{}))
	var masks := _authored_masks(copy,spec)
	if masks.is_empty(): return wb.refuse("The inspected actor has no physical footprint.")
	error = overlap_error(wb,masks)
	if not error.is_empty(): return wb.refuse(error)
	return wb._change_actor(next,id,"Duplicated")


static func region_error(wb: Control, region: Rect2i) -> String:
	if not region.has_area(): return "Select a nonempty region."
	var box := Rect2(region)
	var masks: Array[Dictionary] = [{"bounds":box,"center":box.get_center(),
		"half":box.size*0.5,"x":Vector2.RIGHT,"y":Vector2.DOWN}]
	return overlap_error(wb,masks,false)


static func overlap_error(wb: Control, masks: Array[Dictionary], retaining: bool = true) -> String:
	var session = wb.host.physical_actor_session
	for other: Dictionary in wb.applied.get("actors",[]):
		if session == null: return "Wait for the installed physical actors."
		var pose: Dictionary = session.capture_workbench_assembly(int(other.id))
		if pose.is_empty() or pose.model != other.model or pose.epoch != session.epoch \
				or pose.run_id != session.run_id or pose.parts.size() != pose.geometry.size():
			return "Actor #%d changed. Inspect it again before placing." % other.id
		if retaining and not str(pose.pose_error).is_empty():
			return "Cannot retain #%d. %s" % [other.id,pose.pose_error]
		var original := Catalog.definition(str(other.model),other.get("pixelflyers",{}))
		if original.is_empty(): return "Actor #%d has no available definition." % other.id
		if _overlap(masks,_authored_masks(other,original)):
			return "Placement overlaps the saved spawn of #%d. Choose another position." % other.id
		var live: Array[Dictionary] = []
		for i: int in pose.parts.size():
			var part: Dictionary = pose.parts[i]
			_append_masks(live,Transform2D(part.rotation,part.position),pose.geometry[i].rectangles)
		if live.is_empty(): return "No live footprint for #%d." % other.id
		if _overlap(masks,live):
			return "Placement overlaps the current pose of #%d. Choose another position." % other.id
	return ""


static func _authored_masks(actor: Dictionary, spec: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var spawn := Transform2D(deg_to_rad(float(actor.get("spawn_rotation_degrees",0.0))),Setup.point(actor.spawn))
	for part: Dictionary in spec.parts:
		var pose := spawn * Transform2D(float(part.get("angle",0.0)),part.offset)
		_append_masks(result,pose,part.get("collision_rects",[{"center":Vector2.ZERO,"size":part.size}]))
	return result


static func _append_masks(result: Array[Dictionary], pose: Transform2D, rectangles: Array) -> void:
	for rect: Dictionary in rectangles:
		var half: Vector2 = Vector2(rect.size) * 0.5
		var center: Vector2 = pose * Vector2(rect.center)
		var extent: Vector2 = pose.x.abs()*half.x + pose.y.abs()*half.y
		result.append({"center":center,"x":pose.x,"y":pose.y,"half":half,
			"bounds":Rect2(center-extent,extent*2.0)})


static func _overlap(first: Array[Dictionary], second: Array[Dictionary]) -> bool:
	# Separating axes of the two oriented masks. Edge contact is allowed.
	for a: Dictionary in first:
		for b: Dictionary in second:
			if not a.bounds.intersects(b.bounds): continue
			var delta: Vector2 = b.center - a.center
			var separated := false
			for axis: Vector2 in [a.x,a.y,b.x,b.y]:
				var extent_a: float = absf(axis.dot(a.x))*a.half.x + absf(axis.dot(a.y))*a.half.y
				var extent_b: float = absf(axis.dot(b.x))*b.half.x + absf(axis.dot(b.y))*b.half.y
				if absf(axis.dot(delta)) >= extent_a + extent_b:
					separated = true
					break
			if not separated: return true
	return false
