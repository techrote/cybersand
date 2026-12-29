extends Window
## Non-authoritative contact sheet. It cannot write to Play. Only the selected
## mix leaves this window, via the ordinary guarded review and native receipt.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const PartRequest = preload("res://scripts/workbench_art_parts_request.gd")
const Fit = preload("res://scripts/workbench_art_fit.gd")
const SLOT := ["A","B","C"]
var donor := preload("res://scripts/workbench_art_donor.gd").new()
var source_masks := {}
var panel: Control
var engine_choice := OptionButton.new()
var inbox := preload("res://scripts/workbench_art_queue_strip.gd").new()
var settings_button: Button
var model_row: HBoxContainer
var direction := LineEdit.new()
var service: Label
var tools: Window
var call_button: Button
var fix_button: Button
var stop_button: Button
var pin: Button
var pending: RefCounted
var pending_id := -1
var _source_revision := 0
var role := OptionButton.new()
var palette := OptionButton.new()
var reverse := CheckButton.new()
var seed_picker := SpinBox.new()
var clear_rows := SpinBox.new()
var scope: Label
var info := Label.new()
var switcher := OptionButton.new()
var tray := GridContainer.new()
var parts := VBoxContainer.new()
var result: TextureRect
var edges := preload("res://scripts/workbench_art_edges.gd").new()
var join_note: Label
var fit_note: Label
var flip_mix: Button
var mark_mix: Button
var unflipped := {}
var send: Button
var source := {}
var source_key := {}
var variants := []
var _takes := []
var mix := {}
var picks := {}
var allowed := {}
var cut := Rect2i()
var area := Rect2i()
var current := PackedInt32Array()
var frozen := []
var cards := []
var last_mode := ""
var source_size := Vector2i()
var prior_placement := {}
var _fresh := false
var _refreshing := false
var _repair_keys := []
var _stamp := 0


func _label(row: Control, caption: String, color := "a7bbcb") -> Label:
	var item := Label.new()
	item.text = caption
	item.modulate = Color(color)
	row.add_child(item)
	return item


