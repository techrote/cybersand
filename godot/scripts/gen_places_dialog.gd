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
var _x := SpinBox.new()
var _width := OptionButton.new()
var _water := CheckButton.new()
var _shares := {}
var _figures := {}
var _picture := TextureRect.new()
var _said := Label.new()
var _again := CheckBox.new()
var _files := FileDialog.new()
var _choices := HBoxContainer.new()    # one group per district, standing over its own part of the picture
var _settled := {}                     # district number -> what was decided about it; the seed decides the rest
var _extra := {}                       # anything else a loaded recipe carries: brushes, paths, modules, overrides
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
	for item: Array in Places.EXAMPLES:
		_examples.add_item(item[1])
		_examples.set_item_tooltip(_examples.item_count-1,item[2])
	_examples.item_selected.connect(func(i: int) -> void:
		if i > 0: fill(Places.example(Places.EXAMPLES[i-1][0])))
	row.add_child(_examples)
	_spin(row,"Seed",_seed,0,2147483647,1,"The same seed and settings always give the same land")
	_button(row,"New seed","Another land",func() -> void: _seed.value = randi_range(1,999999))
	_spin(row,"From x",_x,-1000000,1000000,64,"Where this canvas lies along the endless strip")
	_button(row,"‹","The stretch to the west. It meets this one cell for cell",func() -> void: step(-1))
	_button(row,"›","The stretch to the east. It meets this one cell for cell",func() -> void: step(1))
	for size: Array in Places.SIZES: _width.add_item("%d × %d" % [size[0],Places.HEIGHT+size[1]])
	_width.select(2)
	_width.tooltip_text = "The land is always 1,024 deep. What is more is sky, for buildings that are taller"
	_width.item_selected.connect(func(_i: int) -> void: _changed())
	row.add_child(_width)
	_water.text = "Water"
	_water.button_pressed = true
	_water.toggled.connect(func(_on: bool) -> void: _changed())
	row.add_child(_water)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation",10)
	box.add_child(grid)
	# Two short columns of what may stand there, two of how it is made. Zero leaves a family or an era out.
	for i: int in 4:
		for f: Array in [Places.FAMILIES[i],Places.FAMILIES[i+4]]: _slider(grid,f[0],f[1],0.0,1.0,f[2]+". 0 leaves it out")
		for s: Array in [Places.SLIDERS[i],Places.SLIDERS[i+4]]: _slider(grid,s[0],s[1],s[2],s[3],s[5])
	for e: Array in Places.ERAS: _slider(grid,e[0],e[1],0.0,1.0,e[2]+". 0 leaves it out")
	_button(grid,"Clear choices","Leave every district below to the seed again",func() -> void:
		_settled = {}
		_changed())
	_choices.custom_minimum_size = Vector2(PICTURE.x,30)
	_choices.add_theme_constant_override("separation",0)
	box.add_child(_choices)
	_picture.custom_minimum_size = Vector2(PICTURE)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_picture)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.custom_minimum_size = Vector2(PICTURE.x,44)
	box.add_child(_said)
	var foot := HFlowContainer.new()
	box.add_child(foot)
	_button(foot,"Load recipe…","A schema-5 GEN recipe. Its brushes, paths, modules and overrides are kept",func() -> void: _pick(false))
	_button(foot,"Save recipe…","The seed and settings as JSON, to share or to compose over by hand",func() -> void: _pick(true))
	_again.text = "Generate it afresh"
	_again.tooltip_text = "Off opens the map you saved for this stretch, with your edits"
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
	spin.tooltip_text = hint
	spin.value_changed.connect(func(_v: float) -> void: _changed())
	row.add_child(spin)

func _slider(grid: Control, key: String, text: String, low: float, high: float, hint: String) -> void:
	var label := Label.new()
	label.text = text
	label.tooltip_text = hint
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	grid.add_child(label)
	var line := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(88,20)
	slider.tooltip_text = hint
	line.add_child(slider)
	var figure := Label.new()
	figure.custom_minimum_size.x = 34
	line.add_child(figure)
	slider.value_changed.connect(func(_v: float) -> void: _changed())
	grid.add_child(line)
	_shares[key] = slider
	_figures[key] = figure

func fill(value: Dictionary) -> void:
	_filling = true
	var places: Dictionary = Places.recipe(0).places.merged(value.places,true)
	_seed.value = int(value.seed)
	_x.value = int(places.x)
	for i: int in Places.SIZES.size(): if Places.SIZES[i] == [int(places.width),int(places.get("sky",0))]: _width.select(i)
	_water.button_pressed = float(places.water) > 0.0
	for row: Array in Places.FAMILIES: _shares[row[0]].value = float(places.families.get(row[0],0.0))
	for row: Array in Places.ERAS: _shares[row[0]].value = float(places.eras.get(row[0],0.0))
	for row: Array in Places.SLIDERS: _shares[row[0]].value = float(places[row[0]])
	_settled = places.get("districts",{}).duplicate(true)
	_extra = value.duplicate(true)
	for key: String in ["schema","seed","candidate","places"]: _extra.erase(key)
	_filling = false
	_changed()

