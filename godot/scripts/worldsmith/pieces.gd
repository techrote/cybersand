extends RefCounted

## The pieces this map remembers, as a list to pick from: choose, go in and out of one, group,
## take apart, rename, put another in its place, and set what can be set without redrawing.
## Every change is one step in the map's own Undo.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")

var smith: Control
var chosen: Array = []              # ids, in the order they were picked
var _ui := {}
var _shown := -1
var _filling := false
var _knob_note := {}


func _init(owner: Control) -> void: smith = owner


func rows() -> Array: return Groups.of(smith.wb.applied)
func held() -> Array: return chosen.map(func(id: String) -> Dictionary: return Groups.find(rows(),id)).filter(func(r: Dictionary) -> bool: return not r.is_empty())


func build(box: VBoxContainer) -> void:
	smith.studio._title(box,"Pieces on this map")
	_ui.tree = Tree.new()
	_ui.tree.hide_root = true
	_ui.tree.select_mode = Tree.SELECT_MULTI
	_ui.tree.custom_minimum_size.y = 120
	_ui.tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ui.tree.focus_mode = Control.FOCUS_NONE
	box.add_child(_ui.tree)
	_ui.tree.multi_selected.connect(func(_i: TreeItem, _c: int, _on: bool) -> void: if not _filling: _picked.call_deferred())
	_ui.tree.item_activated.connect(func() -> void: if not held().is_empty(): smith.look_at(Groups.rect(held()[0])))
	var line: HBoxContainer = smith._row(box)
	_ui.group = smith._button(line,"Group",group,"Make the selection one piece. What it is made of stays as its parts. Ctrl+G")
	_ui.apart = smith._button(line,"Ungroup",ungroup,"Take it apart into its parts. Nothing drawn changes. Ctrl+Shift+G")
	_ui.name = smith._button(line,"Rename…",func() -> void:
		if held().size() == 1: smith._name_dialog(held()[0].title,rename),"Another name for it")
	_ui.shape = smith._button(line,"Shape…",reshape,"Make this mechanism another size, in its place")
	_ui.knobs = VBoxContainer.new()
	box.add_child(_ui.knobs)


func sync() -> void:
	var now: int = hash([rows().map(func(r: Dictionary) -> Array: return [r.id,r.title,r.parent]),chosen])
	if now != _shown:
		_shown = now
		_fill()
	var picked := held()
	_ui.group.disabled = not smith.selection.area.has_area() or (picked.size() == 1 and smith.pieces.whole == picked[0].id)
	_ui.apart.disabled = picked.is_empty()
	_ui.name.disabled = picked.size() != 1
	_ui.shape.visible = picked.size() == 1 and picked[0].get("recipe",{}).get("kind","") == "mechanism"
	_settings()


func _fill() -> void:
	_filling = true
	_ui.tree.clear()
	var made := {"":_ui.tree.create_item()}
	var todo := rows().duplicate()
	while not todo.is_empty():
		var left := todo.filter(func(r: Dictionary) -> bool: return not made.has(r.parent))
		for row: Dictionary in todo:
			if not made.has(row.parent): continue
			var item: TreeItem = _ui.tree.create_item(made[row.parent])
			item.set_text(0,row.title if not row.title.is_empty() else "Piece")
			item.set_tooltip_text(0,"%s · %d × %d" % [row.title,row.area[2],row.area[3]])
			item.set_metadata(0,row.id)
			item.collapsed = true
			made[row.id] = item
			if row.id in chosen:
				item.select(0)
				var up: TreeItem = item.get_parent()
				while up != null:
					up.collapsed = false
					up = up.get_parent()
		if left.size() == todo.size(): break
		todo = left
	_filling = false


func _picked() -> void:
	var ids := []
	var item: TreeItem = _ui.tree.get_next_selected(null)
	while item != null:
		ids.append(item.get_metadata(0))
		item = _ui.tree.get_next_selected(item)
	choose(ids)


func choose(ids: Array) -> void:
	chosen = ids
	if held().is_empty(): return
	smith.select_pieces(held())


## Under the pointer: the whole piece first, and with every further click the part inside it.
func at(cell: Vector2i, how: int) -> bool:
	var inner := Groups.at(rows(),cell)
	if inner.is_empty(): return false
	var line := [inner]
	while not line[-1].parent.is_empty(): line.append(Groups.find(rows(),line[-1].parent))
	line.reverse()
	if how != 0:
		var id: String = line[0].id
		if how < 0: chosen.erase(id)
		elif id not in chosen: chosen.append(id)
		if chosen.is_empty(): smith.selection.clear(); smith._sync()
		else: choose(chosen)
		return true
	var now := -1
	for i: int in line.size(): if chosen == [line[i].id]: now = i
	choose([line[mini(now+1,line.size()-1)].id])
	return true


