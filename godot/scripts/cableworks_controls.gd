extends HBoxContainer

# An extension of the Workbench pilot sampler. The profile lives in the rig.
# Only edges pending immediate publication and player preferences live here.
const Settings = preload("res://scripts/cableworks_settings.gd")
const Tools = preload("res://scripts/cableworks_tools.gd")
const TITLES := ["Pure Rope","Sidejet","Hotkey Hauler","Winchbug","Trihex"]
const SLOTS := [KEY_1, KEY_2, KEY_3]
const KEYS := [KEY_SPACE, KEY_SHIFT, KEY_C, KEY_X, KEY_Z, KEY_Q, KEY_E, KEY_M, KEY_T, KEY_Y, KEY_O]
var camera := preload("res://scripts/cableworks_camera.gd").new()
var wb: Control
var quick := true
var latch := false
var tuning := {}
var alternate := {}
var bank_b := false
var brace := 0
var guide_on := true
var _bank: Button
var _shape: Button
var _live: PanelContainer
var _adjust: Button
var _latch: Button
var _bank_key := ""
var _picker: PanelContainer
var _down := {}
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
	for profile: String in Settings.IDS:
		alternate[profile] = Settings.preset(profile,"Physical")
	wb.add_child(self)
	preload("res://scripts/cableworks_presets.gd").attach(self)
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

func swap_banks() -> void:
	if is_instance_valid(_live): _live.hide()
	var previous := tuning
	tuning = alternate
	alternate = previous
	bank_b = not bank_b
	_bank_key = ""

func _update_bank(profile: String) -> void:
	var key := "%s/%s/%d/%d" % [profile,bank_b,hash(tuning.get(profile,{})),bindings.get(KEY_Y,KEY_Y)]
	if _bank_key == key: return
	_bank_key = key
	var current := Settings.resolve(profile,{"cw_tuning":tuning.get(profile,{})})
	var label := "Custom"
	for candidate: String in Settings.presets(profile):
		if Settings.preset(profile,candidate) == current:
			label = candidate
			break
	if label == "Custom" and is_instance_valid(panel):
		for saved: String in panel.library.rides.get(profile,{}):
			if panel.library.rides[profile][saved].tune == current:
				label = saved.left(15)+"…" if saved.length()>16 else saved
				break
	_bank.text = "%s · %s [%s]" % ["B" if bank_b else "A",label,legend(KEY_Y)]
	_bank.tooltip_text = "Swap both banks live. Current reel %.0f cells/s, pump %.0f cells/s², range %.0f, catch assist %.1f°." % [
		current.reel,current.pump,current.reach,current.assist]

func _cycle_shape() -> void:
	brace = (brace+1)%Tools.BRACES.size()

static func style_popup(box: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0c1724f7")
	style.border_color = Color("405d70")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6.0)
	box.add_theme_stylebox_override("panel",style)

