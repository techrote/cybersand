extends SceneTree
## Real engine pressed-state regression. Browser DOM blur delivery is separately
## exercised by the shell route; this fixture verifies the shared clear ordering.
class FocusHost:
	extends "res://scripts/main.gd"
	var cancellations := 0
	var cancelled_while_pressed := false
	func cancel_playable_course_input() -> void:
		cancellations += 1
		cancelled_while_pressed = Input.is_physical_key_pressed(KEY_W) \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var host := FocusHost.new()
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	_check(Input.is_physical_key_pressed(KEY_W) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"Fixture holds real engine keyboard and pointer state without a keyup")
	host.release_browser_focus_input()
	Input.flush_buffered_events()
	_check(host.cancellations == 1 and host.cancelled_while_pressed,
		"Existing gesture and actor cancellation runs before synthetic releases")
	_check(not Input.is_physical_key_pressed(KEY_W) and not Input.is_key_pressed(KEY_W),
		"Canvas-focus cancellation clears physical and logical keyboard state")
	_check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"Canvas-focus cancellation clears a pointer button whose release occurred elsewhere")
	host.release_browser_focus_input()
	_check(host.cancellations == 2 and not host.cancelled_while_pressed,
		"Repeated canvas/window focus notifications remain safe")
	host.free()
	print("Web focus input: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