func _commit(name: String, after: Array, said: String) -> bool:
	smith._waiting = {"what":"names","said":said}
	smith._serial += 1
	var parts := Transaction.remembering(smith.wb,name,after)
	if smith.wb.paint_editor.commit_assembly(parts,PackedInt32Array(),PackedInt32Array(),name,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)


func group() -> bool:
	if not smith.pick_up(): return false
	if not smith.blocked.is_empty(): return smith.say("%s %s" % [smith.blocked[0].id,smith.blocked[0].why],true)
	var after := rows().duplicate(true)
	if after.size() >= Groups.MOST: return smith.say("A map remembers %d pieces." % Groups.MOST,true)
	var made := Groups.moved(Assembly.as_group(smith.draft,Groups.fresh_id()),smith.selection.area.position)
	made.title = smith.draft.title if smith.draft.title != "Untitled piece" else "Group %d" % (after.filter(func(r: Dictionary) -> bool: return str(r.title).begins_with("Group ")).size()+1)
	made.erase("recipe")
	made.erase("knobs")
	# What was in hand whole goes inside, and its open sockets become the group's own.
	var inside: Array = after.filter(func(r: Dictionary) -> bool: return r.id in smith.pieces.ids and (r.parent.is_empty() or r.parent not in smith.pieces.ids))
	if inside.size() > 0 and inside.all(func(r: Dictionary) -> bool: return r.parent == inside[0].parent): made.parent = inside[0].parent
	var open := []
	for row: Dictionary in inside:
		row.parent = made.id
		open.append_array(row.sockets)
	made.sockets = open.filter(func(a: Dictionary) -> bool: return not open.any(func(b: Dictionary) -> bool: return Assembly.mates(a,b))).slice(0,Assembly.MOST_SOCKETS).duplicate(true)
	after.append(made)
	chosen = [made.id]
	return _commit("Group "+made.title,after,"“%s” is one piece of %d parts." % [made.title,inside.size()])


func ungroup() -> bool:
	var gone := {}
	for row: Dictionary in held(): gone[row.id] = row.parent
	if gone.is_empty(): return false
	var after := rows().filter(func(r: Dictionary) -> bool: return not gone.has(r.id)).duplicate(true)
	var parts := []
	for row: Dictionary in after:
		if not gone.has(row.parent): continue
		parts.append(row.id)
		while gone.has(row.parent): row.parent = gone[row.parent]
	chosen = parts
	return _commit("Ungroup",after,"Apart. What is drawn is as it was.")


func rename(title: String) -> bool:
	if held().size() != 1 or title.is_empty(): return false
	var after := rows().duplicate(true)
	Groups.find(after,chosen[0]).title = title.left(64)
	return _commit("Rename "+title,after,"Called “%s”." % title)


## The chosen mechanism in hand, to be drawn in another size where it stands.
func reshape() -> bool:
	var row: Dictionary = held()[0]
	var made: Dictionary = smith.Mechanisms.make(row.recipe)
	if made.has("error"): return smith.say(made.error,true)
	var now := {}
	for i: int in row.get("knobs",[]).size():
		var v: Variant = reads(row.knobs[i],row)
		now[i] = v if v != null else row.knobs[i].value
	if not smith.pick_up(): return false
	var drawn: Dictionary = made.asset.play
	var mine: bool = Assembly.raster(smith.draft.play,Assembly.size_of(smith.draft)) != Assembly.raster({"cells":drawn.cells,"carve":[]},Assembly.size_of(made.asset))
	if not smith.put_instead(Assembly.tuned(made.asset,now),Groups.rect(row).position): return false
	if mine: smith.say("You have drawn in this one. Putting another in its place replaces that too.",true)
	return true


# ---- settings --------------------------------------------------------------------------------

## The settings of the piece that is chosen, or of any piece it is part of.
func _with_knobs() -> Dictionary:
	if held().size() != 1: return {}
	var row: Dictionary = held()[0]
	while not row.has("knobs") and not row.parent.is_empty(): row = Groups.find(rows(),row.parent)
	return row if row.has("knobs") else {}


