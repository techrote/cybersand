extends "res://scripts/workbench_physics_bridge.gd"

# PixelTanks alone admits dynamic mass properties under its mechanical native
# contract. Ordinary Workbench policy is unchanged. Native proxy geometry is
# relative to physical COM while rectangle geometry is authored from body origin.
func pack_sample(drives: Array[bool]) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0:
		return {}
	var cursor: int = 0
	for slot: int in range(_members.size()):
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(_body_rids[slot])
		if direct == null or not direct.center_of_mass_local.is_finite(): return {}
		var local_com: Vector2 = direct.center_of_mass_local
		for rectangle: Dictionary in _rects[slot]:
			if cursor + 3 >= _geometry.size(): return {}
			var relative: Vector2 = Vector2(rectangle.center) - local_com
			_geometry[cursor] = relative.x
			_geometry[cursor + 1] = relative.y
			_geometry[cursor + 2] = Vector2(rectangle.size).x
			_geometry[cursor + 3] = Vector2(rectangle.size).y
			cursor += 4
	if cursor != _geometry.size(): return {}
	return super.pack_sample(drives)

func preview_sample(drives: Array[bool]) -> Dictionary:
	# A material-tool occupancy preview has no authority to consume a response.
	# Restore the one bounded history slot replaced by the inherited packer and
	# its serial. The final post-tool sample therefore uses the same next serial.
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0 or _history.is_empty():
		return {}
	var previous_serial: int = _serial
	var next_serial: int = (previous_serial + 1) % SAMPLE_SERIAL_LIMIT
	var history_slot: int = next_serial % _history.size()
	var previous_history: Dictionary = _history[history_slot]
	var preview: Dictionary = pack_sample(drives)
	_serial = previous_serial
	_history[history_slot] = previous_history
	return preview
