extends VBoxContainer
## Local, explicit adoption of an editable proposal. The only write to
## Play goes through the editor, after rechecking the exact capture.
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const Stock = preload("res://scripts/workbench_stock_parts.gd")
const Book = preload("res://scripts/depth/workbench_pattern_shelf.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const SOURCE = "res://data/service_art.json"
const DECISIONS = "user://workbench/art-reviews.cfg"
var editor: Control
var stock := OptionButton.new()
var choices := OptionButton.new()
var components := HFlowContainer.new()
var compare := Button.new()
var gaps := CheckButton.new()
var accept := Button.new()
var status := Label.new()
var details := Label.new()
var assets := []
var candidate := {}
var _flags := {}
var _locks := []
var _ticket := 0
var _receipt := 0
var _source := {}
var _selection := Rect2i()
var _decisions := ConfigFile.new()


func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	add_child(line)
	return line


func _button(row: Control, caption: String, hint: String, action: Callable, item := Button.new()) -> Button:
	row.add_child(item)
	item.text = caption
	item.tooltip_text = hint
	item.focus_mode = FOCUS_NONE
	item.clip_text = true
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	if action.is_valid(): item.pressed.connect(action)
	return item


func mount(paint: Control) -> void:
	editor = paint
	hide()
	stock.fit_to_longest_item = false
	for caption: String in ["Build in selection…","Vessel","Truss","Door frame"]: stock.add_item(caption)
	stock.item_selected.connect(build)
	add_child(stock)
	choices.fit_to_longest_item = false
	choices.clip_text = true
	choices.item_selected.connect(_choose)
	add_child(choices)
	add_child(details)
	add_child(components)
	gaps.text = "Gaps only"
	gaps.button_pressed = true
	gaps.toggled.connect(func(_v: bool) -> void: invalidate())
	gaps.tooltip_text = "Skip occupied cells. Off allows replacing unlocked work within the preview."
	var row := _line()
	row.add_child(gaps)
	_button(row,"Close","Discard preview and temporary masks.",close)
	row = _line()
	_button(row,"Protect","Protect the current selection, then select a destination.",protect)
	_button(row,"Clear","Clear temporary protections. Saved GEN locks still apply.",func() -> void:
		_locks.clear()
		invalidate())
	row = _line()
	_button(row,"Preview","Use the upper left of the selection. The selection must enclose the part.",preview)
	compare.toggle_mode = true
	_button(row,"Proposed","Compare the proposed cells against current Play.",Callable(),compare)
	compare.toggled.connect(func(_on: bool) -> void:
		compare.text = "Proposed" if compare.button_pressed else "Current"
		accept.disabled = not compare.button_pressed or candidate.is_empty() or candidate.before.is_empty() or _decision() == "rejected")
	row = _line()
	_button(row,"Adopt","Apply only checked parts to Play with Undo.",adopt,accept)
	_button(row,"Patterns","Keep just the checked parts on the decorative Patterns shelf.",keep)
	row = _line()
	_button(row,"Brief","Copy a local repair request with material planes, immutable sockets, locks and selected parts.",brief)
	_button(row,"Import","Read proposal JSON from the clipboard for review. Never applies automatically.",import_clipboard)
	_button(row,"Reject","Record a rejection in this profile. Repaired versions need a distinct source ID.",reject)
	add_child(status)
	for label: Label in [status,details]:
		label.add_theme_font_size_override("font_size",12)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 4
	editor.cells_operation_finished.connect(_completed)
	for source: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(SOURCE)): _register(source)
	if FileAccess.file_exists(DECISIONS): _decisions.load(DECISIONS)


func _say(message: String) -> bool:
	status.text = message
	status.tooltip_text = message
	editor._say(message)
	return false


func open() -> void:
	if visible:
		close()
		return
	if not editor.host.paused or editor.busy():
		_say("Pause and wait for PAINT before reviewing.")
		return
	editor.select_tool("Select")
	editor.shelf.compare.set_pressed_no_signal(false)
	for row: Dictionary in editor.bench.applied.get("art_receipts",[]):
		_register(row.asset)
	show()
	_reload(0)


func build(index: int) -> void:
	stock.select(0)
	if index <= 0: return
	var asset := Stock.make(stock.get_item_text(index),editor.selection.size)
	if asset.is_empty():
		_say("Select a footprint from 18 × 10 to 128 × 128.")
		return
	stage_asset(asset,editor.selection,_locks)


