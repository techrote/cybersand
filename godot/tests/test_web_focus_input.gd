extends SceneTree
## Pinned-engine pressed-state regression. The browser shell route separately
## drives real DOM focus; this fixture uses the same Window event/signal ordering.
# Native tests supply the DOM predicate; all Window and Input operations below
# use the real pinned engine. The browser routes supply actual DOM focus.
class FocusPlatform:
	extends "res://scripts/web_platform.gd"
	var canvas_has_browser_focus := false
	func _browser_owns_canvas_focus() -> bool:
		return canvas_has_browser_focus

const TEST_ACTION := &"cybersand_test_focus_hold"

class FocusHost:
	extends "res://scripts/main.gd"
	var cancellations := 0
	var cancelled_while_pressed := false
	var release_after_cancel := true
	var pointer_cancelled := false
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
	func _exit_tree() -> void:
		pass
	func cancel_playable_course_input() -> void:
		cancellations += 1
		cancelled_while_pressed = Input.is_physical_key_pressed(KEY_W) \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and not event.pressed:
			release_after_cancel = release_after_cancel and cancellations > 0
		if event is InputEventMouseButton and not event.pressed:
			pointer_cancelled = event.canceled
			release_after_cancel = release_after_cancel and cancellations > 0
		# The platform must see keys even when a scene/UI consumes the event.
		get_viewport().set_input_as_handled()

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _key(physical: Key = KEY_W, logical: Key = KEY_W, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = logical
	event.physical_keycode = physical
	event.key_label = logical
	event.pressed = pressed
	return event


func _mouse(button: MouseButton = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _run() -> void:
	var platform := FocusPlatform.new()
	root.add_child(platform)
	platform._install_focus_input_tracking(root)
	var host := FocusHost.new()
	# Supply Main's small onready references without starting its simulation.
	var layout := Control.new()
	layout.name = "Layout"
	host.add_child(layout)
	var world := TextureRect.new()
	world.name = "World"
	world.material = ShaderMaterial.new()
	layout.add_child(world)
	for child_name in ["Status","CourseTiming"]:
		var label := Label.new()
		label.name = child_name
		layout.add_child(label)
	var bodies := Node2D.new()
	bodies.name = "RigidBodies"
	host.add_child(bodies)
	for index in 3:
		var body := RigidBody2D.new()
		body.name = "TestBody%d" % (index+1)
		bodies.add_child(body)
	root.add_child(host)
	current_scene = host
	InputMap.add_action(TEST_ACTION)
	InputMap.action_add_event(TEST_ACTION,_key())
	Input.parse_input_event(_key())
	Input.parse_input_event(_mouse())
	Input.flush_buffered_events()
	_check(Input.is_physical_key_pressed(KEY_W) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"Fixture holds real engine keyboard and pointer state without a keyup")
	_check(platform._held_keys.size() == 1 and platform._held_mouse_buttons.size() == 1,
		"Window observation precedes scene/UI consumption of the real events")
	_check(Input.is_action_pressed(TEST_ACTION),"Fixture also owns the mapped action")
	var echo := _key()
	echo.echo = true
	Input.parse_input_event(echo)
	Input.flush_buffered_events()
	_check(platform._held_keys.size() == 1,"Key-repeat does not accumulate extra held presses")
	# This is the exact pinned Window::_event_callback ordering. Real canvas
	# blur delivery is exercised through ordinary browser actions in the route.
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	root.focus_exited.emit()
	_check(host.cancellations == 2 and host.cancelled_while_pressed,
		"Notification and post-buffer-drain cancellation precede releases")
	_check(host.release_after_cancel,"Release handlers run after gesture and actor cancellation")
	_check(not Input.is_physical_key_pressed(KEY_W) and not Input.is_key_pressed(KEY_W)
		and not Input.is_key_label_pressed(KEY_W),
		"Canvas-focus cancellation clears physical, logical and label key state")
	_check(not Input.is_action_pressed(TEST_ACTION),"Canvas-focus cancellation clears the mapped key action")
	_check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and host.pointer_cancelled,
		"Missing pointer release is delivered as cancellation, never as a click")
	_check(platform._held_keys.is_empty() and platform._held_mouse_buttons.is_empty(),
		"Focus cancellation retires the owned event copies")
	root.focus_exited.emit()
	_check(platform._focus_released_keys == 1 and platform._focus_released_buttons == 1,
		"Repeated canvas/window focus signals do not emit duplicate releases")
	# Blur can arrive between DOM keydown and Godot's buffered-input flush.
	Input.parse_input_event(_key(KEY_Z,KEY_W))
	Input.parse_input_event(_mouse(MOUSE_BUTTON_RIGHT))
	root.focus_exited.emit()
	_check(not Input.is_physical_key_pressed(KEY_Z) and not Input.is_key_pressed(KEY_W),
		"Buffered layout-specific key press is drained then released on blur")
	_check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
		"Buffered pointer press cannot survive focus cancellation")
	_check(platform._focus_released_keys == 2 and platform._focus_released_buttons == 2,
		"Only actual observed outstanding presses are released")
	Input.parse_input_event(_key())
	Input.parse_input_event(_key(KEY_W,KEY_W,false))
	Input.flush_buffered_events()
	root.focus_exited.emit()
	_check(platform._focus_released_keys == 2 and platform._held_keys.is_empty(),
		"An ordinary observed keyup retires its press without a later synthetic release")
	# Embedded menus transfer Godot Window focus without leaving the DOM canvas.
	# Opening one while the pointer is held must not fabricate its closing
	# release reentrantly inside Viewport::_sub_window_grab_focus().
	platform.canvas_has_browser_focus = true
	var previous_embedding: bool = root.gui_embed_subwindows
	root.gui_embed_subwindows = true
	Input.parse_input_event(_key())
	Input.parse_input_event(_mouse())
	Input.flush_buffered_events()
	var popup := PopupMenu.new()
	popup.add_item("Keep open while pointer is held")
	host.add_child(popup)
	var focus_events: Array[bool] = []
	var observe_focus := func() -> void: focus_events.append(true)
	root.focus_exited.connect(observe_focus)
	var releases_before: int = platform._focus_release_count
	popup.popup(Rect2i(16,16,240,80))
	_check(not focus_events.is_empty(),
		"Real embedded PopupMenu delivers root Window focus_exited")
	_check(popup.is_embedded() and popup.visible and popup.has_focus(),
		"Embedded popup remains registered and focused after its opening callback")
	_check(platform._focus_release_count == releases_before,
		"Godot-only focus transfer performs no browser-blur release pass")
	_check(Input.is_physical_key_pressed(KEY_W) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		and platform._held_keys.size() == 1 and platform._held_mouse_buttons.size() == 1,
		"Embedded menu preserves actual held key and opening pointer ownership")
	popup.hide()
	popup.free()
	root.focus_exited.disconnect(observe_focus)
	root.gui_embed_subwindows = previous_embedding
	# A subsequent genuine canvas blur still retires the same held inputs.
	platform.canvas_has_browser_focus = false
	root.focus_exited.emit()
	_check(not Input.is_physical_key_pressed(KEY_W) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		and platform._held_keys.is_empty() and platform._held_mouse_buttons.is_empty(),
		"Real browser focus loss after a menu still clears outstanding input")
	platform._disconnect_focus_input_tracking()
	_check(not root.window_input.is_connected(platform._observe_window_input)
		and not root.focus_exited.is_connected(platform._on_window_focus_exited),
		"Adapter teardown releases its Window signal ownership")
	InputMap.erase_action(TEST_ACTION)
	current_scene = null
	host.free()
	platform.free()
	print("Web focus input: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
