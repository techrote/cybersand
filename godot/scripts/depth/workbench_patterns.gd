extends VBoxContainer

## Studio's material-pattern rail. The same placement plan serves a drag,
## keyboard refinement or a reviewed recipe. Only Apply writes to STRATA.
const Book = preload("res://scripts/depth/workbench_pattern_shelf.gd")
const Collection = preload("res://scripts/depth/workbench_pattern_collection.gd")
const Plan = preload("res://scripts/depth/workbench_pattern_plan.gd")
const Batch = preload("res://scripts/depth/workbench_pattern_batch.gd")
const Proof = preload("res://scripts/depth/workbench_pattern_proof.gd")
const Exchange = preload("res://scripts/depth/workbench_pattern_exchange.gd")
const NONE := Vector2i(-1,-1)
const PLACE := ["stamp","tile","ribbon","protect","sample"]
const HINT := [
	"Click to preview the top left. Arrows nudge. Enter applies.",
	"Drag a fill. Grid keeps adjacent tiles seamless.",
	"Drag along the centre of an edge. Reverse the drag to reverse the trim.",
	"Drag a no-paint rectangle. Stays on this plane for this session.",
	"Drag around a design. Name it and save the exact IDs to your shelf."
]
var wb: Control
var studio: Control
var opened := false
var book := Book.new()
var proof := Proof.new()
var exchange := Exchange.new()
var assets: Array[Dictionary] = []
var selected := "truss"
var style := "stamp"
var turns := 0
var _session := -1
var _masks := {}
var _layer := ""
var _start := NONE
var _hover := NONE
var _placement := {}
var _sample := {}
var _choice := 0
var _book_error := ""
var _caption: Label
var _bar: Label
var _tools := {}
var _note: Label
var _items: ItemList
var _rotate: Button
var _flip: Button
var _local: Button
var _air: Button
var _before: Button
var _apply: Button
var _clear: Button
var _masks_label: Button
var _name: LineEdit
var _keep: Button
var _layers := {}
var _history: HBoxContainer
var _selection: HBoxContainer
var _oprow: HBoxContainer
var _op: Label
var _info: Label
var _ink: OptionButton
var _tint: Button
var _changes := {}
var _working := {}
var _revert: Button
var _ready_ink := false

var _timer := 0.0

func _button(parent: Control, text: String, fn: Callable, tip: String = "", toggle: bool = false) -> Button:
	var button: Button = studio._button(parent,text,fn)
	button.tooltip_text = tip
	button.toggle_mode = toggle
	return button

func _row() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",3)
	add_child(line)
	return line

func _wrap() -> Label:
	var line: Label = studio._label(self)
	line.clip_text = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.y = 58
	line.add_theme_color_override("font_color",Color("b8cddb"))
	return line