func _button(row: Control, caption: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	if action.is_valid(): button.pressed.connect(action)
	row.add_child(button)
	return button


func _line(row: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",5)
	row.add_child(line)
	return line


func _sample(row: Control) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(144,76)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(picture)
	return picture


func mount(review: Control) -> void:
	panel = review
	title = "Art batches   /   Editable proposals"
	transient = true
	exclusive = true
	size = Vector2i(842,505)
	min_size = Vector2i(765,465)
	close_requested.connect(hide)
	visibility_changed.connect(func() -> void:
		if not visible:
			_stop()
			inbox.detach())
	var dense := Theme.new()
	dense.default_font_size = 14
	theme = dense
	var backdrop := ColorRect.new()
	backdrop.color = Color("0a131d")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,10)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var line := _line(column)
	var heading := _label(line,"PARTS","63e0ce")
	engine_choice.add_item("Local rules")
	engine_choice.add_item("Art provider")
	engine_choice.add_item("Queue · Terra")
	engine_choice.add_item("Queue · Astra")
	engine_choice.tooltip_text = "Local rules are offline. Queue uses ArtGenQueue on Windows after brief review. Art provider uses Direct settings."
	line.add_child(engine_choice)
	engine_choice.item_selected.connect(_engine)
	heading.add_theme_font_size_override("font_size",16)
	scope = _label(line,"")
	scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scope.clip_text = true
	donor.mount(self,line)
	_button(line,"Cancel","Close without changing the canvas",hide)
	line = _line(column)
	for caption: String in Foundry.ROLES: role.add_item(caption)
	line.add_child(role)
	for style: String in Foundry.STYLES: palette.add_item(style)
	line.add_child(palette)
	reverse.text = "Mirror"
	line.add_child(reverse)
	_label(line,"Seed")
	seed_picker.min_value = 0
	seed_picker.max_value = 1000000
	seed_picker.value = 21
	line.add_child(seed_picker)
	_label(line,"Clear")
	clear_rows.tooltip_text = "Bottom rows to reserve as a route. Keep at least 28 rows for the machine."
	clear_rows.max_value = 100
	line.add_child(clear_rows)
	call_button = _button(line,"Generate 3","Use local rules on this selection. No network or provider calls.",generate)
	model_row = _line(column)
	model_row.hide()
	service = _label(model_row,"","83e1dd")
	service.clip_text = true
	service.custom_minimum_size.x = 185
	service.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	settings_button = _button(model_row,"Settings…","Open the Art provider profile. Keep a mix as a source before leaving.",_settings)
	direction.placeholder_text = "Brief · shape, scale, detail or repair intent"
	direction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direction.text_changed.connect(func(_s: String) -> void: _edited())
	model_row.add_child(direction)
	stop_button = _button(model_row,"Stop","Retire this model request without touching the canvas.",_stop)
	stop_button.disabled = true
	inbox.mount(self,column)
	line = _line(column)
	switcher.fit_to_longest_item = false
	switcher.clip_text = true
	_label(line,"Source")
	switcher.custom_minimum_size.x = 152
	switcher.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switcher.tooltip_text = "Source parts from this session and the current map"
	switcher.item_selected.connect(_choose_source)
	line.add_child(switcher)
	_button(line,"Compare","Compare the original and compatible proposals side by side.",compare_sources)
	fix_button = _button(line,"Repair checked","Replate, relight or trim checked source parts. Leave other materials intact.",repair)
	_button(line,"Copy source","Copy the original ordered material planes and identity as JSON.",copy_source)
	pin = _button(line,"Mix → source","Keep the mix in this session for a repair before placing. Reopen after adoption to recover it from a saved start.",use_mix)
	edges.mount(self,line)
	tray.columns = 4
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_theme_constant_override("h_separation",8)
	column.add_child(tray)
	for i: int in 4:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tray.add_child(cell)
		var caption := _label(cell,"","83e1dd" if i==3 else "d8e6f5")
		caption.clip_text = true
		var image := _sample(cell)
		if i == 3:
			caption.text = "Your mix"
			result = image
			join_note = _label(cell,"Source colours · Play to relight")
			join_note.clip_text = true
			break
		var actions := _line(cell)
		var use := _button(actions,"Use "+SLOT[i],"Choose this source for every part.",use_variant.bind(i))
		var reject := _button(actions,"Reject","Record a human rejection of this source in this profile.",reject_variant.bind(i))
		cards.append({"caption":caption,"image":image,"use":use,"reject":reject})
		inbox.shelf.mount(self,cards.back(),i)
	var split := HSeparator.new()
	column.add_child(split)
	line = _line(column)
	_label(line,"COMPOSE","63e0ce")
	flip_mix = _button(line,"Flip mix","Mirror just the mix left to right. Keep host pins, protections and A/B/C fixed. Turn off to restore.",Callable())
	flip_mix.toggle_mode = true
	flip_mix.toggled.connect(func(_on: bool) -> void: _update())
	mark_mix = _button(line,"Marks",Fit.LEGEND+"\n"+Fit.LIMIT,Callable())
	mark_mix.toggle_mode = true
	mark_mix.button_pressed = true
	mark_mix.toggled.connect(func(_on: bool) -> void: _update())
	fit_note = _label(line,"Choose A, B or C by part. Off skips it. Orange stripes mark retained cells.")
	fit_note.clip_text = true
	fit_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 66
	column.add_child(scroll)
	parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(parts)
	line = _line(column)
	line.add_child(info)
	info.add_theme_font_size_override("font_size",13)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.max_lines_visible = 3
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send = _button(line,"Try in Play","Preview against the selected cells. Adopt is a separate action.",stage)
	# The custom job has an extra row. Compact the gaps before reducing
	# the preview so the bottom action stays reachable at minimum height.
	var density := func() -> void:
		var compact := size.y<510
		for side: String in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,6 if compact else 10)
		column.add_theme_constant_override("separation",2 if compact else 4)
		scroll.custom_minimum_size.y = 56 if compact else 66
		info.max_lines_visible = 2 if compact else 3
		for cell: Control in tray.get_children(): cell.add_theme_constant_override("separation",2 if compact else 4)
	size_changed.connect(density)
	density.call()
	for option: OptionButton in [role,palette]:
		option.item_selected.connect(func(_i: int) -> void: _edited())
	for field: SpinBox in [seed_picker,clear_rows]:
		field.value_changed.connect(func(_v: float) -> void: _edited())
	reverse.toggled.connect(func(_v: bool) -> void: _edited())


func _edited() -> void:
	if visible and not _refreshing:
		inbox.detach()
		_source_revision += 1
		_stop()
		_fresh = false
		send.disabled = true
		info.text = "Send shares selection, 1-cell border, locks and repair source. Provider charges may apply." if engine_choice.selected==1 else "Brief changed. Generate or repair again to compare."


