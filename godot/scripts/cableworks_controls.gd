extends HBoxContainer

# An extension of the Workbench pilot sampler. The profile lives in the rig.
# Only edges pending immediate publication and player preferences live here.
const Settings = preload("res://scripts/cableworks_settings.gd")
const Tools = preload("res://scripts/cableworks_tools.gd")
const TITLES := ["Pure Rope","Sidejet","Hotkey Hauler","Winchbug","Trihex"]
const SLOTS := [KEY_1, KEY_2, KEY_3]
const KEYS := [KEY_SPACE, KEY_SHIFT, KEY_C, KEY_X, KEY_Z, KEY_Q, KEY_E, KEY_M, KEY_T]
var wb: Control
var quick := true
var latch := false
var tuning := {}
var bindings := {}
var tool := 0
var _slot := 0
var _last_jets := Vector2i.ZERO
var _title: Button
var _tools: Button
var _state: Label
var _reserve: Label
var _pilot := 0
var _session := 0
var _pilot_model := ""
var _profile := ""
var panel: Window

func mount(bench: Control) -> void:
	wb = bench
	name = "Cableworks"
	hide()
	wb.add_child(self)
	wb.actions.register_action("drive.cableworks","Cableworks · tune and remap",
		"Profile-specific pump, reel, lockouts, thrusters, tripod and pilot bindings.",open_tuning)
	wb.actions.register_action("drive.cableworks.strip","Cableworks · pilot strip",
		"Show pilot status, equipment and quick slots. Hide via Pilot instruments.",_show)

func _show() -> bool:
	if _model() not in Settings.IDS: return wb.refuse("Pilot a Cableworks actor first.")
	if wb.workspace_layout.canvas_only: wb.workspace_layout.toggle_canvas()
	if not wb.workspace_layout.group_visible("instruments"): wb.workspace_layout.toggle_group("instruments")
	return true

func open_tuning() -> bool:
	if panel == null:
		panel = preload("res://scripts/cableworks_tuning.gd").new()
		panel.mount(self)
	return panel.present(_profile)

func _build() -> void:
	_title = wb._button(self,"",func() -> void: quick = not quick)
	_title.focus_mode = FOCUS_NONE
	_title.tooltip_text = "Toggle quick profiles. Off restores Workbench fleet selection. Swapping profiles keeps rope, reserve and motion."
	_tools = wb._button(self,"",_next_tool)
	_tools.focus_mode = FOCUS_NONE
	_reserve = Label.new()
	_reserve.add_theme_color_override("font_color",Color("70e5cf"))
	add_child(_reserve)
	_state = Label.new()
	_state.clip_text = true
	_state.size_flags_horizontal = SIZE_EXPAND_FILL
	_state.mouse_filter = MOUSE_FILTER_PASS
	add_child(_state)
	var mode: Button = wb._button(self,"Latch",func() -> void: latch = not latch)
	mode.focus_mode = FOCUS_NONE
	mode.toggle_mode = true
	mode.tooltip_text = "Keep the rope after letting go. Use either release key to detach."
	var tune: Button = wb._button(self,"Tune",open_tuning)
	tune.focus_mode = FOCUS_NONE
	tune.tooltip_text = "Edit profile limits and keys. Opening settings releases controls and attachments."

func _model() -> String:
	var session: Node = wb.host.physical_actor_session
	if wb.pilot_slot < 0 or session == null: return ""
	if _session != session.get_instance_id() or _pilot != wb.pilot_id():
		tool = session.workbench_input_view(wb.pilot_slot).get("equipment",{}).get("cw_tool",0)
		_session = session.get_instance_id()
		_pilot = wb.pilot_id()
		_pilot_model = str(wb.actor(wb.applied,_pilot).get("model",""))
		_profile = _pilot_model
	return _pilot_model

func _next_tool() -> void:
	if wb.host.physical_actor_session.workbench_input_view(wb.pilot_slot).get("equipment",{}).get("drone",false): return
	tool = (tool+1) % Tools.TOOLS.size()

func cancel() -> void:
	_slot = 0
	_last_jets = Vector2i.ZERO

func legend(key: Key) -> String:
	return OS.get_keycode_string(bindings.get(key,key))

func rebind(key: Key, to: Key) -> bool:
	if key not in KEYS and key not in SLOTS: return false
	if to not in KEYS and to not in SLOTS and to not in [KEY_I,KEY_L,KEY_O,KEY_Y,KEY_COMMA,KEY_SLASH] and not (to >= KEY_KP_0 and to <= KEY_KP_9): return false
	for other: Key in KEYS + SLOTS:
		if bindings.get(other,other) == to:
			bindings[other] = bindings.get(key,key)
			break
	bindings[key] = to
	return true

func held(key: Key) -> bool:
	if key in [KEY_X,KEY_Z,KEY_Q,KEY_E,KEY_M] and (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_ALT)): return false
	return wb.host._workbench_key(bindings.get(key,key))

