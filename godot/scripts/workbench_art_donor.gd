extends RefCounted
## Lift uses the existing PAINT read. Donors become ordinary independent
## proposals, never paste commands. Only the review drawer owns adoption.
const Record = preload("res://scripts/workbench_art_record.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const LIMIT := preload("res://scripts/workbench_setup.gd").BYTE_LIMIT
const PREFIX := "donor-v1/"
const PLANES := ["play","scripted","effects","background"]

var shelf := "user://workbench/art-donors-v1"
var sheet: Window
var saved := MenuButton.new()
var dialog := ConfirmationDialog.new()
var file_picker: FileDialog
var preview: TextureRect
var title: Label
var note: Label
var fields: Array[SpinBox] = []
var rotation := OptionButton.new()
var flip := CheckBox.new()
var incoming := {}
var error := ""


func mount(window: Window, line: Control) -> void:
	sheet = window
	sheet._button(line,"Lift","Save the selection as editable parts by material. Leaves the original in place.",lift)
	sheet._button(line,"Donor…","Crop, mirror or turn a source or clipboard donor before comparing.",open)
	saved.text = "Saved ▾"
	saved.tooltip_text = "Reuse lifted and imported parts on this computer."
	saved.about_to_popup.connect(_list)
	saved.get_popup().index_pressed.connect(_recall)
	line.add_child(saved)
	sheet.add_child(dialog)
	dialog.exclusive = true
	dialog.title = "Editable donor"
	dialog.dialog_hide_on_ok = false
	dialog.get_ok_button().text = "Save & compare"
	dialog.confirmed.connect(_confirm)
	var column := VBoxContainer.new()
	dialog.add_child(column)
	var row: HBoxContainer = sheet._line(column)
	sheet._button(row,"Source","Use the current source, including its editable layers.",_read_source)
	sheet._button(row,"File…","Open a local editable donor JSON file.",_browse)
	sheet._button(row,"Clipboard","Read one ordered Parts asset or a material plane in JSON.",_paste)
	title = sheet._label(row,"")
	title.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview = sheet._sample(column)
	preview.tooltip_text = "Flat colours before fitting to the current scene. Cyan marks sockets, orange marks protected cells."
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row = sheet._line(column)
	for label: String in ["X","Y","W","H"]:
		sheet._label(row,label)
		var field := SpinBox.new()
		field.min_value = 1 if label in ["W","H"] else 0
		fields.append(field)
		row.add_child(field)
		field.value_changed.connect(_changed)
	row = sheet._line(column)
	flip.text = "Mirror X"
	flip.tooltip_text = "Crop first, then flip left/right before turning clockwise."
	row.add_child(flip)
	for caption: String in ["As drawn","90° clockwise","180°","90° left"]: rotation.add_item(caption)
	row.add_child(rotation)
	rotation.item_selected.connect(_changed)
	flip.toggled.connect(_changed)
	note = sheet._label(column,"","83e1dd")
	# A wrapping label measures at zero width before the first popup and
	# pushes the action row below the viewport. Reserve two explicit lines.
	note.clip_text = true
	note.max_lines_visible = 2
	note.custom_minimum_size.y = 40
	note.custom_minimum_size.x = 440
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _fail(message: String) -> Dictionary:
	error = message
	return {}


func _say(message: String) -> bool:
	error = message
	sheet.info.text = message
	return false


static func _digest(data: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish().hex_encode()


# A raw source has flat, row-major ids, optionally finishes and named parts
# via order + part_index (zero-based at painted cells). Empty means transparent.
func _plane(raw: Dictionary) -> Dictionary:
	if not raw.has_all(["id","size","ids"]) or not raw.id is String or raw.id.strip_edges().is_empty() \
			or not Record._point(raw.size,Vector2i(2049,2049)) or raw.size.min()==0:
		return _fail("Use a Parts asset or a donor with id, size [w,h] and flat ids.")
	var size := Vector2i(raw.size[0],raw.size[1])
	var total := size.x*size.y
	if total>preload("res://scripts/workbench_paint_editor_executor.gd").MAX_CELLS:
		return _fail("The original exceeds the PAINT capture size.")
	for key: String in ["ids","finishes","part_index"]:
		if raw.has(key) and (not raw[key] is Array or raw[key].size()!=total):
			return _fail("Expected %d values in %s." % [total,key])
	if raw.has("order")!=raw.has("part_index") or raw.has("parts") or raw.has("brief"):
		return _fail("Supply named parts with both order and part_index.")
	var names := {}
	if raw.has("order"):
		if not raw.order is Array or raw.order.is_empty(): return _fail("Give each part a name.")
		for key: Variant in raw.order:
			if not key is String or key.strip_edges().is_empty() or names.has(key): return _fail("Use unique nonempty part names.")
			names[key] = []
	# Number only the combinations present. Owner + coated paint can exceed
	# 32 bits, while each index fits Foundry.pack's normal cell format.
	var cells := PackedInt32Array()
	cells.resize(total)
	var indices := {}
	var table := [Vector2i.ZERO]
	for i: int in total:
		var coat: Variant = raw.finishes[i] if raw.has("finishes") else 0
		if not Record._number(raw.ids[i],0,4095) or not Record._number(coat,0,255):
			return _fail("Use separate integer material IDs and finishes.")
		var value := CyberMaterialFinish.value(int(raw.ids[i]),int(coat))
		if value and not Record.paint_ok(value): return _fail("Invalid material or finish at cell %d." % i)
		var owner := int(raw.ids[i])
		if raw.has("order"):
			if not Record._number(raw.part_index[i],0,raw.order.size()-1):
				return _fail("Invalid part index at cell %d." % i)
			owner = int(raw.part_index[i])
		if not value: continue
		var pair := Vector2i(owner,value)
		if not indices.has(pair):
			indices[pair] = table.size()
			table.append(pair)
		cells[i] = indices[pair]
	var labels := {}
	for box: Array in Foundry.pack(cells,size):
		var pair: Vector2i = table[box[4]]
		if not labels.has(pair.x):
			labels[pair.x] = raw.order[pair.x] if raw.has("order") else "%s · %d" % [sheet.panel.editor.host.material_name(pair.x),pair.x]
		var key: String = labels[pair.x]
		box[4] = pair.y
		if not names.has(key): names[key] = []
		names[key].append(box)
	var parts := {}
	for name: String in names:
		if not names[name].is_empty(): parts[name] = names[name]
	if parts.is_empty(): return _fail("No painted cells in this source.")
	var brief := {"role":raw.get("role","Material selection"),"plane":raw.get("plane","play"),
		"size":[size.x,size.y],"orientation":raw.get("orientation","as drawn"),
		"sockets":raw.get("sockets",[]),"protect":raw.get("protect",[]),
		"vary":raw.get("vary","Material and detail"),"clearance":raw.get("clearance","Keep protected cells open.")}
	for text: Variant in [brief.orientation,brief.role,brief.clearance,brief.vary,raw.get("model","Material plane")]:
		if not text is String or text.strip_edges().is_empty(): return _fail("Provide nonempty text for the donor brief.")
	if brief.plane not in PLANES: return _fail("Unknown donor plane.")
	if not brief.sockets is Array or not Record._boxes(brief.protect,size): return _fail("Invalid protections or sockets.")
	for point: Variant in brief.sockets:
		if not Record._point(point,size): return _fail("Socket outside source.")
	return {"id":raw.id,"model":raw.get("model","Material plane"),"brief":brief,"parts":parts,"order":parts.keys()}


func _read(value: Variant) -> Dictionary:
	if not value is Dictionary: return _fail("Expected one editable donor object.")
	var asset: Dictionary
	if Record.asset_ok(value):
		asset = Record.ordered(value)
		value = asset
		if _rejected(asset): return _fail("The source is marked rejected.")
	else:
		asset = _plane(value)
		if asset.is_empty(): return {}
	var size := Vector2i(asset.brief.size[0],asset.brief.size[1])
	var ids := PackedByteArray()
	var coats := PackedByteArray()
	ids.resize(2*size.x*size.y)
	coats.resize(size.x*size.y)
	var allowed: PackedInt32Array = sheet.panel.editor.host.simulation_worker.paint_materials()
	for part: String in asset.order:
		for box: Array in asset.parts[part]:
			var id := CyberMaterialFinish.material_of(box[4])
			if not id in allowed: return _fail("Material %d is unavailable on this canvas." % id)
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					var index := y*size.x+x
					ids.encode_u16(index*2,id)
					coats[index] = CyberMaterialFinish.finish_of(box[4])
	var material_hash := _digest(ids)
	var finish_hash := _digest(coats)
	if value.get("material_sha256",material_hash)!=material_hash or value.get("finish_sha256",finish_hash)!=finish_hash:
		return _fail("The material or finish plane does not match its SHA-256.")
	return {"asset":asset,"size":size,"original":value,"source_sha256":Foundry.identifier(value),
		"material_sha256":material_hash,"finish_sha256":finish_hash}


static func _map(point: Vector2i, region: Rect2i, turns: int, mirror: bool) -> Vector2i:
	var local := point-region.position
	var size := region.size
	if mirror: local.x = size.x-1-local.x
	for i: int in turns:
		local = Vector2i(size.y-1-local.y,local.x)
		size = Vector2i(size.y,size.x)
	return local


static func _transform(rows: Array, crop: Rect2i, turns: int, mirror: bool) -> Array:
	var result := []
	for box: Array in rows:
		var cut := crop.intersection(Rect2i(box[0],box[1],box[2],box[3]))
		if not cut.has_area(): continue
		var a := _map(cut.position,crop,turns,mirror)
		var b := _map(cut.end-Vector2i.ONE,crop,turns,mirror)
		var size := (a-b).abs()+Vector2i.ONE
		var output := [mini(a.x,b.x),mini(a.y,b.y),size.x,size.y]
		if box.size()==5: output.append(box[4])
		result.append(output)
	return result


static func _facing(source: String, turns: int, mirror: bool) -> String:
	if not mirror and not turns: return source
	for directions: Array in [["north","east","south","west"],["up","right","down","left"]]:
		var index := directions.find(source.to_lower())
		if index>=0: return directions[posmod((-index if mirror else index)+turns,4)]
	if mirror: source += " · mirror X"
	if turns: source += " · %d° CW" % (turns*90)
	return source


func _project(data: Dictionary, crop: Rect2i, turns: int, mirror: bool, layer: String) -> Dictionary:
	if crop == Rect2i(): crop = Rect2i(Vector2i.ZERO,data.size)
	if not crop.has_area() or not Rect2i(Vector2i.ZERO,data.size).encloses(crop) or crop.size.x>128 or crop.size.y>128:
		return _fail("Choose a crop inside the original, up to 128 × 128.")
	if turns<0 or turns>3 or layer not in PLANES: return _fail("Choose a quarter turn and an active layer.")
	var asset: Dictionary = data.asset
	var brief: Dictionary = asset.brief.duplicate(true)
	var size := Vector2i(crop.size.y,crop.size.x) if turns%2 else crop.size
	var parts := {}
	for key: String in asset.order:
		var rows := _transform(asset.parts[key],crop,turns,mirror)
		if rows.is_empty(): continue
		# Repeated overpainting can exceed the area budget of a smaller crop.
		# Flatten only within this part. The exact input stays in the receipt.
		if not Record._boxes(rows,size,true): rows = Foundry.pack(Foundry.raster(rows,size),size)
		parts[key] = rows
	if parts.is_empty(): return _fail("The crop has no painted cells.")
	brief.size = [size.x,size.y]
	brief.plane = layer
	brief.protect = _transform(asset.brief.protect,crop,turns,mirror)
	brief.sockets = []
	for socket: Array in asset.brief.sockets:
		var point := Vector2i(socket[0],socket[1])
		if not crop.has_point(point): continue
		point = _map(point,crop,turns,mirror)
		brief.sockets.append([point.x,point.y])
	brief.orientation = _facing(brief.orientation,turns,mirror)
	var receipt := {"operation":"donor","original":data.original,"source_sha256":data.source_sha256,
		"material_sha256":data.material_sha256,"finish_sha256":data.finish_sha256,
		"crop":[crop.position.x,crop.position.y,crop.size.x,crop.size.y],"turns":turns,"mirror_x":mirror,
		"source_layer":asset.brief.plane,"target_layer":layer}
	var digest := Foundry.identifier(receipt)
	var output := {"id":asset.id.left(38)+" · "+digest.left(7),"run":PREFIX+digest,"parent":"",
		"model":asset.model,"brief":brief,"parts":parts,"order":parts.keys(),"settings":JSON.stringify(receipt)}
	if not Record.asset_ok(output): return _fail("Check the donor brief, model, material IDs and part names.")
	return output


func _rejected(asset: Dictionary) -> bool:
	return sheet.panel._decisions.get_value("review",Foundry.key(asset),"unreviewed")=="rejected"


func _ready() -> bool:
	if not sheet._check() or sheet.panel.editor.busy() or sheet.pending != null:
		return _say("Wait for PAINT or reopen the current selection.")
	return true


func _activate(asset: Dictionary, persist := true) -> bool:
	if not _ready(): return false
	if asset.is_empty(): return _say(error)
	if _rejected(asset): return _say("This source is marked rejected.")
	var text := JSON.stringify(asset)
	if text.to_utf8_buffer().size()>LIMIT: return _say("The donor exceeds the authored document size. Use a smaller original.")
	if not sheet._fits(asset):
		if not persist: return _say(sheet._size_hint(asset))
		var reason := _save(asset,text)
		if not reason.is_empty(): return _say(reason)
		sheet.info.text = "Saved locally · "+sheet._size_hint(asset)
		return true
	if not sheet.panel.import_batch([asset]): return _say(sheet.panel.status.text)
	sheet.switcher.clear()
	for item: Dictionary in sheet.panel.assets: sheet.switcher.add_item(item.id)
	sheet._choose_source(sheet.panel.choices.selected)
	sheet.compare_sources()
	var message := "Saved locally" if persist else "Recalled"
	if persist:
		var reason := _save(asset,text)
		if not reason.is_empty(): message = "Session only · "+reason
	sheet.info.text = message+" · "+sheet.info.text
	error = ""
	return true


func lift() -> bool:
	if not _ready(): return false
	var cut: Rect2i = sheet.cut
	var area: Rect2i = sheet.area
	if not area.has_area() or not cut.encloses(area) or sheet.current.size()!=cut.get_area():
		return _say("Reopen the selection to capture all its cells.")
	var ids := []
	var finishes := []
	for y: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x):
			var paint: int = sheet.current[(y-cut.position.y)*cut.size.x+x-cut.position.x]
			if paint and not Record.paint_ok(paint): return _say("The selection contains unavailable paint.")
			ids.append(CyberMaterialFinish.material_of(paint))
			finishes.append(CyberMaterialFinish.finish_of(paint))
	var plane: String = sheet.panel.target_plane()
	var raw := {"id":"%s %d,%d" % [plane.capitalize(),area.position.x,area.position.y],
		"origin":[area.position.x,area.position.y],"model":"PAINT selection","plane":plane,
		"size":[area.size.x,area.size.y],"ids":ids,"finishes":finishes,
		"protect":_transform(sheet.frozen,area,0,false)}
	var source := _read(raw)
	if source.is_empty(): return _say(error)
	return _activate(_project(source,Rect2i(),0,false,plane))


func _decode(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>LIMIT: return _fail("The original exceeds the authored document budget.")
	var parser := JSON.new()
	if parser.parse(text)!=OK: return _fail("Copy one Parts source or a material plane as JSON.")
	return _read(parser.data)


func import_text(text: String, crop := Rect2i(), turns := 0, mirror := false, layer := "") -> bool:
	if not _ready(): return false
	var source := _decode(text)
	if source.is_empty(): return _say(error)
	if layer.is_empty(): layer = sheet.panel.target_plane()
	if layer!=sheet.panel.target_plane(): return _say("Select the target layer before importing.")
	return _activate(_project(source,crop,turns,mirror,layer))


func open() -> void:
	if not _ready(): return
	_read_source()
	dialog.popup_centered_clamped(Vector2i(486,330),0.96)


func _read_source() -> void:
	_start(_read(sheet.source))


func _browse() -> void:
	if not is_instance_valid(file_picker):
		file_picker = FileDialog.new()
		file_picker.title = "Open editable donor"
		file_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		file_picker.access = FileDialog.ACCESS_FILESYSTEM
		file_picker.add_filter("*.json","Parts source or material plane")
		dialog.add_child(file_picker)
		file_picker.file_selected.connect(_read_file)
	file_picker.popup_centered_clamped(Vector2i(640,390),0.9)


func _read_file(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>LIMIT:
		_start(_fail("Cannot open the donor within the authored document size."))
		return
	_start(_decode(file.get_as_text()))


func _paste() -> void:
	_start(_decode(DisplayServer.clipboard_get()))


func _start(data: Dictionary) -> void:
	incoming = data
	dialog.get_ok_button().disabled = true
	preview.texture = null
	if incoming.is_empty():
		title.text = ""
		note.text = error
		note.tooltip_text = error
		return
	title.text = "%s · %d × %d" % [data.asset.id,data.size.x,data.size.y]
	title.tooltip_text = "%s\nMaterial SHA-256\n%s\nFinish SHA-256\n%s" % [data.asset.id,data.material_sha256,data.finish_sha256]
	for i: int in fields.size():
		var extent: int = data.size[i%2]
		fields[i].max_value = extent-1 if i<2 else mini(128,extent)
		fields[i].set_value_no_signal(0 if i<2 else mini(128,extent))
	rotation.select(0)
	flip.set_pressed_no_signal(false)
	_changed()


func _crop() -> Rect2i:
	return Rect2i(int(fields[0].value),int(fields[1].value),int(fields[2].value),int(fields[3].value))


func _changed(_value: Variant = null) -> void:
	if incoming.is_empty(): return
	note.tooltip_text = ""
	var crop := _crop()
	var fits := Rect2i(Vector2i.ZERO,incoming.size).encloses(crop)
	dialog.get_ok_button().disabled = not fits
	if not fits:
		preview.texture = null
		note.text = "Crop outside the original. Reduce W or H."
		return
	var size := Vector2i(crop.size.y,crop.size.x) if rotation.selected%2 else crop.size
	var image := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	image.fill(Color("111d29"))
	var painted := false
	for key: String in incoming.asset.order:
		for box: Array in _transform(incoming.asset.parts[key],crop,rotation.selected,flip.button_pressed):
			var id := CyberMaterialFinish.material_of(box[4])
			var coat := CyberMaterialFinish.finish_of(box[4])
			var ink := Color.hex(CyberMaterialFinish.ROWS[coat-1][6] if coat else CyberMaterialAppearanceLut.BASE_RGBA8[id])
			ink.a = 1.0
			image.fill_rect(Rect2i(box[0],box[1],box[2],box[3]),ink)
			painted = true
	var masks := _transform(incoming.asset.brief.protect,crop,rotation.selected,flip.button_pressed)
	for mask: Array in masks:
		image.fill_rect(Rect2i(mask[0],mask[1],mask[2],mask[3]),Color("cb7946"))
	var contacts := 0
	for p: Array in incoming.asset.brief.sockets:
		var point := Vector2i(p[0],p[1])
		if crop.has_point(point):
			image.set_pixelv(_map(point,crop,rotation.selected,flip.button_pressed),Color("64ffed"))
			contacts += 1
	preview.texture = ImageTexture.create_from_image(image)
	dialog.get_ok_button().disabled = not painted
	if not painted:
		note.text = "The crop has no painted cells."
		return
	note.text = "%d × %d → %s · %d of %d sockets · %d protections" % [size.x,size.y,sheet.panel.target_plane().capitalize(),
		contacts,incoming.asset.brief.sockets.size(),masks.size()]
	if size.x>sheet.area.size.x or size.y>sheet.area.size.y: note.text += "\nLarger than selection. Reuse from Saved on a larger area."


func _confirm() -> void:
	if incoming.is_empty(): return
	var asset := _project(incoming,_crop(),rotation.selected,flip.button_pressed,sheet.panel.target_plane())
	if _activate(asset): dialog.hide()
	else:
		note.text = error
		note.tooltip_text = error


# Hash-only file names. The first line is just a menu caption, so opening
# Saved never deserialises all stored planes. Verify geometry before use.
func _save(asset: Dictionary, text: String) -> String:
	if DirAccess.make_dir_recursive_absolute(shelf)!=OK: return "Cannot open the donor shelf."
	var path := shelf.path_join(text.sha256_text()+".part")
	var caption := "%s · %d × %d · %s" % [asset.id,asset.brief.size[0],asset.brief.size[1],asset.brief.plane]
	var body := JSON.stringify(caption)+"\n"+text
	return Transaction.write_text(path,body,LIMIT).error


func _list() -> void:
	var popup := saved.get_popup()
	popup.clear()
	if DirAccess.dir_exists_absolute(shelf):
		for name: String in DirAccess.get_files_at(shelf):
			if not name.ends_with(".part") or name.length()!=69 or not name.get_basename().is_valid_hex_number(): continue
			var file := FileAccess.open(shelf.path_join(name),FileAccess.READ)
			if file==null or file.get_length()>LIMIT: continue
			var parser := JSON.new()
			if parser.parse(file.get_line())!=OK or not parser.data is String: continue
			popup.add_item(parser.data.left(96))
			popup.set_item_metadata(popup.item_count-1,name)
	if not popup.item_count:
		popup.add_item("Lift or import a donor first")
		popup.set_item_disabled(0,true)


func _recall(index: int) -> bool:
	if not _ready(): return false
	var name: Variant = saved.get_popup().get_item_metadata(index)
	if not name is String: return false
	var file := FileAccess.open(shelf.path_join(name),FileAccess.READ)
	if file==null or file.get_length()>LIMIT: return _say("Saved donor unavailable.")
	file.get_line()
	var text := file.get_buffer(file.get_length()-file.get_position()).get_string_from_utf8()
	if text.sha256_text()!=name.get_basename(): return _say("Saved donor changed. Reimport its original.")
	var parser := JSON.new()
	if parser.parse(text)!=OK or not Record.asset_ok(parser.data): return _say("Unreadable donor asset.")
	var asset := Record.ordered(parser.data)
	if not asset.run.begins_with(PREFIX) or not asset.parent.is_empty(): return _say("Invalid donor identity.")
	if _rejected(asset): return _say("This source is marked rejected.")
	var data := _read(asset)
	if data.is_empty(): return _say(error)
	var plane: String = sheet.panel.target_plane()
	if asset.brief.plane==plane: return _activate(asset,false)
	# A transfer between planes is an explicit new revision.
	return _activate(_project(data,Rect2i(),0,false,plane))