func _check() -> bool:
	var paint: Control = panel.editor
	return panel.is_visible_in_tree() and paint.host.paused and paint.paint_mode_active() \
		and (panel.target_plane()!="play" or paint.tool_name()=="Select") and not paint.dragging and panel.area() == area \
		and not source_key.is_empty() and panel.capture_key()==source_key \
		and frozen == panel._all_locks()


func _process(_delta: float) -> void:
	if visible: pin.disabled = send.disabled
	if visible or inbox.queue.busy() or inbox.watching: inbox.tick()
	if visible and not _check():
		_stop()
		send.disabled = true
		info.text = "The selection, locks or canvas changed. Close and open a fresh batch."


func open() -> bool:
	var paint: Control = panel.editor
	if paint.busy() or not paint.host.paused: return panel._say("Pause and wait for PAINT.")
	area = panel.area()
	if not area.has_area() or area.size.x>128 or area.size.y>128:
		return panel._say("Select a footprint up to 128 × 128. Local designs need 40 × 28.")
	if not Rect2i(Vector2i.ZERO,paint.extent()).encloses(area): return panel._say("Select inside the map.")
	cut = area.grow(1).intersection(Rect2i(Vector2i.ZERO,paint.extent()))
	source_key = panel.capture_key()
	frozen = panel._all_locks()
	_stamp += 1
	panel._say("Reading selection and neighbouring sockets…")
	return panel.read_area(cut,source_key,_captured.bind(_stamp,panel._ticket))


func _captured(receipt: Dictionary, ticket: int, selection_ticket: int) -> void:
	if ticket != _stamp or panel._ticket != selection_ticket: return
	if receipt.status != "completed" or receipt.source != source_key or not _check():
		panel._say("Selection expired. Open a fresh batch.")
		return
	current = receipt.materials
	_refreshing = true
	clear_rows.max_value = maxi(0,area.size.y-28)
	switcher.clear()
	for asset: Dictionary in panel.assets: switcher.add_item(asset.id)
	_choose_source(panel.choices.selected)
	_refreshing = false
	var locks := []
	for rect: Array in frozen:
		if rect not in locks and area.intersects(Rect2i(rect[0],rect[1],rect[2],rect[3])): locks.append(rect)
	scope.text = "%s · %d × %d at %d, %d · %d locks" % [panel.target_plane().capitalize(),area.size.x,area.size.y,area.position.x,area.position.y,locks.size()]
	scope.tooltip_text = scope.text
	send.text = "Try in Play" if panel.target_plane()=="play" else "Try on "+panel.target_plane().capitalize()
	# Opening the window cannot send to any provider.
	if engine_choice.selected>=2:
		_engine(engine_choice.selected)
		_clear()
		if _fits(source): compare_sources()
	elif engine_choice.selected == 1:
		_engine(1)
		_clear()
		if _fits(source): compare_sources()
		else: info.text = "Write a brief. Send requests three editable variants from the configured Art provider."
	elif area.size.x >= 40 and area.size.y >= 28: generate()
	elif _fits(source): compare_sources()
	else:
		_clear()
		info.text = "Select at least 40 × 28, or choose a source that fits this area."
	popup_centered_clamped(Vector2i(870,548),0.96)
	inbox.captured()


func _choose_source(index: int) -> void:
	if not _refreshing and _fresh and not _fits(panel.assets[index]):
		switcher.select(panel.assets.find(source))
		info.text = _size_hint(panel.assets[index])
		return
	switcher.select(index)
	source = panel.assets[index]
	switcher.tooltip_text = "%s\n%s\n%s" % [source.id,source.model,source.run]
	_repair_keys = panel._parts() if index == panel.choices.selected else source.order.duplicate()
	_edited()


func _fits(asset: Dictionary) -> bool:
	return asset.brief.size[0] <= area.size.x and asset.brief.size[1] <= area.size.y


func _size_hint(asset: Dictionary) -> String:
	var dims: Array = asset.brief.size
	return "%s needs %d × %d. Here %d × %d. Choose another source or keep these takes." % [
		String(asset.id).left(40),dims[0],dims[1],area.size.x,area.size.y]


func _source_ready() -> bool:
	if not _fits(source):
		info.text = _size_hint(source)
		return false
	if _fresh and last_mode=="design" and inbox.proposal!=null and not variants.is_empty() \
			and (source.order!=variants[0].order or source.brief!=variants[0].brief):
		info.text = "Source belongs to another brief. Use Mix → source to keep these takes for comparison or repair."
		return false
	return true