func awaiting_release(action: Dictionary) -> bool:
	if action.primary or action.secondary or action.auxiliary or held(KEY_T): return true
	for key: Key in SLOTS:
		if held(key): return true
	return false

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	var model := _model()
	if model not in Settings.IDS: return false
	var host: Control = wb.host
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	# No fleet replacement on an intercepted number, even while blocked.
	var reserved := code in SLOTS and quick and model in Settings.QUICK
	if not host._actor_window_has_focus() or wb.busy() or wb.actor_interaction.blocks_human_input(): return reserved
	if bindings.has(code) and not code in bindings.values(): return reserved
	var key: Key = bindings.find_key(code) if code in bindings.values() else code
	var slot := SLOTS.find(key)+1
	if slot and (not quick or model not in Settings.QUICK or event.shift_pressed): return false
	if not slot and key not in KEYS: return false
	if host.paused: return reserved # Retain paused editor and placement controls.
	if event.echo or host._actor_input_rearm: return true
	if slot:
		if not event.pressed: return true
		_slot = slot
	elif key == KEY_T:
		if event.pressed: _next_tool()
		return true
	# Reuse the normal sampled action even for a tap shorter than a frame.
	host._publish_workbench_keyboard()
	_slot = 0
	return true

func extend_action(action: Dictionary, ports: Dictionary, view: Dictionary) -> void:
	var profile := str(view.cable.get("profile",view.model))
	if _slot: profile = Settings.QUICK[_slot-1]
	var jets := Vector2i(int(ports.q),int(ports.e))
	var edge := int(jets.y > _last_jets.y)-int(jets.x > _last_jets.x)
	_last_jets = jets
	action.cw_slot = _slot
	action.cw_jet = edge if profile == "cw_sidejet" and not _slot else 0
	action.cw_latch = latch
	action.cw_tuning = tuning.get(profile,{})
	action.cw_tool = tool

func refresh() -> void:
	var model := _model()
	visible = model in Settings.IDS and wb.workspace_layout.group_visible("instruments")
	if not visible: return
	if not is_instance_valid(_title): _build()
	var session: Node = wb.host.physical_actor_session
	var view: Dictionary = session.workbench_input_view(wb.pilot_slot)
	if view.is_empty():
		hide()
		return
	var line: Dictionary = view.get("cable",{})
	_profile = str(line.get("profile",model))
	var i := Settings.IDS.find(_profile)
	if i < 0: return
	_title.disabled = i >= 3
	var slots := "  ·  %s %s %s" % [legend(KEY_1),legend(KEY_2),legend(KEY_3)]
	_title.text = TITLES[i] + ((slots if quick else "  ·  slots off") if i < 3 else "")
	var equipped: bool = view.equipment.has("salvage") and view.equipment.get("usable_id") == "seed_pod" and not view.equipment.get("released",false)
	_tools.disabled = not equipped or view.equipment.get("drone",false)
	_tools.text = "%s ▸ %s [%s]" % [legend(KEY_T),Tools.TOOLS[tool],legend(KEY_M)]
	_tools.tooltip_text = "Cycle tool here or press %s. %s uses it independently of the rope." % [legend(KEY_T),legend(KEY_M)]
	_reserve.text = "Jet %.1f / %.0f" % [line.get("reserve",0),line.get("capacity",0)] if i < 3 else ""
	var event := str(line.get("event","")) if line.get("event_time",0.0) > 0 else ""
	if event == "jet": event = "Burst left" if line.jet < 0 else "Burst right"
	if event.is_empty() and line.get("length",0.0) > 0.0:
		event = "Limit" if line.limited else ("Taut" if line.tension > 0 else "Slack")
		event += " · %.0f cells" % line.length
	if i == 4:
		var motion: Dictionary = view.get("player_movement",{})
		if not motion.is_empty():
			_reserve.text = "%s · %d feet · %.1f" % [motion.get("phase",""),motion.get("feet",0),motion.get("reserve",0)]
			if motion.get("hold") != null: _reserve.text += " · grip"
	var status := str(view.get("equipment",{}).get("salvage",""))
	if not view.equipment.has("salvage"): status = "Toolkit needs Breakable"
	elif view.equipment.get("usable_id") != "seed_pod": status = "Fit Seed Pod for salvage"
	elif view.equipment.get("released",false): status = "U to reattach"
	elif not view.equipment.drone:
		var cooldown := float(view.equipment.cooldown)
		var charge := " · %.0f%%" % view.equipment.charge
		if cooldown > 0.0: charge += " · %.1fs" % cooldown
		_tools.text += charge
	if view.equipment.get("drone",false):
		status = status.replace("M finish",legend(KEY_M)+" finish")
	if wb.host.paused: event = "Paused"
	elif wb.host._actor_input_rearm: event = "Release keys"
	var hint := ["A/D pump","%s/%s burst" % [legend(KEY_Q),legend(KEY_E)],"S brake","S brake","W leap · S grip"]
	var guide := "%s cast · %s/%s reel" % [legend(KEY_SPACE),legend(KEY_X),legend(KEY_Z)]
	if latch: guide += " · %s/%s release" % [legend(KEY_SHIFT),legend(KEY_C)]
	_state.text = "  ·  ".join([event,status,hint[i],guide].filter(func(s): return not s.is_empty()))
	_state.tooltip_text = _state.text