func _settings() -> void:
	for child: Node in _ui.knobs.get_children():
		_ui.knobs.remove_child(child)
		child.queue_free()
	var row := _with_knobs()
	if row.is_empty(): return
	smith.studio._title(_ui.knobs,"Settings of "+row.title)
	for i: int in row.knobs.size():
		var knob: Dictionary = row.knobs[i]
		var now: Variant = reads(knob,row)
		var line: HBoxContainer = smith._row(_ui.knobs)
		var label: Label = smith.studio._label(line)
		label.custom_minimum_size.x = 96
		label.text = knob.label
		if now == null:
			smith.studio._label(line).text = "its part is gone"
			continue
		if knob.field == "linked":
			var on := CheckBox.new()
			on.focus_mode = Control.FOCUS_NONE
			on.button_pressed = now >= 0.5
			on.toggled.connect(func(v: bool) -> void: turn(row.id,i,1.0 if v else 0.0))
			line.add_child(on)
			continue
		var slide := HSlider.new()
		slide.min_value = knob.least
		slide.max_value = knob.most
		slide.step = (float(knob.most)-float(knob.least))/100.0
		slide.value = now
		slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(slide)
		var told: Label = smith.studio._label(line)
		told.text = "%.2f" % now
		slide.value_changed.connect(func(v: float) -> void: told.text = "%.2f" % v)
		slide.drag_ended.connect(func(moved: bool) -> void: if moved: turn(row.id,i,slide.value))


## What a setting is in the map now. It is read from its owner, never from the piece. null: gone.
func reads(knob: Dictionary, row: Dictionary) -> Variant:
	for part: Dictionary in _rows_of(knob,row,smith.wb.applied.get("structures",Structures.fresh()),_lamps()):
		if knob.field == "linked": return 1.0 if knob.with in part.joins else 0.0
		if part.has(knob.field): return float(part[knob.field])
		return float(smith.wb.applied.structures.defaults.get(knob.field,Structures.BASE.get(knob.field,knob.value)))
	return null


func _lamps() -> Array: return smith.wb.strata.placed_lights() if is_instance_valid(smith.wb.strata) and smith.wb.strata.has_document() else []


static func _rows_of(knob: Dictionary, row: Dictionary, ties: Dictionary, lamps: Array) -> Array:
	if knob.part == "lights":
		var at: Array = knob.ids.filter(func(id: String) -> bool: return int(id) < row.lamps.size()).map(func(id: String) -> Array: return row.lamps[int(id)])
		return lamps.filter(func(l: Dictionary) -> bool: return [int(l.at[0]),int(l.at[1])] in at)
	return ties[knob.part].filter(func(r: Dictionary) -> bool: return r.id in knob.ids)


## The change one setting makes, for its owner. {} when nothing would change.
func turning(id: String, i: int, value: float) -> RefCounted:
	var row := Groups.find(rows(),id)
	if row.is_empty() or i >= row.get("knobs",[]).size(): return null
	var knob: Dictionary = row.knobs[i]
	value = clampf(value,knob.least,knob.most)
	var parts := Transaction.remembering(smith.wb,"%s: %s" % [row.title,knob.label],rows().duplicate(true))
	Groups.find(parts.pieces.after,id).knobs[i].value = value
	if knob.part == "lights":
		var before: Array = _lamps().duplicate(true)
		var after := before.duplicate(true)
		for lamp: Dictionary in _rows_of(knob,row,Structures.fresh(),after): Assembly.set_row(lamp,knob,value)
		parts.lights = {"before":before,"after":CyberLightFixtures.canonical(after)}
	else:
		var before: Dictionary = smith.wb.applied.structures.duplicate(true)
		var after := before.duplicate(true)
		for part: Dictionary in _rows_of(knob,row,after,[]): Assembly.set_row(part,knob,value)
		parts.structures = {"before":before,"after":after}
	parts.fence = smith.placement.fence()
	parts.check = smith.placement.fence
	return parts


func turn(id: String, i: int, value: float) -> bool:
	var stop: String = smith.placement.obstacle()
	if not stop.is_empty(): return smith.say(stop,true)
	var parts := turning(id,i,value)
	if parts == null: return false
	smith._waiting = {"what":"names","said":"%s. Ctrl+Z puts it back." % parts.label}
	smith._serial += 1
	if smith.wb.paint_editor.commit_assembly(parts,PackedInt32Array(),PackedInt32Array(),parts.label,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)
