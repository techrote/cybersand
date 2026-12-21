extends RefCounted

# Optional drawing between two consecutive completed actor samples. Only the
# display transforms change. Keep the accepted endpoint for physics and tools.
# One alpha for the entire cast avoids tearing a joint or a boarded passenger.
const MAX_BODIES := 128
const MAX_PARTS := 2048
const MAX_GAP_USEC := 50000
const MAX_TRAVEL := 8.0
const MAX_TURN := PI * 0.5

var enabled: bool
var _previous: Dictionary = {}
var _frames := 0
var _blended := 0
var _reason := "inactive"
var _alpha := 1.0
var _from := -1
var _to := -1


func _init(active: bool = false) -> void:
	enabled = active


func reset(reason: String) -> void:
	_previous = {}
	_reason = reason
	_from = -1
	_to = -1
	_alpha = 1.0


func status() -> Dictionary:
	return {"enabled":enabled,"frames":_frames,"blended":_blended,"fallback":_frames-_blended,
		"reason":_reason,"alpha":_alpha,"from_step":_from,"to_step":_to}


func retain(receipt: Dictionary) -> void:
	# This is the previous immutable receipt, never the pending segment.
	_previous = receipt


func apply(frame: Dictionary, running: bool) -> void:
	if not enabled: return
	_frames += 1
	if not running or not frame.valid:
		reset("suspended")
		return
	var current: Dictionary = frame.physical_frame
	if _previous.is_empty() or not _previous.is_read_only() or not current.is_read_only():
		reset("waiting_for_pair")
		return
	for key: String in ["owner","bridge","session","epoch","world_generation"]:
		if current[key] != _previous[key]:
			reset("identity_changed")
			return
	var gap: int = current.completed_usec - _previous.completed_usec
	var age: int = frame.draw_usec - current.completed_usec
	if _previous.step < 1 or current.step != _previous.step + 1 or _previous.completed_usec <= 0 \
			or gap <= 0 or gap > MAX_GAP_USEC or age < 0:
		reset("discontinuity")
		return
	# Cap delay at two 60 Hz turns. No extrapolation after a missed step.
	var duration: int = mini(gap,33333)
	if age >= duration:
		reset("at_endpoint")
		return
	var count: int = frame.poses.size()
	if count < 1 or count > MAX_BODIES or frame.parts.is_empty() or frame.parts.size() > MAX_PARTS \
			or count != current.instances.size() or count != _previous.instances.size():
		reset("incomplete_or_over_limit")
		return
	var fraction := float(age) / float(duration)
	var poses := {}
	var offsets := {}
	for id: int in current.instances:
		var a: Dictionary = _previous.instances.get(id,{})
		var b: Dictionary = current.instances[id]
		if a.is_empty() or a.slot != b.slot or a.rid != b.rid or a.generation != b.generation \
				or a.instance_id != id or b.instance_id != id or a.step != _previous.step or b.step != current.step \
				or frame.poses.get(b.slot) != b.pose:
			reset("member_changed")
			return
		var start: Transform2D = a.pose
		var end: Transform2D = b.pose
		if not start.is_finite() or not end.is_finite() or not is_equal_approx(start.determinant(),1.0) \
				or not is_equal_approx(end.determinant(),1.0) or start.origin.distance_squared_to(end.origin) > MAX_TRAVEL * MAX_TRAVEL \
				or absf(angle_difference(start.get_rotation(),end.get_rotation())) > MAX_TURN:
			reset("discontinuous_pose")
			return
		var draw := Transform2D(lerp_angle(start.get_rotation(),end.get_rotation(),fraction),start.origin.lerp(end.origin,fraction))
		poses[b.slot] = draw
		offsets[b.slot] = draw * end.affine_inverse()
	# Keep the local transform of every material run / compound child. Copy
	# only the outer dictionaries so a worker's completed parts stay untouched.
	var parts := []
	for source: Dictionary in frame.parts:
		var slot: int = source.get("physical_body_index",source.get("water_body_index",-1))
		if not offsets.has(slot) or not source.get("transform") is Transform2D or not source.transform.is_finite():
			reset("part_unbound")
			return
		var part := source.duplicate()
		part.transform = offsets[slot] * source.transform
		parts.append(part)
	poses.make_read_only()
	frame["interpolated_poses"] = poses
	frame["interpolation_from"] = _previous
	frame["interpolation_alpha"] = fraction
	for slot: int in poses:
		frame.reasons[slot] = "interpolated_completed_pair"
	frame.parts = parts
	_from = _previous.step
	_to = current.step
	_alpha = fraction
	_blended += 1
	_reason = "interpolated"
