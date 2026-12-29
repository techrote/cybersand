extends Node

# Presentation-only navigation. The existing Workbench/PixelCamera path remains
# the only authority for camera transforms, native picking and legal bounds.
# Views are bounded, current-World/session-local values; they never enter saves.
const HISTORY_LIMIT := 32
const BOOKMARK_COUNT := 5
var wb: Control
var pan_sensitivity := 1.0
var fine_zoom := false
var zoom_step := 1.25
var history: Array[Dictionary] = []
var bookmarks: Dictionary = {}
var _map_views: Array = []
var _identity := -1
var _last_zoom_usec := 0


func mount(workbench: Control) -> void:
	wb = workbench
	name = "WorkbenchCameraNavigation"
	set_process(false)


func configure(values: Dictionary) -> void:
	# Presentation preferences are copied and validated independently of World
	# data. Invalid/corrupt values retain defaults rather than creating NaNs.
	var sensitivity: Variant = values.get("pan_sensitivity", pan_sensitivity)
	pan_sensitivity = clampf(float(sensitivity), 0.25, 3.0) if (sensitivity is float or sensitivity is int) and is_finite(float(sensitivity)) else 1.0
	var fine: Variant = values.get("fine_zoom", fine_zoom)
	fine_zoom = fine if fine is bool else false
	var step: Variant = values.get("zoom_step", zoom_step)
	zoom_step = clampf(float(step), 1.1, 2.0) if (step is float or step is int) and is_finite(float(step)) else 1.25


func preferences() -> Dictionary:
	return {"pan_sensitivity":pan_sensitivity,"fine_zoom":fine_zoom,"zoom_step":zoom_step}


func unavailable(except_window: Window = null) -> String:
	if not is_instance_valid(wb) or wb.applied.is_empty(): return "Wait for an installed World."
	if wb.modal_input_blocked(except_window): return "Close the protected dialog first."
	if wb._camera_gesture_active() or wb._pan: return "Finish or cancel the current gesture first."
	return ""


func _sync_world() -> void:
	var current: int = wb.host.last_uploaded_world_generation
	if current == _identity: return
	_identity = current
	history.clear()
	bookmarks.clear()
	_map_views.clear()
	_last_zoom_usec = 0


# An exemplar can propose framing for the ordinary bookmark slots.
# Keep originals apart from Ctrl+Alt overrides. Again offers the originals
# in the replacement World, without carrying any user history or follows.
func map_views() -> Array:
	_sync_world()
	return _map_views.duplicate(true)


func offer_after_install(frames: Array, serial: int) -> void:
	# Installed runs before the replacement's first texture upload.
	while is_instance_valid(wb) and wb.is_inside_tree() and wb._pending_request_serial == serial:
		await wb.get_tree().process_frame
	if is_instance_valid(wb) and wb.is_inside_tree() and wb.host._microscenario_request_serial == serial:
		offer_views(frames)


func offer_views(frames: Array) -> void:
	_sync_world()
	_map_views.clear()
	for i: int in mini(frames.size(), BOOKMARK_COUNT):
		var frame: Variant = frames[i]
		if not frame is Array or frame.size() != 4: return
		for n: Variant in frame:
			if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > 16384: return
		var size := Vector2i(int(frame[2]), int(frame[3]))
		if size.x < 1 or size.y < 1: return
		_map_views.append(frame.duplicate())
		bookmarks[i+1] = {"origin":Vector2(frame[0], frame[1]), "size":size, "world":_identity}


func current_view() -> Dictionary:
	return {"origin":Vector2(wb.host.camera_origin),"size":Vector2i(wb.host.current_view_size),"world":_identity}


func remember_view(zoom_gesture: bool = false) -> void:
	if wb.applied.is_empty(): return
	_sync_world()
	var now := Time.get_ticks_usec()
	var coalesced := zoom_gesture and _last_zoom_usec > 0 and now - _last_zoom_usec < 350000
	_last_zoom_usec = now if zoom_gesture else 0
	if coalesced: return
	var view := current_view()
	if not history.is_empty() and history.back() == view: return
	history.append(view)
	if history.size() > HISTORY_LIMIT: history.pop_front()


func previous_reason(except_window: Window = null) -> String:
	_sync_world()
	if history.is_empty(): return "No previous camera view in this World."
	var current := current_view()
	var different := false
	for view: Dictionary in history:
		if view != current: different = true; break
	if not different: return "No different camera view in this World."
	return unavailable(except_window)


func previous_view() -> bool:
	var reason := previous_reason()
	if not reason.is_empty(): return wb.refuse(reason)
	var current := current_view()
	while not history.is_empty():
		var view: Dictionary = history.pop_back()
		if view != current:
			_restore(view)
			return true
	return wb.refuse("No different camera view in this World.")