func stage_asset(asset: Dictionary, area: Rect2i, locks: Array) -> bool:
	if editor.busy() or not editor.host.paused or not editor.bench.strata_play_edit_reason().is_empty():
		return _say("Pause on Play and wait for PAINT.")
	if not Record.asset_ok(asset) or area.size != Vector2i(asset.brief.size[0],asset.brief.size[1]) \
			or not Rect2i(Vector2i.ZERO,editor.extent()).encloses(area) or not Record._boxes(locks,editor.extent()):
		return _say("Invalid material parts or bounds.")
	var idx := _register(asset)
	if idx < 0: return _say("Source ID and run already exist with different contents.")
	var layout: Node = editor.bench.workspace_layout
	if layout.canvas_only: layout.toggle_canvas()
	if layout.preset != "Studio" and not layout.apply_preset("Studio"): return false
	layout.studio.show_tools(true)
	layout.studio.set_scene_mode(false)
	layout.studio.show_palette(false)
	if not visible: open()
	editor.selection = area
	for box: Array in locks:
		if box not in _locks: _locks.append(box.duplicate())
	_reload(idx)
	return preview()


func _register(source: Dictionary) -> int:
	var asset := Record.ordered(source)
	for i: int in assets.size():
		if asset.id == assets[i].id and asset.run == assets[i].run:
			return i if asset == assets[i] else -1
	assets.append(asset.duplicate(true))
	return assets.size()-1


func _reload(index: int) -> void:
	choices.clear()
	for asset: Dictionary in assets: choices.add_item(asset.id)
	choices.select(index)
	_choose(index)


func _asset() -> Dictionary:
	return assets[choices.selected]


func _decision() -> String:
	return _decisions.get_value("review",_identity(),"unreviewed")


func _identity() -> String:
	return JSON.stringify([_asset().run,_asset().id]).sha256_text()


func _mark(id: String, value: String) -> void:
	_decisions.set_value("review",id,value)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DECISIONS.get_base_dir()))
	if _decisions.save(DECISIONS) != OK: _say("Review kept in memory. Profile write failed.")


func _choose(index: int) -> void:
	invalidate()
	choices.select(index)
	var asset := _asset()
	var b: Dictionary = asset.brief
	details.text = "%s · %d × %d · %s → Play\n%s · %s" % [b.role,b.size[0],b.size[1],b.plane,asset.model,_decision()]
	details.tooltip_text = JSON.stringify(asset.brief,"  ")+"\n"+asset.run+" · "+asset.settings+"\nParent · "+asset.parent
	for child: Node in components.get_children():
		components.remove_child(child)
		child.queue_free()
	_flags.clear()
	for part: String in asset.order:
		var box := CheckBox.new()
		box.text = part.capitalize()
		box.button_pressed = true
		box.add_theme_font_size_override("font_size",12)
		box.toggled.connect(func(_v: bool) -> void: invalidate())
		components.add_child(box)
		_flags[part] = box
	_say("Select a destination on Play, or keep the parts in Patterns.")


func _parts() -> Array:
	return _flags.keys().filter(func(k: String) -> bool: return _flags[k].button_pressed)


func invalidate() -> void:
	_ticket += 1
	candidate = {}
	_source = {}
	compare.disabled = true
	accept.disabled = true
	compare.text = "Proposed"
	compare.set_pressed_no_signal(true)
	status.text = "Preview required · %d protected areas" % _locks.size()


func close() -> void:
	_locks.clear()
	invalidate()
	hide()


func _process(_delta: float) -> void:
	if not visible: return
	if not editor.paint_mode_active() or editor.tool_name() != "Select" or not editor.host.paused:
		close()
	elif not _source.is_empty() and not _current():
		invalidate()
		_say("Target changed. Preview again.")


func _current() -> bool:
	return is_visible_in_tree() and editor.host.paused and editor.selection == _selection and not editor.dragging \
		and editor._source(editor._current()) == _source and editor.bench.strata_play_edit_reason().is_empty()


func protect() -> void:
	var area: Rect2i = editor.selection
	if not area.has_area():
		_say("Select the cells to protect first.")
		return
	_locks.append([area.position.x,area.position.y,area.size.x,area.size.y])
	invalidate()


func _all_locks() -> Array:
	var locks := _locks.duplicate(true)
	locks.append_array(Patch.protections(editor.bench.applied,"play"))
	return locks


func brief() -> void:
	if _parts().is_empty():
		_say("Check the parts you want repaired.")
		return
	DisplayServer.clipboard_set(JSON.stringify(repair_request()))
	_say("Copied the local repair brief with source parts and locks.")


