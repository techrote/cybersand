extends Window

const Policy = preload("res://scripts/workbench_lab_window_policy.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Start = Setup.Deckwalker
var wb: Control
var strip: Control
var _runner := OptionButton.new()
var _kit := preload("res://scripts/deckwalker_kit_panel.gd").new()
var _feel := preload("res://scripts/deckwalker_handling_panel.gd").new()
var _draft := {}
var _fields := {}
var _hud := CheckBox.new()
var _fade := CheckBox.new()
var _message := Label.new()
var _body := BoxContainer.new()
var _divider := VSeparator.new()
var _legend := Label.new()
var _apply: Button
var _disable: Button
var _test: Button
var _dirty := false


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	return row


func _label(parent: Control, caption: String, tint := Color("94ead8")) -> Label:
	var label := Label.new()
	label.text = caption
	label.modulate = tint
	parent.add_child(label)
	return label


func _note(parent: Control, text: String) -> void:
	var label := _label(parent,text,Color("afc4d9"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _field(row: Control, key: String, text: String, lo: int, hi: int, tip: String) -> void:
	_label(row,text,Color("dfebf9")).tooltip_text = tip
	var field := SpinBox.new()
	field.min_value = lo
	field.max_value = hi
	field.custom_minimum_size.x = 91
	field.tooltip_text = tip
	field.get_line_edit().tooltip_text = tip
	row.add_child(field)
	_fields[key] = field
	field.value_changed.connect(func(_value: float) -> void: _stage())


func mount(owner_strip: Control) -> void:
	strip = owner_strip
	wb = strip.wb
	hide()
	name = "DeckwalkerStart"
	title = "Deckwalker · authored start"
	exclusive = true
	transient = true
	Policy.configure(self,wb.get_window(),Vector2i(892,520),Vector2i(610,380))
	wb.add_child(self)
	close_requested.connect(hide)
	var frame := PanelContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	frame.add_child(margin)
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,10)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var bar := _row(content)
	_label(bar,"Start as")
	bar.add_child(_runner)
	_runner.custom_minimum_size.x = 164
	_runner.item_selected.connect(_pick)
	_apply = wb._button(bar,"Apply + restart",apply_start)
	_apply.tooltip_text = "Rebuild the authored World with this spawn, health and kit. Discards transient play."
	_disable = wb._button(bar,"Disable",disable)
	_disable.tooltip_text = "Remove Deckwalker rules and rebuild with the original motor. Keep cast, equipment and Course."
	_test = wb._button(bar,"Test copy",func() -> void: _launch(wb.test_play.request))
	_test.visible = not OS.has_feature("web")
	wb._button(bar,"Done",hide).tooltip_text = "Close. Unapplied start changes are discarded."
	content.add_child(HSeparator.new())
	content.add_child(_body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 407
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(left)
	var spawn := _row(left)
	_label(spawn,"Spawn")
	_field(spawn,"x","X",0,8191,"Root centre, in Play cells")
	_field(spawn,"y","Y",0,8191,"Root centre, in Play cells")
	wb._button(spawn,"Here",_here).tooltip_text = "Use the centre of the current PAINT selection"
	var damage := _row(left)
	_field(damage,"health","Health",0,12,"Zero disables impact damage")
	_field(damage,"impact","Impact",40,240,"Downward speed in cells/s before a sudden stop costs one point")
	var clock := _row(left)
	_field(clock,"recovery","Heal · s",0,60,"Seconds per point without a hit. Zero for checkpoints only.")
	_field(clock,"seconds","Limit · s",0,3600,"Accepted play time until failure. Zero disables the clock.")
	var options := _row(left)
	for pair: Array in [[_hud,"Show HUD"],[_fade,"Fade foreground"]]:
		options.add_child(pair[0])
		pair[0].text = pair[1]
		pair[0].toggled.connect(func(_on: bool) -> void: _stage())
	left.add_child(HSeparator.new())
	_label(left,"Loadout   ·   one mount, up to six heads")
	left.add_child(_kit)
	_kit.changed.connect(func(value: Dictionary) -> void:
		_draft.kit = value
		_stage())
	_body.add_child(_divider)
	size_changed.connect(_layout_columns)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 396
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(right)
	_label(right,"Handling   ·   live on the current runner")
	right.add_child(_feel)
	_feel.changed.connect(_tune)
	_note(right,"Down + jump drops through marked decks. Climb with up/down. Backtick or pad Y transfers control nearby. P resumes play.")
	right.add_child(HSeparator.new())
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legend.modulate = Color("b6e8e1")
	right.add_child(_legend)
	content.add_child(HSeparator.new())
	var tools := _row(content)
	_label(tools,"Author")
	wb._button(tools,"Cast",func() -> void: _launch(wb.navigator.goto.bind("scene")))
	for tool: String in ["Deck","Ladder","Join"]:
		wb._button(tools,tool,_launch.bind(_structures.bind(tool)))
	wb._button(tools,"Equipment",func() -> void: _launch(strip.open_lab))
	wb._button(tools,"Devices",_launch.bind(_devices))
	wb._button(tools,"Course",func() -> void: _launch(wb.route.design))
	wb._button(tools,"Save start",func() -> void: _launch(wb.save_setup))
	content.add_child(_message)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.modulate = Color("ffd190")


func _layout_columns() -> void:
	_body.vertical = get_visible_rect().size.x < 860
	_divider.visible = not _body.vertical


func _refresh_legend() -> void:
	var names: Array = []
	for action: String in ["left","right","jump","slide","brake","cycle","trigger","alternate","drop","attach","interact"]:
		names.append(Start.Handling.caption(_draft.handling,action))
	_legend.text = ("%s / %s run · %s jump · %s roll / slide · %s glide / brake\n"
		+ "%s cycle · %s use · %s or tap Alt for alternate\n"
		+ "%s drop · %s recover · %s interact · Mouse aims") % names


func _launch(action: Callable) -> void:
	if _dirty:
		_message.text = "Apply staged changes first, or close with Done to discard them."
		return
	hide()
	action.call_deferred()


func _devices() -> void:
	wb.water_lab.select_tab(3)
	wb.water_lab.open()


func _structures(tool: String) -> void:
	wb.host.open_workbench_mechanics()
	var lab: Window = wb.host.workbench_mechanics._panel
	if is_instance_valid(lab):
		lab.show_page("Author")
		lab.arm(tool)


func present() -> bool:
	_runner.clear()
	var chosen: int = wb.applied.get("deckwalker",{}).get("actor",wb.selected_id())
	for actor: Dictionary in wb.applied.actors:
		if actor.model == "acrobat":
			_runner.add_item("Afterimage #%d" % actor.id,actor.id)
			if actor.id == chosen: _runner.select(_runner.item_count-1)
	_body.visible = _runner.item_count > 0
	_runner.disabled = not _body.visible
	_apply.disabled = not _body.visible
	_disable.disabled = not wb.applied.has("deckwalker")
	_test.disabled = wb.test_play.child
	_test.tooltip_text = "Return to the editor to launch another test." if _test.disabled else "Launch a disposable copy of the applied start."
	_dirty = false
	if _body.visible: _pick(_runner.selected)
	else: _message.text = "Cast → Place an Afterimage, then reopen Ctrl+Shift+D. Turn Breakable off before changing the cast."
	wb._cancel()
	var opened := Policy.open(self)
	_layout_columns()
	return opened


func _pick(index: int) -> void:
	if _dirty:
		_runner.select(_runner.get_item_index(_draft.actor))
		_message.text = "Apply staged changes before switching runners. Done discards staged edits."
		return
	var id := _runner.get_item_id(index)
	var actor: Dictionary = wb.actor(wb.applied,id)
	var existing: bool = wb.applied.get("deckwalker",{}).get("actor",0)==id
	# Choosing another runner changes the binding and spawn. Preserve both
	# handling banks, the key layout, the kit and all map rules.
	_draft = wb.applied.deckwalker.duplicate(true) if wb.applied.has("deckwalker") else Start.fresh(id)
	_draft.actor = id
	if not wb.applied.has("deckwalker"):
		var current: int = wb.ActorCatalog.control_for(actor).usable_index
		if current >= 0:
			var head := str(Start.Kit.Catalog.USABLE_IDS[current])
			_draft.kit.items.erase(head)
			_draft.kit.items.push_front(head)
	_disable.disabled = not existing
	_test.disabled = not existing or wb.test_play.child
	_test.tooltip_text = "Apply the player preview before testing." if not existing else (
		"Return to the editor to launch another test." if wb.test_play.child else "Launch a disposable copy of the applied start.")
	_fields.x.max_value = wb.applied.extent[0]-1
	_fields.y.max_value = wb.applied.extent[1]-1
	_fields.x.set_value_no_signal(actor.spawn[0])
	_fields.y.set_value_no_signal(actor.spawn[1])
	for key: String in Start.LIMITS: _fields[key].set_value_no_signal(_draft[key])
	_hud.set_pressed_no_signal(_draft.hud)
	_fade.set_pressed_no_signal(_draft.fade)
	_kit.configure(_draft.kit)
	_feel.configure(_draft.handling)
	_refresh_legend()
	_dirty = false
	_message.text = "Live · %s. Save start to keep changes." % _draft.handling.profile.capitalize() if existing else "Preview · Apply to enable this player and replace its starting equipment."


func _here() -> void:
	var rect: Rect2i = wb.paint_editor.selection
	if not rect.has_area():
		_message.text = "Use PAINT → Select on the map first."
		return
	_fields.x.value = rect.get_center().x
	_fields.y.value = rect.get_center().y


func _tune(value: Dictionary) -> void:
	_draft.handling = value
	_refresh_legend()
	if _draft.actor == wb.applied.get("deckwalker",{}).get("actor",0) and strip.tune(value):
		if not _dirty: _message.text = "Applied · "+value.profile.capitalize()+" · Save start to keep."
	else: _stage()


func _stage() -> void:
	_dirty = true
	_test.disabled = true
	_test.tooltip_text = "Apply staged edits before testing."
	_disable.disabled = true
	_message.text = "Staged · Apply + restart resets the live World. Done discards staged edits."


func disable() -> bool:
	if _dirty:
		_message.text = "Apply staged changes first. Done discards staged edits."
		return false
	var next: Dictionary = wb.authored_start().duplicate(true)
	next.erase("deckwalker")
	return _rebuild(next)


func apply_start() -> bool:
	var next: Dictionary = wb.authored_start().duplicate(true)
	var actor: Dictionary = wb.actor(next,_draft.actor)
	if actor.is_empty(): return false
	for key: String in Start.LIMITS: _draft[key] = int(_fields[key].value)
	_draft.fade = _fade.button_pressed
	_draft.hud = _hud.button_pressed
	next.deckwalker = _draft.duplicate(true)
	next.start_pilot = _draft.actor
	next.selected = _draft.actor
	actor.spawn = [_fields.x.value,_fields.y.value]
	actor.control = wb.ActorCatalog.control_for(actor)
	actor.control.source = "human"
	actor.control.enabled = true
	actor.control.usable_index = Start.Kit.first_index(_draft.kit)
	return _rebuild(next)


func _rebuild(next: Dictionary) -> bool:
	var error := Setup.validate(next,false)
	if error.is_empty(): error = wb.course_draft_block_reason()
	if not error.is_empty() or wb.busy() or not wb.host.paused or not wb._editable_authored_world():
		_message.text = error if not error.is_empty() else "Wait for a paused, settled start."
		return false
	var ok: bool = wb.apply(next,false,0,false,false,wb._generated_active,wb._material_baseline,false,{},{},true,{},{},true)
	if ok: hide()
	else: _message.text = wb.message
	return ok
