class_name CyberWindowPlacement
extends RefCounted

# Godot centres a new window on the primary screen even when it does not fit,
# which can leave part of it on no monitor at all. First-launch placement moves
# only a normal window that is not entirely on one usable screen, title bar
# included. Evaluation/user geometry takes priority over this convenience.

# Returns the screen index and outer rectangle for an outer window size. Keeps the
# primary screen when the window fits there, otherwise prefers the largest screen.
static func plan(outer_size: Vector2i, usable_rects: Array[Rect2i], primary: int) -> Dictionary:
	if usable_rects.is_empty() or outer_size.x <= 0 or outer_size.y <= 0:
		return {}
	var chosen: int = primary if primary >= 0 and primary < usable_rects.size() else 0
	if not _fits(outer_size, usable_rects[chosen]):
		chosen = _largest_screen(outer_size, usable_rects)
	if chosen < 0:
		return {}
	var usable: Rect2i = usable_rects[chosen]
	var size: Vector2i = outer_size.min(usable.size)
	return {"screen":chosen, "rect":Rect2i(usable.position + (usable.size - size) / 2, size)}


static func _fits(outer_size: Vector2i, usable: Rect2i) -> bool:
	return usable.size.x > 0 and usable.size.y > 0 \
		and outer_size.x <= usable.size.x and outer_size.y <= usable.size.y


# A screen that holds the whole window beats one that would shrink it.
static func _largest_screen(outer_size: Vector2i, usable_rects: Array[Rect2i]) -> int:
	var best: int = -1
	for index: int in usable_rects.size():
		var candidate: Rect2i = usable_rects[index]
		if candidate.size.x <= 0 or candidate.size.y <= 0:
			continue
		if best < 0:
			best = index
			continue
		var current: Rect2i = usable_rects[best]
		var candidate_fits: bool = _fits(outer_size, candidate)
		if candidate_fits != _fits(outer_size, current):
			if candidate_fits:
				best = index
		elif candidate.get_area() > current.get_area():
			best = index
	return best


static func is_on_one_screen(outer_rect: Rect2i, usable_rects: Array[Rect2i]) -> bool:
	if outer_rect.size.x <= 0 or outer_rect.size.y <= 0:
		return false
	for usable: Rect2i in usable_rects:
		if _fits(outer_rect.size, usable) and usable.encloses(outer_rect):
			return true
	return false


# Godot/platform launchers can consume engine options before scripts see them.
# Also preserve a client size that differs from the configured ordinary default.
# The explicit user argument/environment guard covers equal-size evaluations too.
static func preserve_requested_geometry(arguments: PackedStringArray,
		user_arguments: PackedStringArray, actual_size: Vector2i,
		configured_size: Vector2i, preserve_environment: String = "") -> bool:
	if preserve_environment == "1" or "--preserve-window-geometry" in user_arguments:
		return true
	for argument: String in arguments:
		for option: String in ["--script", "-s", "--resolution", "--position", "--screen"]:
			if argument == option or argument.begins_with(option + "="):
				return true
	return actual_size != configured_size


# Refuse unusable decoration reports or a usable area smaller than decorations;
# never pass a zero/negative client size to the window system.
static func client_plan(outer: Rect2i, client: Rect2i, target: Rect2i) -> Dictionary:
	var decorations: Vector2i = outer.size - client.size
	var size: Vector2i = target.size - decorations
	if decorations.x < 0 or decorations.y < 0 or size.x <= 0 or size.y <= 0:
		return {}
	return {"rect":Rect2i(target.position + (client.position - outer.position), size)}


static func _observe(window: Window, disposition: String, moved: bool) -> bool:
	print("CYBERSAND_WINDOW_PLACEMENT ", JSON.stringify({
		"disposition":disposition, "moved":moved, "display":DisplayServer.get_name(),
		"client_size":[window.size.x, window.size.y],
		"viewport_size":[window.get_visible_rect().size.x, window.get_visible_rect().size.y],
		"physical_display_qualified":false}))
	return moved


# Applies the plan to a normal top-level desktop window. Returns whether it moved.
# Script-driven fixtures keep the geometry they asked for.
static func apply_at_launch(window: Window) -> bool:
	if window == null:
		return false
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return _observe(window, "host_preserved", false)
	if window.mode != Window.MODE_WINDOWED:
		return _observe(window, "window_mode_preserved", false)
	var configured_size := Vector2i(
		int(ProjectSettings.get_setting("display/window/size/window_width_override", 0)),
		int(ProjectSettings.get_setting("display/window/size/window_height_override", 0)))
	if configured_size.x <= 0:
		configured_size.x = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	if configured_size.y <= 0:
		configured_size.y = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	if preserve_requested_geometry(OS.get_cmdline_args(), OS.get_cmdline_user_args(),
			window.size, configured_size, OS.get_environment("CYBERSAND_PRESERVE_WINDOW_GEOMETRY")):
		return _observe(window, "requested_geometry_preserved", false)
	var usable_rects: Array[Rect2i] = []
	for index: int in range(DisplayServer.get_screen_count()):
		usable_rects.append(DisplayServer.screen_get_usable_rect(index))
	var outer_position: Vector2i = window.get_position_with_decorations()
	var outer_size: Vector2i = window.get_size_with_decorations()
	if is_on_one_screen(Rect2i(outer_position, outer_size), usable_rects):
		return _observe(window, "already_contained", false)
	var placement: Dictionary = plan(outer_size, usable_rects, DisplayServer.get_primary_screen())
	if placement.is_empty():
		return _observe(window, "usable_bounds_unavailable", false)
	var target: Rect2i = placement.rect
	# Window position and size address the client area inside the decorations.
	var client: Dictionary = client_plan(Rect2i(outer_position, outer_size),
		Rect2i(window.position, window.size), target)
	if client.is_empty():
		return _observe(window, "decoration_bounds_refused", false)
	window.size = client.rect.size
	window.position = client.rect.position
	return _observe(window, "placed", true)