func mount(s: Control, bench: Control) -> void:
	studio = s
	wb = bench
	name = "Patterns"
	hide()
	set_process(false)
	add_theme_constant_override("separation",3)
	var row := _row()
	_caption = studio._title(row,"Patterns")
	_caption.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(row,"← Draw",close,"Return to manual tools. Discard any pending preview.")
	_bar = studio._label(self)
	row = _row()
	for id: String in ["scripted","effects","background"]:
		_layers[id] = _button(row,{"scripted":"Front","effects":"FX","background":"Back"}[id],
			select_plane.bind(id),id.capitalize()+" · decorative · never changes Play",true)
	_items = ItemList.new()
	_items.name = "PatternShelf"
	_items.custom_minimum_size.y = 155
	_items.fixed_icon_size = Vector2i(36,24)
	_items.auto_height = false
	_items.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_items.item_selected.connect(_choose)
	add_child(_items)
	_info = studio._label(self)
	row = _row()
	for index: int in 3:
		var key: String = PLACE[index]
		_tools[key] = _button(row,key.capitalize(),mode.bind(key),HINT[index],true)
	row = _row()
	_rotate = _button(row,"0°",rotate_tile,"Turn clockwise by a quarter turn")
	_flip = _button(row,"Mirror",change,"Flip the source before rotating it",true)
	_local = _button(row,"Grid",change,"Grid locks repeats to plane coordinates. Local restarts at the stroke.",true)
	row = _row()
	_air = _button(row,"Infill",change,"Skip occupied cells. Empty in the motif always stays transparent.",true)
	_tools.protect = _button(row,"Protect",mode.bind("protect"),HINT[3],true)
	_masks_label = _button(row,"− 0",unmask,"Remove the last protected area on this layer")
	_oprow = _row()
	_button(_oprow,"‹",step_operation.bind(-1),"Previous operation")
	_op = studio._label(_oprow)
	_op.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(_oprow,"›",step_operation.bind(1),"Next operation")
	_button(_oprow,"View",focus_operation,"Centre the camera on this operation")
	_note = _wrap()
	row = _row()
	_before = _button(row,"Original",toggle_before,"Compare at the same camera without writing",true)
	_apply = _button(row,"Apply",commit,"Commit as a single edit · Enter")
	_apply.modulate = Color("68f5d0")
	_clear = _button(row,"Cancel",cancel,"Discard the preview · Esc")
	_history = _row()
	_button(_history,"Undo",history.bind(false))
	_button(_history,"Redo",history.bind(true))
	_tools.sample = _button(_history,"Sample",mode.bind("sample"),HINT[4],true)
	_selection = _row()
	_name = LineEdit.new()
	_name.max_length = 48
	_name.placeholder_text = "Motif name"
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(_text: String) -> void: keep())
	_selection.add_child(_name)
	_keep = _button(_selection,"Keep",keep,"Add your selection to the personal pattern shelf")
	_tint = _button(self,"Remap materials ▸",_show_ink,"Replace a material ID in your manual stamps using the A/B palette. Never changes the original asset or a batch.",true)
	_ink = OptionButton.new()
	_ink.fit_to_longest_item = false
	_ink.clip_text = true
	add_child(_ink)
	row = _row()
	_button(row,"Use A",recolour.bind(0),"Replace with primary material")
	_button(row,"Use B",recolour.bind(1),"Replace with secondary material")
	_revert = _button(row,"Reset",reset_ink,"Restore the selected motif")
	_show_ink()

	row = _row()
	_button(row,"Exchange…",exchange.open.bind(self,"library"),"Export or import exact material IDs")
	_button(row,"Recipe…",exchange.open.bind(self,"recipe"),"Copy a brief and review a batch at its real coordinates")
	var result := book.load_book()
	reload_assets()
	if not result.ok: _book_error = result.error
	_sync()

func active() -> bool:
	return opened and is_visible_in_tree() and not studio.scene_mode

func open() -> bool:
	if is_instance_valid(wb.worldsmith): wb.worldsmith.close()
	var layers: Node = wb.ensure_strata()
	if not layers.enabled() and not layers.set_enabled(true): return false
	if layers.presenter.play_preview and not layers.set_play_preview(false): return false
	if layers.active_layer()=="play" and not layers.select_layer("scripted"): return false
	layers.cancel_gesture()
	wb.paint_editor.cancel_preview()
	opened = true
	set_process(true)
	for control: Control in studio.paint_controls: control.hide()
	studio.show_palette(false)
	studio.reflow()
	_read_target()
	mode("stamp")
	if not _book_error.is_empty(): say(_book_error)
	return true

func close() -> void:
	opened = false
	set_process(false)
	cancel()
	_sample = {}
	if not studio.is_queued_for_deletion():
		for control: Control in studio.paint_controls: control.visible = not studio.scene_mode
		studio._sync_tabs()
		studio.left.get_parent().scroll_vertical = 0

func _exit_tree() -> void:
	proof.clear()

func select_plane(id: String) -> void:
	cancel()
	if wb.strata.select_layer(id): _read_target()
	else: say(wb.message)
	_sync()

func _read_target() -> void:
	var generation: int = wb.strata.layer_owner.generation()
	if generation != _session:
		_session = generation
		_masks.clear()
	var id: String = wb.strata.active_layer()
	if _layer != id:
		_layer = id
		_sample = {}
		_hover = NONE
		cancel()

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0: return
	_timer = 0.08
	if not is_instance_valid(wb.strata) or not wb.strata.enabled() or wb.strata.active_layer()=="play" \
			or wb.strata.presenter.play_preview or not wb.host.paused or not wb.is_visible_in_tree():
		close()
		return
	_read_target()
	if not proof.plane.is_empty():
		var strata: Node = wb.strata
		if not is_instance_valid(proof.frame) or proof.frame != strata.presenter or not strata.presenter.effective_visible(_layer) \
				or not strata.layer_owner.can_edit(_layer) or proof.expected.generation!=_session \
				or proof.expected.revision!=strata.layer_owner.stats().layers[_layer].revision:
			cancel()
			say("Plane changed. Review again.")
	if not is_visible_in_tree() and not proof.plane.is_empty(): cancel()