func recipe() -> Dictionary:
	var places := {"x":int(_x.value),"width":Places.SIZES[_width.selected][0],"families":{},"eras":{},"water":1.0 if _water.button_pressed else 0.0}
	for row: Array in Places.FAMILIES: if _shares[row[0]].value > 0.0: places.families[row[0]] = snappedf(_shares[row[0]].value,0.05)
	for row: Array in Places.ERAS: if _shares[row[0]].value > 0.0: places.eras[row[0]] = snappedf(_shares[row[0]].value,0.05)
	for row: Array in Places.SLIDERS: places[row[0]] = snappedf(_shares[row[0]].value,0.05)
	if not _settled.is_empty(): places["districts"] = _settled.duplicate(true)
	var value := {"schema":Places.SCHEMA,"seed":int(_seed.value),"candidate":"places","places":places}
	value.merge(_extra.duplicate(true))
	return value

func step(direction: int) -> void: _x.value += direction*Places.SIZES[_width.selected][0]

func open() -> void:
	if not Places.available():
		wb.refuse("GEN Places needs the current native library.")
		return
	if wb.applied.has(Setup.GEN_PLACES): fill(wb.applied[Setup.GEN_PLACES])
	wb._cancel()
	_changed()
	if Places.earlier(wb.applied.get(Setup.GEN_PLACES,{})): _said.text = "Your map was laid out by the earlier planner. It stays as it is; land made here will not meet it."
	popup_centered_clamped(Vector2i(PICTURE.x+24,600),0.95)

func _changed() -> void:
	if _filling: return
	for key: String in _figures: _figures[key].text = "off" if _shares[key].value == 0.0 else "%.2f" % _shares[key].value
	_wanted += 1
	_settle = 0.25
	_again.set_pressed_no_signal(false)
	_update_ok()

func saved_path() -> String: return Setup._path(Places.label(recipe()))

func _update_ok() -> void:
	var kept := FileAccess.file_exists(saved_path())
	_again.visible = kept
	get_ok_button().text = "Open your saved map" if kept and not _again.button_pressed else "Open in Workbench"
	get_ok_button().disabled = not (kept and not _again.button_pressed) and (_shown != _wanted or _result.is_empty())

func _process(delta: float) -> void:
	if _thread != null and not _thread.is_alive():
		var done: Dictionary = _thread.wait_to_finish()
		_thread = null
		_take(done)
	if not visible or _thread != null or _shown == _wanted or _working == _wanted: return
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
	if done.has("error"): _said.text = str(done.error)
	else:
		_picture.texture = ImageTexture.create_from_image(done.picture)
		_offer(done)
		_said.text = "%s\nFlat colours only: light, texture and depth come with the map. Made in %.1f s." % [Places.summary(done),done.usec/1000000.0]
	_update_ok()

## The districts in view, each with what the author may settle about it. Changing the kind frees the way of building it.
func _offer(done: Dictionary) -> void:
	for old: Node in _choices.get_children():
		_choices.remove_child(old)
		old.queue_free()
	for d: Dictionary in done.districts:
		var from := maxi(int(d.x0),int(done.x))
		var to := mini(int(d.x1),int(done.x)+int(done.extent.x))
		if to-from < 8: continue
		var group := HBoxContainer.new()
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.size_flags_stretch_ratio = float(to-from)
		group.clip_contents = true
		group.add_theme_constant_override("separation",1)
		_choices.add_child(group)
		if to-from < 260: continue
		var id := str(int(d.index))
		var held: Dictionary = _settled.get(id,{})
		_choice(group,id,"family",Places.FAMILIES,d.family,held.has("family"))
		_choice(group,id,"form",Places.forms(d.family),d.form,held.has("form"))
		_choice(group,id,"era",Places.ERAS,d.era,held.has("era"))

func _choice(group: Control, id: String, key: String, rows: Array, now: String, held: bool) -> void:
	var picker := OptionButton.new()
	picker.clip_text = true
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
	if FileAccess.file_exists(saved_path()) and not _again.button_pressed:
		wb._name.text = Places.label(recipe())
		wb.load_setup()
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
		else: file.store_string(JSON.stringify(recipe(),"  ")+"\n")
		return
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var error := Places.problem(value)
	if error.is_empty(): fill(value)
	else: _said.text = error

func _exit_tree() -> void:
	if _thread != null: _thread.wait_to_finish()
