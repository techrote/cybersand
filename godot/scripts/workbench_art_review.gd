extends VBoxContainer
## Local, explicit adoption of an editable proposal. The only write to
## Play goes through the editor, after rechecking the exact capture.
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Fit = preload("res://scripts/workbench_art_fit.gd")
const Batch = preload("res://scripts/workbench_art_batch_window.gd")
const Stock = preload("res://scripts/workbench_stock_parts.gd")
const Book = preload("res://scripts/depth/workbench_pattern_shelf.gd")
const Proof = preload("res://scripts/depth/workbench_pattern_proof.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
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
var _proof := Proof.new()
var _rear_picture: ImageTexture
var _plane := "play"
var _guards := {}
var components := HFlowContainer.new()
var compare := Button.new()
var fit_marks := Button.new()
var fit_help := Label.new()
var fit_texture: ImageTexture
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
	for caption: String in ["Build in selection…","Vessel","Truss","Door frame","Firing bay","Quench trough","Kiln repair","Seam welder","Grout sluice",
		"Lab vat","Brine lock","Heat dump","Strip relay"]: stock.add_item(caption)
	stock.item_selected.connect(build)
	var designs := _line()
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	designs.add_child(stock)
	stock.set_item_text(0,"Build…")
	stock.tooltip_text = "Vessel, truss or door frame from 18 × 10. All others from 36 × 24. Maximum 128 × 128."
	stock.set_item_tooltip(4,"Lava heats the shelf, then the oil lights. Leave out Link to isolate the tank.")
	stock.set_item_tooltip(5,"Water feeds the pad. Remove Water before firing to compare the dry wick.")
	stock.set_item_tooltip(6,"Bridge the gap in the lead with Kiln Shelf 303.")
	stock.set_item_tooltip(7,"Run to weld Alloy Filings into the rails. Omit Link for a cold joint.")
	stock.set_item_tooltip(8,"Water drops the left plug into place. The wider breach on the right leaks.")
	stock.set_item_tooltip(9,"Chemical Glass inside Mesh Concrete. Omit Seal to let acid attack the floor.")
	stock.set_item_tooltip(10,"Twin drains. Brine seals the left throat, fresh Water spills on the right. Omit Lip to drain both.")
	stock.set_item_tooltip(11,"Lava strips two Ablative Tile layers before reaching Water. Omit Spare for an earlier spill.")
	stock.set_item_tooltip(12,"Heat strips the yellow sleeve. Paint Spark beside the red socket to light the lamp. Wet a live lead to burn it out.")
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
	_button(row,"Preview","Use the upper left of the active layer selection. The selection must enclose the part.",preview)
	compare.toggle_mode = true
	_button(row,"Proposed","Compare the proposed cells against the current layer.",Callable(),compare)
	compare.toggled.connect(func(_on: bool) -> void:
		if not _proof.expected.is_empty():
			if not _current() or not _proof.display(_on):
				invalidate()
				_say("The reviewed layer changed. Preview again.")
				return
			_track_picture()
		compare.text = "Proposed" if compare.button_pressed else "Current"
		accept.disabled = not compare.button_pressed or candidate.is_empty() or candidate.before.is_empty() or _decision() == "rejected")
	row = _line()
	_button(row,"Adopt","Apply only checked parts to the active layer with its own Undo.",adopt,accept)
	_button(row,"Patterns","Keep just the checked parts on the decorative Patterns shelf.",keep)
	fit_marks.toggle_mode = true
	_button(_line(),"Join","Show the exact problem cells on Proposed.",Callable(),fit_marks)
	fit_marks.hide()
	fit_help.hide()
	add_child(fit_help)
	fit_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fit_help.add_theme_font_size_override("font_size",12)
	fit_help.modulate = Color("ffce92")
	fit_marks.toggled.connect(func(_on: bool) -> void: _fit_label())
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


func target_plane() -> String:
	var layers: Node = editor.bench.get("strata")
	return layers.active_layer() if is_instance_valid(layers) else "play"


func area() -> Rect2i:
	return editor.selection if target_plane() == "play" else editor.bench.strata.selection


func focus_area(rect: Rect2i, ascii_stencil := false) -> bool:
	if editor.busy() or not editor.host.paused or editor.dragging or capture_key().is_empty():
		return _say("Pause and select a visible, unlocked layer.")
	if not rect.has_area() or ((rect.size.x > 128 or rect.size.y > 128) and not (ascii_stencil and rect.size == Vector2i(160,80) and target_plane() == "play")) or not Rect2i(Vector2i.ZERO,editor.extent()).encloses(rect):
		return _say("Choose a footprint inside this layer up to 128 × 128.")
	invalidate()
	if target_plane() == "play": editor.selection = rect
	else: editor.bench.strata.selection = rect
	return true


func _records() -> Dictionary:
	var plane := target_plane()
	return editor.bench.applied if plane == "play" else Document.plane(editor.bench.strata._document,plane)


func receipts() -> Array:
	return _records().get("art_receipts",[])


func capture_key() -> Dictionary:
	var plane := target_plane()
	if plane == "play":
		return editor._source(editor._current()) if editor.bench.strata_play_edit_reason().is_empty() else {}
	var layers: Node = editor.bench.strata
	if layers.presenter.play_preview or not layers.presenter.effective_visible(plane) or not layers.layer_owner.can_edit(plane) \
			or layers.authoring_busy() or layers.replacement_pending() or layers._publication_errors.has(plane) or not layers.gesture().is_empty():
		return {}
	return {"plane":plane,"generation":layers.layer_owner.generation(),"revision":_records().revision,
		"presenter":layers.presenter.get_instance_id()}


func read_area(cut: Rect2i, key: Dictionary, done: Callable) -> bool:
	if key.is_empty() or key != capture_key(): return _say("Layer changed or unavailable. Select a visible, unlocked layer.")
	if target_plane() == "play":
		if not editor._queue_capture("gen_context",cut,Vector2i.ZERO,key): return _say(editor._message)
		editor._operation.completion = done
		return true
	var layers: Node = editor.bench.strata
	if not layers._edit_ready(key.plane): return _say(editor.bench.message)
	if not cut.has_area() or cut.size.x > 130 or cut.size.y > 130 or not Rect2i(Vector2i.ZERO,editor.extent()).encloses(cut):
		return _say("Select a complete area and its one-cell rim.")
	# The rim of a full-size brief exceeds one decorative capture. Read
	# consecutive rows from the same owner, then validate again on delivery.
	var values := PackedInt32Array()
	var stride: int = layers.MAX_EDIT_CELLS / cut.size.x
	for y: int in range(cut.position.y,cut.end.y,stride):
		var strip := Rect2i(cut.position.x,y,cut.size.x,mini(stride,cut.end.y-y))
		var data: Dictionary = layers.layer_owner.capture_region(key.plane,strip)
		if not data.get("ok",false) or data.materials.size() != strip.get_area():
			return _say(data.get("error","Incomplete decorative layer capture."))
		values.append_array(data.materials)
	done.call_deferred({"status":"completed","source":key,"materials":values})
	return true


func open() -> void:
	if visible:
		close()
		return
	if not editor.host.paused or editor.busy():
		_say("Pause and wait for PAINT before reviewing.")
		return
	editor.select_tool("Select")
	editor.shelf.compare.set_pressed_no_signal(false)
	_plane = target_plane()
	var target := area()
	var selected := maxi(0,choices.selected)
	var previous := {}
	for row: Dictionary in receipts():
		var index := _register(row.asset)
		if row.plane == _plane and row.has("placed") and row.mode == "stamp" and not row.asset.parent.is_empty():
			_bound_repairs[Foundry.key(row.asset)] = true
		if index >= 0 and row.plane == _plane and target.has_area() \
				and row.target == [target.position.x,target.position.y]:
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
	if not editor.host.paused or editor.busy() or editor.dragging or editor.tool_name()!="Select" or not area().has_area():
		return _say("Pause and select a point in the placed part.")
	var spot := area().get_center()
	var history := receipts()
	var visited := {}
	for i: int in range(history.size()-1,-1,-1):
		var row: Dictionary = history[i]
		if row.plane != target_plane(): continue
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
		if not focus_area(Rect2i(at,size),Record.ascii_stencil(row.asset)): return false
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
	var asset := Stock.make(stock.get_item_text(index),area().size)
	if asset.is_empty():
		_say("Select a footprint from %s to 128 × 128." % ("36 × 24" if index>=4 else "18 × 10"))
		return
	stage_asset(asset,area(),_locks)


func stage_asset(asset: Dictionary, area: Rect2i, locks: Array) -> bool:
	if editor.busy() or not editor.host.paused or capture_key().is_empty():
		return _say("Pause on a visible, unlocked layer and wait for PAINT.")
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
	if not focus_area(area,Record.ascii_stencil(asset)): return false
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
	var destination := target_plane().capitalize()
	if b.plane != target_plane(): destination = b.plane.capitalize()+" → "+destination
	details.text = "%s · %d × %d · %s\n%s · %s" % [b.role,b.size[0],b.size[1],destination,asset.model,_decision()]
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
	_say("Select on %s or keep the parts in Patterns." % target_plane().capitalize())


func _parts() -> Array:
	return _flags.keys().filter(func(k: String) -> bool: return _flags[k].button_pressed)


func _track_picture() -> void:
	_rear_picture = _proof.frame._proof_texture
	if _proof.shown: _rear_picture.set_meta(&"workbench_art_preview",true)


func _owns_picture() -> bool:
	return _proof.expected.is_empty() or (is_instance_valid(_proof.frame) and _proof.frame._proof_texture == _rear_picture)


func invalidate(keep_versions := false) -> void:
	_ticket += 1
	# The rear proof surface is shared with GEN and Patterns. Never clear
	# someone else's newer comparison or adopt a picture no longer shown.
	if not _owns_picture(): _proof.frame = null
	_proof.clear()
	_rear_picture = null
	candidate = {}
	fit_marks.hide()
	fit_help.hide()
	fit_texture = null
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
	elif _plane != target_plane():
		close()
		open()
	elif not _source.is_empty() and (not _current() or _frozen != _all_locks()):
		invalidate()
		_say("Target changed. Preview again.")


func _current() -> bool:
	return is_visible_in_tree() and editor.host.paused and area() == _selection and not editor.dragging \
		and editor.paint_mode_active() and editor.tool_name() == "Select" \
		and not _source.is_empty() and capture_key() == _source and _owns_picture()


func protect() -> void:
	var region := area()
	if not region.has_area():
		_say("Select the cells to protect first.")
		return
	_locks.append([region.position.x,region.position.y,region.size.x,region.size.y])
	invalidate()


func _all_locks() -> Array:
	var locks := _locks.duplicate(true)
	locks.append_array(Patch.protections(_records(),target_plane()))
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
	var data := {"repair":scope,"source_digest":_request_key(),"parent":_asset(),"target_plane":target_plane(),"target":str(area()),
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
			if CyberMaterialFinish.material_of(int(box[4])) not in allowed: return PackedInt32Array()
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


func preview(band: Dictionary = {}) -> bool:
	if not _comparison.is_empty() and (not _current() or _frozen != _all_locks()):
		invalidate()
		return _say("Selection, locks or canvas changed. Reopen the batch.")
	invalidate(true)
	if editor.busy() or _parts().is_empty(): return _say("Choose parts and wait for PAINT.")
	if _asset().run.begins_with("direct-json/") and target_plane() != "play":
		return _say("This Direct proposal targets Play. Select Play before staging it.")
	_selection = area()
	var b: Dictionary = _asset().brief
	var size := Vector2i(b.size[0],b.size[1])
	if not _selection.encloses(Rect2i(_selection.position,size)): return _say("Select at least %d × %d on %s." % [size.x,size.y,target_plane().capitalize()])
	var pixels := _raster()
	if pixels.is_empty(): return _say("A required material is unavailable.")
	_source = capture_key()
	_frozen = _all_locks().duplicate(true)
	var guard := _review_context()
	if guard.is_empty():
		invalidate()
		return _say("Source changed. Reopen the job at its original footprint or refit a placed part.")
	_say("Reading %s…" % target_plane().capitalize())
	var cut := Rect2i(_selection.position,size).grow(1).intersection(Rect2i(Vector2i.ZERO,editor.extent()))
	return read_area(cut,_source,_captured.bind(_ticket,size,pixels,guard,cut,band.duplicate()))


func _captured(result: Dictionary, ticket: int, size: Vector2i, pixels: PackedInt32Array, guard: Dictionary, cut: Rect2i, band: Dictionary) -> void:
	if ticket != _ticket: return
	if result.status != "completed" or not _current() or _source != result.source or _frozen != _all_locks() or result.materials.size()!=cut.get_area():
		invalidate()
		_say("Read expired. Preview again.")
		return
	var at := _selection.position
	var mask := protection_mask(_asset(),at,guard.changed,guard.saved_locks)
	var parent := _prior_placement(_asset(),at)
	if not _repair_valid(_asset(),parent):
		invalidate()
		_say("Repair expired. Select the latest placed source at its original position.")
		return
	if not parent.is_empty(): _bound_repairs[_identity()] = true
	# The rim is evidence only. Never include it in proposal ownership,
	# repair requests, undo, the persisted receipt or the paint command.
	var host: PackedInt32Array = result.materials
	var inside := PackedInt32Array()
	for y: int in size.y:
		var offset := (at.y-cut.position.y+y)*cut.size.x+at.x-cut.position.x
		inside.append_array(host.slice(offset,offset+size.x))
	_build_candidate(inside,pixels,size,at,mask,parent,cut,host,band)
	if not candidate.is_empty():
		for lock: Array in guard.saved_locks:
			if lock not in candidate.locks: candidate.locks.append(lock)


func protection_mask(asset: Dictionary, at: Vector2i, changed: Array = [], saved_locks: Array = []) -> PackedByteArray:
	var mask := PackedByteArray()
	var size := Vector2i(asset.brief.size[0],asset.brief.size[1])
	mask.resize(size.x*size.y)
	var region := Rect2i(at,size)
	var boxes := _all_locks()
	boxes.append_array(saved_locks)
	for box: Array in asset.brief.protect: boxes.append([box[0]+at.x,box[1]+at.y,box[2],box[3]])
	var lock_count := boxes.size()
	boxes.append_array(changed)
	for index: int in boxes.size():
		var box: Array = boxes[index]
		var cut := region.intersection(Rect2i(box[0],box[1],box[2],box[3]))
		for y: int in range(cut.position.y,cut.end.y):
			for x: int in range(cut.position.x,cut.end.x):
				mask[(y-at.y)*size.x+x-at.x] = 1 if index < lock_count else 2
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


func _build_candidate(context: PackedInt32Array, pixels: PackedInt32Array, size: Vector2i, at: Vector2i,
		mask: PackedByteArray, parent: Dictionary, cut: Rect2i, host: PackedInt32Array, band: Dictionary) -> void:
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
	# Proposal planes contain stock only. Zero means absence of a proposed
	# pixel, never an implicit instruction to erase an opening or hand work.
	var counts := {"added":0,"replaced":0,"erased":0,"protected":0,"changed":0,"occupied":0}
	var conflicts := PackedInt32Array()
	conflicts.resize(pixels.size())
	var held := PackedByteArray()
	held.resize(pixels.size())
	var fitted := context.duplicate()
	for i: int in pixels.size():
		var prior := context[i]
		if not owned.is_empty() and owned[i] and owned[i] == prior and mask[i] != 2: placed[i] = prior
		if not pixels[i]:
			pixels[i] = -1
		elif mask[i] == 2 or (not owned.is_empty() and owned[i] and owned[i] != prior):
			counts.changed += 1
			conflicts[i] = 1
			held[i] = 2
			pixels[i] = -1
		elif mask[i]:
			counts.protected += 1
			held[i] = 1
			pixels[i] = -1
		elif pixels[i] == prior:
			if not placed[i]: held[i] = 3
			pixels[i] = -1
		elif (direct and prior not in [0,58]) \
				or (not owned.is_empty() and not placed[i]) \
				or (owned.is_empty() and (safe or gaps.button_pressed) and prior != 0):
			pixels[i] = -1
			counts.occupied += 1
			held[i] = 3
		else:
			if prior: counts.replaced += 1
			else: counts.added += 1
			cells.append(at.x+i%size.x)
			cells.append(at.y+i/size.x)
			cells.append(pixels[i])
			before.append(prior)
			placed[i] = pixels[i]
			fitted[i] = pixels[i]
	var plane := target_plane()
	if plane != "play" and not before.is_empty():
		if not editor.bench.strata.presenter._proof_plane.is_empty():
			_say("Close the other layer preview first.")
			return
		var plan := {"ok":true,"cells":cells,"masked":counts.protected}
		if not _proof.inspect(editor.bench.strata,plan,false):
			_say(_proof.error)
			return
		_track_picture()
		if _proof.cells != cells or _proof.expected.before != before or not _current():
			invalidate()
			_say("Layer changed during preview. Read it again.")
			return
	# placed already excludes unowned material and late changes. A protected
	# pin still belongs to the existing assembly, even when a write is held.
	var fit := Fit.inspect(size,at,cut,host,fitted,placed,held,_asset().brief.sockets)
	Fit.probe(fit,size,fitted,band)
	if not band.is_empty(): fit_marks.set_pressed_no_signal(true)
	candidate = {"clip":{"materials":pixels,"size":size,"at":at},"cells":cells,"before":before,
		"context":context,"locks":_locks.duplicate(true),"placed":Foundry.pack(placed,size),"fit":fit,
		"plane":plane,"counts":counts,"conflicts":Foundry.pack(conflicts,size) if counts.changed else [],
		"repair":not owned.is_empty(),"parent":parent.duplicate(true)}
	compare.disabled = false
	fit_marks.show()
	_fit_label()
	accept.disabled = before.is_empty() or _decision() == "rejected"
	var mode := plane.capitalize()+(" · repair" if not owned.is_empty() else "")
	if plane != "play": mode += " · visual"
	_say("%s · %d added · %d replaced · 0 erased\nKept %d protected · %d changed · %d occupied" % [
		mode,counts.added,counts.replaced,counts.protected,counts.changed,counts.occupied])


func _fit_label() -> void:
	if candidate.is_empty(): return
	var fit: Dictionary = candidate.fit
	fit_marks.text = ("Hide" if fit_marks.button_pressed else "Mark")+" · "+fit.label
	fit_marks.modulate = Color("ffbf75") if fit.warning else Color("83e1dd")
	fit_marks.tooltip_text = fit.note+"\n"+Fit.LEGEND+"\n"+Fit.LIMIT
	fit_help.visible = fit_marks.button_pressed
	fit_help.text = fit.hint+" Geometry only."
	fit_help.tooltip_text = fit_marks.tooltip_text
	if fit_marks.button_pressed and fit_texture==null:
		fit_texture = Fit.texture(fit.marks,candidate.clip.size)


func clip() -> Dictionary:
	return candidate.clip if not candidate.is_empty() and candidate.plane == "play" and compare.button_pressed and _current() else {}


func guide(overlay: Control, lit: bool) -> bool:
	var showing := not candidate.is_empty() and _current()
	var visible_locks: Array = candidate.locks if showing else _locks
	for box: Array in visible_locks:
		overlay._draw_region(Rect2i(box[0],box[1],box[2],box[3]),Color.TRANSPARENT if showing else Color("ffbf3328"),Color("ffbf33"))
	if not showing: return false
	# Frame the same footprint on Current and Proposed without staining
	# either picture with the selection tint or covering edges twice.
	var area := Rect2i(candidate.clip.at,candidate.clip.size)
	overlay._draw_region(area,Color.TRANSPARENT,Color("74e7cd") if compare.button_pressed else Color("ffbf33"))
	if compare.button_pressed:
		for box: Array in candidate.conflicts:
			overlay._draw_region(Rect2i(area.position+Vector2i(box[0],box[1]),Vector2i(box[2],box[3])),Color("ff907050"))
	if compare.button_pressed and not lit:
		for i: int in range(0,candidate.cells.size(),3):
			overlay._draw_region(Rect2i(candidate.cells[i],candidate.cells[i+1],1,1),overlay._material_tint(candidate.cells[i+2]))
	if compare.button_pressed and fit_marks.button_pressed and fit_texture!=null:
		overlay.draw_join(area,fit_texture,candidate.fit.gaps)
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
	var row := {"asset":_asset().duplicate(true),"parts":_parts(),"plane":target_plane(),"review":"accepted",
		"target":[_selection.position.x,_selection.position.y],"locks":candidate.locks,"mode":"gaps" if gaps.button_pressed else "stamp"}
	row.placed = candidate.placed
	if _sources.has(_identity()): row.sources = _sources[_identity()].duplicate(true)
	if candidate.repair: _retain_repair(row)
	if _decisions.get_value("review",Foundry.key(row.asset),"unreviewed") == "rejected": return _say("This result was rejected.")
	if not Record.valid([row],editor.extent()): return _say("Invalid source or mask.")
	Record.canonical(row)
	var token := int(Time.get_ticks_usec())+1
	if row.plane == "play":
		var after := receipts().duplicate(true)
		after.append(row)
		if not editor.commit_proposal(candidate.cells,candidate.before,"art_receipts",after,"Art · "+_asset().id,token):
			return _say("PAINT refused this proposal.")
	else:
		if not _proof.shown or _proof.plane != row.plane: return _say("Preview the active layer again.")
		_proof.expected.art_receipt = row
		if not _proof.apply(editor.bench.strata):
			invalidate()
			return _say(_proof.error)
	_receipt = token
	accept.set_meta("decision",_identity())
	accept.set_meta("placement",row)
	invalidate()
	if row.plane == "play": _say("Awaiting PAINT receipt…")
	else:
		_completed(token,{"status":"completed","recorded":true})
		if not editor.bench.strata.last_edit_receipt.published:
			_say("Layer committed. Display stale. Save and reopen the scene.")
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
		_say("%s adopted · Undo restores the source and cells." % row.plane.capitalize())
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


func bind_context(variants: Array, changed: Array, saved_locks: Array = []) -> bool:
	var key := capture_key()
	if key.is_empty() or not Record._boxes(changed,editor.extent()) or not Record._boxes(saved_locks,editor.extent()): return _say("Source or changed-cell mask expired.")
	var guard := {"key":key,"area":area(),"changed":changed.duplicate(true),"saved_locks":saved_locks.duplicate(true),"locks":_all_locks().duplicate(true)}
	for asset: Dictionary in variants: _guards[Foundry.key(asset)] = guard
	return true


func _review_context() -> Dictionary:
	# The drawer also lists retained sources. Going through that list, or
	# composing a different mix, must not bypass a returned job's late edits.
	var pending := [_asset()]
	var family := {}
	for source: Dictionary in _sources.get(_identity(),[]): family[Foundry.key(source)] = source
	var seen := {}
	var masks := []
	var saved_locks := []
	while not pending.is_empty():
		var asset: Dictionary = pending.pop_back()
		var key := Foundry.key(asset)
		if seen.has(key): continue
		seen[key] = true
		if _guards.has(key):
			var guard: Dictionary = _guards[key]
			if guard.key != _source or guard.area != _selection or guard.locks != _frozen: return {}
			if guard.changed not in masks: masks.append(guard.changed)
			for lock: Array in guard.saved_locks:
				if lock not in saved_locks: saved_locks.append(lock)
		if not _is_batch(asset) or asset.run.begins_with("donor-v1/"): continue
		var settings: Variant = JSON.parse_string(asset.settings)
		if not settings is Dictionary: continue
		if settings.get("operation")=="mirror-x":
			var original: Dictionary = family.get(settings.get("source"),{})
			if original.is_empty() or Foundry.identifier(original)!=settings.get("source_sha256"): return {}
			if _decisions.get_value("review",Foundry.key(original),"unreviewed")=="rejected": return {}
			pending.append(original)
		if settings.has("batch"):
			if not _guards.has(key): return {} # Read the original job or explicitly refit a placed source.
			continue
		if settings.get("operation") == "mix" and settings.get("origins") is Dictionary:
			for origin: Variant in settings.origins.values():
				if not origin is Dictionary or not origin.has_all(["id","run"]): return {}
				var id := Foundry.key(origin)
				if not family.has(id): return {}
				pending.append(family[id])
		if not asset.parent.is_empty() and family.has(settings.get("parent")) \
				and _prior_placement(asset,_selection.position).is_empty():
			pending.append(family[settings.parent])
	var changed := []
	for mask: Array in masks: changed.append_array(mask)
	return {"changed":changed,"saved_locks":saved_locks}


func keep_mix(asset: Dictionary, inputs: Array, chosen: Array, changed: Array = [], saved_locks: Array = []) -> bool:
	if chosen.is_empty() or editor.busy() or not editor.host.paused: return _say("Choose parts and wait for PAINT.")
	if not Record._boxes(changed,editor.extent()): return _say("Invalid changed-cell mask.")
	if not _register_batch(inputs+[asset]): return false
	var id := Foundry.key(asset)
	if _decisions.get_value("review",id,"unreviewed")=="rejected": return _say("Pick a source still in review.")
	if asset.run.begins_with(Foundry.PREFIX):
		var options: Variant = JSON.parse_string(asset.settings)
		if options is Dictionary and options.get("operation") in ["mix","mirror-x"]:
			# Rebuild from each actual source guard. Never let an older
			# mask for the same mix hide a newer individual refusal.
			_guards.erase(id)
		elif (not changed.is_empty() or not saved_locks.is_empty()) and not bind_context([asset],changed,saved_locks): return false
	elif (not changed.is_empty() or not saved_locks.is_empty()) and not bind_context([asset],changed,saved_locks): return false
	_sources[id] = _source_family(asset,inputs)
	_reload(_register(asset))
	for key: String in _flags: _flags[key].set_pressed_no_signal(key in chosen)
	return true


func try_mix(asset: Dictionary, inputs: Array, chosen: Array, variants: Array = [],
		original: Dictionary = {}, in_place := false, changed: Array = [], band: Dictionary = {}, saved_locks: Array = []) -> bool:
	if variants.size() > 3 or not Record.asset_ok(asset): return _say("Invalid comparison.")
	for other: Variant in variants:
		if not Record.asset_ok(other) or other not in inputs or other.brief != asset.brief or other.order != asset.order:
			return _say("Compare sources with the same footprint, sockets and parts.")
	if not original.is_empty():
		if original not in inputs or not Record.asset_ok(original) or original.id != asset.parent:
			return _say("Repair requires the exact source.")
		if in_place:
			for option: Dictionary in variants+[asset]: _bound_repairs[Foundry.key(option)] = true
	if (not changed.is_empty() or not saved_locks.is_empty()) and not bind_context(variants,changed,saved_locks): return false
	if not keep_mix(asset,inputs,chosen,changed,saved_locks) or not preview(band): return false
	if variants.size() > 1 or (variants.size()==1 and variants[0]!=asset):
		# The contact sheet reuses and clears its containers on each new run.
		# Freeze the mix separately even if it initially equals one column.
		_comparison = {"inputs":inputs,"variants":variants,"mix":asset,"band":band}.duplicate(true)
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
	if not preview(frozen.band): return false
	_comparison = frozen
	_show_versions(slot)
	return true


static func _is_batch(asset: Dictionary) -> bool:
	return asset.run.begins_with(Foundry.PREFIX) or asset.run.begins_with(Batch.PartRequest.PREFIX) or asset.run.begins_with("donor-v1/")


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
		for row: Dictionary in receipts():
			if row.plane == target_plane() and Foundry.key(row.asset) == key: return false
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
	var rows := receipts()
	for index: int in range(rows.size()-1,-1,-1):
		var row: Dictionary = rows[index]
		if row.plane != target_plane() or row.target != [at.x,at.y]: continue
		if not row.has("placed") or row.asset.id != asset.parent or row.asset.brief != asset.brief: return {}
		if Foundry.key(row.asset) != request.parent: return {}
		for source: Dictionary in _sources.get(Foundry.key(asset),[]):
			if source == row.asset and Foundry.identifier(row.asset) == request.get("source_sha256",""): return row
		return {}
	return {}