func _build() -> void:
	_title = wb._button(self,"",func() -> void: quick = not quick)
	_title.focus_mode = FOCUS_NONE
	_title.tooltip_text = "Toggle quick profiles. Off restores Workbench fleet selection. Swapping profiles keeps rope, reserve and motion."
	_tools = wb._button(self,"",_next_tool)
	_tools.focus_mode = FOCUS_NONE
	_shape = wb._button(self,"",_cycle_shape)
	_shape.focus_mode = FOCUS_NONE
	_shape.tooltip_text = "Cycle the steel footprint. The preview is checked again on placement."
	# A popup Window would revoke the pilot lease on focus change. Keep
	# direct tool selection in the same viewport with focusless controls.
	_picker = PanelContainer.new()
	style_popup(_picker)
	_picker.top_level = true
	_picker.z_index = 50
	_tools.add_child(_picker)
	_picker.hide()
	var options := GridContainer.new()
	options.columns = 3
	_picker.add_child(options)
	for index in Tools.TOOLS.size():
		var choice: Button = wb._button(options,Tools.TOOLS[index],_choose_tool.bind(index))
		choice.focus_mode = FOCUS_NONE
	var guide := CheckButton.new()
	guide.text = "Aim guide"
	guide.focus_mode = FOCUS_NONE
	guide.tooltip_text = "Estimated arcs include your velocity and the first bank. Brace placement is checked again on use."
	guide.button_pressed = guide_on
	guide.toggled.connect(func(enabled: bool) -> void:
		guide_on = enabled
		_picker.hide())
	options.add_child(guide)
	_tools.gui_input.connect(func(event: InputEvent) -> void:
		if _tools.disabled or not event is InputEventMouseButton: return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_live.hide()
			_tools.accept_event()
			_picker.position = _tools.global_position+Vector2.DOWN*_tools.size.y
			_picker.visible = not _picker.visible)
	_reserve = Label.new()
	_reserve.add_theme_color_override("font_color",Color("70e5cf"))
	add_child(_reserve)
	_state = Label.new()
	_state.clip_text = true
	_state.size_flags_horizontal = SIZE_EXPAND_FILL
	_state.mouse_filter = MOUSE_FILTER_PASS
	add_child(_state)
	_bank = wb._button(self,"",swap_banks)
	_bank.focus_mode = FOCUS_NONE
	var mode: Button = wb._button(self,"Latch",func() -> void: latch = not latch)
	_latch = mode
	mode.focus_mode = FOCUS_NONE
	mode.toggle_mode = true
	mode.tooltip_text = "Keep the rope after letting go. Use either release key to detach."
	_live = preload("res://scripts/cableworks_live.gd").new()
	_live.mount(self)
	_adjust = wb._button(self,"±",func() -> void:
		_picker.hide()
		_live.toggle())
	_adjust.focus_mode = FOCUS_NONE
	_adjust.tooltip_text = "Adjust this ride live. Keep the current line, pilot and momentum."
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

func _choose_tool(index: int) -> void:
	if is_instance_valid(_picker): _picker.hide()
	var session: Node = wb.host.physical_actor_session
	if session == null: return
	var gear: Dictionary = session.workbench_input_view(wb.pilot_slot).get("equipment",{})
	if not gear.has("salvage") or gear.get("drone",false) or gear.get("released",false) or gear.get("usable_id") != "seed_pod": return
	tool = index

func _next_tool() -> void:
	_choose_tool((tool+1) % Tools.TOOLS.size())

func cancel() -> void:
	_down.clear()
	if is_instance_valid(_live): _live.hide()
	if is_instance_valid(_picker): _picker.hide()
	_slot = 0
	_last_jets = Vector2i.ZERO

func legend(key: Key) -> String:
	return OS.get_keycode_string(bindings.get(key,key))

static func valid_binding(to: Key) -> bool:
	return to in KEYS or to in SLOTS or to in [KEY_I,KEY_L,KEY_COMMA,KEY_SLASH] or (to >= KEY_KP_0 and to <= KEY_KP_9)

func rebind(key: Key, to: Key) -> bool:
	if key not in KEYS and key not in SLOTS: return false
	if not valid_binding(to): return false
	# Number keys stay in the fleet namespace when quick slots are off.
	if (key in SLOTS) != (to in SLOTS): return false
	for other: Key in KEYS + SLOTS:
		if bindings.get(other,other) == to:
			bindings[other] = bindings.get(key,key)
			break
	bindings[key] = to
	return true

func held(key: Key) -> bool:
	var pressed: bool = wb.host._workbench_key(bindings.get(key,key))
	if key not in KEYS: return pressed
	if not pressed:
		_down.erase(key)
		return false
	# A shortcut must neither press C/Shift nor duplicate a held trigger
	# when the modifier is released. Keep a prior cast until real key-up.
	if not _down.has(key):
		_down[key] = not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_ALT))
	return _down[key]

