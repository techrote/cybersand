extends VBoxContainer
## Local, explicit adoption of an editable proposal. The only write to
## Play goes through the editor, after rechecking the exact capture.
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Batch = preload("res://scripts/workbench_art_batch_window.gd")
const Stock = preload("res://scripts/workbench_stock_parts.gd")
const Book = preload("res://scripts/depth/workbench_pattern_shelf.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const MOTORS = "res://data/relay_motors.json"
const SOURCE = "res://data/service_art.json"
const DECISIONS = "user://workbench/art-reviews.cfg"
var batch: Window
var _sources := {}
var editor: Control
var stock := OptionButton.new()
var choices := OptionButton.new()
var versions := HBoxContainer.new()
var _comparison := {}
var _frozen := []
var _bound_repairs := {}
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
var find_button: Button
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
	for caption: String in ["Build in selection…","Vessel","Truss","Door frame","Firing bay","Quench trough","Kiln repair","Seam welder","Grout sluice"]: stock.add_item(caption)
	stock.item_selected.connect(build)
	var designs := _line()
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	designs.add_child(stock)
	stock.set_item_text(0,"Build…")
	stock.tooltip_text = "Vessel, truss or door frame from 18 × 10. Thermal and repair parts from 36 × 24. Maximum 128 × 128."
	stock.set_item_tooltip(4,"Lava heats the shelf, then the oil lights. Leave out Link to isolate the tank.")
	stock.set_item_tooltip(5,"Water feeds the pad. Remove Water before firing to compare the dry wick.")
	stock.set_item_tooltip(6,"Bridge the gap in the lead with Kiln Shelf 303.")
	stock.set_item_tooltip(7,"Run to weld Alloy Filings into the rails. Omit Link for a cold joint.")
	stock.set_item_tooltip(8,"Water drops the left plug into place. The wider breach on the right leaks.")
	var compare_batches := _button(designs,"Batch…","Mix local designs or model proposals. Repair checked parts without touching hand edits.",open_batch)
	compare_batches.size_flags_horizontal = SIZE_FILL
	compare_batches.clip_text = false
	choices.fit_to_longest_item = false
	choices.clip_text = true
	choices.item_selected.connect(_choose)
	add_child(choices)
	versions.hide()
	add_child(versions)
	for caption: String in ["A","B","C","Mix"]:
		var slot := versions.get_child_count()
		var option := _button(versions,caption,"",preview_variant.bind(slot))
		option.toggle_mode = true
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
	find_button = _button(row,"Find","Select a spot on a placed part to recover the footprint, source and repair scope.",find_part)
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
	_button(row,"Import","Read one proposal or a JSON array of editable source variants for comparison. Never applies automatically.",import_clipboard)
	_button(row,"Reject","Record a rejection in this profile. Repaired versions need a distinct source ID.",reject)
	add_child(status)
	for label: Label in [status,details]:
		label.add_theme_font_size_override("font_size",12)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 4
	editor.cells_operation_finished.connect(_completed)
	for path: String in [SOURCE,MOTORS]:
		for source: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)): _register(source)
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
	var selected := maxi(0,choices.selected)
	var previous := {}
	for row: Dictionary in editor.bench.applied.get("art_receipts",[]):
		var index := _register(row.asset)
		if row.plane == "play" and row.has("placed") and row.mode == "stamp" and not row.asset.parent.is_empty():
			_bound_repairs[Foundry.key(row.asset)] = true
		if index >= 0 and row.plane=="play" and editor.selection.has_area() \
				and row.target == [editor.selection.position.x,editor.selection.position.y]:
			selected = index
			previous = row
		for extra: Dictionary in row.get("sources",[]): _register(extra)
		if row.has("sources"): _sources[Foundry.key(row.asset)] = row.sources.duplicate(true)
	show()
	_reload(selected)
	if not previous.is_empty():
		for key: String in _flags: _flags[key].set_pressed_no_signal(key in previous.parts)
		for box: Array in previous.locks:
			if box not in _locks: _locks.append(box.duplicate())
		_say("Placed source · check parts for repair.")


