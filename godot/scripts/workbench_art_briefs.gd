extends RefCounted
## Templates contain design controls only. Rendered cells, job IDs, locks and
## parent geometry always come from the active Parts window on a fresh request.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
var path := "user://workbench/parts-briefs.json"
var sheet: Window
var menu := MenuButton.new()
var editor := ConfirmationDialog.new()
var title := LineEdit.new()
var words := TextEdit.new()
var notice := Label.new()
var remove: Button
var confirm := ConfirmationDialog.new()
var templates := {}
var mode := ""


func install(window: Window, row: HBoxContainer) -> void:
	sheet = window
	menu.text = "Briefs"
	menu.tooltip_text = "Edit a longer direction or reuse a saved design. No jobs are sent."
	menu.about_to_popup.connect(_populate)
	menu.get_popup().index_pressed.connect(_choose)
	row.add_child(menu)
	row.move_child(menu,sheet.inbox.quick.get_index())
	menu.visible = sheet.inbox.quick.visible
	sheet.inbox.quick.visibility_changed.connect(func() -> void: menu.visible = sheet.inbox.quick.visible)
	sheet.add_child(editor)
	editor.exclusive = true
	editor.confirmed.connect(_accept)
	var box := VBoxContainer.new()
	editor.add_child(box)
	title.placeholder_text = "Name this brief"
	title.text_changed.connect(func(_value: String) -> void: _label())
	box.add_child(title)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Bound the initial minimum height before the popup has a layout width.
	notice.max_lines_visible = 3
	notice.modulate = Color("a3e8e0")
	box.add_child(notice)
	words.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	words.custom_minimum_size = Vector2(340,142)
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.placeholder_text = "Describe the composition, materials and permitted variations."
	box.add_child(words)
	remove = editor.add_button("Delete…",true)
	remove.pressed.connect(func() -> void:
		confirm.dialog_text = "Delete the saved brief “"+title.text+"” from this profile?"
		confirm.popup_centered_clamped(Vector2i(352,100)))
	editor.add_child(confirm)
	confirm.get_ok_button().text = "Delete"
	confirm.confirmed.connect(func() -> void:
		templates.erase(title.text)
		if _persist(): editor.hide())


func _populate() -> void:
	var popup := menu.get_popup()
	popup.clear()
	popup.add_item("Edit direction…")
	popup.add_item("Save as…")
	templates.clear()
	if not FileAccess.file_exists(path): return
	var data := JSON.new()
	if data.parse(FileAccess.get_file_as_string(path))!=OK or not data.data is Dictionary:
		popup.set_item_disabled(1,true)
		sheet.info.text = "Unreadable saved briefs. Kept the original file."
		return
	templates = data.data
	var names := templates.keys()
	names.sort()
	if not names.is_empty(): popup.add_separator("Apply a brief")
	for key: String in names:
		popup.add_item(key.left(54))
		var index := popup.item_count-1
		popup.set_item_metadata(index,key)
		popup.set_item_tooltip(index,key)
		popup.set_item_disabled(index,not _valid(templates[key]))


func _snapshot() -> Dictionary:
	var tools: RefCounted = sheet.inbox
	return {"plane":sheet.panel.target_plane(),"size":[sheet.area.size.x,sheet.area.size.y],
		"direction":sheet.direction.text,"role":sheet.role.selected,"custom":tools.role_name.text,
		"parts":tools.part_names.text,"edge":tools.edge.selected,"count":int(tools.count.value),
		"tier":tools.tier(),"palette":sheet.palette.selected,"reverse":sheet.reverse.button_pressed,
		"seed":int(sheet.seed_picker.value),"clear":int(sheet.clear_rows.value),
		"pins":tools.mount_point.sockets.duplicate(true),"vary":tools.mount_point.vary}


func _valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("reverse") is bool or not data.get("pins") is Array: return false
	for key: String in ["plane","tier","custom","parts","direction","vary"]:
		if not data.get(key) is String: return false
	if data.tier not in ["terra","astra"] or not Record._point(data.get("size"),Vector2i(129,129)): return false
	if not Record._number(data.get("role"),0,Foundry.ROLES.size()) or not Record._number(data.get("edge"),0,sheet.inbox.edge.item_count-1) \
			or not Record._number(data.get("palette"),0,sheet.palette.item_count-1) or not Record._number(data.get("count"),1,2147483647) \
			or not Record._number(data.get("seed"),0,sheet.seed_picker.max_value) or not Record._number(data.get("clear"),0,data.size[1]-1): return false
	for p: Variant in data.pins:
		if not Record._point(p,Vector2i(data.size[0],data.size[1]-data.clear)): return false
	return true