func asset() -> Dictionary:
	return _working

func _show_ink() -> void:
	var on := _tint.button_pressed
	_tint.text = ("Remap materials ▾" if on else "Remap materials ▸") + ("  ·  "+str(_changes.size()) if not _changes.is_empty() else "")
	_ink.visible = on
	_revert.get_parent().visible = on
	if on and not _ready_ink: _set_colours()

func _set_colours() -> void:
	var source: Dictionary = assets[_items.get_selected_items()[0]]
	var values := {}
	for id: int in source.ids:
		if id>0: values[id] = int(values.get(id,0))+1
	var ids := values.keys()
	ids.sort_custom(func(a: int,b: int) -> bool: return values[a]>values[b] if values[a]!=values[b] else a<b)
	var previous := _ink.get_selected_id()
	_ink.clear()
	for id: int in ids:
		var out: int = _changes.get(id,id)
		var chip := Image.create(18,13,false,Image.FORMAT_RGBA8)
		chip.fill(Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id]))
		chip.fill_rect(Rect2i(9,0,9,13),Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[out]))
		var title: String = wb.host.material_name(id).capitalize()
		var label: String = title if out==id else "%d → %s" % [id,wb.host.material_name(out).capitalize()]
		_ink.add_icon_item(ImageTexture.create_from_image(chip),label,id)
		_ink.set_item_tooltip(_ink.item_count-1,"%s · #%d · %d cells" % [title,id,values[id]])
		if id==previous: _ink.select(_ink.item_count-1)
	_ready_ink = true

func recolour(slot: int) -> void:
	var id := _ink.get_selected_id()
	if id<=0: return
	var out: int = wb.paint_editor.material_id if slot==0 else wb.paint_editor.procedural_options.secondary
	if out==id: _changes.erase(id)
	else: _changes[id] = out
	_remap()

func reset_ink() -> void:
	_changes.clear()
	_remap()

func _remap() -> void:
	var index: int = _items.get_selected_items()[0]
	_working = assets[index].duplicate(true)
	var ids: PackedInt32Array = _working.ids
	for i: int in ids.size():
		if _changes.has(ids[i]): ids[i] = _changes[ids[i]]
	_working.ids = ids
	_items.set_item_icon(index,_thumbnail(_working))
	_set_colours()
	_show_ink()
	if not proof.spec.has("operations"): change()

func _thumbnail(pattern: Dictionary) -> ImageTexture:
	var dims: Vector2i = pattern.size
	var im := Image.create(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	for y: int in dims.y:
		for x: int in dims.x:
			var id: int = pattern.ids[y*dims.x+x]
			if id>0: im.set_pixel(x,y,Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id]))
	return ImageTexture.create_from_image(im)

func reload_assets(id: String = "") -> void:
	assets = Collection.list_assets()
	assets.append_array(book.list_assets())
	_items.clear()
	var index := 0
	for pattern: Dictionary in assets:
		var i := _items.add_item(pattern.title,_thumbnail(pattern))
		_items.set_item_tooltip(i,"%s · %dx%d · %s" % [pattern.title,pattern.size.x,pattern.size.y,pattern.id])
		if (id if not id.is_empty() else selected)==pattern.id: index = i
	_items.select(index)
	_items.ensure_current_is_visible()
	_choose(index)

func _choose(index: int) -> void:
	if not _changes.is_empty():
		for i: int in assets.size():
			if assets[i].id==selected: _items.set_item_icon(i,_thumbnail(assets[i]))
	_changes.clear()
	selected = assets[index].id
	_working = assets[index]
	_ready_ink = false
	_show_ink()
	var tile := assets[index]
	_info.text = "%d × %d  ·  %s" % [tile.size.x,tile.size.y,"My shelf" if selected.begins_with("user-") else "Copperlight"]
	if style in ["protect","sample"]: mode("stamp")
	else: change()

func mode(key: String) -> void:
	style = key
	_sample = {}
	cancel()
	say(HINT[PLACE.find(key)])
	_sync()

func rotate_tile() -> void:
	turns = (turns+1)%4
	change()

func change() -> void:
	if not _placement.is_empty():
		review(_placement.a,_placement.b)
	else: cancel()
	_sync()