# Recover the recorded source at a spot without treating the current paint
# under the cursor as authoritative ownership. Repair rechecks live cells.
func find_part() -> bool:
	if not editor.host.paused or editor.busy() or editor.dragging or editor.tool_name()!="Select" or not editor.selection.has_area():
		return _say("Pause and select a point in the placed part.")
	var spot: Vector2i = editor.selection.get_center()
	var history: Array = editor.bench.applied.get("art_receipts",[])
	var visited := {}
	for i: int in range(history.size()-1,-1,-1):
		var row: Dictionary = history[i]
		if row.plane!="play": continue
		var at := Vector2i(row.target[0],row.target[1])
		if visited.has(at): continue
		visited[at] = true
		var local := spot-at
		var size := Vector2i(row.asset.brief.size[0],row.asset.brief.size[1])
		if not Rect2i(at,size).has_point(spot) or not row.has("placed"): continue
		var slot := local.y*size.x+local.x
		if not Foundry.raster(row.placed,size)[slot]: continue
		var owner := _owners(row,size)[slot]
		if owner<0: continue
		var index := _register(row.asset)
		if index<0: return _say("Source identity conflicts with a different geometry.")
		if row.has("sources"): _sources[Foundry.key(row.asset)] = row.sources.duplicate(true)
		editor.selection = Rect2i(at,size)
		for box: Array in row.locks:
			if box not in _locks: _locks.append(box.duplicate())
		_reload(index)
		var part: String = row.asset.order[owner]
		for key: String in _flags: _flags[key].set_pressed_no_signal(key==part)
		_say("Placed "+part+" · Batch → Review repair")
		return true
	return _say("No recorded part at the selection centre.")


func build(index: int) -> void:
	stock.select(0)
	if index <= 0: return
	var asset := Stock.make(stock.get_item_text(index),editor.selection.size)
	if asset.is_empty():
		_say("Select a footprint from %s to 128 × 128." % ("36 × 24" if index>=4 else "18 × 10"))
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
	var guarded: bool = _is_batch(asset) or _sources.has(_identity())
	if guarded: gaps.set_pressed_no_signal(true)
	gaps.disabled = guarded
	gaps.text = "Safe edits" if guarded else "Gaps only"
	gaps.tooltip_text = "Keep all occupied cells. A repair updates only matching placed cells at its original location." if guarded else "Skip occupied cells. Off allows replacing unlocked work within the preview."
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
		box.toggled.connect(func(_v: bool) -> void: invalidate(true))
		components.add_child(box)
		_flags[part] = box
	_say("Select a destination on Play, or keep the parts in Patterns.")


func _parts() -> Array:
	return _flags.keys().filter(func(k: String) -> bool: return _flags[k].button_pressed)


func invalidate(keep_versions := false) -> void:
	_ticket += 1
	candidate = {}
	if not keep_versions or _comparison.is_empty():
		_comparison = {}
		versions.hide()
		_source = {}
		_frozen = []
	compare.disabled = true
	accept.disabled = true
	compare.text = "Proposed"
	compare.set_pressed_no_signal(true)
	status.text = "Preview required · %d protected areas" % _locks.size()


func close() -> void:
	if is_instance_valid(batch): batch.hide()
	_locks.clear()
	invalidate()
	hide()


func _process(_delta: float) -> void:
	if not visible: return
	if not editor.paint_mode_active() or editor.tool_name() != "Select" or not editor.host.paused:
		close()
	elif not _source.is_empty() and (not _current() or _frozen != _all_locks()):
		invalidate()
		_say("Target changed. Preview again.")


