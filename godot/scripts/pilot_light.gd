class_name CyberPilotLight
extends Node
## A torch the piloted actor carries. It sits on the body as it is drawn this frame and points at the cursor, or where the right
## stick points, and is one more lamp for light_emitters.gd: same rays, same soft shade, same air. Presentation only. It asks the
## host where the pilot and the cursor are and sends nothing back, so aiming, moving and editing never notice it.
## The torch at the cursor in the Lighting panel is another thing: that one is for an author who wants to look around.
const KEYS := {"L":KEY_L,"T":KEY_T,"Y":KEY_Y,";":KEY_SEMICOLON,"'":KEY_APOSTROPHE,"Backspace":KEY_BACKSPACE,"Insert":KEY_INSERT,"None":KEY_NONE}
const PAD := JOY_BUTTON_RIGHT_STICK
# name: least, most, default
const RANGES := {"flash_power":[0.1,3.0,1.4],"flash_width":[12.0,110.0,46.0],"flash_reach":[80.0,700.0,330.0],"flash_focus":[0.0,1.0,1.0],"flash_warm":[0.0,1.0,0.45]}
var host: Node
var lit := false
var key := "L"
var settings := {}                     # the ranges above
var at := Vector2.ZERO                 # where the lens is, in cells, and where it points: for tests and the cue
var aim := Vector2.RIGHT
var changed := func(_on: bool) -> void: pass
# Where the mouse is, in the World view. A test says so itself, and the desktop's own cursor stays where it is.
var pointer := func() -> Vector2: return host.world_view.get_local_mouse_position()
var _known := false


func _init() -> void:
	for name_: String in RANGES: settings[name_] = RANGES[name_][2]


func take(values: Dictionary) -> void:
	for name_: String in RANGES: if values.has(name_): settings[name_] = clampf(float(values[name_]),RANGES[name_][0],RANGES[name_][1])
	if values.get("flash") is bool: lit = values.flash
	if KEYS.has(str(values.get("flash_key",""))): key = values.flash_key


func toggle() -> void:
	lit = not lit
	changed.call(lit)


# Reached only by what nobody else wanted: the host has already given the pilot, the tools and every shortcut their keys.
func _unhandled_input(event: InputEvent) -> void:
	if host == null or pilot() < 0: return
	if event is InputEventJoypadButton and event.pressed and event.button_index == PAD: toggle()
	elif event is InputEventKey and event.pressed and not event.echo and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed) \
			and KEYS[key] != KEY_NONE and (event.keycode if event.keycode != KEY_NONE else event.physical_keycode) == KEYS[key] and not _busy():
		toggle()
		get_viewport().set_input_as_handled()


func _busy() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit or (host.shared_workbench != null and host.shared_workbench.modal_input_blocked())


## The actor under human hands, or -1.
func pilot() -> int:
	if host.shared_workbench != null: return int(host.shared_workbench.pilot_slot)
	return 0 if host.has_method("actor_human_control_active") and host.actor_human_control_active() else -1


## The lamp for this frame, or nothing. casters: who casts, in the order their shadows are drawn, so that the wearer can be left out.
func row(casters: Array) -> Dictionary:
	if not lit: return {}
	var who := pilot()
	var overlay: Control = host.physical_actor_overlay
	if who < 0 or not is_instance_valid(overlay): return {}
	var body: Variant = null
	for part: Dictionary in overlay._parts:
		if int(part.actor_id) == who:
			body = part
			break
	if body == null: return {}
	var pose: Transform2D = body.transform
	var size_: Vector2 = body.size
	var eye: Vector2 = pose.origin-Vector2(0.0,minf(size_.y*0.28,3.0))
	_look(eye)
	at = eye+aim*minf(size_.x*0.5+0.8,4.5)
	var worn := 0
	for i: int in casters.size(): if int(casters[i].id) == who and casters[i].get("body",true): worn = i+1
	var warm := float(settings.flash_warm)
	var colour := Color(0.82,0.91,1.0).lerp(Color(1.0,0.84,0.60),warm)*(float(settings.flash_power)*1.9)
	var reach := float(settings.flash_reach)
	return {"at":at,"aim":aim,"reach":reach,"cone":cos(deg_to_rad(float(settings.flash_width))*0.5),"edge":0.5,"source":0.06,"colour":colour,"falloff":0.55,
		"profile":2.0 if float(settings.flash_focus) > 0.5 else 0.0,"owner":worn,"shadows":true}


func _look(eye: Vector2) -> void:
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var stick := Vector2(Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_X),Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.35:
			aim = stick.normalized()
			_known = true
			return
	var spot: Vector2 = pointer.call()
	if host.view_content_rect().has_point(spot):
		var to: Vector2 = host.world_position_from_local_point(spot)-eye
		if to.length() > 1.5:
			aim = to.normalized()
			_known = true
	elif not _known: aim = Vector2.RIGHT