func _sync() -> void:
	if not is_instance_valid(_apply): return
	var pending := not proof.plane.is_empty()
	_bar.text = _layer.capitalize()+"  ·  scenery only"
	_bar.modulate = Color("ffd78b") if pending else Color("8bb8ca")
	for id: String in _layers: _layers[id].set_pressed_no_signal(_layer==id)
	for name_: String in _tools: _tools[name_].set_pressed_no_signal(name_==style and not proof.spec.has("operations"))
	_rotate.text = str(turns*90)+"°"
	_local.text = "Local" if _local.button_pressed else "Grid"
	var count := masks().size()
	_masks_label.disabled = count==0
	_masks_label.text = "− "+str(count)
	_selection.visible = style=="sample"
	_keep.disabled = _sample.is_empty()
	_before.disabled = not pending
	_before.set_pressed_no_signal(pending and not proof.shown)
	_before.text = "Original" if not pending or proof.shown else "Preview"
	_apply.disabled = not pending or not proof.shown
	_clear.disabled = not pending and _start==NONE and _sample.is_empty()
	_oprow.visible = pending and proof.spec.has("operations")
	if _oprow.visible:
		_bar.text = _layer.capitalize()+"  ·  batch preview"
		var ops: Array = proof.spec.operations
		_op.text = "%d / %d" % [_choice+1,ops.size()]
		_op.tooltip_text = str(ops[_choice])

func say(text: String) -> void:
	_note.text = text
	_note.tooltip_text = text
	wb.message = text

func masks() -> Array:
	return _masks.get(_layer,[])

func unmask() -> void:
	cancel()
	var zones := masks()
	if not zones.is_empty(): zones.pop_back()
	say("Protected areas · "+str(zones.size()))
	_sync()

func cancel() -> void:
	proof.clear()
	_start = NONE
	_placement = {}
	_sample = {}
	if opened: say(HINT[PLACE.find(style)])
	_sync()

func toggle_before() -> void:
	if not proof.display(not proof.shown): say(proof.error)
	_sync()

func step_operation(direction: int) -> void:
	_choice = posmod(_choice+direction,proof.spec.operations.size())
	_sync()

func focus_operation() -> void:
	if not proof.spec.has("operations"): return
	var region: Rect2i = proof.spec.operations[_choice].bounds
	var center: Vector2 = wb.strata.presenter.layer_to_screen(Vector2(region.get_center()),_layer)
	var viewport: Rect2 = wb.host.view_content_rect()
	var origin: Vector2 = wb.host.camera_origin
	var size_px := Vector2(wb.host.current_view_size)
	wb.set_camera(0)
	wb._set_view(origin+(center-viewport.get_center())/viewport.size*size_px,Vector2i(size_px))

func history(redo: bool) -> void:
	cancel()
	if redo: wb.strata.redo_layer()
	else: wb.strata.undo_layer()
	say(wb.message)

func recipe_guide() -> String:
	return Batch.instructions(assets,_layer,wb.strata.presenter.extent,masks())

func review_text(text: String) -> bool:
	if not active(): return false
	_read_target()
	cancel()
	return _inspect(Batch.parse(text,assets,_layer,wb.strata.presenter.extent,masks()))

func review(a: Vector2i,b: Vector2i) -> bool:
	if not active(): return false
	_read_target()
	var extent: Vector2i = wb.strata.presenter.extent
	var box := Rect2i(a.min(b),a.max(b)-a.min(b)+Vector2i.ONE)
	cancel()
	if not Rect2i(Vector2i.ZERO,extent).encloses(box):
		say("Stay inside the layer. Nothing applied.")
		return false
	if style=="protect":
		var zones := masks()
		if zones.size()>=Plan.MAX_MASKS:
			say("32 protected areas. Remove one to add another.")
			return false
		zones.append(box)
		_masks[_layer] = zones
		say("Protected · %d × %d on %s" % [box.size.x,box.size.y,_layer])
		_sync()
		return true
	if style=="sample":
		if box.size.x>128 or box.size.y>128:
			say("Sample up to 128 × 128 cells.")
			return false
		var capture: Dictionary = wb.strata.layer_owner.capture_region(_layer,box)
		if not capture.ok:
			say(capture.error)
			return false
		_sample = {"size":box.size,"ids":capture.materials,"area":box}
		say("Sampled %d × %d · name and keep." % [box.size.x,box.size.y])
		_sync()
		return true
	var result := Plan.plan(asset(),style,a,b,extent,{"quarter":turns,"flip":_flip.button_pressed,"local":_local.button_pressed,"protect":masks()})
	_placement = {"a":a,"b":b}
	return _inspect(result)