func _current() -> bool:
	return is_visible_in_tree() and editor.host.paused and editor.selection == _selection and not editor.dragging \
		and editor.paint_mode_active() and editor.tool_name() == "Select" \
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
	if incoming is Array:
		import_batch(incoming)
		return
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
	if index >= 0 and not incoming.parent.is_empty():
		_sources[Foundry.key(incoming)] = _source_family(incoming,[_asset()])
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
			# Editable source planes contain material IDs. The running catalogue
			# grants placement authority independently of document validation.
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
	if not _comparison.is_empty() and (not _current() or _frozen != _all_locks()):
		invalidate()
		return _say("Selection, locks or canvas changed. Reopen the batch.")
	invalidate(true)
	if editor.busy() or _parts().is_empty(): return _say("Choose parts and wait for PAINT.")
	_selection = editor.selection
	var b: Dictionary = _asset().brief
	var size := Vector2i(b.size[0],b.size[1])
	if not _selection.encloses(Rect2i(_selection.position,size)): return _say("Select a Play area at least %d × %d." % [size.x,size.y])
	var pixels := _raster()
	if pixels.is_empty(): return _say("A required material is unavailable.")
	_source = editor._source(editor._current())
	_frozen = _all_locks().duplicate(true)
	if not editor._queue_capture("gen_context",Rect2i(_selection.position,size)):
		return _say(editor._message)
	editor._operation.completion = _captured.bind(_ticket,size,pixels)
	_say("Reading Play…")
	return true


func _captured(result: Dictionary, ticket: int, size: Vector2i, pixels: PackedInt32Array) -> void:
	if ticket != _ticket: return
	if result.status != "completed" or not _current() or _source != result.source or _frozen != _all_locks():
		invalidate()
		_say("Read expired. Preview again.")
		return
	var at := _selection.position
	var mask := protection_mask(_asset(),at)
	var parent := _prior_placement(_asset(),at)
	if not _repair_valid(_asset(),parent):
		invalidate()
		_say("Repair expired. Select the latest placed source at its original position.")
		return
	if not parent.is_empty(): _bound_repairs[_identity()] = true
	_build_candidate(result,pixels,size,at,mask,parent)


func protection_mask(asset: Dictionary, at: Vector2i) -> PackedByteArray:
	var mask := PackedByteArray()
	var size := Vector2i(asset.brief.size[0],asset.brief.size[1])
	mask.resize(size.x*size.y)
	var region := Rect2i(at,size)
	var boxes := _all_locks()
	for box: Array in asset.brief.protect: boxes.append([box[0]+at.x,box[1]+at.y,box[2],box[3]])
	for box: Array in boxes:
		var cut := region.intersection(Rect2i(box[0],box[1],box[2],box[3]))
		for y: int in range(cut.position.y,cut.end.y):
			for x: int in range(cut.position.x,cut.end.x):
				mask[(y-at.y)*size.x+x-at.x] = 1
	return mask


static func _owners(parent: Dictionary, size: Vector2i) -> PackedInt32Array:
	var owner := PackedInt32Array()
	owner.resize(size.x*size.y)
	owner.fill(-1)
	for index: int in parent.asset.order.size():
		var key: String = parent.asset.order[index]
		if key not in parent.parts: continue
		for box: Array in parent.asset.parts[key]:
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					owner[y*size.x+x] = index
	return owner


func repair_plane(parent: Dictionary, selected: Array, child: Dictionary) -> PackedInt32Array:
	# A sparse reply must not reveal and then stamp the layer beneath a
	# missing pixel. Only its original visible owner may supply a new value.
	var size := Vector2i(parent.asset.brief.size[0],parent.asset.brief.size[1])
	var owner := _owners(parent,size)
	var plane := PackedInt32Array()
	plane.resize(owner.size())
	var request: Variant = JSON.parse_string(child.settings)
	if not request is Dictionary or not request.get("scope") is Array: return plane
	for index: int in parent.asset.order.size():
		var key: String = parent.asset.order[index]
		if key not in selected or key not in request.scope: continue
		for box: Array in child.parts[key]:
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					var i := y*size.x+x
					if owner[i] == index: plane[i] = box[4]
	return plane


