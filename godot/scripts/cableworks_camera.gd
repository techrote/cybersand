extends RefCounted

# Offsets only the selected pilot's Follow view. Poses, pointer conversion,
# selection, manual Focus and world bounds still belong to Workbench.
var offset := Vector2.ZERO
var _identity := Vector2i(-1,-1)
var _step := -1
var _last := Vector2.INF

# Travel lead alone can push the very rail we are casting toward out of
# shot. Reserve an inset for the next catch (or current hook), per axis.
# The caller still applies the normal quarter-view limit and smoothing.
static func frame_catch(travel: Vector2, to_hook: Vector2, size: Vector2) -> Vector2:
	var margin := size*0.39
	return travel.clamp(to_hook-margin,to_hook+margin)

func follow(wb: Control, frame: Dictionary, dt: float) -> bool:
	if wb.pilot_slot < 0 or wb.pilot_id() != frame.get("follow_instance_id",-1) \
			or wb.selected_id() != wb.pilot_id() or not frame.get("valid",false) \
			or frame.get("follow_held",false) or wb._camera_gesture_active():
		return false
	var origin: Vector2 = frame.follow_target
	if not origin.is_finite(): return false
	var root := {}
	for part: Dictionary in frame.get("parts",[]):
		if part.actor_id == wb.pilot_slot and part.has("cue"):
			root = part.cue
			break
	if not root.has("cable"): return false
	var line: Dictionary = root.cable
	var lead: float = line.get("lead",0.0)
	var size := Vector2(wb.host.current_view_size)
	var identity := Vector2i(wb.pilot_slot,wb.pilot_id())
	var step: int = frame.get("follow_source_step",-1)
	if _identity != identity or step < _step or _last.distance_to(origin) > size.y*0.5:
		offset = Vector2.ZERO
	_identity = identity
	_step = step
	_last = origin
	# Limit the preview's influence to the outer margin. Moving the mouse
	# across the pilot at rest should not drag the camera under the pointer.
	var delta := Vector2(root.velocity) * Vector2(0.21,0.16)
	if root.velocity.y > 25.0: delta.y += minf(14.0,root.velocity.y*0.11)
	if line.points.size() > 1:
		var arm: Vector2 = line.points[-1] - origin
		delta += arm * (0.28 if line.moving else 0.105)
	# Prefer a fresh sight to the old hook during a transfer.
	var goal: Vector2 = line.next
	if not goal.is_finite() and line.points.size() > 1: goal = line.points[-1]
	if goal.is_finite(): delta = frame_catch(delta,goal-origin,size)
	var kit: Dictionary = root.get("salvage",{})
	if kit.get("drone",false):
		for shot: Dictionary in kit.shots:
			if shot.kind == preload("res://scripts/cableworks_tools.gd").DRONE:
				delta = (Vector2(shot.at)-origin)*0.52
	var limit := size*0.25
	if not wb.host.paused:
		# Settle sooner at speed without snapping on a release or a stationary aim change.
		var speed := clampf((Vector2(root.velocity).length()-35.0)/65.0,0.0,1.0)
		var blend := 1.0-exp(-(10.0+9.0*speed)*clampf(dt,0.0,0.05))
		offset = offset.lerp((delta*lead).clamp(-limit,limit),blend)
	if offset.length_squared() < 0.04: offset = Vector2.ZERO
	offset = offset.clamp(-limit,limit)
	wb._set_view(origin+offset-size*0.5,wb.host.current_view_size)
	return true
