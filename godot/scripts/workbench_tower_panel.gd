extends PanelContainer

## The tower as a drawing board: one column a stack, its roof on top and its
## ground floor at the bottom, the way it will stand. Click a floor to change it.
const Plan = preload("res://scripts/workbench_tower_plan.gd")
const GOAL_WORDS := {"free":"Free play","climb":"Climb to the top room","fell":"Bring it down","escape":"Get out in time"}
var towers: Control
var plan: Dictionary = {}
var _board: HBoxContainer
var _words: Label
var _preset: OptionButton
var _goal: OptionButton
var _charges: SpinBox
var _share: SpinBox
var _fuse: SpinBox
var _rider: OptionButton
var _street: OptionButton
var _menu: PopupMenu
var _slot: Array = []
var _filling := false


func _ready() -> void:
	name = "TowerPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1620f4")
	style.border_color = Color("58c4ff")
	style.border_width_top = 4
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel",style)
	position = Vector2(8,46)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_preset = _pick(top,"Start from one of these.")
	for row: Dictionary in Plan.presets():
		_preset.add_item(row.plan.name)
		_preset.set_item_tooltip(_preset.item_count-1,row.hint)
	_preset.item_selected.connect(func(index: int) -> void: edit(Plan.presets()[index].plan))
	for item: Array in [["Build it","Build","Replace the open map with this tower. Save the map first if you want it back.",func() -> void: _build()],["+ Stack","Stack","Another stack beside the last one.",func() -> void: _stack()],["+ Bridge","Bridge","Join the backs of two neighbouring stacks.",func() -> void: _bridge()],["Close","Close","Keep the open map.",func() -> void: hide()]]:
		_button(top,item[0],item[2],item[3]).name = item[1]
	var rules := HBoxContainer.new()
	column.add_child(rules)
	_goal = _pick(rules,"What the player is asked to do.")
	for id: String in Plan.GOALS: _goal.add_item(GOAL_WORDS[id])
	_goal.item_selected.connect(func(index: int) -> void: plan.goal.kind = Plan.GOALS[index]; _show())
	_charges = _number(rules,"charges",0,24,"charges")
	_share = _number(rules,"% down",10,100,"share")
	_fuse = _number(rules,"s fuse",0,120,"fuse")
	_rider = _pick(rules,"Who goes in.")
	for row: Array in towers.RIDERS: _rider.add_item(row[1])
	_rider.item_selected.connect(func(index: int) -> void: plan.goal.rider = towers.RIDERS[index][0])
	_street = _pick(rules,"What lies between the towers.")
	for words: String in ["Dry street","Canal"]: _street.add_item(words)
	_street.item_selected.connect(func(index: int) -> void: plan.street = ["dry","canal"][index])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560,330)
	column.add_child(scroll)
	_board = HBoxContainer.new()
	_board.add_theme_constant_override("separation",10)
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_board)
	_words = Label.new()
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size.x = 540
	column.add_child(_words)
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(_chosen)
	add_child(_menu)
	if plan.is_empty() and not Plan.presets().is_empty(): edit(Plan.presets()[0].plan)
	else: _show()


func _pick(where: Control, tip: String) -> OptionButton:
	var out := OptionButton.new()
	out.focus_mode = Control.FOCUS_NONE
	out.tooltip_text = tip
	where.add_child(out)
	return out


func _button(where: Control, words: String, tip: String, does: Callable) -> Button:
	var out := Button.new()
	out.text = words
	out.tooltip_text = tip
	out.focus_mode = Control.FOCUS_NONE
	out.pressed.connect(does)
	where.add_child(out)
	return out


func _number(where: Control, words: String, low: int, high: int, key: String) -> SpinBox:
	var out := SpinBox.new()
	out.min_value = low
	out.max_value = high
	out.suffix = words
	out.value_changed.connect(func(value: float) -> void: if not _filling: plan.goal[key] = int(value))
	where.add_child(out)
	return out


func edit(row: Dictionary) -> void:
	if not row.is_empty() and Plan.problem(row).is_empty(): plan = Plan.canonical(row)
	if is_node_ready(): _show()
	show()


func _show() -> void:
	if plan.is_empty(): return
	_filling = true
	_goal.selected = Plan.GOALS.find(plan.goal.kind)
	_charges.value = plan.goal.charges
	_share.value = plan.goal.share
	_fuse.value = plan.goal.fuse
	_charges.visible = plan.goal.kind == "fell"
	_share.visible = plan.goal.kind == "fell"
	_fuse.visible = plan.goal.kind == "escape"
	for i: int in towers.RIDERS.size(): if towers.RIDERS[i][0] == plan.goal.rider: _rider.selected = i
	_street.selected = 1 if plan.street == "canal" else 0
	var names: Array = Plan.presets().map(func(row: Dictionary) -> String: return str(row.plan.name))
	_preset.selected = names.find(plan.name)
	_filling = false
	for old: Node in _board.get_children(): old.queue_free()
	for i: int in plan.stacks.size(): _column(i)
	var wrong := Plan.problem(plan)
	(find_child("Build",true,false) as Button).disabled = not wrong.is_empty()
	_words.text = wrong if not wrong.is_empty() else "%d cells high. A floor's hint shows when you point at it." % Plan.height(plan)


