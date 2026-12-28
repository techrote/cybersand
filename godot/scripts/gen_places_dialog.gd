extends ConfirmationDialog

## One compact form over the site planner: what stands there on the left of each row, its share on the right, and the stretch
## itself below. It generates on its own thread and touches no World until Open is pressed.
const Places = preload("res://scripts/gen_places.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Palette = preload("res://scripts/material_appearance_lut.gd")
const PICTURE := Vector2i(1024,256)
var wb: Control
var _examples := OptionButton.new()
var _seed := SpinBox.new()
var _landscape := HBoxContainer.new()
var _extent_tools := HBoxContainer.new()
var _survey := HBoxContainer.new()
var _plan := preload("res://scripts/gen_places_survey.gd").new()
var _find := LineEdit.new()
var _room := OptionButton.new()
var _frame := Button.new()
var _rooms := []
var _site := Label.new()
var _x := SpinBox.new()
var _width := OptionButton.new()
var _sizes: Array = []
var _families: Array = []
var _values := GridContainer.new()
var _list := ScrollContainer.new()
var _weights := {"families":{}, "eras":{}}
var _source := {}                      # original recipe, including optional settings and its own catalogue
var _installed := {}                   # the map already open when the author brought up the form
var _retained := Label.new()
var _keeping := false
var _saved := false
var _shares := {}
var _figures := {}
var _picture := TextureRect.new()
var _said := Label.new()
var _again := CheckBox.new()
var _files := FileDialog.new()
var _choices := HBoxContainer.new()    # one group per district, standing over its own part of the picture
var _settled := {}                     # district number -> what was decided about it; the seed decides the rest
var _thread: Thread
var _result := {}
var _wanted := 0                       # serial of the newest form, of the one in work and of the one shown
var _working := 0
var _shown := 0
var _settle := 0.0
var _filling := false

func mount(bench: Control) -> void:
	wb = bench
	title = "GEN · Places"
	ok_button_text = "Open in Workbench"
	cancel_button_text = "Keep current map"
	exclusive = true
	transient = true
	var box := VBoxContainer.new()
	add_child(box)
	var row := HFlowContainer.new()
	box.add_child(row)
	_examples.add_item("Examples…")
	var examples := Places.EXAMPLES + Places.OWN_EXAMPLES
	for item: Array in examples:
		_examples.add_item(item[1])
		_examples.set_item_tooltip(_examples.item_count-1,item[2])
	_examples.item_selected.connect(func(i: int) -> void:
		if i > 0: fill(Places.example(examples[i-1][0])))
	row.add_child(_examples)
	_spin(row,"Seed",_seed,0,9007199254740991,1,"The same seed and settings always give the same land")
	_button(row,"New seed","Another land",func() -> void: _seed.value = randi_range(1,999999))
	row.add_child(_extent_tools)
	_spin(_extent_tools,"From x",_x,-1000000,1000000,1,"Where this canvas lies along the endless strip")
	_button(_extent_tools,"‹","The stretch to the west. It meets this one cell for cell",func() -> void: step(-1))
	_button(_extent_tools,"›","The stretch to the east. It meets this one cell for cell",func() -> void: step(1))
	_width.tooltip_text = "The land is always 1,024 deep. What is more is sky, for buildings that are taller"
	_width.item_selected.connect(func(_i: int) -> void: _changed())
	row.add_child(_width)
	row.add_child(_site)
	box.add_child(_survey)
	_find.placeholder_text = "Find room or assembly"
	_find.custom_minimum_size.x = 210
	_find.text_changed.connect(_filter_rooms)
	_survey.add_child(_find)
	_room.fit_to_longest_item = false
	_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_survey.add_child(_room)
	_room.item_selected.connect(_mark_room)
	_plan.picked.connect(_inspect_room)
	_frame.text = "Frame + select"
	_frame.tooltip_text = "Select the original footprint on the active layer, including edits."
	_frame.pressed.connect(_frame_room)
	_survey.add_child(_frame)
	var settings := _landscape
	box.add_child(settings)
	_list.custom_minimum_size = Vector2(430,146)
	size_changed.connect(func() -> void:
		# Five or seven full rows. The preview retains room when the screen is short.
		_list.custom_minimum_size.y = 206 if size.y >= 600 else 146)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings.add_child(_list)
	_values.columns = 4
	_values.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(_values)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(grid)
	for setting: Array in Places.SLIDERS:
		_slider(grid,setting[0],setting[1],setting[2],setting[3],setting[5])
	_slider(grid,"water","Water",0.0,1.0,"Basin and river level. Zero leaves everything dry")
	_button(grid,"Clear choices","Leave every district below to the seed again",func() -> void:
		_settled = {}
		_changed())
	var rail := ScrollContainer.new()
	rail.custom_minimum_size.y = 46
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(rail)
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.add_child(_choices)
	_picture.custom_minimum_size = Vector2(0,128)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_picture)
	_retained.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_retained.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_retained.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_retained.clip_text = true
	_retained.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.add_child(_retained)
	_picture.add_child(_plan)
	_plan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.custom_minimum_size = Vector2(640,44)
	_said.max_lines_visible = 2
	box.add_child(_said)
	var foot := HFlowContainer.new()
	box.add_child(foot)
	_button(foot,"Load recipe…","A schema-5 GEN recipe. Its brushes, paths, modules and overrides are kept",func() -> void: _pick(false))
	_button(foot,"Save recipe…","The seed and settings as JSON, to share or to compose over by hand",func() -> void: _pick(true))
	_again.text = "Generate it afresh"
	_again.tooltip_text = "Preview the recipe without hand edits. Only Open replaces the canvas"
	_again.toggled.connect(func(_on: bool) -> void: _update_ok())
	foot.add_child(_again)
	_files.access = FileDialog.ACCESS_FILESYSTEM
	_files.add_filter("*.json","GEN recipe")
	_files.file_selected.connect(_file)
	add_child(_files)
	fill(Places.example("dam-and-street"))
	confirmed.connect(_open)
	wb.add_child(self)

