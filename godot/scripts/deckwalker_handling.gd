extends RefCounted

# Authored banks, scoped to the named Acrobat. Editing a bank does not
# construct a new body or give the actor another mid-air action.
const PROFILES := ["arcade", "physical", "original"]
# Label, min, max, step, Arcade, Physical, tooltip.
const FIELDS := {
	"speed":["Speed",40,150,1,106,79,"Run speed in cells/s, relative to the floor. A shove can carry you faster."],
	"accel":["Thrust",200,1600,10,1120,510,"Ground acceleration in cells/s². Force scales with the assembly mass."],
	"reverse":["Reverse",300,2200,10,1650,650,"Acceleration when changing direction, in cells/s²."],
	"brake":["Coast drag",40,1200,10,740,190,"Deceleration on releasing movement, in cells/s². Hold brake to stop harder."],
	"air":["Air steer",40,900,5,470,175,"Mid-air acceleration in cells/s², with no speed reset at takeoff."],
	"slide":["Slide steer",30,420,5,235,115,"Steering during a held slide, in cells/s². Tap for a roll."],
	"jump":["Jump",45,96,1,94,80,"Launch speed at standard gravity (156 cells/s²). Scales with √gravity within the impulse cap."],
	"cut":["Jump cut",180,1500,10,990,350,"Deceleration on early release in cells/s². More gives shorter hops."],
	"fall":["Fall %",100,220,5,165,110,"Percent of rig gravity on descent. A glide still uses the normal finite reserve."],
	"coyote":["Edge ms",0,200,5,120,85,"Time to jump after stepping off a ledge. Deliberate drops suppress this grace."],
	"buffer":["Buffer ms",20,240,5,160,115,"Queue a jump just before contact. Holding jump does not repeat it."],
	"lead":["View ms",0,350,5,185,115,"Horizontal look-ahead in Follow selected. Zero keeps the original centred camera."],
}
const GROUPS := {
	"Run":["speed","accel","reverse","brake","air","slide"],
	"Jump & view":["jump","cut","fall","coyote","buffer","lead"]
}
const KEYS := {"left":KEY_A, "right":KEY_D, "up":KEY_W, "down":KEY_S,
	"jump":KEY_SPACE, "slide":KEY_SHIFT, "brake":KEY_C, "lean left":KEY_Q, "lean right":KEY_E,
	"trigger":KEY_M, "alternate":KEY_SLASH, "drop":KEY_N, "attach":KEY_U, "cycle":KEY_COMMA, "interact":KEY_I}
const ARROWS := {KEY_LEFT:KEY_A, KEY_RIGHT:KEY_D, KEY_UP:KEY_W, KEY_DOWN:KEY_S}
const PAD := {"jump":JOY_BUTTON_A, "slide":JOY_BUTTON_B, "brake":JOY_BUTTON_X,
	"lean left":JOY_BUTTON_LEFT_SHOULDER, "lean right":JOY_BUTTON_RIGHT_SHOULDER,
	"cycle":JOY_BUTTON_DPAD_LEFT, "interact":JOY_BUTTON_DPAD_RIGHT,
	"drop":JOY_BUTTON_DPAD_DOWN, "attach":JOY_BUTTON_DPAD_UP}
const SPARES := [KEY_T,KEY_Y,KEY_KP_0,KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4,
	KEY_KP_5,KEY_KP_6,KEY_KP_7,KEY_KP_8,KEY_KP_9]


static func stock() -> Dictionary:
	var result := {"profile":"arcade", "arcade":{}, "physical":{}, "bindings":KEYS.duplicate()}
	for field: String in FIELDS:
		result.arcade[field] = FIELDS[field][4]
		result.physical[field] = FIELDS[field][5]
	return result


static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
		and value >= low and value <= high and float(value) == floorf(float(value))


static func valid(config: Variant) -> bool:
	if not config is Dictionary or config.size() != 4 or not config.has_all(["profile","bindings","arcade","physical"]) \
			or not config.profile is String or config.profile not in PROFILES: return false
	for bank: String in ["arcade","physical"]:
		var values: Variant = config[bank]
		if not values is Dictionary or values.size() != FIELDS.size(): return false
		for field: String in FIELDS:
			if not _integer(values.get(field),FIELDS[field][1],FIELDS[field][2]) \
					or int(values[field]) % int(FIELDS[field][3]) != 0: return false
	var bindings: Variant = config.bindings
	if not bindings is Dictionary or bindings.size() != KEYS.size(): return false
	var seen := {}
	for name: String in KEYS:
		var code: Variant = bindings.get(name)
		if not _integer(code,1,KEY_KP_9) or seen.has(int(code)) \
				or (int(code) not in KEYS.values() and int(code) not in SPARES): return false
		seen[int(code)] = true
	return true