func _pins(data: Dictionary) -> Array:
	if data.plane!=sheet.panel.target_plane() or Vector2i(data.size[0],data.size[1])!=sheet.area.size: return []
	for point: Array in data.pins:
		var world: Vector2i = sheet.area.position+Vector2i(point[0],point[1])
		for rect: Array in sheet.frozen:
			if Rect2i(rect[0],rect[1],rect[2],rect[3]).has_point(world): return []
	return data.pins


func _choose(index: int) -> void:
	mode = "edit" if index==0 else "save" if index==1 else "apply"
	title.text = menu.get_popup().get_item_metadata(index) if mode=="apply" else ""
	title.visible = mode=="save"
	remove.visible = mode=="apply"
	words.text = templates[title.text].direction if mode=="apply" else sheet.direction.text
	editor.title = "Apply “"+title.text+"”" if mode=="apply" else "Save brief" if mode=="save" else "Edit direction"
	_label()
	editor.popup_centered_clamped(Vector2i(548,334),.94)
	if title.visible: title.grab_focus()
	else: words.grab_focus()


func _label() -> void:
	var ok := editor.get_ok_button()
	ok.disabled = mode=="save" and title.text.strip_edges().is_empty()
	ok.text = "Use direction"
	notice.text = "Changes only the direction on this sheet. No submission."
	if mode=="edit": return
	var data: Dictionary = templates[title.text] if mode=="apply" else _snapshot()
	ok.text = "Apply brief" if mode=="apply" else "Replace brief" if templates.has(title.text.strip_edges()) else "Save brief"
	var pins := "%d pins"%data.pins.size()
	if data.pins.is_empty(): pins = "Auto pins"
	elif _pins(data).is_empty(): pins = "Pins reset for this layer, size or protection"
	notice.text = "%s · %d takes · %s · %d × %d · %s\nUses current cells and locks. Nothing is sent."%[
		data.tier.capitalize(),data.count,data.plane,data.size[0],data.size[1],pins]


func _persist() -> bool:
	var file_name := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(file_name.get_base_dir())
	var file := FileAccess.open(file_name+".tmp",FileAccess.WRITE)
	if file!=null:
		var content := JSON.stringify(templates,"  ")
		file.store_string(content)
		file.close()
		if FileAccess.get_sha256(file_name+".tmp")==content.sha256_text() and DirAccess.rename_absolute(file_name+".tmp",file_name)==OK: return true
	sheet.info.text = "Could not save briefs in this profile."
	return false


func _accept() -> void:
	if not sheet._check(): return
	var key := title.text.strip_edges()
	if mode=="save":
		if key.is_empty(): return
		var snapshot := _snapshot()
		snapshot.direction = words.text
		if not _valid(snapshot):
			sheet.info.text = "Check the footprint and pins before saving."
			return
		templates[key] = snapshot
		if not _persist(): return
	if mode!="apply":
		if sheet.direction.text!=words.text:
			sheet.direction.text = words.text
			sheet._edited()
		if mode=="save": sheet.info.text = "Saved brief · "+key
		return
	var data: Dictionary = templates[key]
	if data.role<Foundry.ROLES.size() and (sheet.area.size.x<40 or sheet.area.size.y<28):
		sheet.info.text = "Use a custom brief here or select at least 40 × 28."
		return
	var tools: RefCounted = sheet.inbox
	sheet._refreshing = true
	sheet.engine_choice.select(3 if data.tier=="astra" else 2)
	sheet._engine(sheet.engine_choice.selected)
	sheet.role.select(data.role)
	tools.role_name.text = data.custom
	tools.part_names.text = data.parts
	tools.layout_changed()
	tools.edge.select(data.edge)
	tools.count.value = data.count
	sheet.clear_rows.value = data.clear
	sheet.palette.select(data.palette)
	sheet.reverse.button_pressed = data.reverse
	sheet.seed_picker.value = data.seed
	sheet.direction.text = words.text
	tools.mount_point.reset(_pins(data))
	tools.mount_point.vary = data.vary
	tools.series = ""
	tools.revision = 1
	tools.retry_of = ""
	tools.recalled_layout.clear()
	tools.take = ""
	sheet._refreshing = false
	tools.fresh()
	sheet.info.text = "Applied “"+key+"” · "+notice.text.get_slice("\n",0)
