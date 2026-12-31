extends "res://tests/test_cumulative_mechanical_workbench.gd"

const Doc = preload("res://scripts/workbench_structures_document.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")


func drag(a: Vector2i, b: Vector2i) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		var area: Rect2 = host.view_content_rect()
		event.position = area.position + (Vector2(a if pressed else b)+Vector2.ONE*0.5-host.presentation_camera_origin()) * area.size / Vector2(host.current_view_size)
		bench._world_input(event)


func run() -> void:
	root.size = Vector2i(1280,720)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var start := Setup.fresh(bridge.default_liquid_policy(),Vector2i(512,512))
	start.edits = [[48,64,256,8,7],[48,128,256,8,7]]
	check(Setup.validate(start).is_empty() and not Setup.for_save(start).has("structures"),"legacy start unchanged")
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start,"workbench_water_options":{"workbench_worker_threads":1}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"ordinary Main opens"): finish();return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,"Main initializes"): finish();return
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"authoring canvas installed"): finish();return
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	var lab: Window = controller._panel
	# The headless subwindow backend clamps popup() to its dummy screen.
	if DisplayServer.get_name() == "headless": lab.size = Vector2i(504,644)
	bench._set_view(Vector2.ZERO,Vector2i(384,256))
	await process_frame
	await process_frame
	check(lab.visible and not bench.modal_input_blocked(),"nonmodal Structures Lab")
	lab.show_page("Author")
	lab.arm("Fixed to hull")
	drag(Vector2i(48,64),Vector2i(295,71))
	lab.arm("Join")
	drag(Vector2i(72,66),Vector2i(72,130))
	if not check(lab.draft.joins.size() == 1 and lab.draft.regions.size() == 1 and lab.missing.is_empty(),"World input authored a root and end-to-end join"):
		print("LAB ",lab._notice.text," ",lab.draft," ",host.view_content_rect()," ",host.current_view_size)
		finish();return
	var first: String = lab.selected
	lab._name_field.text = "West tie"
	lab._rename()
	check(lab.selected == first and lab.draft.joins[0].name == "West tie","rename preserves identity")
	check(not bench.applied.has("structures") and bench.applied.edits == start.edits,"no paint leak or implicit Apply")
	check(lab.copy() and lab.paste(Vector2i(128,66)) and lab.selected != first,"copied join gets a new key")
	lab.history(false)
	check(lab.draft.joins.size() == 1,"Undo")
	lab.history(true)
	check(lab.draft.joins.size() == 2,"Redo")
	lab.select("joins",first)
	lab.show_page("Tune")
	lab._fields.bending.enabled.button_pressed = true
	lab._fields.bending.field.value = 0.025
	check(is_equal_approx(lab.draft.joins[0].bending,0.025) and lab._settings.text.contains("×0.025"),"fractional bending remains exact in Tune and Inspect")
	lab._fields.strength.enabled.button_pressed = true
	lab._fields.strength.field.value = 6.0
	lab.arm("Foreground")
	drag(Vector2i(62,90),Vector2i(86,95))
	lab._set_property("material",7)
	lab._physical.button_pressed = true
	check(not lab.draft.foreground[0].has("traversal"),"old foreground stays open")
	lab._traversal.select(2)
	lab._traversal.item_selected.emit(2)
	check(lab.draft.foreground[0].traversal == "drop","drop-through is separate from physical release")
	lab._bond.select(0)
	lab._link()
	check(lab.draft.foreground[0].physical and lab.draft.foreground[0].joins == [first],"load and release independent")
	check(lab.copy() and lab.paste(Vector2i(180,90)) and lab.draft.foreground[1].joins == [lab.draft.joins[2].id] \
		and lab.draft.foreground[1].joins[0] != first,"assembly paste remaps references and offsets endpoints")
	lab.arm("Ladder")
	drag(Vector2i(102,90),Vector2i(108,123))
	check(lab.draft.foreground.size() == 3 and lab.draft.foreground[2].traversal == "ladder","ladder shortcut authors a climbable")
	lab.history(false)
	lab.select("foreground",lab.draft.foreground[1].id)
	check(lab.apply_draft(false),"Apply while paused · "+lab._notice.text)
	if not check(bench.applied.has("structures"),"structure document adopted"): finish();return
	var doc: Dictionary = bench.applied.structures.duplicate(true)
	check(doc.joins[0].strength == 6.0 and doc.joins[2].strength == 6.0,"tuned values copied")
	doc.defaults = {"strength":2.0,"transfer":0.6}
	doc.materials = [{"material":7,"strength":3.0}]
	doc.regions.append({"id":"first","box":[48,128,100,8],"fixed":false,"strength":4.0})
	doc.regions.append({"id":"second","box":[48,128,100,8],"fixed":false,"strength":5.0})
	var cell := Vector2i(72,130)
	var values := Doc.effective(doc,cell,7)
	check(values.strength == 5.0 and values.sources.strength == "second" and values.transfer == 0.6,"last region, then material then map per field")
	check(Doc.effective(doc,cell,7,doc.joins[0]).strength == 6.0,"join overrides region")
	check(doc.foreground[0].traversal == "drop" and doc.foreground[1].traversal == "drop","paste and Apply preserve contact")
	var malformed := doc.duplicate(true)
	malformed.foreground[1].traversal = "unknown"
	check(not Doc.problem(malformed,Vector2i(512,512),Setup._stamp_material).is_empty(),"unknown contact refused")
	malformed = doc.duplicate(true)
	malformed.joins[1].id = first
	check(not Doc.problem(malformed,Vector2i(512,512),Setup._stamp_material).is_empty(),"duplicate reference refused")
	malformed = doc.duplicate(true)
	malformed.foreground[1].joins = ["missing"]
	check(not Doc.problem(malformed,Vector2i(512,512),Setup._stamp_material).is_empty(),"missing bond reference refused")
	malformed = doc.duplicate(true)
	malformed.regions[0].box[2] = 2.5
	check(not Doc.problem(malformed,Vector2i(512,512),Setup._stamp_material).is_empty(),"fractional geometry refused")
	bench._name.text = "lab-"+Crypto.new().generate_random_bytes(6).hex_encode()
	lab.save()
	var loaded := Setup.read_named(bench._name.text)
	check(loaded.get("setup",{}).get("structures",{}) == bench.applied.structures,"normal Save start and reopen · "+lab._notice.text)
	DirAccess.remove_absolute(Setup._path(bench._name.text))
	var map := Maps.read("glasshouse")
	if check(not map.has("error"),"glasshouse import · "+str(map.get("error",""))):
		var layered := Maps.make(map,bridge.default_liquid_policy())
		check(layered.setup.structures == map.structures,"exemplar carries structures")
		var label := "glass-"+Crypto.new().generate_random_bytes(6).hex_encode()
		var error := Layers.write_named(label,layered.setup,{},layered.baseline,layered.document)
		check(error.is_empty(),"four-layer save · "+error)
		var opened := Layers.read_named(label)
		check(opened.get("setup",{}).get("structures",{}) == layered.setup.structures,"four-layer reopen")
		DirAccess.remove_absolute(Setup._path(label))
	lab.show_page("Author")
	lab.arm("Pick")
	for _i: int in 3: await process_frame
	check(lab._front_material.size.y <= 48 and lab._front_material.size.x >= 120,"material selector stays on one line")
	check(lab._links.get_global_rect().end.y < lab.size.y,"front authoring fits at 1280 × 720 · %s / %s / %s" % [lab._links.get_global_rect(),lab.size,root.size])
	await capture("structures-author")
	lab.show_page("Tune")
	for _i: int in 3: await process_frame
	await capture("structures-tune")
	lab.show_page("Inspect")
	lab.select("joins",first)
	for _i: int in 3: await process_frame
	await capture("structures-inspect")
	root.size = Vector2i(1024,600)
	lab.hide()
	controller.open_panel()
	for _i: int in 3: await process_frame
	check(lab.size.x < root.size.x*0.55 and lab.size.y < root.size.y and lab._tool.size.y <= 48,"compact layout leaves the canvas usable at 1024 × 600")
	await capture("structures-small")
	lab.show_page("Advanced")
	for _i: int in 3: await process_frame
	check(controller._segments.size.y <= 48 and controller._workers.size.y <= 48,"advanced scheduling keeps single-line controls")
	await capture("structures-advanced")
	lab._check_links()
	check(lab.missing.is_empty(),"matching witnesses")
	bench.applied.edits.append([72,130,1,1,0])
	lab._check_links()
	check(lab.missing.has(first),"missing Play endpoint warning")
	bench.applied.edits.pop_back()
	lab.show_page("Inspect")
	bench.breakable.want(true)
	if not await until(func() -> bool: return bench.breakable.awake or not controller.fault.is_empty(),"Breakable admission",15000): finish();return
	if not check(controller.active(),"admitted with authored plan · "+controller.fault): finish();return
	lab.select("joins",first)
	lab._fields.strength.field.value = 8.0
	check(lab.apply_draft(true),"temporary Apply on live World · "+lab._notice.text)
	check(controller.structures.doc.joins[0].strength == 8.0 and bench.applied.structures.joins[0].strength == 6.0,"trial and authored settings independent")
	bench._name.text = "trial-"+Crypto.new().generate_random_bytes(6).hex_encode()
	check(bench.save_setup(),"Save start during trial · "+bench.message)
	loaded = Setup.read_named(bench._name.text)
	check(loaded.get("setup",{}).get("structures",{}) == bench.applied.structures,"reopened trial save excludes experiment")
	DirAccess.remove_absolute(Setup._path(bench._name.text))
	check(lab.apply_draft(false),"promote trial on live World · "+lab._notice.text)
	check(bench.applied.structures.joins[0].strength == 8.0,"normal Apply adopts trial")
	lab.break_selected()
	check(not controller.structures.inspect(cell).joins[0].active,"cut releases real native join")
	lab.save()
	loaded = Setup.read_named(bench._name.text)
	check(loaded.get("setup",{}).get("structures",{}) == bench.applied.structures,"reopened applied save excludes live cut")
	DirAccess.remove_absolute(Setup._path(bench._name.text))
	finish()