func _button(row: Control, text: String, hint: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = hint
	button.pressed.connect(action)
	row.add_child(button)

func _spin(row: Control, text: String, spin: SpinBox, low: int, high: int, step_: int, hint: String) -> void:
	var label := Label.new()
	label.text = text
	row.add_child(label)
	spin.min_value = low
	spin.max_value = high
	spin.step = step_
	spin.rounded = true
	spin.custom_minimum_size.x = 120
	spin.tooltip_text = hint
	spin.value_changed.connect(func(_v: float) -> void: _changed())
	row.add_child(spin)

func _slider(grid: Control, key: String, text: String, low: float, high: float, hint: String) -> void:
	var label := Label.new()
	label.text = text
	label.tooltip_text = hint
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	var line := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.001
	slider.custom_minimum_size = Vector2(60,20)
	slider.tooltip_text = hint
	line.add_child(slider)
	var figure := Label.new()
	figure.custom_minimum_size.x = 45
	line.add_child(figure)
	slider.value_changed.connect(func(_v: float) -> void: _changed())
	grid.add_child(line)
	_shares[key] = slider
	_figures[key] = figure

# Keep original precision (including weights that fall between ticks) until the author actually changes a field.
func _populate(control: Range, number: float) -> void:
	control.value = number
	control.set_meta(&"loaded",control.value)

func _weight(group: String, row: Array, number: float) -> void:
	var label := Label.new()
	label.text = row[1]
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.tooltip_text = "%s · %s\n%s\nWeight 0–100. Zero leaves it out." % [row[1],row[0],row[2]]
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	_values.add_child(label)
	var spin := SpinBox.new()
	spin.max_value = 100
	spin.step = 0.001
	spin.custom_arrow_step = 0.1
	spin.custom_minimum_size.x = 90
	spin.tooltip_text = label.tooltip_text
	_populate(spin,number)
	spin.value_changed.connect(func(_v: float) -> void: _changed())
	_values.add_child(spin)
	_weights[group][row[0]] = spin

# The inventory is the original construction drawing. Selecting it reads
# the installed canvas, including repairs made after generation.
func _filter_rooms(query: String) -> void:
	_room.clear()
	for row: Array in _rooms:
		if not query.strip_edges().is_empty() and str(row[0]).findn(query.strip_edges()) < 0: continue
		var bounds := Rect2i(int(row[1]),int(row[2]),int(row[3]),int(row[4]))
		_room.add_item("%s    %d × %d    @ %d, %d" % [row[0],bounds.size.x,bounds.size.y,bounds.position.x,bounds.position.y])
		_room.set_item_metadata(_room.item_count-1,bounds)
	_frame.disabled = _room.item_count == 0
	_plan.filter = query.strip_edges()
	_mark_room(_room.selected)

func _mark_room(i: int) -> void:
	_plan.selected = _room.get_item_metadata(i) if i >= 0 else Rect2i()
	_plan.queue_redraw()

func _inspect_room(area: Rect2i, enter: bool) -> void:
	if not _keeping: return
	if not _find.text.is_empty():
		_find.clear()
		_filter_rooms("")
	for i: int in _room.item_count:
		if _room.get_item_metadata(i)==area:
			_room.select(i)
			_mark_room(i)
			if enter: _frame_room()
			return

func _frame_room() -> void:
	if not _keeping or _room.selected < 0 or wb.applied.get(Setup.GEN_PLACES,{}) != _installed: return
	var bounds: Rect2i = _room.get_selected_metadata()
	if not wb.host.paused or wb.busy() or not Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied)).encloses(bounds):
		_said.text = "Pause and finish edits before framing a room."
		return
	hide()
	wb.set_camera(0)
	var view := (bounds.size+Vector2i(74,60)).max(Vector2i(416,234))
	wb._set_view(Vector2(bounds.get_center()-view/2),view)
	var editor: Control = wb.paint_editor
	editor.select_tool("Select")
	editor.selection = bounds
	editor.selection_changed.emit(bounds)
	editor.selection_drawn.emit(bounds)
	wb.message = _room.text+" · Original footprint on current layer. Ctrl+C copies the cells here now."

