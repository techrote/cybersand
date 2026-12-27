extends Window
## Non-authoritative contact sheet. It cannot write to Play. Only the selected
## mix leaves this window, via the ordinary guarded review and native receipt.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const SLOT := ["A","B","C"]
var panel: Control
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
var send: Button
var source := {}
var source_key := {}
var variants := []
var mix := {}
var picks := {}
var allowed := {}
var cut := Rect2i()
var area := Rect2i()
var current := PackedInt32Array()
var frozen := []
var blocks := PackedByteArray()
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
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _line(row: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",5)
	row.add_child(line)
	return line


func _sample(row: Control) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(144,130)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(picture)
	return picture


func mount(review: Control) -> void:
	panel = review
	title = "Art batches   /   Local workshop"
	transient = true
	exclusive = true
	size = Vector2i(842,505)
	min_size = Vector2i(765,465)
	close_requested.connect(hide)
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
	var heading := _label(line,"LOCAL WORKSHOP","63e0ce")
	heading.add_theme_font_size_override("font_size",16)
	scope = _label(line,"")
	scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scope.clip_text = true
	_button(line,"Cancel","Close without changing Play",hide)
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
	_button(line,"Generate 3","Use local rules on this selection. No network or provider calls.",generate)
	line = _line(column)
	switcher.fit_to_longest_item = false
	_label(line,"Source")
	switcher.custom_minimum_size.x = 152
	switcher.tooltip_text = "Source parts from this session and the current map"
	switcher.item_selected.connect(_choose_source)
	line.add_child(switcher)
	_button(line,"Compare","Compare the original and compatible proposals side by side.",compare_sources)
	_button(line,"Repair checked","Replate, relight or trim checked source parts. Leave other materials intact.",repair)
	_button(line,"Copy source","Copy the original ordered material planes and identity as JSON.",copy_source)
	_label(line,"No provider calls","829ab2")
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
			_label(cell,"Source colours · Play to relight")
			break
		var actions := _line(cell)
		var use := _button(actions,"Use "+SLOT[i],"Choose this source for every part.",use_variant.bind(i))
		var reject := _button(actions,"Reject","Record a human rejection of this source in this profile.",reject_variant.bind(i))
		cards.append({"caption":caption,"image":image,"use":use,"reject":reject})
	var split := HSeparator.new()
	column.add_child(split)
	line = _line(column)
	_label(line,"COMPOSE","63e0ce")
	_label(line,"Pick A, B or C by part. Off skips it. Orange marks protections and occupied cells.")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 107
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
	for option: OptionButton in [role,palette]:
		option.item_selected.connect(func(_i: int) -> void: _edited())
	for field: SpinBox in [seed_picker,clear_rows]:
		field.value_changed.connect(func(_v: float) -> void: _edited())
	reverse.toggled.connect(func(_v: bool) -> void: _edited())


func _edited() -> void:
	if visible and not _refreshing:
		_fresh = false
		send.disabled = true
		info.text = "Brief changed. Generate or repair again to compare."


func _check() -> bool:
	var paint: Control = panel.editor
	return panel.is_visible_in_tree() and paint.host.paused and paint.paint_mode_active() \
		and paint.tool_name()=="Select" and not paint.dragging and paint.selection == area \
		and paint.bench.strata_play_edit_reason().is_empty() and paint._source(paint._current()) == source_key \
		and frozen == panel._all_locks()


func _process(_delta: float) -> void:
	if visible and not _check():
		send.disabled = true
		info.text = "The selection, locks or canvas changed. Close and open a fresh batch."


func open() -> bool:
	var paint: Control = panel.editor
	if paint.busy() or not paint.host.paused: return panel._say("Pause and wait for PAINT.")
	area = paint.selection
	if not area.has_area() or area.size.x>128 or area.size.y>128:
		return panel._say("Select a Play footprint up to 128 × 128. Local designs need 40 × 28.")
	if not Rect2i(Vector2i.ZERO,paint.extent()).encloses(area): return panel._say("Select inside Play.")
	cut = area.grow(1).intersection(Rect2i(Vector2i.ZERO,paint.extent()))
	source_key = paint._source(paint._current())
	frozen = panel._all_locks()
	if not paint._queue_capture("gen_context",cut,Vector2i.ZERO,source_key): return panel._say(paint._message)
	_stamp += 1
	paint._operation.completion = _captured.bind(_stamp,panel._ticket)
	panel._say("Reading selection and neighbouring sockets…")
	return true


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
	scope.text = "Play · %d × %d at %d, %d · protected areas %d" % [area.size.x,area.size.y,area.position.x,area.position.y,frozen.size()]
	if area.size.x >= 40 and area.size.y >= 28: generate()
	elif _fits(source): compare_sources()
	else:
		_clear()
		info.text = "Select at least 40 × 28, or choose a source that fits this area."
	popup_centered_clamped(Vector2i(842,505),0.96)


func _choose_source(index: int) -> void:
	switcher.select(index)
	source = panel.assets[index]
	switcher.tooltip_text = "%s\n%s\n%s" % [source.id,source.model,source.run]
	_repair_keys = panel._parts() if index == panel.choices.selected else source.order.duplicate()
	_edited()


func _fits(asset: Dictionary) -> bool:
	return asset.brief.size[0] <= area.size.x and asset.brief.size[1] <= area.size.y


func _clear() -> void:
	for child: Node in parts.get_children():
		parts.remove_child(child)
		child.queue_free()
	variants.clear()
	mix.clear()
	picks.clear()
	allowed.clear()
	for card: Dictionary in cards:
		card.caption.text = "—"
		card.image.texture = null
		card.use.disabled = true
		card.reject.disabled = true
	result.texture = null
	send.disabled = true

func generate() -> void:
	_clear()
	if area.size.x < 40 or area.size.y-int(clear_rows.value)<28:
		info.text = "A design needs 40 × 28 after clearance. Try Compare sources on a smaller part."
		return
	var request := {"role":role.selected,"reverse":reverse.button_pressed,"palette":palette.selected,
		"clearance":int(clear_rows.value),"seed":int(seed_picker.value),
		"context_sha256":var_to_bytes(current).hex_encode().sha256_text(),"locked":frozen}
	var engine := Foundry.new()
	for i: int in 3:
		var variant := engine.design(request,i,current,cut,area)
		if not Record.asset_ok(variant):
			_clear()
			info.text = "Invalid local geometry. Select another size."
			return
		variants.append(variant)
	_show("design")


func compare_sources() -> void:
	_clear()
	if not _fits(source):
		info.text = "Select at least %d × %d for %s." % [source.brief.size[0],source.brief.size[1],source.id]
		return
	variants.append(source)
	for other: Dictionary in panel.assets:
		if Foundry.key(other)==Foundry.key(source) or other.order != source.order or other.brief != source.brief: continue
		variants.append(other)
		if variants.size()==3: break
	_show("source")


func repair() -> void:
	if not _fits(source):
		info.text = "The selected source needs %d × %d. Select a larger area." % source.brief.size
		return
	var repair_scope := _repair_keys.duplicate()
	if last_mode == "source" and not variants.is_empty() and variants[0]==source: repair_scope = _enabled()
	if repair_scope.is_empty():
		info.text = "Check the parts to repair in Parts + art or Compare sources."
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
	_fresh = true
	var first: Dictionary = variants[0]
	source_size = Vector2i(first.brief.size[0],first.brief.size[1])
	blocks = panel.protection_mask(first,area.position)
	prior_placement = {}
	if mode == "repair":
		var history: Array = panel.editor.bench.applied.get("art_receipts",[])
		for i: int in range(history.size()-1,-1,-1):
			var row: Dictionary = history[i]
			if row.plane!="play" or row.target != [area.position.x,area.position.y]: continue
			if row.has("placed") and row.asset==source: prior_placement = row
			break
	for i: int in variants.size():
		var asset: Dictionary = variants[i]
		var decision: String = panel._decisions.get_value("review",Foundry.key(asset),"unreviewed")
		var card: Dictionary = cards[i]
		card.caption.text = "%s   %s" % [SLOT[i],asset.id]
		card.caption.tooltip_text = "%s\n%s\n%s\n%s" % [asset.id,asset.model,asset.run,asset.settings]
		card.image.tooltip_text = card.caption.tooltip_text
		card.image.texture = _texture(asset,asset.order)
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
	info.text = "All three sources were rejected. Change the seed, palette or parent."


func _texture(asset: Dictionary, selected: Array) -> ImageTexture:
	var image := Image.create(source_size.x,source_size.y,false,Image.FORMAT_RGBA8)
	var plane := PackedInt32Array()
	plane.resize(source_size.x*source_size.y)
	for key: String in selected:
		for box: Array in asset.parts[key]:
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					plane[y*source_size.x+x] = box[4]
	var offset := area.position-cut.position
	var owned := PackedInt32Array()
	var permitted := PackedByteArray()
	if not prior_placement.is_empty():
		owned = Foundry.raster(prior_placement.placed,source_size)
		permitted = Foundry.repair_mask(prior_placement,selected,asset)
	for i: int in plane.size():
		var x := i%source_size.x
		var y := i/source_size.x
		var prior := current[(y+offset.y)*cut.size.x+x+offset.x]
		var locked := bool(blocks[i])
		if not owned.is_empty():
			if prior != owned[i]: locked = true
			if not owned[i] or not permitted[i]: plane[i] = 0
		elif prior: locked = true
		var id := plane[i] if plane[i] and not locked else CyberMaterialFinish.material_of(prior)
		var color := Color("14202e") if ((x/6+y/6)%2) else Color("101a25")
		if id>0 and id<CyberMaterialAppearanceLut.BASE_RGBA8.size():
			color = Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id])
			color.a = 1.0
			if y==0 or plane[i-source_size.x]!=id: color = color.lightened(.17)
			elif x==0 or plane[i-1]!=id: color = color.darkened(.16)
		if locked:
			color = color.lerp(Color("f49a4d"),.54 if (x+y)%4<2 else .26)
		image.set_pixel(x,y,color)
	return ImageTexture.create_from_image(image)


