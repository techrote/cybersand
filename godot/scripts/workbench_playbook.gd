extends Window

# Discovery only. The regular map owners still present their own replacement
# prompts, check the current start again and install the selected recipe.
const Exemplars = preload("res://scripts/workbench_exemplar_maps.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Yard = preload("res://scripts/workbench_mixed_yard.gd")
const Panorama = preload("res://scripts/depth/workbench_panorama.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const Art = preload("res://scripts/workbench_playbook_art.gd")
const MINT := Color("82edda")
const GOLD := Color("ffd18b")
const ICE := Color("e4f3fc")
const DIM := Color("a8c1d5")
const GROUPS := ["All activities","Travel","Machinery","Flight","Rescue","Painting","Structures","Exemplars"]
# Short names in the list. The full title and objective come from the same
# editable map as the confirmation dialog. Each illustration leads to another.
const MATERIAL_MAPS := {
	"caldera":["Painting · Machinery","bunker","Zoom in under the valve wheel. Paint a Spark above the brass switch at 1028, 698 and press P. Restore start closes the shutter."],
	"bunker":["Structures · Painting","tower","Click blasts, radius 7. Sever the hangers on row 620 at x 1938, 2019 and 2101. Press P and watch the camp above the lake. Again resets the shell."],
	"tower":["Structures · Machinery","caldera","Click blasts, radius 20. Hit the brace and four uprights on row 522 at x 751, 820, 948, 1076 and 1148. Press P to run or Again to reset."],
	"foundry3":["Painting · Machinery","foundry2","P starts the CPU. Left-click Oil at radius 2 to set a program bit, right-click to clear. TEST Z selects odd or zero for Brine. Clear AUTO to stop after return."],
	"foundry2":["Painting · Machinery","foundry","P runs the order. Left-click Oil at radius 2 to set, right-click to clear. LIMIT stops after a count. MIX chooses the next fluid. Follow the returning pulses."],
	"foundry":["Painting · Machinery","stockworks","P runs the mill. Low bit on the left. Pause to paint or erase Brine at radius 2. Q0 and Q1 select the recovery lines."],
	"stockworks":["Painting · Machinery","assay","Watch the three recovery screens. Use Pick in Paint to copy a grate with its finish. Try fresh water on the salt sensor."],
	"district":["Travel · Painting","assay","Use Next seed to vary the crossing. Keep recipe, then drive Scout past Rinse to compare the wet and dry nursery beds."],
	"tidemill":["Structures · Machinery","district","Choose Click blasts. Open the drain first, then cut one support at a time. Use Again to try a different order."],
	"assay":["Painting · Structures","tidemill","Compare the upper rack before and after impact. Use Again to restore the controls."]
}
const TOURS := {
	"kettle":["Put the Kettle On","Save a fresh start first. The radio names each job and hands you the next vehicle: Scout, Wisp, Runner, Stoker. P plays. Release every key at a handover, then drive."],
	"overdue":["The Moon Is Overdue","Save a fresh start before cutting. Use the radio to take each vehicle or inspect a job. P plays. Each vehicle stamp pauses for you. Find the crescent, trust no gulls."],
	"wideworld":["Wideworld","Choose Scout, Wisp or Runner from the tour bar. Drive with A/D or lift off with W. Use the district arrows to explore. Alt+Left returns to your last view."],
	"meridian":["Meridian","In Fieldwork, choose Beacon and Locate. Cut + run opens the amber gate. Watch for a gain of 320 Sand cells inside the mint box. Try a new survey in the next district."]
}
# Activity filters can overlap. A related challenge offers a path from
# practice to a route, or from a route to another way of playing the map.
const GUIDES := {
	"kettle":["Travel · Flight · Painting · Night shift","Eight districts, 1,024 cells tall. The city's kettle has gone cold. Clear the road, fly to the crown cistern, let the rain down and ride it to breakfast.","overdue"],
	"overdue":["Travel · Flight · Painting · Night post","Eight districts. Three pilots. One very late moon. Solve the gull's postal puzzles with fire, flight and a little grand larceny.","wideworld"],
	"lockflight":["Structures · Travel · Flight","Land on a floating platform, flood the harbour and ferry Wisp east. Drive off the pier, then fly from the deck.","spillway"],
	"ferry":["Travel","Drive Scout #2 onto a floating deck, then take the helm of platform #1.","relay"],
	"relay":["Travel","Follow three markers from the pier to the far bank. Keep Scout on board during the handoff.","dispatch"],
	"dispatch":["Travel · Machinery","Carry Scout east, then lift the barrel with Atlas. Follow the four course markers in order.","copperlight"],
	"tideworks":["Travel · Flight · Machinery","Explore a working harbour with two floating decks and a freight crane. Lift the barrel on the east quay.","recovery"],
	"twins":["Machinery · Flight","Drive two Scouts independently. Switch pilots and see which vehicle responds to the next key press.","buckets"],
	"buckets":["Machinery","Scoop sand with one excavator and switch to the other. Check which bucket still holds the load.","atlas"],
	"atlas":["Machinery","Hook the barrel beside the crane, lift it clear of the quay and set it down again.","dispatch"],
	"deck":["Flight","Set Wisp down on a moving deck. Switch between the ship and the aircraft for takeoff.","airmail"],
	"airmail":["Flight · Travel","Land Wisp #4 on platform #3 and carry the aircraft through the delivery zone.","skyletter"],
	"recovery":["Rescue","Secure a line to the powerless skiff and bring it past the beacon without losing tension.","lifeline"],
	"lifeline":["Rescue · Travel","Inspect skiff #2 and choose Tow. Pull both boats into the marked zone with the line under load.","recovery"],
	"copperlight":["Painting · Travel · Machinery","Deliver Scout and lift the freight. Pause and add your own skyline with Patterns on a decorative layer.","skyletter"],
	"skyletter":["Painting · Flight","Carry Wisp by sea beneath Copperlight's skyline. Compare the layered harbour with the Play plane alone.","deck"],
	"quay":["Structures · Machinery","Catch a falling timber on Scout. Take the boat or fly Wisp to see the quay from another angle.","lockflight"],
	"spillway":["Structures · Painting","Split the timber floor and steer Amphibian through the flooded bay. Try acid on the separate test block.","lockflight"],
	"wideworld":["Travel · Flight · Painting","Visit eight connected districts on one editable 8,192 × 512 map. Travel by land, water and air.","tideworks"],
	"meridian":["Travel · Painting","Run eight Fieldwork experiments across Wideworld. Measure how much material moves after each gate opens.","wideworld"]
}

var wb: Control
var selected := "lockflight"
var saved := Button.new()
var _save_names: Array[String] = []
var _offer := {}
var _confirm := ConfirmationDialog.new()
var search := LineEdit.new()
var group := OptionButton.new()
var results := ItemList.new()
var preview := Control.new()
var play := Button.new()
var _body := BoxContainer.new()
var _detail := ScrollContainer.new()
var _tag := Label.new()
var _heading := Label.new()
var _objective := Label.new()
var _controls := Label.new()
var _instructions := Label.new()
var _related := Button.new()
var _notice := Label.new()
var _count := Label.new()
var _shown: Array[String] = []
var _query := ""
var _source: Array = []


func mount(bench: Control) -> void:
	wb = bench
	name = "Playbook"
	title = "Workbench  /  Playbook"
	hide()
	transient = true
	exclusive = true
	handle_input_locally = true
	theme = wb.theme
	WindowPolicy.configure(self,wb.get_window(),Vector2i(932,562),Vector2i(460,388))
	wb.add_child(self)
	close_requested.connect(hide)
	window_input.connect(_input_key)
	_build()
	size_changed.connect(_layout)


static func _panel(fill: String, border: String, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(fill)
	box.border_color = Color(border)
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.set_content_margin_all(padding)
	return box


static func _label(parent: Control, label: Label, tint: Color) -> void:
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)


func _build() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel",_panel("0b1723","324c61",12))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",9)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",8)
	column.add_child(top)
	search.placeholder_text = "Find a map, actor or tool…"
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_stylebox_override("normal",_panel("09131f","456177",7))
	search.text_changed.connect(_filter_text)
	search.text_submitted.connect(_submit)
	search.gui_input.connect(_search_key)
	top.add_child(search)
	for caption: String in GROUPS: group.add_item(caption)
	group.item_selected.connect(_filter_group)
	WindowPolicy.configure_popup_font(group.get_popup())
	top.add_child(group)
	saved.text = "My starts"
	saved.toggle_mode = true
	saved.tooltip_text = "Browse named starts in this profile. Toggle again for built-in maps."
	saved.toggled.connect(_show_starts)
	top.add_child(saved)
	_confirm.title = "Open saved start"
	_confirm.ok_button_text = "Replace and open"
	_confirm.exclusive = true
	_confirm.dialog_autowrap = true
	_confirm.confirmed.connect(_accept_start)
	_confirm.canceled.connect(_cancel_start)
	wb.add_child(_confirm)
	_count.add_theme_color_override("font_color",MINT)
	top.add_child(_count)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",10)
	column.add_child(_body)
	results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results.add_theme_stylebox_override("panel",_panel("101f2e","294459",7))
	results.add_theme_stylebox_override("selected",_panel("1a4851","428988",4))
	results.add_theme_stylebox_override("selected_focus",_panel("1a4851","71ddcb",4))
	results.add_theme_color_override("font_color",ICE)
	results.add_theme_color_override("font_selected_color",Color.WHITE)
	results.add_theme_constant_override("v_separation",10)
	results.item_selected.connect(_select)
	results.item_activated.connect(_activate)
	results.gui_input.connect(_input_key)
	results.resized.connect(_list_width)
	_body.add_child(results)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",_panel("112536","304d62",12))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.85
	_body.add_child(card)
	_detail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(_detail)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",6)
	_detail.add_child(info)
	_label(info,_tag,MINT)
	_label(info,_heading,ICE)
	_label(info,_objective,ICE)
	preview.custom_minimum_size = Vector2(280,120)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.clip_contents = true
	preview.draw.connect(_draw_map)
	preview.resized.connect(preview.queue_redraw)
	info.add_child(preview)
	_label(info,_controls,MINT)
	_controls.text = "HOW TO START     ·     P  Play / pause"
	_label(info,_instructions,ICE)
	_instructions.add_theme_constant_override("line_spacing",2)
	_related.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_related.clip_text = true
	_related.add_theme_color_override("font_color",GOLD)
	_related.pressed.connect(_follow)
	info.add_child(_related)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",8)
	column.add_child(footer)
	_label(footer,_notice,DIM)
	_notice.max_lines_visible = 2
	_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(hide)
	footer.add_child(close)
	play.text = "Load map…"
	play.tooltip_text = "Start fresh or replay. Save edits before confirming replacement."
	play.add_theme_color_override("font_color",MINT)
	play.add_theme_stylebox_override("normal",_panel("154148","448b8b",8))
	play.pressed.connect(launch)
	footer.add_child(play)
	search.focus_neighbor_bottom = search.get_path_to(results)
	group.focus_neighbor_bottom = group.get_path_to(results)
	results.focus_neighbor_top = results.get_path_to(search)
	results.focus_neighbor_right = results.get_path_to(play)
	play.focus_neighbor_left = play.get_path_to(results)


func _layout() -> void:
	if not visible: return
	var width := get_visible_rect().size.x
	var font := search.get_theme_font_size("font_size")
	_heading.add_theme_font_size_override("font_size",font+5)
	_body.vertical = width < maxi(714,font*45)
	_count.visible = width >= 560
	preview.custom_minimum_size.y = 120 if _body.vertical else clampf(get_visible_rect().size.y*0.33,120,210)
	play.custom_minimum_size.x = font*8


func _list_width() -> void:
	results.fixed_column_width = maxi(64,floori(results.size.x)-38)


func _identity() -> Array:
	# Initial presentation can finish after --playbook opens. Match the
	# installed World even while its first texture is still on the way.
	return [wb.host.get_instance_id(),wb.host._workbench_world_generation,
		wb.host._microscenario_request_serial,wb.host._physical_epoch]


func open() -> bool:
	if wb.modal_input_blocked(self): return false
	if wb._camera_gesture_active() or wb._pan or (is_instance_valid(wb.navigator) and wb.navigator.composition_gesture()):
		return wb.refuse("Finish the current gesture before opening the Playbook.")
	if not visible:
		wb._commit_field()
		wb._cancel()
		_source = _identity()
		theme = wb.theme
		if saved.button_pressed: _index_starts()
		_refresh()
		if not WindowPolicy.open(self): return wb.refuse("Enlarge the Workbench to open the Playbook.")
		_layout()
	if not _shown.is_empty(): results.ensure_current_is_visible()
	if Input.get_connected_joypads().is_empty():
		search.grab_focus()
		search.select_all()
	else: results.grab_focus()
	return true


static func _maps() -> Array[String]:
	var ids: Array[String] = []
	if OS.has_feature("web"):
		for row: Array in Exemplars.available(): ids.append(row[0])
		if CyberWebCapabilities.physics().ok:
			for id: String in Yard.Maps: ids.append(id)
		return ids
	ids.append("lockflight")
	if Panorama.enabled():
		ids.append("meridian")
		ids.insert(1,"overdue")
		ids.insert(1,"kettle")
	ids.append("wideworld")
	for id: String in Yard.Maps:
		if id not in ids: ids.append(id)
	for row: Array in Exemplars.MAPS:
		if row[0] in MATERIAL_MAPS: continue
		if row[0] == "lastlift": ids.insert(1,row[0])
		elif row[0] == "skyjack": ids.insert(2,row[0])
		else: ids.append(row[0])
	var slot := 1
	for id: String in MATERIAL_MAPS:
		ids.insert(slot,id)
		slot += 1
	return ids


static func _exemplar(id: String) -> Array:
	for row: Array in Exemplars.MAPS:
		if row[0] == id: return row
	return []


static func _map(id: String) -> Array:
	var row := _exemplar(id)
	if not row.is_empty():
		if id in MATERIAL_MAPS: return [row[1],MATERIAL_MAPS[id][2]]
		if OS.has_feature("web"):
			return [row[1],"Use P to play or pause. Again rebuilds the authored start. Switch between Play view and Workbench to edit this same world."]
		return [row[1],"Starting ride is #1. Pause to place more in Scene, choose Pilot + start by number, then Test copy."]
	return TOURS[id] if TOURS.has(id) else Yard.Maps[id]


static func _guide(id: String) -> Array:
	var row := _exemplar(id)
	if not row.is_empty():
		if id in MATERIAL_MAPS: return ["Exemplars · "+MATERIAL_MAPS[id][0],row[2],MATERIAL_MAPS[id][1]]
		var structures: bool = "breakable" in row[1] or id.begins_with("stress")
		return ["Exemplars · Structures" if structures else "Exemplars · Travel",row[2],"skyjack" if id == "lastlift" else "lastlift" if structures else "wideworld"]
	return GUIDES.get(id,["Travel","Explore this editable start.","wideworld"])


func _index_starts() -> void:
	_save_names.clear()
	var directory := DirAccess.open(Setup.DIRECTORY)
	if directory == null: return
	# Enumerate names only. Leave all format detection, size checks and
	# application to the ordinary bounded Load path after confirmation.
	for file: String in directory.get_files():
		if not file.begins_with("setup-") or not file.ends_with(".json"): continue
		var label := file.trim_prefix("setup-").trim_suffix(".json")
		if Setup._path(label).get_file()==file: _save_names.append(label)


func _show_starts(enabled: bool) -> void:
	group.visible = not enabled
	search.placeholder_text = "Find a saved start…" if enabled else "Find a map, actor or tool…"
	search.clear()
	if enabled: _index_starts()
	selected = wb._name.text if enabled else "lockflight"
	_refresh()
	search.grab_focus()


func _offer_start() -> bool:
	var path := Setup._path(selected)
	if not FileAccess.file_exists(path):
		_index_starts()
		_refresh()
		_hint("That start is no longer available.",GOLD)
		return false
	if wb.host.workbench_mechanical_active() or not wb._editable_authored_world():
		_hint("Finish editing or Restore start to leave Structures first.",GOLD)
		return false
	_offer = {"label":selected,"stamp":wb.yard._stamp(),"modified":FileAccess.get_modified_time(path)}
	_confirm.dialog_text = "Open “%s” at its authored start? This replaces the current map, unsaved edits and live motion." % selected
	hide()
	_confirm.popup_centered(Vector2i(480,200))
	return true


func _cancel_start() -> void:
	_offer.clear()
	open.call_deferred()


func _accept_start() -> void:
	if _offer.is_empty(): return
	var target := _offer
	_offer = {}
	var path := Setup._path(target.label)
	if target.stamp != wb.yard._stamp() or not wb.host.paused or wb.host.workbench_mechanical_active() \
			or not FileAccess.file_exists(path) or FileAccess.get_modified_time(path)!=target.modified:
		wb.refuse("The map or save changed. Choose the start again.")
		return
	var previous: String = wb._name.text
	wb._name.text = target.label
	if not wb.load_setup():
		wb._name.text = previous
		var reason: String = wb.message
		if open(): _hint(reason,GOLD)


func _filter_text(text: String) -> void:
	if visible and text != _query: _refresh()


func _filter_group(_index: int) -> void:
	_refresh()
	results.grab_focus()


func _refresh() -> void:
	_query = search.text
	var terms := _query.to_lower().split(" ",false)
	_shown.clear()
	results.clear()
	var local := saved.button_pressed
	play.text = "Open start…" if local else "Load map…"
	for id: String in (_save_names if local else _maps()):
		if local:
			if not _query.is_empty() and id.to_lower().find(_query.to_lower())<0: continue
			results.set_item_tooltip(results.add_item(id),id)
			_shown.append(id)
			continue
		var guide := _guide(id)
		if group.selected > 0 and not guide[0].contains(GROUPS[group.selected]): continue
		var entry := _map(id)
		var text := ("%s %s %s %s %s" % [id,entry[0],entry[1],guide[0],guide[1]]).to_lower()
		var matched := true
		for term: String in terms:
			if not text.contains(term):
				matched = false
				break
		if not matched: continue
		var index := results.add_item(str(entry[0]).get_slice(" · ",0) if id in MATERIAL_MAPS else entry[0])
		results.set_item_tooltip(index,guide[0]+"\n"+guide[1])
		if id == "lockflight": results.set_item_custom_fg_color(index,GOLD)
		_shown.append(id)
	_count.text = ("%d start%s" if local else "%d map%s") % [_shown.size(),"" if _shown.size()==1 else "s"]
	play.disabled = _shown.is_empty()
	for item: Control in [_tag,_controls,_instructions]: item.visible = not _shown.is_empty()
	for item: Control in [preview,_related]: item.visible = not local and not _shown.is_empty()
	_controls.text = "REOPEN     /     PAUSED" if local else "HOW TO START     ·     P  Play / pause"
	_detail.scroll_vertical = 0
	if _shown.is_empty():
		selected = ""
		_heading.text = "No matching starts" if local else "No matching maps"
		_objective.text = "Clear the search or choose All activities. Try “ferry”, “Wisp” or “crane”."
		if local: _objective.text = "Use Save start in Studio to keep an authored map in this profile. Clear the search to see every saved name."
		_hint("Ctrl+F   Search     ·     Esc   Close")
		return
	_select(maxi(0,_shown.find(selected)))


func select_map(id: String) -> bool:
	if id not in _maps(): return false
	if saved.button_pressed: saved.button_pressed = false
	selected = id
	if _query != search.text or id not in _shown:
		search.clear()
		group.select(0)
		_refresh()
	else: _select(_shown.find(id))
	return true


func _select(index: int) -> void:
	if index < 0 or index >= _shown.size(): return
	selected = _shown[index]
	results.select(index)
	results.ensure_current_is_visible()
	if saved.button_pressed:
		_tag.text = "MY STARTS    /    LOCAL PROFILE"
		_tag.add_theme_color_override("font_color",MINT)
		_heading.text = selected
		_objective.text = "Reopen the authored map, material edits, actors and course. Live motion and course progress start over."
		_instructions.text = "Use P to play and pause in this world. Save your authored changes before opening another." if OS.has_feature("web") else "Use Studio to edit or Drive to play. Test Play leaves this document in place."
		_detail.scroll_vertical = 0
		_hint("↑ ↓  Browse     ·     Enter  Open     ·     Ctrl+F  Find")
		return
	var entry := _map(selected)
	var guide := _guide(selected)
	_tag.text = ("SPOTLIGHT    /    " if selected == "lockflight" else "") + str(guide[0]).to_upper()
	_tag.add_theme_color_override("font_color",GOLD if selected == "lockflight" else MINT)
	_heading.text = entry[0]
	_objective.text = guide[1]
	_instructions.text = entry[1]
	_tag.text += "    /    " + ("Wave Flow · temporary" if selected == "kettle" else "Session Water")
	preview.visible = OS.has_feature("web") or selected in MATERIAL_MAPS or selected in ["lastlift","skyjack"] or _exemplar(selected).is_empty()
	_related.visible = guide[2] in _maps()
	_related.text = "Try next   →   " + str(_map(guide[2])[0])
	_related.tooltip_text = "Preview the next challenge without loading it."
	_detail.scroll_vertical = 0
	preview.queue_redraw()
	_hint("↑ ↓  Browse     ·     Enter  Load     ·     Ctrl+F  Find     ·     Esc  Close")


func _draw_map() -> void:
	if not saved.button_pressed and not selected.is_empty(): Art.draw(preview,selected)


func _follow() -> void:
	if selected.is_empty() or saved.button_pressed: return
	select_map(_guide(selected)[2])
	results.grab_focus()


func _hint(message: String, tint: Color = DIM) -> void:
	_notice.text = message
	_notice.tooltip_text = message
	_notice.add_theme_color_override("font_color",tint)


func _input_key(event: InputEvent) -> void:
	if group.get_popup().visible: return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		set_input_as_handled()
		hide()
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE:
		set_input_as_handled()
		hide()
	elif event.keycode == KEY_F and event.is_command_or_control_pressed():
		set_input_as_handled()
		search.grab_focus()
		search.select_all()


func _search_key(event: InputEvent) -> void:
	_input_key(event)
	if not event is InputEventKey or not event.pressed: return
	if event.keycode not in [KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]: return
	if _query != search.text: _refresh()
	search.accept_event()
	if _shown.is_empty(): return
	var step := 1 if event.keycode in [KEY_UP,KEY_DOWN] else maxi(1,int(results.size.y/(results.get_theme_font_size("font_size")+12)))
	if event.keycode in [KEY_UP,KEY_PAGEUP]: step = -step
	_select(clampi(_shown.find(selected)+step,0,_shown.size()-1))


func _submit(_text: String) -> void:
	launch()


func _activate(index: int) -> void:
	_select(index)
	launch()


func launch() -> bool:
	if not visible or wb.modal_input_blocked(self): return false
	if _query != search.text: _refresh()
	if selected not in _shown: return false
	if not saved.button_pressed and selected not in _maps(): return false
	if _identity() != _source:
		# Installation can finish while browsing. Keep the search and require
		# another deliberate choice against the newly installed World.
		_source = _identity()
		if saved.button_pressed: _index_starts()
		_refresh()
		_hint("The current world changed. Check your selection and choose Load again.",GOLD)
		return false
	if not wb.host.paused:
		_hint("Close the Playbook and pause with P before replacing a map.",GOLD)
		return false
	var draft: String = wb.course_draft_block_reason()
	if not draft.is_empty():
		_hint(draft,GOLD)
		return false
	if saved.button_pressed: return _offer_start()
	# Release this exclusive route before its sibling confirmation opens.
	# The request only offers replacement. The map owner handles acceptance.
	hide()
	var offered: bool
	var prompt: ConfirmationDialog
	if not _exemplar(selected).is_empty():
		if Exemplars.open(wb,selected): return true
		var refusal: String = wb.message
		if open(): _hint(refusal,GOLD)
		return false
	if selected == "kettle":
		offered = wb.districts.request()
		prompt = wb.districts.confirm
	elif TOURS.has(selected):
		offered = wb.wideworld.request(selected in ["meridian","overdue"],selected=="overdue")
		prompt = wb.wideworld.confirm
	else:
		offered = wb.yard.request(selected)
		prompt = wb.yard._prompt
	if offered and is_instance_valid(prompt) and prompt.visible: return true
	var reason: String = "Could not show the replacement prompt." if offered else wb.message
	if open(): _hint(reason,GOLD)
	return false