func fill(value: Dictionary) -> void:
	_filling = true
	_source = Places.canonical(value)
	var places: Dictionary = Places.recipe(0).places.merged(_source.places,true)
	var edition := str(places.get("edition",""))
	_landscape.visible = edition.is_empty()
	_extent_tools.visible = edition.is_empty()
	_width.disabled = not edition.is_empty()
	_site.text = "" if edition.is_empty() else edition.to_upper()+" · Fixed site. Seed varies fittings."
	_rooms = []
	if not edition.is_empty() and edition.is_valid_filename() and edition.get_file() == edition:
		var path := "res://data/places/"+edition+".json"
		if FileAccess.file_exists(path):
			var recorded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if recorded is Array: _rooms = recorded
	_plan.rooms = _rooms
	_plan.extent = Vector2i(int(places.width),Places.HEIGHT+int(places.get("sky",0)))
	_find.clear()
	_filter_rooms("")
	_seed.value = int(value.seed)
	_x.value = int(places.x)
	var size := [int(places.width),int(places.get("sky",0))]
	_sizes = Places.SIZES.duplicate()
	if not _sizes.has(size): _sizes.append(size)
	_width.clear()
	for item: Array in _sizes: _width.add_item("%d × %d" % [item[0],Places.HEIGHT+item[1]])
	_width.select(_sizes.find(size))
	# The catalogue may add a family, replace a title or extend the variants of a shipped family.
	_families = Places.families(places)
	for old: Node in _values.get_children():
		_values.remove_child(old)
		old.queue_free()
	_list.scroll_vertical = 0
	for group: String in _weights:
		_weights[group].clear()
		var weights: Dictionary = places[group] if places[group] is Dictionary else {}
		# Keep the active families in view on compact screens. Never change picker or native declaration order.
		for active: bool in [true,false]:
			for row: Array in (_families if group == "families" else Places.ERAS):
				var number: Variant = weights.get(row[0],0.0)
				var amount: float = number if number is float or number is int else 0.0
				if (amount > 0.0) == active: _weight(group,row,amount)
	for key: String in _shares:
		var number: Variant = places[key]
		_populate(_shares[key],number if number is float or number is int else 0.0)
	_settled = places.get("districts",{}).duplicate(true)
	_filling = false
	_changed()

func recipe() -> Dictionary:
	var value := _source.duplicate(true)
	value.seed = int(_seed.value)
	var places: Dictionary = value.places
	places.x = int(_x.value)
	var size: Array = _sizes[_width.selected]
	places.width = size[0]
	if size[1] != 0 or places.has("sky"): places.sky = size[1]
	for group: String in _weights:
		for key: String in _weights[group]:
			var spin: SpinBox = _weights[group][key]
			if spin.value == spin.get_meta(&"loaded"): continue
			if not places.has(group): places[group] = Places.recipe(0).places[group]
			if places[group] is Dictionary: places[group][key] = spin.value
	for key: String in _shares:
		var slider: HSlider = _shares[key]
		if slider.value != slider.get_meta(&"loaded"): places[key] = slider.value
	if not _settled.is_empty() or places.has("districts"): places.districts = _settled.duplicate(true)
	return value

func step(direction: int) -> void:
	var next := int(_x.value) + direction * int(_sizes[_width.selected][0])
	if next < _x.min_value or next > _x.max_value:
		_said.text = "The next whole stretch is outside the planner's range."
		return
	_x.value = next