func _build_candidate(result: Dictionary, pixels: PackedInt32Array, size: Vector2i, at: Vector2i,
		mask: PackedByteArray, parent: Dictionary) -> void:
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var placed := PackedInt32Array()
	placed.resize(pixels.size())
	var owned := PackedInt32Array()
	if not parent.is_empty():
		owned = Foundry.raster(parent.placed,size)
		pixels = repair_plane(parent,_parts(),_asset())
	var safe: bool = _is_batch(_asset()) or _sources.has(_identity())
	var direct: bool = _asset().run.begins_with("direct-json/")
	var blocked := 0
	for i: int in pixels.size():
		var prior: int = result.materials[i]
		if not owned.is_empty() and owned[i] and owned[i] == prior: placed[i] = prior
		if not pixels[i] or pixels[i] == prior:
			pixels[i] = -1
		elif mask[i] or (direct and prior not in [0,58]) \
				or (not owned.is_empty() and not placed[i]) \
				or (owned.is_empty() and (safe or gaps.button_pressed) and prior != 0):
			pixels[i] = -1
			blocked += 1
		else:
			cells.append(at.x+i%size.x)
			cells.append(at.y+i/size.x)
			cells.append(pixels[i])
			before.append(prior)
			placed[i] = pixels[i]
	candidate = {"clip":{"materials":pixels,"size":size,"at":at},"cells":cells,"before":before,
		"context":result.materials,"locks":_locks.duplicate(true),"placed":Foundry.pack(placed,size),
		"repair":not owned.is_empty(),"parent":parent.duplicate(true)}
	compare.disabled = false
	accept.disabled = before.is_empty() or _decision() == "rejected"
	var mode := "Repair placed" if not owned.is_empty() else "Play"
	_say("%s · %d changes · %d protected or occupied" % [mode,before.size(),blocked])


func clip() -> Dictionary:
	return candidate.clip if not candidate.is_empty() and compare.button_pressed and _current() else {}


func guide(overlay: Control, lit: bool) -> bool:
	var showing := not candidate.is_empty() and _current()
	for box: Array in _locks:
		overlay._draw_region(Rect2i(box[0],box[1],box[2],box[3]),Color.TRANSPARENT if showing else Color("ffbf3328"),Color("ffbf33"))
	if not showing: return false
	# Frame the same footprint on Current and Proposed without staining
	# either picture with the selection tint or covering edges twice.
	var area := Rect2i(candidate.clip.at,candidate.clip.size)
	overlay._draw_region(area,Color.TRANSPARENT,Color("74e7cd") if compare.button_pressed else Color("ffbf33"))
	if compare.button_pressed and not lit:
		for i: int in range(0,candidate.cells.size(),3):
			overlay._draw_region(Rect2i(candidate.cells[i],candidate.cells[i+1],1,1),overlay._material_tint(candidate.cells[i+2]))
	return true