static func compare(config: Dictionary) -> Dictionary:
	var next := config.duplicate(true)
	next.profile = "physical" if config.profile == "arcade" else "arcade"
	return next


static func rebind(config: Dictionary, action: String, code: Key) -> Dictionary:
	if not KEYS.has(action) or (code not in KEYS.values() and code not in SPARES): return {}
	var next := config.duplicate(true)
	for other: String in KEYS:
		if int(next.bindings[other]) == code:
			next.bindings[other] = config.bindings[action]
			break
	next.bindings[action] = code
	return next


static func apply(session, config: Dictionary, actor_id: int = 0) -> void:
	if session == null or (not config.is_empty() and not valid(config)): return
	var selected: int = session.slot_for_instance(actor_id) if actor_id > 0 else -1
	for slot: int in range(session._rigs.size()):
		var rig = session._rigs[slot]
		if rig.rig_id == &"acrobat" and rig._player_controller != null:
			var name: String = config.get("profile","original") if actor_id == 0 or selected == slot else "original"
			if not config.is_empty() and (actor_id == 0 or selected == slot): rig.enable_traversal()
			rig._player_controller.configure(name,config.get(name,{}))


static func caption(config: Dictionary, action: String) -> String:
	return OS.get_keycode_string(config.bindings[action])


static func hud(config: Dictionary, movement: Dictionary) -> String:
	return "%s · %s" % [str(config.profile).capitalize(),str(movement.get("mode","ready")).capitalize()]


# Logical keys and the physical-only fallback for legacy synthetic events
# share the Workbench sampler. Arrow keys and pad controls remain aliases.
static func _key(key: Key, config: Dictionary, host) -> bool:
	if OS.has_feature("web") and host._web_pilot_held(key): return true
	var direction: Key = ARROWS.get(key,key)
	if host.workbench_toggle_hold and not host._actor_input_rearm and direction in ARROWS.values():
		return host._workbench_key(direction)
	var code: Key = key if key in ARROWS else int(config.bindings[KEYS.find_key(key)]) as Key
	return Input.is_key_pressed(code) or Input.is_physical_key_pressed(code)


static func reader(config: Dictionary, host) -> Callable:
	return _key.bind(config,host)


static func held(config: Dictionary, action: String, host) -> bool:
	if _key(KEYS[action],config,host): return true
	var pads := Input.get_connected_joypads()
	return not pads.is_empty() and pad_held(action,pads[0])


static func pad_held(action: String, pad: int) -> bool:
	if action == "trigger": return Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_RIGHT) > 0.3
	if action == "alternate": return Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT) > 0.3
	return PAD.has(action) and Input.is_joy_button_pressed(pad,PAD[action])


static func matches(config: Dictionary, action: String, event: InputEvent) -> bool:
	if event is InputEventKey:
		if event.echo or event.ctrl_pressed or event.meta_pressed: return false
		var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		return code == int(config.bindings[action]) or ARROWS.get(code,KEY_NONE) == KEYS[action]
	if event is InputEventJoypadButton and PAD.has(action):
		var pads := Input.get_connected_joypads()
		return not pads.is_empty() and pads[0] == event.device and event.button_index == PAD[action]
	return false


