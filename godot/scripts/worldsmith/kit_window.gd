extends RefCounted

## The numbers of the kit in hand: which there are, what each sets, and another one.
const Kits = preload("res://scripts/worldsmith/kits.gd")

var smith: Control
var _dialog: AcceptDialog
var _list: VBoxContainer
var _what: OptionButton
var _name: LineEdit
var _least: SpinBox
var _most: SpinBox
var _rows: Array = []


func _init(owner: Control) -> void: smith = owner


func open() -> void:
	if smith.source.get("recipe",{}).get("kind","") != "kit": return
	_dialog = AcceptDialog.new()
	_dialog.title = "Numbers of “%s”" % smith.source.title
	smith.add_child(_dialog)
	_dialog.set_meta("kit_window",self)                  # lives as long as the window does
	_dialog.visibility_changed.connect(func() -> void: if not _dialog.visible: _dialog.queue_free())
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(440,0)
	_dialog.add_child(box)
	_list = VBoxContainer.new()
	box.add_child(_list)
	var line: HBoxContainer = smith._row(box)
	_what = OptionButton.new()
	_what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_what.clip_text = true
	line.add_child(_what)
	line = smith._row(box)
	_name = LineEdit.new()
	_name.placeholder_text = "What you call it"
	_name.max_length = 32
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_name)
	_least = SpinBox.new()
	_most = SpinBox.new()
	for spin: SpinBox in [_least,_most]:
		spin.min_value = -4096
		spin.max_value = 20000
		spin.step = 0.05
		line.add_child(spin)
	_what.item_selected.connect(_suggest)
	smith._button(line,"Add",add,"This number then sets that part, and only that")
	fill()
	_dialog.popup_centered()


func fill() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var r: Dictionary = smith.source.recipe
	var now := Kits.numbers(r)
	for c: Dictionary in r.controls:
		var line: HBoxContainer = smith._row(_list)
		smith._button(line,"✕",func() -> void: take_away(c.id),"Without it. What it set stays as it is now.")
		var label := Label.new()
		label.text = "%s · %s%s · %s" % [c.label,String.num(now[c.id],2),", follows from others" if c.has("from") and not r.values.has(c.id) else "",", ".join(Kits.depends(r,c.id))]
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
	_rows = []
	_what.clear()
	for p: Dictionary in r.parts:
		for row: Array in Kits.settable(p):
			if p.bind.has(row[0]): continue
			_rows.append([p.id,row[0],row[1]])
			_what.add_item("%s: %s" % [p.title,Kits.path_name(p,row[0])])
	if not _rows.is_empty(): _suggest(0)


func _suggest(i: int) -> void:
	var now: float = _rows[i][2]
	_least.value = now*0.5 if now > 0.0 else now-64.0
	_most.value = now*2.0 if now > 0.0 else now+64.0
	_name.text = _what.get_item_text(i).get_slice(": ",1).capitalize().left(32)


func add() -> bool:
	if _rows.is_empty() or _name.text.strip_edges().is_empty(): return false
	var row: Array = _rows[_what.selected]
	var got := Kits.with_control(smith.source.recipe,_name.text.strip_edges(),row[0],row[1],_least.value,_most.value)
	if got.has("error"): return smith.say(got.error,true)
	if not smith._as_kit(got.recipe): return false
	fill()
	return true


func take_away(id: String) -> void:
	if smith._as_kit(Kits.without_control(smith.source.recipe,id)): fill()