func open() -> void:
	if not Places.available():
		wb.refuse("GEN Places needs the current native library.")
		return
	_installed = wb.applied.get(Setup.GEN_PLACES,{}).duplicate(true)
	if _installed.is_empty(): _changed()
	else:
		_examples.select(0)
		fill(_installed)
	wb._cancel()
	popup_centered_clamped(Vector2i(PICTURE.x+24,650),0.95)

func _changed() -> void:
	if _filling: return
	for key: String in _figures: _figures[key].text = "off" if _shares[key].value == 0.0 else str(_shares[key].value)
	_wanted += 1
	_settle = 0.25
	_again.set_pressed_no_signal(false)
	_update_ok()

func _update_ok() -> void:
	var value := recipe()
	var same := not _installed.is_empty() and _installed == value
	var stored := not same and Places.saved_recipe_matches(Places.Document.read_named(Places.label(value)),value)
	_again.visible = same or stored
	_keeping = same and not _again.button_pressed
	_saved = stored and not same and not _again.button_pressed
	_retained.visible = _keeping or _saved
	_survey.visible = _keeping and not _rooms.is_empty()
	_plan.visible = _survey.visible
	if _plan.visible: _plan.show_ground(wb.host.texture)
	_retained.self_modulate.a = 0.0 if _plan.visible else 1.0
	_choices.get_parent().visible = not _retained.visible and not value.places.has("edition")
	if _retained.visible:
		_picture.texture = null
		_clear_choices()
		_retained.text = "Current map · your edits stay in place" if _keeping else "Saved map · open the painted cells"
		_retained.text += "\nTick Generate it afresh to preview the recipe alone."
		var pins: Array[String] = []
		for id: String in _settled:
			var pin: Variant = _settled[id]
			if pin is Dictionary: pins.append("%s · %s" % [id," / ".join(pin.values())])
		if not pins.is_empty(): _retained.text += "\n" + "    ".join(pins)
		_retained.tooltip_text = _retained.text
		_said.text = "%s · %d sky rows · planner %s" % [_width.text,int(value.places.get("sky",0)),str(value.places.get("planner","unstamped"))]
		if Places.earlier(value): _said.text += " · Older or unstamped plan. Neighbouring land may not meet."
		_said.tooltip_text = _said.text
		_shown = 0
		_working = 0
		_result = {}
	get_cancel_button().visible = not _keeping
	get_ok_button().text = "Return to map" if _keeping else ("Open your saved map" if _saved else "Open in Workbench")
	get_ok_button().disabled = not _retained.visible and (_shown != _wanted or _result.is_empty())

func _process(delta: float) -> void:
	if _thread != null and not _thread.is_alive():
		var done: Dictionary = _thread.wait_to_finish()
		_thread = null
		_take(done)
	if not visible or _keeping or _saved or _thread != null or _shown == _wanted or _working == _wanted: return
	_settle -= delta
	if _settle > 0.0: return
	_working = _wanted
	_said.text = "Laying out the ground…"
	_thread = Thread.new()
	_thread.start(_work.bind(recipe()))

static func _work(value: Dictionary) -> Dictionary:
	var result := Places.generate(value)
	if not result.has("error"): result["picture"] = picture(result)
	return result

func _take(done: Dictionary) -> void:
	if _working != _wanted: return              # the form has moved on
	_shown = _working
	_result = {} if done.has("error") else done
	if done.has("error"):
		_picture.texture = null
		_clear_choices()
		_said.text = str(done.error)
	else:
		_picture.texture = ImageTexture.create_from_image(done.picture)
		_offer(done)
		_said.text = "%s\nFlat colours only: light, texture and depth come with the map. Made in %.1f s." % [Places.summary(done,_families),done.usec/1000000.0]
	_said.tooltip_text = _said.text
	_update_ok()

## The districts in view, each with what the author may settle about it. Changing the kind frees the way of building it.
func _clear_choices() -> void:
	for old: Node in _choices.get_children():
		_choices.remove_child(old)
		old.queue_free()

func _offer(done: Dictionary) -> void:
	_clear_choices()
	for d: Dictionary in done.districts:
		var from := maxi(int(d.x0),int(done.x))
		var to := mini(int(d.x1),int(done.x)+int(done.extent.x))
		if to-from < 8: continue
		var group := HBoxContainer.new()
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.size_flags_stretch_ratio = float(to-from)
		group.add_theme_constant_override("separation",1)
		_choices.add_child(group)
		var id := str(int(d.index))
		var held: Dictionary = _settled.get(id,{})
		_choice(group,id,"family",_families,d.family,held.has("family"))
		_choice(group,id,"form",Places.forms(d.family,_families),d.form,held.has("form"))
		_choice(group,id,"era",Places.ERAS,d.era,held.has("era"))

