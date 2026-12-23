extends VBoxContainer

const Kits = preload("res://scripts/workbench_cast_kit.gd")
const Copy = preload("res://scripts/workbench_actor_copy.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
var editor: RefCounted
var members := ItemList.new()
var anchor := OptionButton.new()
var title := LineEdit.new()
var stored := OptionButton.new()
var place: Button
var figure := Control.new()
var note: Label
var _source := {}
var _drawing: Array[Dictionary] = []
var _bounds := Rect2()
var _selected: Array[int] = []

func mount(composer: RefCounted) -> void:
	editor = composer
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",5)
	editor.studio._title(self,"Pack from this cast")
	var hint: Label = editor._note(self,2)
	hint.text = "Pick up to 16 actors. Save their starts and tuning as one stamp."
	members.select_mode = ItemList.SELECT_TOGGLE
	members.custom_minimum_size.y = 108
	members.size_flags_vertical = SIZE_EXPAND_FILL
	members.multi_selected.connect(_member)
	add_child(members)
	var row := HBoxContainer.new()
	add_child(row)
	var heading: Label = editor.studio._label(row)
	heading.clip_text = false
	heading.text = "Anchor"
	anchor.fit_to_longest_item = false
	anchor.clip_text = true
	anchor.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(anchor)
	var naming := HBoxContainer.new()
	add_child(naming)
	title.placeholder_text = "New kit name"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.max_length = 48
	title.text_submitted.connect(func(_s: String) -> void: save_kit())
	naming.add_child(title)
	var save: Button = editor.studio._button(naming,"Save kit",save_kit)
	save.clip_text = false
	save.size_flags_horizontal = SIZE_SHRINK_END
	save.tooltip_text = "Keep a reusable copy in this player profile. Existing kits are protected."
	editor.studio._title(self,"Saved kits")
	stored.fit_to_longest_item = false
	stored.clip_text = true
	stored.item_selected.connect(_choose)
	add_child(stored)
	figure.custom_minimum_size.y = 110
	figure.draw.connect(_draw_kit)
	add_child(figure)
	note = editor._note(self,3)
	place = editor.studio._button(self,"Place together",_place)
	place.add_theme_color_override("font_color",editor.MINT)
	populate()
	_index()

func populate() -> void:
	members.clear()
	var wb: Control = editor.wb
	_selected.clear()
	for part: Dictionary in wb.applied.get("actors",[]):
		var i := members.add_item("#%d   %s" % [part.id,editor._name(part.model)])
		members.set_item_metadata(i,part.id)
		if part.id == wb.selected_id():
			members.select(i,false)
			_selected.append(int(part.id))
	_update_anchor()

func _member(i: int, checked: bool) -> void:
	var id := int(members.get_item_metadata(i))
	if checked:
		if _selected.size() >= 16:
			members.deselect(i)
			editor.wb.refuse("Pick up to 16 members per kit.")
			return
		_selected.append(id)
	else: _selected.erase(id)
	_update_anchor()

func _update_anchor() -> void:
	var previous := anchor.get_selected_id()
	anchor.clear()
	for id: int in _selected:
		var actor: Dictionary = editor.wb.actor(editor.wb.applied,id)
		if not actor.is_empty(): anchor.add_item("#%d  %s" % [id,editor._name(actor.model)],id)
	if previous in _selected: anchor.select(anchor.get_item_index(previous))

func save_kit() -> void:
	var wb: Control = editor.wb
	wb._commit_field()
	if wb.busy() or not wb.host.paused:
		wb.refuse("Pause before saving a cast kit.")
		return
	var built := Kits.build(wb.applied,_selected,anchor.get_selected_id())
	if not built.ok:
		wb.refuse(built.error)
		return
	var result := Kits.save(title.text,built.kit)
	if not result.ok:
		wb.refuse(result.error)
		return
	_index(title.text.strip_edges())
	wb.message = "Saved %d authored actors in %s." % [_selected.size(),title.text]
	title.clear()

func _index(wanted: String = "") -> void:
	stored.clear()
	var names := Kits.names()
	for kit_name: String in names: stored.add_item(kit_name)
	if names.is_empty():
		stored.add_item("No saved kits")
		stored.disabled = true
		place.disabled = true
		note.text = "Save a group above to reuse it on another map."
		return
	stored.disabled = false
	stored.select(maxi(0,names.find(wanted)))
	_choose(stored.selected)

func _choose(i: int) -> void:
	editor.cancel()
	var label := stored.get_item_text(i)
	stored.tooltip_text = label
	var result := Kits.load_kit(label)
	place.disabled = not result.ok
	_drawing.clear()
	figure.queue_redraw()
	if not result.ok:
		note.text = result.error
		return
	_source = result.kit
	var names := PackedStringArray()
	for actor: Dictionary in _source.actors:
		names.append(editor._name(actor.model))
		var spec := Catalog.definition(actor.model,actor.get("pixelflyers",{}))
		for m: Dictionary in Copy._authored_masks(actor,spec):
			_bounds = m.bounds if _drawing.is_empty() else _bounds.merge(m.bounds)
			m.anchor = int(actor.id) == 1
			_drawing.append(m)
	note.text = "%d actors   ·   %d × %d cells\n%s" % [names.size(),ceili(_bounds.size.x),ceili(_bounds.size.y),", ".join(names)]
	note.tooltip_text = note.text

func _draw_kit() -> void:
	figure.draw_rect(Rect2(Vector2.ZERO,figure.size),Color("0c161f"))
	if _drawing.is_empty(): return
	var ratio := (figure.size-Vector2(18,18))/_bounds.size.max(Vector2.ONE)
	var factor := minf(ratio.x,ratio.y)
	for part: Dictionary in _drawing:
		var c: Vector2 = figure.size*0.5+(part.center-_bounds.get_center())*factor
		var x: Vector2 = part.x*part.half.x*factor
		var y: Vector2 = part.y*part.half.y*factor
		var color := Color("ffcc76") if part.anchor else Color("75d9c6")
		figure.draw_colored_polygon(PackedVector2Array([c-x-y,c+x-y,c+x+y,c-x+y]),color)

func _place() -> void:
	if _source.is_empty() or place.disabled: return
	editor.arm_group(stored.get_item_text(stored.selected),_source)