func use_variant(i: int) -> void:
	if not allowed.get(i,false): return
	for key_name: String in picks:
		var absent: bool = not prior_placement.is_empty() and key_name not in prior_placement.parts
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
		result.texture = null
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
		if last_mode=="repair":
			settings.source_sha256 = Foundry.identifier(source)
			settings.parent = Foundry.key(source)
			settings.scope = _repair_keys
		var digest := Foundry.identifier(settings)
		mix.run = Foundry.PREFIX+digest
		mix.id = "Mix · "+digest.left(9)
		mix.model = "Interactive mix · material planes"
		mix.parent = source.id if last_mode=="repair" else ""
		mix.settings = JSON.stringify(settings)
	result.texture = _texture(mix,selected)
	info.text = "%s · %s" % [mix.id,("repair "+", ".join(_repair_keys)) if last_mode=="repair" else ", ".join(selected)]
	info.tooltip_text = "%s\n%s" % [mix.model,mix.settings]
	send.disabled = not _fresh or panel._decisions.get_value("review",Foundry.key(mix),"unreviewed")=="rejected"


func stage() -> bool:
	if send.disabled or not _fresh or not _check() or panel.editor.busy(): return false
	var original := source if last_mode == "repair" else {}
	var rows := variants.duplicate()
	if not original.is_empty(): rows.append(original)
	var selected := _enabled()
	if not panel.try_mix(mix,rows,selected):
		info.text = panel.status.text
		return false
	hide()
	return true