func _retain_repair(row: Dictionary) -> void:
	var prior: Dictionary = candidate.parent
	row.mode = "stamp"
	row.parts = prior.parts.duplicate()
	var size: Vector2i = candidate.clip.size
	var updates: PackedInt32Array = candidate.clip.materials
	var owner := _owners(prior,size)
	var merged: Dictionary = prior.asset.parts.duplicate()
	var changed := []
	for index: int in prior.asset.order.size():
		var key: String = prior.asset.order[index]
		if key not in row.parts or prior.asset.parts[key] == row.asset.parts[key]: continue
		var plane := Foundry.raster(prior.asset.parts[key],size)
		var touched := false
		for i: int in updates.size():
			if owner[i] != index or updates[i] <= 0: continue
			plane[i] = updates[i]
			touched = true
		if not touched: continue
		changed.append(key)
		merged[key] = row.asset.parts[key] if plane == Foundry.raster(row.asset.parts[key],size) else Foundry.pack(plane,size)
	if merged == row.asset.parts: return
	# This placement is a partial application. Preserve the untouched parent
	# geometry and the exact proposed geometry under their original identities.
	var proposal: Dictionary = row.asset
	var settings := {"operation":"partial repair","scope":changed,
		"parent":Foundry.key(prior.asset),"source_sha256":Foundry.identifier(prior.asset),
		"proposal":Foundry.key(proposal),"proposal_sha256":Foundry.identifier(proposal),
		"parts_sha256":Foundry.identifier(merged)}
	var id := Foundry.identifier(settings)
	row.asset = proposal.duplicate(true)
	row.asset.parts = merged
	row.asset.id = "Partial · "+id.left(9)
	row.asset.run = Foundry.PREFIX+id
	row.asset.settings = JSON.stringify(settings)
	row.sources = _source_family(row.asset,[proposal,prior.asset])


func adopt() -> bool:
	if not compare.button_pressed or accept.disabled or candidate.is_empty() or not _current() or editor.busy() or _receipt \
			or _decision() == "rejected" or _frozen != _all_locks() or candidate.parent != _prior_placement(_asset(),_selection.position):
		return _say("No current proposal. Preview again.")
	var after: Array = editor.bench.applied.get("art_receipts",[]).duplicate(true)
	var row := {"asset":_asset().duplicate(true),"parts":_parts(),"plane":"play","review":"accepted",
		"target":[_selection.position.x,_selection.position.y],"locks":candidate.locks,"mode":"gaps" if gaps.button_pressed else "stamp"}
	row.placed = candidate.placed
	if _sources.has(_identity()): row.sources = _sources[_identity()].duplicate(true)
	if candidate.repair: _retain_repair(row)
	if _decisions.get_value("review",Foundry.key(row.asset),"unreviewed") == "rejected": return _say("This result was rejected.")
	if not Record.valid([row],editor.extent()): return _say("Invalid source or mask.")
	Record.canonical(row)
	after.append(row)
	var token := int(Time.get_ticks_usec())+1
	if not editor.commit_proposal(candidate.cells,candidate.before,"art_receipts",after,"Art · "+_asset().id,token):
		return _say("PAINT refused this proposal.")
	_receipt = token
	accept.set_meta("decision",_identity())
	accept.set_meta("placement",row)
	invalidate()
	_say("Awaiting PAINT receipt…")
	return true


func _completed(token: int, result: Dictionary) -> void:
	if token != _receipt or not _receipt: return
	_receipt = 0
	var row: Dictionary = accept.get_meta("placement")
	accept.remove_meta("placement")
	if result.get("status","") == "completed" and result.get("recorded",false):
		var id := Foundry.key(row.asset)
		if row.mode == "stamp" and not row.asset.parent.is_empty(): _bound_repairs[id] = true
		if id != accept.get_meta("decision"):
			_sources[id] = row.sources.duplicate(true)
			var index := _register(row.asset)
			if index >= 0 and accept.get_meta("decision") == _identity():
				var selected := _parts()
				_reload(index)
				for key: String in _flags: _flags[key].set_pressed_no_signal(key in selected)
		_mark(id,"accepted")
		if id == _identity(): details.text = details.text.get_slice("\n",0)+"\n"+_asset().model+" · accepted"
		_say("Adopted · Undo restores the source and cells.")
	else: _say(str(result.get("reason","Edit incomplete. Inspect PAINT history.")))


func has_candidate() -> bool:
	return not candidate.is_empty()


func open_batch() -> bool:
	if not is_instance_valid(batch):
		batch = Batch.new()
		batch.hide()
		add_child(batch)
		batch.mount(self)
	return batch.open()