func _column(i: int) -> void:
	var stack: Dictionary = plan.stacks[i]
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",2)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.add_child(column)
	_floor(column,i,-1,str(stack.crown))
	for k: int in range(stack.floors.size()-1,-1,-1): _floor(column,i,k,stack.floors[k])
	var line := HBoxContainer.new()
	column.add_child(line)
	_button(line,"+","Another floor like the top one.",func() -> void: stack.floors.append(stack.floors[-1]); _show())
	_button(line,"−","Take the top floor off.",func() -> void: if stack.floors.size() > 1: stack.floors.pop_back(); _show())
	_button(line,"▶" if stack.open == "right" else "◀","Which side is open. Two stacks that face each other, 48 apart, make a shaft that can be climbed.",func() -> void: stack.open = "left" if stack.open == "right" else "right"; _show())
	_button(line,"½" if stack.low else "1","½: half a floor lower than its neighbour, so that every leap across the shaft is half a floor.",func() -> void: stack.low = not stack.low; _show())
	_button(line,"✕","Remove this stack.",func() -> void: if plan.stacks.size() > 1: plan.stacks.remove_at(i); plan.bridges.clear(); _show())
	var at := SpinBox.new()
	at.min_value = 16
	at.max_value = Plan.SIDE-136
	at.step = 4
	at.value = stack.x
	at.tooltip_text = "Where it stands on the lot."
	at.value_changed.connect(func(value: float) -> void: stack.x = int(value); _words.text = Plan.problem(plan))
	column.add_child(at)


func _floor(where: Control, i: int, k: int, id: String) -> void:
	var row := Plan.floor_row(id)
	var button := _button(where,str(row.get("name","No roof")),str(row.get("hint","Click to put something on top.")),func() -> void: _choose(i,k))
	button.custom_minimum_size.x = 150
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if k < 0: button.add_theme_color_override("font_color",Color("ffd34d"))


func _choose(i: int, k: int) -> void:
	_slot = [i,k]
	_menu.clear(true)
	var wanted := "crown" if k == -1 else "floor"
	if k < 0: _menu.add_item("Nothing",9999)
	for theme_: Dictionary in Plan.library().themes:
		var rows: Array = Plan.library().floors.filter(func(row: Dictionary) -> bool: return row.theme == theme_.id and Plan.kind(row) == wanted)
		if rows.is_empty(): continue
		_menu.add_separator(theme_.name)
		for row: Dictionary in rows:
			_menu.add_item(row.name,int(Plan.library().at[row.id]))
			_menu.set_item_tooltip(_menu.item_count-1,row.hint)
	_menu.popup(Rect2i(Vector2i(get_global_mouse_position()),Vector2i(200,420)))


func _chosen(index: int) -> void:
	var id: String = "" if index == 9999 else str(Plan.library().floors[index].id)
	if _slot[1] < 0: plan.stacks[_slot[0]].crown = id
	else: plan.stacks[_slot[0]].floors[_slot[1]] = id
	_show()


func _stack() -> void:
	var last: Dictionary = plan.stacks[-1]
	var next: Dictionary = last.duplicate(true)
	next.open = "left" if last.open == "right" else "right"
	next.low = not last.low
	next.x = int(last.x)+120+(Plan.SHAFT if last.open == "right" else 60)
	plan.stacks.append(next)
	plan.width = clampi(ceili((next.x+136)/64.0)*64,int(plan.width),Plan.SIDE)
	_show()


func _bridge() -> void:
	for a: int in plan.stacks.size():
		for b: int in plan.stacks.size():
			var gap := int(plan.stacks[b].x)-int(plan.stacks[a].x)-120
			if plan.stacks[a].open != "left" or plan.stacks[b].open != "right" or gap < 24 or gap > Plan.LONGEST: continue
			var used: Array = plan.bridges.filter(func(row: Dictionary) -> bool: return row.from == a).map(func(row: Dictionary) -> int: return row.floor)
			for k: int in range(mini(plan.stacks[a].floors.size(),plan.stacks[b].floors.size())-1,-1,-1):
				if k in used or k+1 in used or k-1 in used: continue
				plan.bridges.append({"from":a,"to":b,"floor":k})
				_show()
				return
	_words.text = "A bridge needs two stacks standing back to back, up to %d cells apart." % Plan.LONGEST


func _build() -> void:
	if towers.raise(plan): hide()
	else: _words.text = str(towers.wb.message)