func _inspect(plan: Dictionary) -> bool:
	_choice = 0
	var ok := proof.inspect(wb.strata,plan,_air.button_pressed)
	if ok:
		var counts := "%d changed · %d replaced · %d protected" % [proof.expected.before.size(),proof.occupied,plan.masked]
		if proof.skipped: counts += " · %d kept" % proof.skipped
		if plan.get("overwritten",0): counts += " · %d overlaid" % plan.overwritten
		say(counts)
		_note.tooltip_text = counts + "\n%d same · %d transparent" % [proof.identical,plan.transparent]
	else:
		say(proof.error)
	_sync()
	return ok

func commit() -> bool:
	if proof.plane.is_empty() or not proof.shown or not active(): return false
	var count: int = proof.expected.before.size()
	var ok := proof.apply(wb.strata)
	_placement = {}
	if ok:
		if wb.strata.last_edit_receipt.get("published",false): say("Applied %d cells to %s. Undo available." % [count,_layer])
		else: say(wb.message)
	else:
		say(proof.error)
	_sync()
	return ok

func keep() -> void:
	if _sample.is_empty(): return
	var result := book.add(_name.text.strip_edges(),_sample.size,_sample.ids)
	if result.ok:
		_name.clear()
		_name.release_focus()
		reload_assets(result.id)
		say("Saved to My shelf.")
	else: say(result.error)

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed: return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	if event.ctrl_pressed or event.meta_pressed:
		if event.keycode in [KEY_Z,KEY_Y]:
			if not event.echo: history(event.keycode==KEY_Y or event.shift_pressed)
			return true
		return false
	if event.alt_pressed: return false
	if event.keycode==KEY_ESCAPE:
		if _start!=NONE or not proof.plane.is_empty() or not _placement.is_empty() or not _sample.is_empty(): cancel()
		else: close()
		return true
	if event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not proof.plane.is_empty():
		if not event.echo: commit()
		return true
	var move := {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
	if event.keycode in move and not _placement.is_empty():
		var delta: Vector2i = move[event.keycode]*(8 if event.shift_pressed else 1)
		review(_placement.a+delta,_placement.b+delta)
		return true
	if event.keycode in [KEY_B,KEY_E,KEY_L,KEY_R,KEY_O,KEY_S,KEY_V,KEY_P]: close()
	return false

func world_input(event: InputEvent) -> bool:
	if not event is InputEventMouse or wb._pan: return false
	if not wb.host.paused or not wb.strata.enabled() or wb.strata.active_layer()!=_layer:
		close()
		return true
	_hover = wb.strata._point(event.position)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			return true
		if event.button_index != MOUSE_BUTTON_LEFT: return false
		if event.pressed:
			cancel()
			_start = _hover
		elif _start!=NONE:
			var a := _start
			_start = NONE
			review(a,_hover)
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)==0: _start = NONE
	return true

func draw_marks(overlay: Control,controller: Node) -> void:
	if _layer!=controller.active_layer(): return
	for rect: Rect2i in masks():
		overlay._region(rect,Color("ed907325"),true)
		overlay._region(rect,Color("ff9c72"))
	if not _sample.is_empty(): overlay._region(_sample.area,Color("e1bb78"))
	if not proof.plane.is_empty():
		var box: Rect2i = proof.spec.bounds
		if proof.spec.has("operations"): box = proof.spec.operations[_choice].bounds
		overlay._region(box,Color("61edcc") if proof.shown else Color("ffcd86"))
		return
	if _hover == NONE: return
	var a := _hover if _start==NONE else _start
	var shape := Rect2i(a.min(_hover),a.max(_hover)-a.min(_hover)+Vector2i.ONE)
	var dims: Vector2i = asset().size
	if turns%2: dims = Vector2i(dims.y,dims.x)
	match style:
		"stamp": shape = Rect2i(a,dims)
		"ribbon":
			var head: Vector2 = controller.presenter.layer_to_screen(Vector2(a),_layer)
			var tail: Vector2 = controller.presenter.layer_to_screen(Vector2(_hover),_layer)
			overlay.draw_line(head,tail,Color("61edcc"),2.0)
			var run := _hover-a
			if absi(run.x)>=absi(run.y):
				shape.position.y -= dims.y>>1
				shape.size.y += dims.y-1
			else:
				shape.position.x -= dims.y>>1
				shape.size.x += dims.y-1
	var fits := Rect2i(Vector2i.ZERO,controller.presenter.extent).encloses(shape)
	overlay._region(shape,Color("61edcc") if fits else Color("ff7058"))