func _choice(group: Control, id: String, key: String, rows: Array, now: String, held: bool) -> void:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.add_theme_font_size_override("font_size",12)
	picker.add_item("Seed decides")
	for row: Array in rows:
		picker.add_item(row[1])
		if row.size() > 2: picker.set_item_tooltip(picker.item_count-1,str(row[2]))
		if row[0] == now: picker.select(picker.item_count-1)
	picker.tooltip_text = "District %s · %s. %s" % [id,Places.title(rows,now),"Settled by you" if held else "The seed's choice. Pick one to keep it"]
	if held: picker.add_theme_color_override("font_color",Color("79e5d0"))
	picker.item_selected.connect(func(i: int) -> void:
		var entry: Dictionary = _settled.get(id,{}).duplicate()
		if key == "family": entry.erase("form")
		if i == 0: entry.erase(key)
		else:
			entry[key] = rows[i-1][0]
			if key == "form": entry["family"] = _family_of(id)
		if entry.is_empty(): _settled.erase(id)
		else: _settled[id] = entry
		_changed())
	group.add_child(picker)
	# Fit the selected title. The rail can scroll when several districts share a narrow window.
	if picker.get_combined_minimum_size().x > 210:
		picker.clip_text = true
		picker.custom_minimum_size.x = 210

func _family_of(id: String) -> String:
	for d: Dictionary in _result.get("districts",[]): if str(int(d.index)) == id: return d.family
	return ""

## Flat colours of all four layers, far to near. Enough to choose by shape.
static func picture(result: Dictionary) -> Image:
	var size: Vector2i = result.extent
	var step_ := maxi(1,size.x/PICTURE.x)
	var small := Vector2i(size.x/step_,size.y/step_)
	var image := Image.create(small.x,small.y,false,Image.FORMAT_RGB8)
	var tones: Array[Color] = []
	for tone: int in Palette.BASE_RGBA8: tones.append(Color.hex(tone))
	for id: String in ["background","effects","scripted"]:
		var shade: float = {"background":0.45,"effects":0.5,"scripted":0.75}[id]
		var rows: PackedInt32Array = result[id]
		for i: int in range(0,rows.size(),5):
			var from := Vector2i(rows[i],rows[i+1])/step_
			var to := Vector2i(rows[i]+rows[i+2]+step_-1,rows[i+1]+rows[i+3]+step_-1)/step_
			image.fill_rect(Rect2i(from,to-from),look_tone(rows[i+4],tones).darkened(1.0-shade))
	var cells: PackedByteArray = result.play
	for y: int in small.y: for x: int in small.x:
		var at := (y*step_*size.x+x*step_)*3
		var value := CyberMaterialFinish.value(cells.decode_u16(at),cells[at+2])
		if value != 0: image.set_pixel(x,y,look_tone(value,tones))
	return image

static func look_tone(value: int, tones: Array[Color]) -> Color:
	var finish := CyberMaterialFinish.finish_of(value)
	return tones[CyberMaterialFinish.material_of(value)] if finish == CyberMaterialFinish.NONE else Color.hex(int(CyberMaterialFinish.ROWS[finish-1][6]))

func _open() -> void:
	if _keeping: return
	if _saved:
		var old: String = wb._name.text
		wb._name.text = Places.label(recipe())
		if not wb.load_setup(recipe()): wb._name.text = old
		return
	if _shown != _wanted or _result.is_empty():
		wb.refuse("Wait for a valid preview. The current map is unchanged.")
		return
	if not wb.applied.is_empty() and (not wb.host.paused or wb.busy() or wb._camera_gesture_active()):
		wb.refuse("Pause and finish edits before opening another map.")
		return
	Places.install(wb,_result)

func _pick(save: bool) -> void:
	_files.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	_files.current_file = Places.label(recipe())+".json" if save else ""
	_files.popup_centered_clamped(Vector2i(760,520),0.9)

func _file(path: String) -> void:
	if _files.file_mode == FileDialog.FILE_MODE_SAVE_FILE:
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file == null: _said.text = "Could not write "+path
		else: file.store_string(JSON.stringify(recipe(),"  ",false,true)+"\n")
		return
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var error := Places.problem(value)
	if error.is_empty(): fill(value)
	else: _said.text = error

func _exit_tree() -> void:
	if _thread != null: _thread.wait_to_finish()