# Recalling a design changes the selection independently of the drawer. Prefer
# its actual placement, then a matching source. Never infer a repair parent.
func recall_source(brief: Dictionary, order: Array, parent: Dictionary) -> void:
	var index := -1
	if not parent.is_empty():
		index = panel.assets.find(parent)
	else:
		var history: Array = panel.receipts()
		for i: int in range(history.size()-1,-1,-1):
			var row: Dictionary = history[i]
			if row.plane!=panel.target_plane() or row.target!=[area.position.x,area.position.y]: continue
			if row.has("placed") and row.asset.order==order and row.asset.brief==brief:
				index = panel.assets.find(row.asset)
			break
		if index<0:
			for i: int in panel.assets.size():
				var asset: Dictionary = panel.assets[i]
				if asset.order==order and asset.brief==brief:
					index = i
					break
	if index<0: return
	_refreshing = true
	_choose_source(index)
	_refreshing = false


func _clear() -> void:
	edges.button.disabled = true
	edges.reset()
	flip_mix.disabled = true
	mark_mix.disabled = true
	flip_mix.set_pressed_no_signal(false)
	unflipped = {}
	fit_note.text = "Choose A, B or C by part. Off skips it. Orange stripes mark retained cells."
	fit_note.tooltip_text = ""
	inbox.shelf.clear_view()
	for child: Node in parts.get_children():
		parts.remove_child(child)
		child.queue_free()
	variants.clear()
	_takes.clear()
	source_masks.clear()
	mix.clear()
	picks.clear()
	allowed.clear()
	for card: Dictionary in cards:
		card.caption.text = "—"
		card.image.texture = null
		card.use.disabled = true
		card.reject.disabled = true
	result.texture = null
	join_note.text = "Source colours · Play to relight"
	send.disabled = true

func brief_options() -> Dictionary:
	var options := {"role":role.selected,"reverse":reverse.button_pressed,"palette":palette.selected,
		"clearance":int(clear_rows.value),"seed":int(seed_picker.value),
		"context_sha256":var_to_bytes(current).hex_encode().sha256_text(),"locked":frozen}
	if panel.target_plane()!="play": options.plane = panel.target_plane()
	return options


func generate() -> void:
	if engine_choice.selected>=2:
		inbox.prepare([])
		return
	if area.size.x < 40 or area.size.y-int(clear_rows.value)<28:
		info.text = "A design needs 40 × 28 after clearance. Try Compare sources on a smaller part."
		return
	if engine_choice.selected==1:
		_request([])
		return
	_clear()
	var request := brief_options()
	var engine := Foundry.new()
	for i: int in 3:
		var variant := engine.design(request,i,current,cut,area)
		if not Record.asset_ok(variant):
			_clear()
			info.text = "Invalid local geometry. Select another size."
			return
		variants.append(variant)
	_show("design")


func _placed_source() -> Dictionary:
	var history: Array = panel.receipts()
	for i: int in range(history.size()-1,-1,-1):
		var row: Dictionary = history[i]
		if row.plane!=panel.target_plane() or row.target != [area.position.x,area.position.y]: continue
		if row.has("placed") and row.asset==source: return row
		break
	return {}


func compare_sources() -> void:
	if not _source_ready(): return
	inbox.detach()
	_stop()
	_clear()
	var prior := _placed_source()
	var pool: Array = prior.get("sources",[])+panel.assets
	var originals := [source]
	for other: Dictionary in pool:
		if other in originals or other.order != source.order or other.brief != source.brief: continue
		if not prior.is_empty() and panel._decisions.get_value("review",Foundry.key(other),"unreviewed")=="rejected": continue
		originals.append(other)
		if originals.size()==3: break
	if prior.is_empty():
		variants = originals
		_show("source")
	else:
		# These are projections, never replay the earlier repair ticket.
		_takes = originals
		for take: Dictionary in originals: variants.append(Foundry.refit(source,take,prior.parts))
		_show("refit")
	# Honour the checks carried over from the PAINT drawer. The author can
	# still change the scope here before sending a repair.
	for key: String in picks:
		if key not in _repair_keys: picks[key].select(0)
	_update()