func awaiting_release(action: Dictionary) -> bool:
	if action.primary or action.secondary or action.auxiliary or held(KEY_T) or held(KEY_Y) or held(KEY_O): return true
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
	elif key == KEY_Y:
		if event.pressed: swap_banks()
		return true
	elif key == KEY_O:
		if event.pressed and tool == Tools.BEAM and is_instance_valid(_tools) and not _tools.disabled: _cycle_shape()
		return true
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
	action.cw_jet = edge if not _slot else 0 # Motor checks the admitted profile.
	action.cw_latch = latch
	action.cw_tuning = tuning.get(profile,{})
	action.cw_tool = tool
	action.cw_guide = guide_on
	if tool == Tools.BEAM: action.cw_brace = brace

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
	if _live.visible and _live.profile != _profile: _live.hide()
	_update_bank(_profile)
	_latch.set_pressed_no_signal(latch)
	_title.disabled = i >= 3
	if _title.disabled: _title.add_theme_color_override("font_disabled_color",Color("c6d9e5"))
	var slots := "  ·  %s %s %s" % [legend(KEY_1),legend(KEY_2),legend(KEY_3)]
	_title.text = TITLES[i] + ((slots if quick else "  ·  slots off") if i < 3 else "")
	var equipped: bool = view.equipment.has("salvage") and view.equipment.get("usable_id") == "seed_pod" and not view.equipment.get("released",false)
	_tools.disabled = not equipped or view.equipment.get("drone",false)
	if _tools.disabled: _picker.hide()
	_tools.text = "%s ▸ %s [%s]" % [legend(KEY_T),Tools.TOOLS[tool],legend(KEY_M)]
	_tools.tooltip_text = "Right-click for tools and aim guide. %s cycles, %s uses the tool." % [legend(KEY_T),legend(KEY_M)]
	_shape.visible = equipped and tool == Tools.BEAM
	if _shape.visible: _shape.text = "%s [%s]" % [Tools.BRACES[brace],legend(KEY_O)]
	_reserve.text = "Jet %.1f / %.0f" % [line.get("reserve",0),line.get("capacity",0)] if i < 3 else ""
	var event := str(line.get("event","")) if line.get("event_time",0.0) > 0 else ""
	if event == "jet": event = "" if line.jet == 0 else ("Burst left" if line.jet < 0 else "Burst right")
	if event == "empty" and line.reserve >= 1.0: event = "Jet cooling"
	if event.is_empty() and line.get("length",0.0) > 0.0:
		event = "Limit" if line.limited else ("Taut" if line.tension > 0 else "Slack")
		event += " · %.0f cells" % line.length
	if line.get("length",0.0) > 0:
		if line.get("moving",false): event += " · Load"
		var wraps: int = line.pivots.size()
		if wraps: event += " · %d bend%s" % [wraps,"s" if wraps>1 else ""]
		if line.get("braced",false):
			if line.get("gear",1.0)>1.0: event += " · Low %.1f×" % line.gear
			event += " · Brake %.0f%% · slip %.1f" % [100.0*line.get("grip",0.0),absf(line.get("slip",0.0))]
	if line.get("next_assisted",false): event += " · Assist"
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
	var hint := ["A/D pump","%s/%s burst" % [legend(KEY_Q),legend(KEY_E)],"S brake","S brake","W leap · S grip · %s/%s twist" % [legend(KEY_Q),legend(KEY_E)]]
	if i == 1 and tuning.get(_profile,{}).get("pump",0)>0: hint[1] = "A/D pump · "+hint[1]
	var guide := "%s cast · %s/%s reel" % [legend(KEY_SPACE),legend(KEY_X),legend(KEY_Z)]
	if latch: guide += " · %s/%s release" % [legend(KEY_SHIFT),legend(KEY_C)]
	_state.text = "  ·  ".join([event,status,hint[i],guide].filter(func(s): return not s.is_empty()))
	_state.tooltip_text = _state.text