func _request_key() -> String:
	return JSON.stringify(_asset()).sha256_text()


func repair_request() -> Dictionary:
	var scope := _parts()
	_decisions.set_value("repair",_request_key(),scope)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DECISIONS.get_base_dir()))
	if _decisions.save(DECISIONS) != OK: _say("Keep this review open. The repair scope is in memory only.")
	var data := {"repair":scope,"source_digest":_request_key(),"parent":_asset(),"target_plane":"play","target":str(editor.selection),
		"locked_world_rectangles":_all_locks(),"return":"One new JSON asset. Copy parent schema. Set parent to source ID. Keep unrequested parts, scale, sockets and clearance. Keep order. Each part may only reuse its own existing footprint. Use local [x,y,width,height,material] rectangles only."}
	if not candidate.is_empty():
		data["existing_materials"] = Array(candidate.context)
	return data


func import_clipboard() -> void:
	import_text(DisplayServer.clipboard_get())


func import_text(raw: String) -> void:
	if raw.to_utf8_buffer().size() > Setup.BYTE_LIMIT:
		_say("Proposal exceeds the authored document budget.")
		return
	var incoming: Variant = JSON.parse_string(raw)
	if not Record.asset_ok(incoming):
		_say("Invalid proposal. Use the Brief format.")
		return
	incoming = Record.ordered(incoming)
	if not incoming.parent.is_empty():
		var parent := _asset()
		var scope: Array = _decisions.get_value("repair",_request_key(),[])
		if scope.is_empty() or incoming.parent != parent.id or incoming.brief != parent.brief or incoming.get("order") != parent.order:
			_say("Copy Brief for the selected parent. Keep its order, size and sockets.")
			return
		if incoming.parts.size() != parent.parts.size():
			_say("Repair must match the selected parent and its brief.")
			return
		for key: String in parent.parts:
			if not incoming.parts.has(key) or (key not in scope and incoming.parts[key] != parent.parts[key]):
				_say("Repair changed a protected component.")
				return
			if key in scope and not Record.within_part(parent.parts[key],incoming.parts[key],parent.brief.size[0],parent.brief.size[1]):
				_say("Repair exceeded the requested part footprint.")
				return
	var index := _register(incoming)
	if index < 0:
		_say("That run and source ID already exist. Keep the original and name the revision.")
		return
	_reload(index)


func reject() -> void:
	if _receipt:
		_say("Waiting for the current PAINT receipt.")
		return
	_mark(_identity(),"rejected")
	invalidate()
	details.text = details.text.get_slice("\n",0)+"\n"+_asset().model+" · rejected"
	_say("Rejected. Copy Brief for a bounded repair.")


func _raster() -> PackedInt32Array:
	var asset := _asset()
	var dimensions: Array = asset.brief.size
	var plane := PackedInt32Array()
	plane.resize(int(dimensions[0])*int(dimensions[1]))
	var allowed: PackedInt32Array = editor.host.simulation_worker.paint_materials()
	for part: String in _parts():
		for box: Array in asset.parts[part]:
			if int(box[4]) not in allowed: return PackedInt32Array()
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					plane[y*int(dimensions[0])+x] = box[4]
	return plane


func keep() -> void:
	var plane := _raster()
	if plane.is_empty() or _parts().is_empty() or _decision() == "rejected":
		_say("Choose available parts from a proposal still in review.")
		return
	var book := Book.new()
	var loaded := book.load_book()
	if not loaded.ok:
		_say(loaded.error)
		return
	var pair: Array = _asset().brief.size
	var title: String = _asset().id+" "+"+".join(_parts())
	if title.length() > Book.MAX_TITLE: title = title.left(Book.MAX_TITLE-9)+" "+title.sha256_text().left(8)
	var result := book.add(title,Vector2i(pair[0],pair[1]),plane)
	if result.ok:
		var patterns: Control = editor.bench.patterns
		if is_instance_valid(patterns):
			patterns.book = book
			patterns.reload_assets(result.id)
		_say("Kept in Patterns · choose a decorative plane to place it.")
	else: _say(result.error)


func preview() -> bool:
	invalidate()
	if editor.busy() or _parts().is_empty(): return _say("Choose parts and wait for PAINT.")
	_selection = editor.selection
	var b: Dictionary = _asset().brief
	var size := Vector2i(b.size[0],b.size[1])
	if not _selection.encloses(Rect2i(_selection.position,size)): return _say("Select a Play area at least %d × %d." % [size.x,size.y])
	var pixels := _raster()
	if pixels.is_empty(): return _say("A required material is unavailable.")
	_source = editor._source(editor._current())
	if not editor._queue_capture("gen_context",Rect2i(_selection.position,size)):
		return _say(editor._message)
	editor._operation.completion = _captured.bind(_ticket,size,pixels)
	_say("Reading Play…")
	return true