func repair(direct := false) -> void:
	if not _source_ready(): return
	var active_ids: PackedInt32Array = panel.editor.host.simulation_worker.paint_materials()
	for boxes: Array in source.parts.values():
		for box: Array in boxes:
			if CyberMaterialFinish.material_of(box[4]) not in active_ids or CyberMaterialFinish.material_of(box[4]) >= CyberMaterialAppearanceLut.BASE_RGBA8.size():
				info.text = "A source material is unavailable in this runtime. Choose another source."
				return
	var repair_scope := _repair_keys.duplicate()
	if last_mode=="refit" or (last_mode=="source" and not variants.is_empty() and variants[0]==source): repair_scope = _enabled()
	if repair_scope.is_empty():
		info.text = "Check the parts to repair in Parts + art or Compare sources."
		return
	if engine_choice.selected>=2:
		inbox.prepare(repair_scope,direct)
		return
	if engine_choice.selected==1:
		_request(repair_scope)
		return
	_clear()
	_repair_keys = repair_scope
	for i: int in 3:
		var repaired := Foundry.repair(source,_repair_keys,palette.selected,i,int(seed_picker.value))
		if not Record.asset_ok(repaired):
			_clear()
			info.text = "The source exceeds the editable part limits."
			return
		variants.append(repaired)
	_show("repair")


func copy_source() -> void:
	DisplayServer.clipboard_set(JSON.stringify(source))
	info.text = "Copied source · "+source.id


func _enabled() -> Array:
	return picks.keys().filter(func(key: String) -> bool: return picks[key].selected>0)


func _show(mode: String) -> void:
	last_mode = mode
	mark_mix.disabled = false
	flip_mix.disabled = mode not in ["source","design"] or variants.any(func(a: Dictionary) -> bool: return not a.parent.is_empty())
	_fresh = true
	var first: Dictionary = variants[0]
	source_size = Vector2i(first.brief.size[0],first.brief.size[1])
	prior_placement = _placed_source() if mode in ["repair","refit"] else {}
	for i: int in variants.size():
		var asset: Dictionary = variants[i]
		var decision: String = panel._decisions.get_value("review",Foundry.key(asset),"unreviewed")
		var card: Dictionary = cards[i]
		var title_id: String = _takes[i].id if mode=="refit" else asset.id
		if mode=="refit" and panel._decisions.get_value("review",Foundry.key(_takes[i]),"unreviewed")=="rejected":
			decision = "rejected"
		if title_id.length()>18: title_id = title_id.left(7)+"…"+title_id.right(10)
		card.caption.text = "%s   %s" % [SLOT[i],title_id]
		var shown: Dictionary = _takes[i] if mode=="refit" else asset
		card.caption.tooltip_text = "%s\n%s\n%s" % [shown.id,shown.model,shown.run]
		card.image.tooltip_text = card.caption.tooltip_text
		card.image.texture = _texture(asset,asset.order,_source_mask([i]))
		card.use.disabled = decision == "rejected"
		card.reject.disabled = decision == "rejected"
		card.reject.text = "Rejected" if decision == "rejected" else "Reject"
		allowed[i] = decision != "rejected"
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.add_child(grid)
	for key: String in first.order:
		var pair := _line(grid)
		pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var label := _label(pair,key.capitalize())
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.tooltip_text = key
		var picker := OptionButton.new()
		picker.add_item("Off")
		for i: int in variants.size():
			picker.add_item(SLOT[i])
			picker.set_item_disabled(i+1,not allowed[i])
			picker.set_item_tooltip(i+1,variants[i].id)
		picker.custom_minimum_size.x = 73
		picker.item_selected.connect(func(_i: int) -> void: _update())
		pair.add_child(picker)
		picks[key] = picker
	for i: int in variants.size():
		if allowed[i]:
			use_variant(i)
			return
	info.text = "All sources were rejected. Change the seed, palette or parent."


func fit_for(asset: Dictionary, guards: Array, locks: Array = []) -> Dictionary:
	if source_size!=Vector2i(asset.brief.size[0],asset.brief.size[1]) or not _fits(asset) or current.size()!=cut.get_area():
		return {}
	var mask: PackedByteArray = panel.protection_mask(asset,area.position,guards,locks)
	var data := _layers(asset,asset.order,mask)
	return Fit.inspect(source_size,area.position,cut,current,data.picture,data.body,data.held,asset.brief.sockets)


