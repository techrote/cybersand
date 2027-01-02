extends RefCounted

## The linked copies on this map, by the piece each came from: which form it has, what is its own,
## and what would become of it. Any number of them take the shelf's present form in one step, in
## the parts that are ticked, after each has been weighed where it stands. Nothing is ticked that
## would lose something, and nothing changes until it is asked for.
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Revisions = preload("res://scripts/worldsmith/revisions.gd")

var smith: Control
var take: Array = Revisions.PARTS.keys()
var ready: Array = []
var _window: Window
var _ui := {}


func _init(owner: Control) -> void: smith = owner


func open() -> void:
	if not is_instance_valid(_window): _build()
	refresh()
	_window.popup_centered_clamped(Vector2i(560,520),0.9)


func close() -> void: if is_instance_valid(_window): _window.hide()


func _build() -> void:
	_window = Window.new()
	_window.title = "Linked copies"
	_window.transient = true
	_window.close_requested.connect(close)
	smith.add_child(_window)
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window.add_child(back)
	var box := VBoxContainer.new()
	back.add_child(box)
	_ui.about = smith._text(box,2)
	_ui.tree = Tree.new()
	_ui.tree.columns = 3
	_ui.tree.hide_root = true
	_ui.tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ui.tree.set_column_expand_ratio(0,3)
	_ui.tree.set_column_expand_ratio(1,2)
	_ui.tree.set_column_expand_ratio(2,5)
	box.add_child(_ui.tree)
	_ui.tree.item_edited.connect(_count)
	_ui.tree.item_selected.connect(func() -> void:
		var item: TreeItem = _ui.tree.get_selected()
		if item != null and item.get_metadata(0) is String:
			smith.parts_list.choose([item.get_metadata(0)])
			smith.look_at(Groups.rect(Groups.find(Groups.of(smith.wb.applied),item.get_metadata(0)))))
	var line: HBoxContainer = smith._row(box)
	smith._value(line).text = "Take"
	for part: String in Revisions.PARTS:
		_ui[part] = smith._button(line,Revisions.PARTS[part],func() -> void:
			if _ui[part].button_pressed: take.append(part)
			else: take.erase(part)
			refresh(),{"shape":"What is solid, its ties, zones and sockets","look":"The finish of what is solid in both","rear":"What is drawn behind","lamps":"Its lamps","settings":"What each setting comes as. What you set on a copy stays."}[part],true)
		_ui[part].set_pressed_no_signal(true)
	line = smith._row(box)
	_ui.go = smith._button(line,"Update",func() -> void: if go(): close(),"All that are ticked, in one step of Undo")
	_ui.pin = smith._button(line,"Pin or unpin",func() -> void:
		var item: TreeItem = _ui.tree.get_selected()
		if item == null or not item.get_metadata(0) is String: return
		var row := Groups.find(Groups.of(smith.wb.applied),item.get_metadata(0))
		smith.parts_list.pin([row.id],not row.link.get("pinned",false))
		_later(),"The chosen copy stays at its form and is left out here")
	smith._button(line,"Close",close)


# After the map has answered.
func _later() -> void:
	while smith.wb.paint_editor.busy(): await smith.get_tree().process_frame
	await smith.get_tree().process_frame
	if is_instance_valid(_window) and _window.visible: refresh()


## Weighs every copy again: {id: what it says}.
func refresh() -> Dictionary:
	var out := {}
	smith.library.refresh()
	var rows := Groups.of(smith.wb.applied).filter(func(r: Dictionary) -> bool: return r.has("link")) as Array
	var old: Array = smith.parts_list.older()
	var got: Dictionary = smith.parts_list.weigh(old,take)
	ready = got.ready
	var by := {}
	for row: Dictionary in rows:
		var title: String = row.link.title
		if not by.has(title): by[title] = []
		by[title].append(row)
	var names := by.keys()
	names.sort()
	_ui.tree.clear()
	var root: TreeItem = _ui.tree.create_item()
	for title: String in names:
		var head: TreeItem = _ui.tree.create_item(root)
		head.set_text(0,title)
		head.set_text(1,"%d here" % by[title].size())
		for row: Dictionary in by[title]:
			var item: TreeItem = _ui.tree.create_item(head)
			item.set_metadata(0,row.id)
			item.set_text(0,"at %d, %d" % [row.area[0],row.area[1]])
			var is_: Dictionary = smith.parts_list.standing(row)
			item.set_text(1,{"now":"present form","older":"older","pinned":"pinned","gone":"not on the shelf"}[is_.state])
			item.set_tooltip_text(1,is_.says)
			var can: Array = ready.filter(func(r: Dictionary) -> bool: return r.id == row.id)
			var not_: Array = got.refused.filter(func(r: Dictionary) -> bool: return r.id == row.id)
			if not can.is_empty():
				item.set_cell_mode(0,TreeItem.CELL_MODE_CHECK)
				item.set_editable(0,true)
				item.set_checked(0,can[0].warn.is_empty())
				item.set_text(2,can[0].says+("" if can[0].warn.is_empty() else " · "+can[0].warn))
				if not can[0].warn.is_empty(): item.set_custom_color(2,smith.Overlay.GOLD)
			elif not not_.is_empty():
				item.set_text(2,not_[0].why)
				item.set_custom_color(2,smith.Overlay.CORAL)
			item.set_tooltip_text(2,item.get_text(2))
			out[row.id] = item.get_text(2)
	_ui.about.text = "No piece on this map is linked to the shelf." if rows.is_empty() else "%d of %d copies have an older form than the shelf. What would lose something is not ticked." % [old.size(),rows.size()]
	_count()
	return out


func ticked() -> Array:
	var on := {}
	var head: TreeItem = _ui.tree.get_root().get_first_child() if _ui.tree.get_root() != null else null
	while head != null:
		for item: TreeItem in head.get_children(): if item.get_cell_mode(0) == TreeItem.CELL_MODE_CHECK and item.is_checked(0): on[item.get_metadata(0)] = true
		head = head.get_next()
	return ready.filter(func(r: Dictionary) -> bool: return on.has(r.id))


func tick(id: String, on: bool) -> void:
	for head: TreeItem in _ui.tree.get_root().get_children(): for item: TreeItem in head.get_children(): if item.get_metadata(0) == id: item.set_checked(0,on)
	_count()


func _count() -> void:
	var n := ticked().size()
	_ui.go.disabled = n == 0
	_ui.go.text = "Update %d" % n if n > 0 else "Update"


## What is ticked. The map may have changed since it was weighed, and then it is weighed again.
func go() -> bool:
	var want := ticked()
	if want.is_empty(): return smith.say("Tick the copies that should change.",true)
	if want[0].parts.fence != smith.placement.fence():
		refresh()
		return smith.say("The map has changed. Look again.",true)
	return smith.parts_list.renew(want)