func _restore(view: Dictionary) -> void:
	wb._focus_pending = false
	wb._select_camera_mode(0)
	wb._set_view(view.origin, view.size)
	_last_zoom_usec = 0


func fit_world() -> bool:
	var reason := unavailable()
	if not reason.is_empty(): return wb.refuse(reason)
	wb.set_camera(2)
	return true


func selection_reason(except_window: Window = null) -> String:
	if not selection_rectangle().has_area(): return "Select a region first."
	return unavailable(except_window)


func selection_rectangle() -> Rect2i:
	if is_instance_valid(wb.strata) and wb.strata.enabled() and wb.strata.active_layer() != "play":
		return wb.strata.selection
	return wb.paint_editor.selection if is_instance_valid(wb.paint_editor) else Rect2i()


# Returning to a recorded job moves the camera only when necessary.
# Keep the current magnification if the footprint already fits in this view.
func reveal_selection(window: Window) -> bool:
	var reason := selection_reason(window)
	if not reason.is_empty(): return wb.refuse(reason)
	var region := selection_rectangle()
	var size: Vector2i = wb.host.current_view_size
	if Rect2(wb.host.camera_origin,Vector2(size)).encloses(Rect2(region)): return true
	if region.size.x>size.x or region.size.y>size.y: return fit_selection(window)
	remember_view()
	_restore({"origin":Vector2(region.position)+Vector2(region.size-size)*0.5,"size":size})
	return true


func fit_selection(except_window: Window = null) -> bool:
	var reason := selection_reason(except_window)
	if not reason.is_empty(): return wb.refuse(reason)
	var selected: Rect2i = selection_rectangle()
	var extent: Vector2i = wb.Setup.extent_of(wb.applied)
	selected = selected.intersection(Rect2i(Vector2i.ZERO, extent))
	if not selected.has_area(): return wb.refuse("The selection is outside this World.")
	var padding := maxi(4, ceili(float(maxi(selected.size.x, selected.size.y)) * 0.08))
	var size := (selected.size + Vector2i.ONE * padding * 2).min(extent)
	var canvas: Vector2 = wb.host.world_view.size
	# Fill the available canvas aspect while preserving the complete selection.
	# _set_view retains legal native extent bounds and the renderer letterboxes
	# if those bounds prevent the requested aspect.
	if canvas.x > 0.0 and canvas.y > 0.0:
		var aspect := canvas.x / canvas.y
		if float(size.x) / float(size.y) < aspect: size.x = mini(extent.x, ceili(size.y * aspect))
		else: size.y = mini(extent.y, ceili(size.x / aspect))
	remember_view()
	_restore({"origin":Vector2(selected.position) + Vector2(selected.size - size) * 0.5,"size":size})
	return true


func focus_inspected() -> bool:
	var reason := unavailable()
	if not reason.is_empty(): return wb.refuse(reason)
	if wb.selected_id() <= 0: return wb.refuse("Select an actor to focus.")
	remember_view()
	wb._select_camera_mode(0)
	wb.focus_selected()
	return true


func bookmark_reason(slot: int, recall: bool = false, except_window: Window = null) -> String:
	_sync_world()
	if slot < 1 or slot > BOOKMARK_COUNT: return "Unknown camera bookmark."
	if recall and not bookmarks.has(slot): return "Bookmark %d is empty in this World." % slot
	return unavailable(except_window)


func save_bookmark(slot: int) -> bool:
	var reason := bookmark_reason(slot)
	if not reason.is_empty(): return wb.refuse(reason)
	bookmarks[slot] = current_view()
	wb.message = "Camera bookmark %d stored for this World · Alt+%d recalls it." % [slot, slot]
	return true


func recall_bookmark(slot: int) -> bool:
	var reason := bookmark_reason(slot, true)
	if not reason.is_empty(): return wb.refuse(reason)
	remember_view()
	_restore(bookmarks[slot])
	wb.message = "Camera bookmark %d · Free camera." % slot
	return true


func zoom_size(direction: int, extent: Vector2i, fine_override: bool = false) -> Vector2i:
	var current: Vector2i = wb.host.current_view_size
	if not fine_zoom and not fine_override: return Vector2i.ZERO
	var factor := zoom_step if direction > 0 else 1.0 / zoom_step
	# Integer view dimensions retain exact native-cell picking through the
	# existing shared transform; camera origin itself stays continuous.
	var size := Vector2i((Vector2(current) * factor).round()).clamp(Vector2i(8,8).min(extent), extent)
	return size