func _captured(result: Dictionary, ticket: int, size: Vector2i, pixels: PackedInt32Array) -> void:
	if ticket != _ticket: return
	if result.status != "completed" or not _current() or _source != result.source:
		_say("Read expired. Preview again.")
		return
	var locks := _all_locks()
	var mask := PackedByteArray()
	mask.resize(pixels.size())
	var at := _selection.position
	var region := Rect2i(at,size)
	var boxes: Array = locks.duplicate()
	for box: Array in _asset().brief.protect: boxes.append([box[0]+at.x,box[1]+at.y,box[2],box[3]])
	for box: Array in boxes:
		var cut := region.intersection(Rect2i(box[0],box[1],box[2],box[3]))
		for y: int in range(cut.position.y,cut.end.y):
			for x: int in range(cut.position.x,cut.end.x):
				mask[(y-at.y)*size.x+x-at.x] = 1
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var direct: bool = _asset().run.begins_with("direct-json/")
	var blocked := 0
	for i: int in pixels.size():
		var prior: int = result.materials[i]
		if not pixels[i] or pixels[i] == prior:
			pixels[i] = -1
		elif mask[i] or (gaps.button_pressed and prior != 0) or (direct and prior not in [0,58]):
			pixels[i] = -1
			blocked += 1
		else:
			cells.append(at.x+i%size.x)
			cells.append(at.y+i/size.x)
			cells.append(pixels[i])
			before.append(prior)
	candidate = {"clip":{"materials":pixels,"size":size,"at":at},"cells":cells,"before":before,
		"context":result.materials,"locks":_locks.duplicate(true)}
	compare.disabled = false
	accept.disabled = before.is_empty() or _decision() == "rejected"
	_say("Play · %d changes · %d protected or occupied" % [before.size(),blocked])


func clip() -> Dictionary:
	return candidate.clip if not candidate.is_empty() and compare.button_pressed and _current() else {}


func guide(overlay: Control, lit: bool) -> void:
	for box: Array in _locks:
		overlay._draw_region(Rect2i(box[0],box[1],box[2],box[3]),Color("ffbf3328"),Color("ffbf33"))
	if clip().is_empty(): return
	var area := Rect2i(candidate.clip.at,candidate.clip.size)
	overlay._draw_region(area,Color.TRANSPARENT,Color("74e7cd"))
	if not lit:
		for i: int in range(0,candidate.cells.size(),3):
			overlay._draw_region(Rect2i(candidate.cells[i],candidate.cells[i+1],1,1),overlay._material_tint(candidate.cells[i+2]))


func adopt() -> bool:
	if not compare.button_pressed or accept.disabled or candidate.is_empty() or not _current() or editor.busy() or _receipt:
		return _say("No current proposal. Preview again.")
	var after: Array = editor.bench.applied.get("art_receipts",[]).duplicate(true)
	var row := {"asset":_asset().duplicate(true),"parts":_parts(),"plane":"play","review":"accepted",
		"target":[_selection.position.x,_selection.position.y],"locks":candidate.locks,"mode":"gaps" if gaps.button_pressed else "stamp"}
	if not Record.valid([row],editor.extent()): return _say("Invalid source or mask.")
	Record.canonical(row)
	after.append(row)
	var token := int(Time.get_ticks_usec())+1
	if not editor.commit_proposal(candidate.cells,candidate.before,"art_receipts",after,"Art · "+_asset().id,token):
		return _say("PAINT refused this proposal.")
	_receipt = token
	accept.set_meta("decision",_identity())
	invalidate()
	_say("Awaiting PAINT receipt…")
	return true


func _completed(token: int, result: Dictionary) -> void:
	if token != _receipt or not _receipt: return
	_receipt = 0
	if result.get("status","") == "completed" and result.get("recorded",false):
		var id: String = accept.get_meta("decision")
		_mark(id,"accepted")
		if id == _identity(): details.text = details.text.get_slice("\n",0)+"\n"+_asset().model+" · accepted"
		_say("Adopted · Undo restores the source and cells.")
	else: _say(str(result.get("reason","Edit incomplete. Inspect PAINT history.")))


func has_candidate() -> bool:
	return not candidate.is_empty()