func focus_batch(area: Rect2i, locks: Array) -> bool:
	if editor.busy() or not editor.host.paused or not editor.bench.strata_play_edit_reason().is_empty():
		return _say("Pause on Play and wait for PAINT.")
	if not Rect2i(Vector2i.ZERO,editor.extent()).encloses(area) or not area.has_area() \
			or area.size.x>128 or area.size.y>128 or not Record._boxes(locks,editor.extent()):
		return _say("Use a Play Focus of at most 128 × 128.")
	var layout: Node = editor.bench.workspace_layout
	if layout.canvas_only: layout.toggle_canvas()
	if layout.preset != "Studio" and not layout.apply_preset("Studio"): return false
	layout.studio.show_tools(true)
	layout.studio.set_scene_mode(false)
	layout.studio.show_palette(false)
	if not visible: open()
	invalidate()
	editor.selection = area
	for box: Array in locks:
		if box not in _locks: _locks.append(box.duplicate())
	return open_batch()


func _source_family(asset: Dictionary, inputs: Array) -> Array:
	# Keep exact independent planes once, including earlier mixed or repaired parents.
	var unique := {}
	for source: Dictionary in inputs: unique[Foundry.key(source)] = source
	for source: Dictionary in inputs:
		for ancestor: Dictionary in _sources.get(Foundry.key(source),[]):
			unique[Foundry.key(ancestor)] = ancestor
	unique.erase(Foundry.key(asset))
	return unique.values().duplicate(true)


func _register_batch(items: Array) -> bool:
	var ids := {}
	for src: Dictionary in assets: ids[Foundry.key(src)] = src
	for value: Variant in items:
		if not Record.asset_ok(value): return _say("Invalid proposal. Keep all material planes and their names.")
		var src := Record.ordered(value)
		var id := Foundry.key(src)
		if ids.has(id) and ids[id] != src: return _say("That source identity is already in use. Name a new revision.")
		ids[id] = src
	for src: Dictionary in items: _register(src)
	return true


func import_batch(items: Array) -> bool:
	if items.is_empty(): return _say("The batch is empty.")
	for src: Variant in items:
		if not Record.asset_ok(src) or not src.parent.is_empty():
			return _say("Use independent source proposals for a batch. Import one repair against its parent.")
	if not _register_batch(items): return false
	_reload(_register(items[0]))
	_say("Loaded %d variants. Batch → Compare sources groups matching briefs." % items.size())
	return true


func keep_mix(asset: Dictionary, inputs: Array, chosen: Array) -> bool:
	if chosen.is_empty() or editor.busy() or not editor.host.paused: return _say("Choose parts and wait for PAINT.")
	if not _register_batch(inputs+[asset]): return false
	var id := Foundry.key(asset)
	if _decisions.get_value("review",id,"unreviewed")=="rejected": return _say("Pick a source still in review.")
	_sources[id] = _source_family(asset,inputs)
	_reload(_register(asset))
	for key: String in _flags: _flags[key].set_pressed_no_signal(key in chosen)
	return true


func try_mix(asset: Dictionary, inputs: Array, chosen: Array, variants: Array = [],
		original: Dictionary = {}, in_place := false) -> bool:
	if variants.size() > 3 or not Record.asset_ok(asset): return _say("Invalid comparison.")
	for other: Variant in variants:
		if not Record.asset_ok(other) or other not in inputs or other.brief != asset.brief or other.order != asset.order:
			return _say("Compare sources with the same footprint, sockets and parts.")
	if not original.is_empty():
		if original not in inputs or not Record.asset_ok(original) or original.id != asset.parent:
			return _say("Repair requires the exact source.")
		if in_place:
			for option: Dictionary in variants+[asset]: _bound_repairs[Foundry.key(option)] = true
	if not keep_mix(asset,inputs,chosen) or not preview(): return false
	if variants.size() > 1:
		# The contact sheet reuses and clears its containers on each new run.
		# Freeze the mix separately even if it initially equals one column.
		_comparison = {"inputs":inputs,"variants":variants,"mix":asset}.duplicate(true)
		_show_versions(3)
	return true


