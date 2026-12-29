extends VBoxContainer

# This optional drawer has no approval signal. Coordinates and material IDs
# come from the private host ledger, never model-authored status strings.
signal jump_requested(revision: int, index: int, ordinal: int, whole: bool)

var toggle := CheckButton.new()
var _drawer := VBoxContainer.new()
var operation := OptionButton.new()
var ordinal := SpinBox.new()
var summary := Label.new()
var detail := Label.new()
var jump_cell: Button
var jump_operation: Button
var _blocked: Button
var _overwrite: Button
var _previous: Button
var _next: Button
var _prior_operation: Button
var _next_operation: Button
var _ledger: RefCounted
var _revision := -1
var _states: Dictionary = {}
var _can_jump := false
var _history := false
var _material_name: Callable


func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func mount(material_name: Callable) -> void:
	_material_name = material_name
	hide()
	add_child(toggle)
	add_child(_drawer)
	_drawer.hide()
	toggle.toggled.connect(func(active: bool) -> void:
		_drawer.visible = active
		if active: _refresh())
	var header := HBoxContainer.new()
	_drawer.add_child(header)
	_prior_operation = _button(header,"‹",func() -> void: select(operation.selected-1))
	_prior_operation.tooltip_text = "Previous operation"
	operation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	operation.fit_to_longest_item = false
	operation.clip_text = true
	operation.item_selected.connect(select)
	header.add_child(operation)
	_next_operation = _button(header,"›",func() -> void: select(operation.selected+1))
	_next_operation.tooltip_text = "Next operation"
	jump_operation = _button(header,"Frame operation",_jump.bind(true))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_drawer.add_child(summary)
	var row := HFlowContainer.new()
	_drawer.add_child(row)
	_previous = _button(row,"‹",func() -> void: ordinal.value -= 1)
	_previous.tooltip_text = "Previous request in raster order"
	ordinal.min_value = 1
	ordinal.custom_minimum_size.x = 106
	ordinal.tooltip_text = "Requested cell, in order. Repeated points keep their individual outcomes."
	row.add_child(ordinal)
	ordinal.value_changed.connect(func(_value: float) -> void: _refresh())
	_next = _button(row,"›",func() -> void: ordinal.value += 1)
	_next.tooltip_text = "Next request in raster order"
	jump_cell = _button(row,"Go to cell",_jump.bind(false))
	_blocked = _button(row,"First blocked",_first.bind("first_blocked"))
	_overwrite = _button(row,"First overwrite",_first.bind("first_overwrite"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_drawer.add_child(detail)


func set_history(earlier: bool) -> void:
	_history = earlier
	visible = not earlier and _ledger != null and not _ledger.operations.is_empty()


func update_review(ledger: RefCounted, revision: int, states: Dictionary, current: bool) -> void:
	_states = states.duplicate()
	_can_jump = current
	var changed := _ledger != ledger or _revision != revision
	_ledger = ledger
	_revision = revision
	set_history(_history)
	if changed:
		operation.clear()
		if ledger == null: return
		for op: Dictionary in ledger.operations:
			operation.add_item("Stage %d   /   %02d  %s   ·   %d cells" % [op.index+1,operation.item_count+1,op.shape,op.count])
		select(0)
	if _ledger == null: return
	var count: int = ledger.operations.size()
	toggle.text = "Inspect %d operation%s · Play materials" % [count,"" if count == 1 else "s"]
	if toggle.button_pressed: _refresh()


func select(index: int) -> void:
	if _ledger == null or index < 0 or index >= operation.item_count: return
	operation.select(index)
	var count: int = _ledger.operations[index].count
	ordinal.set_value_no_signal(1)
	ordinal.max_value = maxi(count,1)
	_refresh()


func _first(key: String) -> void:
	if _ledger == null or operation.selected < 0: return
	ordinal.value = int(_ledger.operations[operation.selected][key])+1


func _name(id: int) -> String:
	if id == 0: return "Empty (0)"
	return str(_material_name.call(id)) if id >= 0 else "unknown"


func _refresh() -> void:
	if _ledger == null or operation.selected < 0: return
	var index := operation.selected
	var op: Dictionary = _ledger.operations[index]
	var state: String = _states.get(op.stage,"unapproved")
	var bounds: Rect2i = op.bounds
	_prior_operation.disabled = index == 0
	_next_operation.disabled = index+1 == operation.item_count
	_previous.disabled = ordinal.value <= 1
	_next.disabled = ordinal.value >= int(op.count)
	ordinal.editable = int(op.count) > 0
	_blocked.visible = int(op.blocked) > 0
	_overwrite.visible = int(op.overwritten) > 0
	jump_operation.disabled = not _can_jump
	jump_cell.disabled = not _can_jump or not ordinal.editable
	summary.text = "%s · %s at %s · Predicted %d changes (%d overwrites) · %d unchanged · %d blocked\nNative rows matched %d/%d · %s" % [
		op.stage,bounds.size,bounds.position,op.changed,op.overwritten,op.count-op.changed-op.blocked,op.blocked,
		op.acknowledged,op.count,state]
	if not _can_jump: summary.text += " · retained evidence only"
	if not _ledger.error.is_empty(): summary.text += "\n"+_ledger.error
	var cell: Dictionary = _ledger.cell(index,int(ordinal.value)-1)
	if cell.is_empty():
		detail.text = "No cells requested by this operation."
		return
	var disposition := "No matching native receipt"
	if cell.confirmed: disposition = "Accepted at write · "+_name(cell.desired)
	elif not cell.reason.is_empty(): disposition = "Blocked · "+str(cell.reason)
	elif state in ["partial","skipped","refused"]: disposition = "Skipped or unconfirmed · no write credited"
	detail.text = "%s · Original %s · Before %s · Proposed %s\n%s" % [
		cell.point,_name(cell.original),_name(cell.before),_name(cell.desired),disposition]
	detail.tooltip_text = "Original is the captured Play cell. Before includes earlier operations. Accepted is historical, even if another operation or Undo later changed this location."


func _jump(whole: bool) -> void:
	if not _can_jump or _history or _ledger == null: return
	jump_requested.emit(_revision,operation.selected,int(ordinal.value)-1,whole)
