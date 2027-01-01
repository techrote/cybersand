extends Window

const Policy = preload("res://scripts/workbench_lab_window_policy.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Rules = preload("res://scripts/pressure_campaign.gd")
const UI = preload("res://scripts/industry_editor.gd")
var wb: Control
var game: Control
var _draft := {}
var _controls := {}
var _boxes := {}
var _info := Label.new()
var _fleet := preload("res://scripts/pressure_fleet_panel.gd").new()
var _threats := preload("res://scripts/pressure_threat_panel.gd").new()
var _tabs := TabContainer.new()
var _mode := OptionButton.new()


func _tab(title_text: String) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = title_text
	_tabs.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(page)
	page.add_theme_constant_override("separation",9)
	return page


func _field(parent: Control, key: String, text: String, lo: int, hi: int, tip := "") -> SpinBox:
	if text!="": UI.label(parent,text)
	var field := SpinBox.new()
	field.min_value = lo
	field.max_value = hi
	field.custom_minimum_size.x = 82
	field.tooltip_text = tip
	field.get_line_edit().tooltip_text = tip
	field.get_line_edit().select_all_on_focus = true
	parent.add_child(field)
	if key!="": _controls[key] = field
	return field


func _check(parent: Control, key: String, label: String, help: String) -> void:
	var box := CheckBox.new()
	box.text = label
	box.tooltip_text = help
	parent.add_child(box)
	_controls[key] = box


func _launch(action: Callable) -> void:
	hide()
	action.call_deferred()


func mount(owner_game: Control) -> void:
	game = owner_game
	wb = game.wb
	name = "PressureRules"
	title = "Deckwalker   /   Pressure rules"
	hide()
	exclusive = true
	transient = true
	Policy.configure(self,wb.get_window(),Vector2i(972,614),Vector2i(625,400))
	wb.add_child(self)
	close_requested.connect(hide)
	var frame := PanelContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := MarginContainer.new()
	frame.add_child(outer)
	for edge: String in ["top","bottom","left","right"]: outer.add_theme_constant_override("margin_"+edge,10)
	var body := VBoxContainer.new()
	outer.add_child(body)
	var line := UI.row(body)
	_check(line,"active","Pressure","Remove just the optional mission block on Apply when cleared.")
	_check(line,"mission","Mission","Off for free exploration, keeping the fleet and selected encounters.")
	for mode: String in Rules.Stock.MODES: _mode.add_item(mode.capitalize())
	line.add_child(_mode)
	UI.button(line,"Apply + restart",apply_start,"Rebuild from the authored start with the changes on all tabs")
	UI.button(line,"Save start",_launch.bind(wb.save_setup),"Save the installed document. Apply changes first.")
	if not OS.has_feature("web"):
		UI.button(line,"Test copy",_launch.bind(wb.test_play.request),"Test installed document in a disposable copy.")
	UI.button(line,"Done",hide,"Discard unapplied changes")
	body.add_child(_tabs)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var page := _tab("Mission")
	line = UI.row(page)
	_check(line,"hud","Journal","Show the briefing, task bearings and outcome during play.")
	_check(line,"heal","Recover at jobs","Each completed job restores runner health. No time or terrain rewind.")
	_check(line,"hazards","Hazards","Damage near Lava, molten glass, sludge, acid or under water.")
	_field(line,"required","Jobs to open",1,3,"Any combination. Reach transit with the runner to finish.")
	line = UI.row(page)
	_field(line,"hopper","Access hopper",0,9999,"Installation ID inside cache. Zero disables unload credit.")
	_field(line,"material","Material",1,999,"Salvage material ID in the bin catalogue.")
	_check(line,"collect","Or collect it","Credit only a new accepted collection into stock.")
	line = UI.row(page)
	_field(line,"store","Reserve hopper",0,9999,"Store ID to supply as an alternative to a live processor cycle.")
	_check(line,"supply","Or resupply","Supply this store instead of observing the processor.")
	_field(line,"dry","Dry points",1,16,"Required fall in wet probes out of a 4 by 4 grid in the basin.")
	line = UI.row(page)
	UI.label(line,"Both relays bypass")
	var bypass := OptionButton.new()
	for option: String in ["None"]+game.NAMES: bypass.add_item(option)
	line.add_child(bypass)
	_controls.bypass = bypass
	UI.label(line,"Send an active flyer or visit each zone with the runner.",Color.WHITE)
	var grid := GridContainer.new()
	grid.columns = 6
	page.add_child(grid)
	for col: String in ["Job area","X","Y","Width","Height","Observation"]: UI.label(grid,col)
	var notes := ["Unload the named hopper","Produce a real batch","Lose Water coverage","West relay contact","East relay contact","Runner inside after opening"]
	for i: int in Rules.AREAS.size():
		var key: String = Rules.AREAS[i]
		UI.label(grid,key.capitalize(),Color.WHITE)
		_boxes[key] = []
		for j: int in 4: _boxes[key].append(_field(grid,"","",int(j>=2),8192))
		UI.label(grid,notes[i],Color.WHITE)
	line = UI.row(page)
	for key: String in ["gate","spill","left","right"]: _field(line,key,key.capitalize(),-1,7,"Zero-based Workbench valve index or −1 to unlink.")
	UI.label(page,"Valve indices start at 0. Use −1 to unlink. Gate and spill open together. Left and right follow the relays.")
	_tab("Flyers").add_child(_fleet)
	_tab("Encounters").add_child(_threats)
	line = UI.row(body)
	UI.button(line,"Runner + health",_launch.bind(game.strip.open))
	UI.button(line,"Gear + plant",_launch.bind(game.strip.open_lab))
	line.add_child(_info)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.modulate = Color("f3c689")


func present() -> bool:
	_draft = wb.authored_start().duplicate(true)
	var deck: Dictionary = _draft.deckwalker
	var config: Dictionary = deck.get("pressure",Rules.fresh())
	_controls.active.button_pressed = true
	for name_key: String in Rules.FLAGS: _controls[name_key].button_pressed = config[name_key]
	for key: String in _controls:
		if _controls[key] is SpinBox: _controls[key].value = config[key]
	for key: String in _boxes:
		for i: int in 4: _boxes[key][i].value = config[key][i]
	_controls.bypass.select(config.bypass)
	_mode.select(Rules.Stock.MODES.find(deck.industry.tools.mode))
	_fleet.configure(config.fleet,_draft)
	_threats.configure(config.threats,_draft.actors,deck.actor)
	_info.text = "Runner #%d   ·   Apply before saving or testing. Again resets the whole start." % deck.actor
	wb._cancel()
	return Policy.open(self)


func apply_start() -> bool:
	gui_release_focus()
	var next := _draft.duplicate(true)
	if _controls.active.button_pressed:
		var config := Rules.fresh()
		for key: String in Rules.FLAGS: config[key] = _controls[key].button_pressed
		for key: String in _controls:
			if _controls[key] is SpinBox: config[key] = int(_controls[key].value)
		for key: String in _boxes:
			for i: int in 4: config[key][i] = int(_boxes[key][i].value)
		config.bypass = _controls.bypass.selected
		config.fleet = _fleet.value()
		config.threats = _threats.value.duplicate(true)
		next.deckwalker.pressure = config
		next.deckwalker.industry.tools.mode = Rules.Stock.MODES[_mode.selected]
	else:
		next.deckwalker.erase("pressure")
	var why := Setup.validate(next,false)
	if why=="": why = wb.course_draft_block_reason()
	if why!="" or wb.busy() or not wb.host.paused or not wb._editable_authored_world():
		_info.text = why if why!="" else "Pause and wait for the current transaction."
		return false
	Setup.Deckwalker.canonical(next.deckwalker)
	var ok: bool = wb.apply(next,false,0,false,false,wb._generated_active,wb._material_baseline,false,{},{},true,{},{},true)
	if ok: hide()
	else: _info.text = wb.message
	return ok