func _layers(asset: Dictionary, selected: Array, mask: PackedByteArray) -> Dictionary:
	var plane := PackedInt32Array()
	plane.resize(source_size.x*source_size.y)
	for key: String in selected:
		for box: Array in asset.parts[key]:
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					plane[y*source_size.x+x] = box[4]
	var offset := area.position-cut.position
	var visible_plane := PackedInt32Array()
	var body := PackedInt32Array()
	var held := PackedByteArray()
	var stripes := PackedByteArray()
	visible_plane.resize(plane.size())
	body.resize(plane.size())
	held.resize(plane.size())
	stripes.resize(plane.size())
	var source_plane := plane
	var owned := PackedInt32Array()
	if not prior_placement.is_empty():
		owned = Foundry.raster(prior_placement.placed,source_size)
		plane = panel.repair_plane(prior_placement,selected,asset)
	for i: int in plane.size():
		var x := i%source_size.x
		var y := i/source_size.x
		var prior := current[(y+offset.y)*cut.size.x+x+offset.x]
		var reason := mask[i]
		if not owned.is_empty():
			if owned[i] and prior!=owned[i]: reason = 2
			elif not owned[i] and not reason: reason = 3
		elif prior and not reason: reason = 3
		# Sparse repairs leave every unrequested sibling in the picture.
		var paint := prior if reason or not plane[i] else plane[i]
		visible_plane[i] = paint
		# A placed socket is locked for writing. Its unchanged original
		# material still connects the assembly during a repair.
		if not reason or (reason==1 and not owned.is_empty() and owned[i]==prior):
			body[i] = paint
		if reason and plane[i]: held[i] = reason
		if mask[i] or (reason and (prior or plane[i])): stripes[i] = 1
	return {"picture":visible_plane,"source":source_plane,"body":body,"held":held,"stripes":stripes}


func _source_mask(used: Array) -> Dictionary:
	var late := []
	var locks := []
	for slot: int in used:
		var mask: Dictionary = source_masks.get(Foundry.key(variants[slot]),{})
		for box: Array in mask.get("changed",[]):
			if box not in late: late.append(box)
		for box: Array in mask.get("locks",[]):
			if box not in locks: locks.append(box)
	return {"changed":late,"locks":locks}


func _texture(asset: Dictionary, selected: Array, guard: Dictionary, composed := false) -> ImageTexture:
	var image := Image.create(source_size.x,source_size.y,false,Image.FORMAT_RGBA8)
	var mask: PackedByteArray = panel.protection_mask(asset,area.position,guard.changed,guard.locks)
	var data := _layers(asset,selected,mask)
	var plane: PackedInt32Array = data.picture
	for i: int in plane.size():
		var x := i%source_size.x
		var y := i/source_size.x
		var id := CyberMaterialFinish.material_of(plane[i])
		var color := Color("14202e") if ((x/6+y/6)%2) else Color("101a25")
		if id>0 and id<CyberMaterialAppearanceLut.BASE_RGBA8.size():
			color = Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id])
			color.a = 1.0
			if y==0 or CyberMaterialFinish.material_of(plane[i-source_size.x])!=id: color = color.lightened(.17)
			elif x==0 or CyberMaterialFinish.material_of(plane[i-1])!=id: color = color.darkened(.16)
		if data.stripes[i]:
			color = color.lerp(Color("f49a4d"),.54 if (x+y)%4<2 else .26)
		image.set_pixel(x,y,color)
	if composed:
		var fit := Fit.inspect(source_size,area.position,cut,current,plane,data.body,data.held,asset.brief.sockets)
		Fit.probe(fit,source_size,plane,edges.band)
		edges.bind(source_size,area.position,cut,current,data.source,plane,fit,asset.id+" · "+asset.run)
		join_note.text = fit.title.get_slice(" · ",0)
		join_note.tooltip_text = fit.note+"\n"+Fit.LIMIT
		if fit.loose: join_note.text += " · split"
		if not fit.contacts and not asset.brief.sockets.is_empty(): join_note.text += " · no rim"
		var tone := Color("ffbf75") if fit.warning else Color("83e1dd")
		join_note.modulate = tone
		fit_note.modulate = tone
		fit_note.text = fit.label+" · "+fit.hint
		fit_note.tooltip_text = join_note.tooltip_text
		if mark_mix.button_pressed: Fit.tint(image,fit.marks,source_size)
	return ImageTexture.create_from_image(image)


func use_variant(i: int) -> void:
	if not allowed.get(i,false): return
	for key_name: String in picks:
		var absent: bool = not prior_placement.is_empty() and (key_name not in prior_placement.parts or (last_mode=="repair" and key_name not in _repair_keys))
		picks[key_name].select(0 if absent else i+1)
		picks[key_name].disabled = absent
	_update()


