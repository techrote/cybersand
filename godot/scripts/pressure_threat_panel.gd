extends VBoxContainer

# Edit only the containing panel's draft. Arm explicitly binds an existing rig.
const Threats = preload("res://scripts/pressure_threats.gd")
signal changed
var value := Threats.fresh()
var _actors: Array
var _runner := 0
var _actor: OptionButton
var _kind: OptionButton
var _info: Label


func configure(threats: Dictionary, actors: Array, runner: int) -> void:
	value = threats.duplicate(true)
	_actors = actors
	_runner = runner
	_rebuild()


func _rebuild(selected_id := 0) -> void:
	for node: Node in get_children():
		remove_child(node)
		node.queue_free()
	var bar := HBoxContainer.new()
	add_child(bar)
	for name_key: String in ["enabled","markers"]:
		var flag := CheckBox.new()
		flag.text = "Encounters" if name_key=="enabled" else "Show signals"
		flag.tooltip_text = "Enable hostile leases. Disabled actors remain physical." if name_key=="enabled" else "Show opponent health, shots, aim warning and laser contact."
		flag.button_pressed = value[name_key]
		flag.toggled.connect(_toggle.bind(name_key))
		bar.add_child(flag)
	var bind_bar := HBoxContainer.new()
	add_child(bind_bar)
	_actor = OptionButton.new()
	_actor.size_flags_horizontal = SIZE_EXPAND_FILL
	_actor.fit_to_longest_item = false
	_actor.clip_text = true
	bind_bar.add_child(_actor)
	for actor: Dictionary in _actors:
		if actor.model=="acrobat" and actor.id!=_runner:
			_actor.add_item("#%d  Afterimage" % actor.id,actor.id)
			if actor.id==selected_id: _actor.select(_actor.item_count-1)
	_actor.item_selected.connect(_role)
	_kind = OptionButton.new()
	for kind: String in Threats.KINDS: _kind.add_item(kind.capitalize())
	bind_bar.add_child(_kind)
	var apply := Button.new()
	bind_bar.add_child(apply)
	apply.text = "Arm"
	apply.disabled = _actor.item_count==0
	apply.tooltip_text = "Replace this draft actor's controller with External Policy and equip the selected role. Existing opponents keep their authored limits."
	apply.pressed.connect(_arm)
	_kind.item_selected.connect(_describe)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	_role(_actor.selected)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation",4)
	add_child(grid)
	var keys := ["health","shots","notice","jobs"]
	for title: String in ["Role","HP","Shots","Cells","Jobs",""]:
		var label := Label.new()
		label.text = title
		grid.add_child(label)
	for u: Dictionary in value.units:
		var tag := Label.new()
		tag.text = "#%d %s" % [u.id,u.kind.capitalize()]
		tag.tooltip_text = "Square = Warden, ring = Skipper, chevron = Seeker. Red warns before a shot. Pale line shows ammunition."
		grid.add_child(tag)
		for i: int in keys.size():
			var spin := SpinBox.new()
			spin.min_value = [1,1,24,0][i]
			spin.max_value = [200,32,384,Threats.MAX_JOBS][i]
			spin.value = u[keys[i]]
			spin.custom_minimum_size.x = 50
			spin.size_flags_horizontal = SIZE_EXPAND_FILL
			spin.tooltip_text = ["Health lost on physical payload hits.","Successful projectile launches before standing down.",
				"Arrival radius in cells. Detects the runner and piloted rig.","Completed jobs required before arrival can wake this role. Zero needs arrival only."][i]
			spin.get_line_edit().tooltip_text = spin.tooltip_text
			spin.value_changed.connect(_set_limit.bind(u,keys[i]))
			grid.add_child(spin)
		var drop := Button.new()
		drop.text = "×"
		drop.tooltip_text = "Remove from encounters. The actor stays in the cast with its existing equipment and controller."
		drop.pressed.connect(_remove.bind(u))
		grid.add_child(drop)
	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = "Cells sets arrival range. Jobs needs that many completed jobs first. Arm sets Policy and equipment. × keeps the rig."
	add_child(help)


func _toggle(pressed: bool, key: String) -> void:
	value[key] = pressed
	changed.emit()


func _set_limit(n: float, u: Dictionary, key: String) -> void:
	u[key] = int(n)
	changed.emit()


func _role(_index: int) -> void:
	for row: Dictionary in value.units:
		if row.id==_actor.get_selected_id():
			_kind.select(Threats.KINDS.find(row.kind))
			break
	_describe(_kind.selected)


func _describe(index: int) -> void:
	if _actor.item_count==0:
		_info.text = "Place another Afterimage in Scene to arm a role."
		return
	_info.text = ["Warden holds its ground with Water capsules.",
		"Skipper hops and lobs Cement from a short run-up.",
		"Seeker approaches in bursts and fires chip rounds."][index]


func _arm() -> void:
	var id := _actor.get_selected_id()
	var kind: String = Threats.KINDS[_kind.selected]
	for actor: Dictionary in _actors:
		if actor.id!=id or id==_runner or actor.model!="acrobat": continue
		var found := false
		for row: Dictionary in value.units:
			if row.id==id:
				row.kind = kind
				found = true
				break
		if not found:
			if value.units.size()>=Threats.LIMIT:
				_info.text = "Remove an opponent before adding another."
				return
			value.units.append(Threats.unit(id,kind))
		Threats.prepare(actor,kind)
		_rebuild(id)
		changed.emit()
		return


func _remove(row: Dictionary) -> void:
	value.units.erase(row)
	_rebuild(row.id)
	changed.emit()