func _show_versions(active: int) -> void:
	versions.show()
	for slot: int in 4:
		var button: Button = versions.get_child(slot)
		button.visible = slot == 3 or slot < _comparison.variants.size()
		if not button.visible: continue
		var asset: Dictionary = _comparison.mix if slot == 3 else _comparison.variants[slot]
		button.disabled = _decisions.get_value("review",Foundry.key(asset),"unreviewed") == "rejected"
		button.tooltip_text = "%s · %s\n%s" % [asset.id,asset.model,asset.run]
		button.set_pressed_no_signal(slot == active)
	_comparison.active = active


func preview_variant(slot: int) -> bool:
	if _comparison.is_empty() or slot < 0 or (slot != 3 and slot >= _comparison.variants.size()): return false
	if not _current() or _frozen != _all_locks():
		invalidate()
		return _say("Selection, locks or canvas changed. Reopen the batch.")
	var frozen := _comparison
	_show_versions(frozen.active)
	if _receipt or editor.busy(): return _say("Wait for the current PAINT read.")
	var asset: Dictionary = frozen.mix if slot == 3 else frozen.variants[slot]
	if not keep_mix(asset,frozen.inputs,_parts()): return false
	if not preview(): return false
	_comparison = frozen
	_show_versions(slot)
	return true


static func _is_batch(asset: Dictionary) -> bool:
	return asset.run.begins_with(Foundry.PREFIX) or asset.run.begins_with(Batch.PartRequest.PREFIX)


func _repair_valid(asset: Dictionary, prior: Dictionary) -> bool:
	if asset.parent.is_empty() or not _is_batch(asset): return true
	var request: Variant = JSON.parse_string(asset.settings)
	if not request is Dictionary or not request.get("scope") is Array or request.scope.is_empty(): return false
	if not request.get("parent") is String: return false
	var key: String = request.parent
	if prior.is_empty():
		# Bind the revision, not its reusable source. A new design made from
		# the same stock in a different document is free to iterate before use.
		if _bound_repairs.has(Foundry.key(asset)): return false
		for row: Dictionary in editor.bench.applied.get("art_receipts",[]):
			if row.plane == "play" and Foundry.key(row.asset) == key: return false
	for source: Dictionary in _sources.get(Foundry.key(asset),[]):
		if Foundry.key(source) != key: continue
		if source.id != asset.parent or Foundry.identifier(source) != request.get("source_sha256","") \
				or source.order != asset.order or source.brief != asset.brief: return false
		for part: Variant in request.scope:
			if not part is String or not source.parts.has(part): return false
		for part: String in source.order:
			if source.parts[part] == asset.parts[part]: continue
			if part not in request.scope or not Record.within_part(source.parts[part],asset.parts[part],source.brief.size[0],source.brief.size[1]): return false
		return true
	return false


func _prior_placement(asset: Dictionary, at: Vector2i) -> Dictionary:
	# A touch-up can only update the latest acknowledged placement of its
	# exact parent here. A never-placed design can still be revised before use.
	if asset.parent.is_empty() or not _is_batch(asset): return {}
	var request: Variant = JSON.parse_string(asset.settings)
	if not request is Dictionary or not request.has("parent"): return {}
	var rows: Array = editor.bench.applied.get("art_receipts",[])
	for index: int in range(rows.size()-1,-1,-1):
		var row: Dictionary = rows[index]
		if row.plane!="play" or row.target != [at.x,at.y]: continue
		if not row.has("placed") or row.asset.id != asset.parent or row.asset.brief != asset.brief: return {}
		if Foundry.key(row.asset) != request.parent: return {}
		for source: Dictionary in _sources.get(Foundry.key(asset),[]):
			if source == row.asset and Foundry.identifier(row.asset) == request.get("source_sha256",""): return row
		return {}
	return {}