func reject_variant(i: int) -> void:
	var rejected: Dictionary = variants[i]
	panel._mark(Foundry.key(rejected),"rejected")
	allowed[i] = false
	cards[i].use.disabled = true
	cards[i].reject.disabled = true
	cards[i].reject.text = "Rejected"
	for picker: OptionButton in picks.values():
		if picker.selected==i+1: picker.select(0)
		picker.set_item_disabled(i+1,true)
	_update()


func _update() -> void:
	var selected := _enabled()
	send.disabled = true
	if selected.is_empty():
		edges.button.disabled = true
		result.texture = null
		join_note.text = ""
		fit_note.text = "All parts off"
		info.text = "Choose one or more parts."
		return
	var origins := {}
	var first: Dictionary = variants[picks[selected[0]].selected-1]
	mix = first.duplicate(true)
	var used := []
	for key: String in selected:
		var idx: int = picks[key].selected-1
		if not allowed.get(idx,false): return
		var original: Dictionary = variants[idx]
		mix.parts[key] = original.parts[key].duplicate(true)
		origins[key] = {"id":original.id,"run":original.run,"digest":Foundry.identifier(original)}
		if idx not in used: used.append(idx)
	if used.size()==1: mix = variants[used[0]].duplicate(true)
	else:
		var settings := {"origins":origins,"operation":"mix","underlay":Foundry.identifier(first)}
		if last_mode in ["repair","refit"]:
			settings.source_sha256 = Foundry.identifier(source)
			settings.parent = Foundry.key(source)
			settings.scope = prior_placement.parts if last_mode=="refit" else _repair_keys
		var digest := Foundry.identifier(settings)
		mix.run = Foundry.PREFIX+digest
		mix.id = "Mix · "+digest.left(9)
		mix.model = "Interactive mix · material planes"
		mix.parent = source.id if last_mode in ["repair","refit"] else ""
		mix.settings = JSON.stringify(settings)
	unflipped = {}
	if flip_mix.button_pressed and not flip_mix.disabled:
		unflipped = mix
		mix = _mirror_mix(unflipped)
	var guard := _source_mask(used)
	result.texture = _texture(mix,selected,guard,true)
	info.text = "%s · %s" % [mix.id,("repair "+", ".join(_repair_keys)) if last_mode=="repair" else ", ".join(selected)]
	if last_mode=="refit": info.text = "Fitting saved takes to placed parts · only overlapping material can change"
	if not guard.changed.is_empty(): info.text += " · late edits held out"
	if not guard.locks.is_empty(): info.text += " · original locks active"
	info.tooltip_text = "%s\n%s" % [mix.model,mix.settings]
	send.disabled = pending != null or not _fresh or panel._decisions.get_value("review",Foundry.key(mix),"unreviewed")=="rejected"


func _mirror_mix(original: Dictionary) -> Dictionary:
	var asset := original.duplicate(true)
	for key: String in asset.order:
		for box: Array in asset.parts[key]: box[0] = source_size.x-box[0]-box[2]
	var transform := {"operation":"mirror-x","source":Foundry.key(original),
		"source_sha256":Foundry.identifier(original),"host_pins_fixed":true}
	var digest := Foundry.identifier(transform)
	asset.id = "Flip X · "+digest.left(9)
	asset.run = Foundry.PREFIX+digest
	asset.settings = JSON.stringify(transform)
	return asset


func use_mix() -> void:
	if pending != null or send.disabled or not _fresh or not _check() or panel.editor.busy(): return
	var rows := variants.duplicate()
	if not unflipped.is_empty(): rows.append(unflipped)
	if last_mode=="repair": rows.append(source)
	rows.append_array(_takes)
	if not panel.keep_mix(mix,rows,_enabled()):
		info.text = panel.status.text
		return
	switcher.clear()
	for asset: Dictionary in panel.assets: switcher.add_item(asset.id)
	_choose_source(panel.choices.selected)
	compare_sources()
	info.text = "Source kept in this session. Set parts to Off to exclude them from the next repair."


func stage() -> bool:
	if pending != null or send.disabled or not _fresh or not _check() or panel.editor.busy(): return false
	var original := source if last_mode in ["repair","refit"] else {}
	var rows := variants.duplicate()
	if not unflipped.is_empty(): rows.append(unflipped)
	rows.append_array(_takes)
	if not original.is_empty() and original not in rows: rows.append(original)
	var selected := _enabled()
	if not panel.try_mix(mix,rows,selected,variants,original,not prior_placement.is_empty(),[],edges.band):
		info.text = panel.status.text
		return false
	hide()
	return true


