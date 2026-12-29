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

func mount(bench: Control) -> void:
	wb = bench
	name = "Cableworks"
	hide()
	wb.add_child(self)
	wb.actions.register_action("drive.cableworks","Cableworks · pilot strip",
		"Show the Cableworks pilot status, equipment and quick slots.",_show)

func _show() -> bool:
	if wb.workspace_layout.canvas_only: wb.workspace_layout.toggle_canvas()
	if not wb.workspace_layout.group_visible("instruments"): wb.workspace_layout.toggle_group("instruments")
	if _model() not in Settings.IDS: return wb.refuse("Pilot a Cableworks actor first.")
	return true

func _build() -> void:
	_title = wb._button(self,"",func() -> void: quick = not quick)
	_title.focus_mode = FOCUS_NONE
	_title.tooltip_text = "Toggle lightweight profile keys. Holds, reserve and motion carry over."
	_tools = wb._button(self,"",_next_tool)
	_tools.focus_mode = FOCUS_NONE
	_tools.tooltip_text = "Cycle equipment. M uses it independently of the rope."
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
	mode.tooltip_text = "Keep the line after letting go of Space. Shift or C detaches."

func _model() -> String:
	if wb.pilot_slot < 0 or wb.host.physical_actor_session == null: return ""
	return str(wb.actor(wb.applied,wb.pilot_id()).get("model",""))

func _next_tool() -> void:
	tool = (tool+1) % Tools.TOOLS.size()

func cancel() -> void:
	_slot = 0
	_last_jets = Vector2i.ZERO

func held(key: Key) -> bool:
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
	if not host._actor_window_has_focus() or wb.busy() or wb.actor_interaction.blocks_human_input(): return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	var key: Key = bindings.find_key(code) if code in bindings.values() else code
	var slot := SLOTS.find(key)+1
	if slot and (not quick or model not in Settings.QUICK or event.shift_pressed): return false
	if not slot and key not in KEYS: return false
	if host.paused: return slot > 0 # Do not replace the paused pilot with a fleet actor.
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
	if _session != session.get_instance_id() or _pilot != wb.pilot_id():
		_session = session.get_instance_id()
		_pilot = wb.pilot_id()
		tool = 0
	var view: Dictionary = session.workbench_input_view(wb.pilot_slot)
	var line: Dictionary = view.get("cable",{})
	var profile := str(line.get("profile",model))
	var i := Settings.IDS.find(profile)
	if i < 0: return
	_title.disabled = i >= 3
	_title.text = TITLES[i] + (("  ·  1 2 3" if quick else "  ·  slots off") if i < 3 else "")
	_tools.text = "T ▸ %s [M]" % Tools.TOOLS[tool]
	_reserve.text = "Jet %.1f / %.0f" % [line.get("reserve",0),line.get("capacity",0)] if i < 3 else ""
	var event := str(line.get("event","")) if line.get("event_time",0.0) > 0 else ""
	var status := str(view.get("equipment",{}).get("salvage",""))
	if wb.host.paused: event = "Paused"
	elif wb.host._actor_input_rearm: event = "Release keys"
	var hint := ["A/D pump","Q/E burst","S brake","S brake","W leap · S grab"]
	_state.text = "  ·  ".join([event,status,hint[i],"Space cast · X/Z reel"].filter(func(s): return not s.is_empty()))
	_state.tooltip_text = _state.text