static func key_input(wb: Control, event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion) \
			or not wb.applied.has("deckwalker") \
			or wb.pilot_id() != int(wb.applied.deckwalker.actor) or wb.pilot_slot < 0 \
			or wb.actor(wb.applied,wb.pilot_id()).get("model","") != "acrobat": return false
	var host: Control = wb.host
	var focus := wb.get_viewport().gui_get_focus_owner()
	if host.paused or not host._actor_window_has_focus() or focus is LineEdit or focus is TextEdit \
			or wb.busy() or wb.modal_input_blocked() or wb.actor_interaction.blocks_human_input(): return false
	if event is InputEventJoypadMotion:
		var pads := Input.get_connected_joypads()
		if pads.is_empty() or event.device != pads[0]: return false
		if event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT] and not host._actor_input_rearm:
			host._publish_workbench_keyboard()
		# Suppress UI movement from the selected stick during play.
		return true
	if event is InputEventKey:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if event.ctrl_pressed or event.meta_pressed or (event.alt_pressed and key != KEY_ALT):
			if not host._actor_input_rearm: host.cancel_playable_course_input()
			return false
		# A bare Alt tap remains an alias. Wait until release to distinguish
		# it from a window manager chord such as Alt+Tab or Alt+Enter.
		if key == KEY_ALT:
			if event.echo: return true
			if event.pressed:
				host._deck_alt_armed = not host._actor_input_rearm
			else:
				if host._deck_alt_armed and not host._actor_input_rearm:
					host._deck_alt_tap = true
					host._publish_workbench_keyboard()
					host._deck_alt_tap = false
				host._deck_alt_armed = false
			return true
	var session: Node = host.physical_actor_session
	if is_instance_valid(session) and session.industry_actor==wb.pilot_slot \
			and preload("res://scripts/industry_grip.gd").handles(session._rigs[wb.pilot_slot]._industry.config,event):
		# Grip and repair override the Drain and Reset shortcuts only while
		# actively piloting an Industry runner. Editing keeps its shortcuts.
		if not host._actor_input_rearm and not (event is InputEventKey and event.echo):
			host._publish_workbench_keyboard()
		return true
	var config: Dictionary = wb.applied.deckwalker.handling
	for action: String in KEYS:
		if not matches(config,action,event): continue
		if event is InputEventKey and KEYS[action] in ARROWS.values():
			# Translate once for the existing Helm latch and trace.
			var translated: InputEventKey = event.duplicate()
			translated.keycode = KEYS[action]
			if host.workbench_toggle_hold_event(translated): return true
		# The normal actor session already queues accepted short button
		# edges across owner ticks and discards them on cancellation.
		if not host._actor_input_rearm: host._publish_workbench_keyboard()
		return true
	# An unbound WASD key must not fall through to the legacy Helm latch.
	return event is InputEventKey and event.keycode in ARROWS.values()


var _identity := Vector2i(-1,-1)
var _offset := Vector2.ZERO
var _last := Vector2.INF


func follow(wb: Control, frame: Dictionary, dt: float) -> bool:
	if not wb.applied.has("deckwalker") or wb.pilot_slot < 0 or not frame.get("valid",false) \
			or wb.pilot_id() != int(wb.applied.deckwalker.actor) or wb.pilot_id() != frame.get("follow_instance_id",-1) \
			or wb.pilot_id() != wb.selected_id() or frame.get("follow_held",false) or wb._camera_gesture_active() \
			or wb.actor(wb.applied,wb.pilot_id()).get("model","") != "acrobat": return false
	var config: Dictionary = wb.applied.deckwalker.handling
	var lead: float = float(config.get(config.profile,{}).get("lead",0)) * 0.001
	if lead <= 0.0:
		_offset = Vector2.ZERO
		return false
	var origin: Vector2 = frame.follow_target
	var size := Vector2(wb.host.current_view_size)
	var identity := Vector2i(wb.host.physical_actor_session.epoch,wb.pilot_id())
	if not origin.is_finite(): return false
	if _identity != identity or _last.distance_to(origin) > size.y*0.5: _offset = Vector2.ZERO
	_last = origin
	_identity = identity
	var velocity := Vector2.ZERO
	for part: Dictionary in frame.get("parts",[]):
		if part.actor_id == wb.pilot_slot and part.has("cue"):
			velocity = part.cue.get("velocity",Vector2.ZERO)
			break
	# Keep the first half of a hop in view without swinging the camera
	# vertically on each stride. Ease into longer falls and reversals.
	var limit := size * 0.19
	var target := Vector2(velocity.x, maxf(0.0,velocity.y-40.0)*0.65) * lead
	if wb.applied.deckwalker.has("pressure"):
		# Dampen stride-scale wobble and ease the camera into a climb.
		# Abrupt vertical speed changes during a hop stay centred.
		if absf(velocity.x)<6.0: target.x = 0.0
		if velocity.y < -18.0: target.y = maxf(-5.0,(velocity.y+18.0)*lead*0.62)
	if not wb.host.paused:
		var blend := 1.0 - exp(-11.0 * clampf(dt,0.0,0.05))
		_offset = _offset.lerp(target.clamp(-limit,limit),blend)
	_offset = _offset.clamp(-limit,limit)
	wb._set_view(origin+_offset-size*0.5,wb.host.current_view_size)
	return true