func _settings() -> void:
	if pending != null: return
	hide()
	tools.show_collaboration(false)
	if tools.input_mode.selected != 1:
		tools.input_mode.select(1)
		tools.change_mode(1)
	tools.open_window()


func _engine(index: int) -> void:
	_edited()
	var online := index == 1
	model_row.visible = index!=0
	service.visible = online
	settings_button.visible = online
	stop_button.visible = online
	inbox.mode(index>=2)
	if index>=2:
		if inbox.batch.text.is_empty(): inbox.fresh()
		call_button.text = "Review brief"
		fix_button.text = "Review repair"
		call_button.tooltip_text = "Check the selected footprint, mounting sockets, palette and exact request before starting jobs."
		fix_button.tooltip_text = "Request revised geometry only for checked source parts. Inspect the request before sending."
		info.text = "New ID for each submission. Read an existing ID to resume. Queue takes never edit Play."
		return
	call_button.text = "Send brief" if online else "Generate 3"
	fix_button.text = "Send repair" if online else "Repair checked"
	call_button.tooltip_text = "Send one request with the brief, Play selection plus a one-cell border, locks and palette. The selected provider may charge." if online else "Design three variants offline."
	fix_button.tooltip_text = "Send the selected source planes and current selection for repair of checked parts only. The provider may charge." if online else "Replate, relight or trim checked source parts."
	if online:
		tools = panel.editor.bench._ensure_art_batches()
		service.text = tools.current_provider+" · "+tools.model.text
		service.tooltip_text = service.text+"\nArt → Model prompt configures provider, model, tokens and timeout. One Send requests up to three options."
		info.text = "Send shares the brief, selection, 1-cell rim and locks. Repair includes the source. Provider charges may apply."
	else:
		info.text = "Local rules · no network requests."


func _waiting(value: bool) -> void:
	call_button.disabled = value
	fix_button.disabled = value
	stop_button.disabled = not value
	if value: send.disabled = true


func _stop() -> void:
	if pending == null: return
	var id: String = pending.request_id
	pending = null
	if is_instance_valid(tools): tools.provider.cancel_owned(pending_id,id,"Parts request stopped")
	_waiting(false)
	info.text = "Stopped. Canvas untouched."


func _admitted(ticket: int, revision: int) -> bool:
	return pending != null and visible and _stamp == ticket and _source_revision == revision \
		and is_instance_valid(tools) and engine_choice.selected == 1 and _check() and not panel.editor.busy()


func _request(scope_keys: Array) -> void:
	if pending != null or not _check() or panel.editor.busy(): return
	var blocked: String = tools.proposal_transport_block_reason()
	if not blocked.is_empty():
		info.text = blocked
		return
	if direction.text.strip_edges().is_empty():
		info.text = "Describe the desired look or change before sending."
		direction.grab_focus()
		return
	var profile: Dictionary = tools.proposal_configuration_snapshot()
	var provider: Node = tools.provider
	var job := PartRequest.new()
	job.prepare(self,profile,provider.redact(direction.text.strip_edges()),scope_keys)
	profile.merge({"prompt":job.prompt,"instructions":PartRequest.INSTRUCTIONS,
		"mode":"part-proposal","request_id":job.request_id})
	pending = job
	pending_id = provider.serial+1
	_waiting(true)
	info.text = "Awaiting %s · %s · request %d" % [profile.provider,profile.model,pending_id]
	var result: Dictionary = provider.send_owned(profile,_received.bind(_stamp,_source_revision),
		_admitted.bind(_stamp,_source_revision))
	if pending == job and not result.ok:
		pending = null
		_waiting(false)
		info.text = result.reason


func _received(id: int, text: String, receipt: Dictionary, error: String, ticket: int, revision: int) -> void:
	if pending == null or id != pending_id: return
	var job: RefCounted = pending
	var fresh := _admitted(ticket,revision)
	pending = null
	_waiting(false)
	if not fresh or receipt.get("request_id") != job.request_id:
		info.text = "Selection or request changed. Discarded stale result."
		return
	if not error.is_empty():
		info.text = error
		return
	var admitted: Array = job.decode(text,receipt,tools.provider.returned_model)
	if not admitted.is_empty():
		_clear()
		variants = admitted
		if not job.parent.is_empty(): _repair_keys = job.keys
		_show("design" if job.parent.is_empty() else "repair")
		info.text = "%s · %d proposals · pick parts to review on Play" % [variants[0].model,variants.size()]
	if not job.refusal.is_empty(): info.text = job.refusal
