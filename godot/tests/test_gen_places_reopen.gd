extends "res://tests/test_gen_places.gd"

# Load an unmodified, pre-wide authored file. Then use the form in a real Workbench, with a named start whose
# title is independent of the recipe's suggested slot. All writes go to this run's private names.
const OLD := "res://fixtures/water_fidelity/setup-wave-hybrid-eval.json"
const FROST := 260 | (82 << 16)
var _label := "places-reopen-"+Crypto.new().generate_random_bytes(8).hex_encode()

func run() -> void:
	root.size = Vector2i(1280,800)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if await until(func() -> bool: return host.shared_workbench != null,"the Workbench"):
		wb = host.shared_workbench
		if await until(settled,"the first map"):
			if not host.paused: wb.toggle_pause()
			await until(func() -> bool: return host.paused and settled(),"pause")
			await _old_save()
			if check(Places.available(),"native planner"): await _recipe()
	for name_: String in [_label,_label+"-old"]:
		var path := Setup._path(name_)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("GEN_PLACES_REOPEN ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

func _old_save() -> void:
	var copy := Setup._path(_label+"-old")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Setup.DIRECTORY))
	if not check(DirAccess.copy_absolute(OLD,copy) == OK,"stage the 198-material save"): return
	var expected := PackedByteArray()
	expected.resize(3 * 1024 * 1024)
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD))
	for box: Array in original.edits:
		for y: int in range(int(box[1]),int(box[1]+box[3])):
			for x: int in range(int(box[0]),int(box[0]+box[2])): expected[(y*1024+x)*3] = int(box[4])
	var serial: int = host._microscenario_request_serial
	wb._name.text = _label+"-old"
	if not check(wb.load_setup(),"load the old authored start / "+str(wb.message)) or not await opened(serial): return
	check((await plane()) == expected,"the entire old start opens as painted")

func _recipe() -> void:
	wb.open_places()
	var form: Window = wb.places
	var previous := Places.recipe(4294967301,0,2048,{"sky":512,"planner":2})
	form.fill(previous)
	check(form.recipe() == previous,"keep an earlier planner, a preset with sky and a large seed")
	form._width.select(0)
	check(form.recipe().places.sky == 0 and form.recipe().places.width == 1024,"a deliberate preset change updates both axes")
	form._width.select(3)
	check(form.recipe() == previous,"switching back restores the original preset")
	# Exact non-preset dimensions, a non-aligned start, non-slider weights and a dependency on document order.
	var value := Places.example("salt-coast")
	value.places.merge({"planner":Places.PLANNER,"x":-13,"width":1152,"sky":192,
		"families":{"salt-coast":27.1259},"eras":{"civic":2.35,"concrete":0.11374},"water":0.61278},true)
	value.places.catalogue.kinds["salt-coast"].variants["a-later"] = {"extends":"salt-coast/main","title":"Later"}
	value["overrides"] = [{"id":"handrail","bounds":[600,500,64,2],"material":118}]
	form.fill(value)
	check(form.recipe() == value and form._width.text == "1152 × 1216","the form keeps the complete original")
	check(form._weights.families.has("salt-coast") and Places.forms("harbour",form._families).back()[0] == "twin-arms","both new and extended kinds are selectable")
	form.step(1)
	check(form.recipe().places.x == 1139,"next uses the actual width")
	form.step(-1)
	form._weights.eras.civic.value = 16.0
	var changed := value.duplicate(true)
	changed.places.eras.civic = 16.0
	check(form.recipe() == changed,"one edited weight changes only that weight")
	form._weights.eras.civic.value = 2.35
	var file := "user://"+_label+".json"
	form._files.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	form._file(file)
	form.fill(Places.recipe(77))
	form._files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	form._file(file)
	DirAccess.remove_absolute(file)
	var loaded: Dictionary = form.recipe()
	check(Places.label(loaded) == Places.label(value) and loaded.places.catalogue.kinds["salt-coast"].variants.keys() == ["main","a-later"],"file preserves slot identity and declaration order")
	check(Places.label(Places.recipe(77,0,1024)) != Places.label(Places.recipe(77,0,4096)),"different widths have different slots")
	if not await until(func() -> bool: return form._shown == form._wanted,"preview"): return
	if not check(not form.get_ok_button().disabled and form._result.extent == Vector2i(1152,1216),"custom recipe produces a correctly sized preview / "+form._said.text): return
	var serial: int = host._microscenario_request_serial
	form.hide()
	form.confirmed.emit()
	if not await opened(serial): return
	if not check(wb.applied.gen_places == loaded,"install preserves the custom recipe"): return
	var stamp := PackedInt32Array([40,40,FROST,41,40,FROST])
	if not check(wb.paint_editor.commit_cells(stamp,"Frost marker"),"paint coated 260"): return
	await until(func() -> bool: return not wb.paint_editor.busy() and settled(),"the edit lands")
	wb._name.text = _label
	if not check(wb.save_setup(),"save named start / "+str(wb.message)): return
	serial = host._microscenario_request_serial
	if not check(wb.load_setup(),"read named start / "+str(wb.message)) or not await opened(serial): return
	check(wb.applied.gen_places == loaded and wb.applied.gen_places.places.catalogue.kinds["salt-coast"].variants.keys() == ["main","a-later"],"named start preserves the catalogue in declaration order")
	serial = host._microscenario_request_serial
	wb.open_places()
	form._process(1.0)
	check(form._thread == null and form._result.is_empty() and form._keeping and form.recipe() == loaded,"reopening the form does not re-plan")
	form._again.button_pressed = true
	if not await until(func() -> bool: return form._shown == form._wanted,"explicit preview"): return
	check(not form.get_ok_button().disabled,"can still request a fresh preview after reopening")
	form._again.button_pressed = false
	form.hide()
	form.confirmed.emit()
	check(host._microscenario_request_serial == serial and wb._name.text == _label,"return leaves the installation and custom save slot alone")
	var live := await plane()
	var at := (40*1152+40)*3
	check(live.size() == 1152*1216*3 and live.decode_u16(at) == 260 and live[at+2] == 82,"fresh preview did not commit over the coated hand edit")
