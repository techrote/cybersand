extends SceneTree

# GEN Places in the ordinary Workbench: a generated stretch installs as four editable layers, stands still when it runs,
# keeps a hand edit through Save and Load, meets its neighbour cell for cell and never generates over a saved map.
const Places = preload("res://scripts/gen_places.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const WEST := "3121e56a41d422472c03124a790256be61853dba25a4455e8a2fa73ed88d5006"
var checks := 0
var failures: Array[String] = []
var host: Node
var wb: Control

func _initialize() -> void: run.call_deferred()

func check(value: bool, what: String) -> bool:
	checks += 1
	if not value:
		failures.append(what)
		push_error(what)
	return value

func until(ready: Callable, what: String, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while not ready.call():
		if Time.get_ticks_msec() > end: return check(false,"timed out: %s / %s" % [what,str(wb.message) if wb != null else ""])
		await process_frame
	return true

func settled() -> bool: return host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting

func opened(serial: int) -> bool:
	return await until(func() -> bool: return host._microscenario_request_serial != serial and settled(),"the map opens")

func run() -> void:
	values()
	await workbench()
	print("GEN_PLACES ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

func column(cells: PackedByteArray, width: int, x: int) -> PackedByteArray:
	var out := PackedByteArray()
	for y: int in Places.HEIGHT: out.append_array(cells.slice((y*width+x)*3,(y*width+x)*3+3))
	return out

func values() -> void:
	if not check(Places.available(),"the native library offers GEN Places"): return
	check(not Places.problem({}).is_empty() and not Places.problem({"schema":4}).is_empty(),"other recipes are refused")
	var odd := Places.recipe(5,0,1000)
	check("64" in Places.problem(odd),"a canvas that is no multiple of 64 is refused")
	check(Places.generate(Places.recipe(5,0,1024,{"relief":7.0})).has("error"),"the planner refuses what is out of range")
	var ids := {}
	for row: Array in Places.EXAMPLES+Places.OWN_EXAMPLES:
		var value := Places.example(row[0])
		check(Places.problem(value).is_empty(),"example "+row[0])
		ids[Places.label(value)] = true
	check(ids.size() == Places.EXAMPLES.size()+Places.OWN_EXAMPLES.size(),"every example saves under its own name")
	var round_trip: Dictionary = JSON.parse_string(JSON.stringify(Places.recipe(77,1024)))
	check(Places.canonical(round_trip) == Places.recipe(77,1024) and Places.label(round_trip) == "places-77-e1024","a recipe survives JSON")
	# What an author settles about one district is what stands there; the seed still decides the rest.
	var asked := Places.recipe(5,0,2048,{"districts":{"1":{"family":"power","form":"mountain","era":"civic"}}})
	var given := Places.generate(asked)
	if check(not given.has("error"),"a settled district generates / "+str(given.get("error",""))):
		var row: Array = given.districts.filter(func(d: Dictionary) -> bool: return int(d.index) == 1)
		check(row.size() == 1 and row[0].family == "power" and row[0].form == "mountain" and row[0].era == "civic","district 1 is what was asked for / "+str(row))
	check(Places.canonical(JSON.parse_string(JSON.stringify(asked))) == asked,"settled districts survive JSON")
	check(Places.generate(Places.recipe(5,0,1024,{"districts":{"1":{"form":"mountain"}}})).has("error"),"a form without its family is refused")
	check(Places.generate(Places.recipe(5,0,1024,{"districts":{"1":{"family":"castle"}}})).has("error"),"an unknown family is refused")
	# What the form lists is what the native catalogue has, name for name.
	var known: Dictionary = Places.places_catalogue()
	if check(known.get("ok",false) and known.modules.size() > 30 and known.landforms.size() == 12,"the catalogue describes itself / "+str(known.get("error",""))):
		for row: Array in Places.FAMILIES: check(known.kinds.has(row[0]) and known.kinds[row[0]].variants.keys() == row[3].map(func(v: Array) -> String: return v[0]),"the form and the catalogue agree on "+row[0])
		check(known.modules.hold.set.height.least == 50 and known.modules.hold.on == ["ground","deck"],"a module says what can be set and where it stands")
	# An author's own kind of place, module, style and service live in the recipe and nowhere else.
	var own := Places.example("salt-coast")
	check(Places.places_catalogue(own.places.catalogue).kinds.has("salt-coast") and not Places.places_catalogue().kinds.has("salt-coast"),"a document adds a kind to its own catalogue only")
	check("unknown module `crane`" in str(Places.places_catalogue({"kinds":{"a":{"landform":"plain","variants":{"b":{"rules":[{"module":"crane","on":"ground"}]}}}}}).get("error","")),"a mistake is named")
	own.places.width = 1024
	var coast := Places.generate(JSON.parse_string(JSON.stringify(own)))
	if check(not coast.has("error"),"a kind only the recipe knows generates / "+str(coast.get("error",""))):
		check(coast.districts.any(func(d: Dictionary) -> bool: return d.family == "salt-coast"),"and stands on the canvas")
		check(int(coast.planner) == int(known.version),"the result says which planner laid it out")
		check(Places.views(coast.districts,coast.x,coast.extent).any(func(row: Array) -> bool: return "Salt" in row[0]),"and has views of its own")
	# A part of a place in an ordinary recipe, and one of GEN's own modules in a place.
	var generator: Object = ClassDB.instantiate(&"CyberWorldGenerator")
	check(generator.configure({"schema":1,"seed":5,"candidate":"district_grammar","modules":[{"id":"crane","module":"place_tower_crane","bounds":[0,0,256,256]}]}).get("ok",false),"a crane stands in an ordinary GEN recipe")
	var mixed := Places.recipe(5,0,1024,{"families":{"yard":1.0},"catalogue":{"kinds":{"yard":{"landform":"plain","variants":{"a":{"rules":[{"id":"mast","module":"gen","on":"ground","take":"pack","width":120,"set":{"name":"lattice_tower","height":150}}]}}}}}})
	check(generator.configure(mixed).get("ok",false) and generator.get_places_parts().any(func(p: Dictionary) -> bool: return p.id == "mast"),"GEN's own module is a part of a place")
	# Two stretches that overlap agree there, so two that touch meet without a seam.
	var west := Places.generate(Places.recipe(77,0,1024))
	var both := Places.generate(Places.recipe(77,512,1024))
	if not check(not west.has("error") and not both.has("error"),"two stretches generate"): return
	# The same bytes on Windows and Linux. A change here changes every saved recipe: raise kPlacesVersion with it.
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	# Taken over the older two-byte form, which every material here still fits, so it also proves that widening moved nothing.
	var narrow := PackedByteArray()
	narrow.resize(west.play.size()/3*2)
	for i: int in west.play.size()/3:
		if west.play[i*3+1] != 0: failures.append("the shipped kinds use only stock below 256")
		narrow[i*2] = west.play[i*3]
		narrow[i*2+1] = west.play[i*3+2]
	hash.update(narrow)
	check(hash.finish().hex_encode() == WEST,"the first stretch of seed 77 has changed")
	for x: int in [512,700,1023]: check(column(west.play,1024,x) == column(both.play,1024,x-512),"column %d differs between two canvases" % x)
	# What GEN could already do still lands on the plan, and only there.
	var composed := Places.recipe(77,0,1024)
	composed["overrides"] = [{"id":"slab","bounds":[600,500,64,32],"material":118}]
	composed["paths"] = [{"id":"cut","points":[[100,700],[400,700]],"width":10}]
	var result := Places.generate(composed)
	if check(not result.has("error") and result.composed_cells > 0,"composition over a plan / "+str(result.get("error",""))):
		check(result.play.decode_u16((510*1024+620)*3) == 118 and result.play.decode_u16((700*1024+200)*3) == 0,"the override and the path show")
		check(column(result.play,1024,900) == column(west.play,1024,900),"untouched columns keep their looks")

func workbench() -> void:
	root.size = Vector2i(1280,800)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool: return host.shared_workbench != null,"the Workbench"): return
	wb = host.shared_workbench
	if not await until(settled,"the first canvas"): return
	if not host.paused: wb.toggle_pause()
	await until(func() -> bool: return host.paused and settled(),"pause")
	wb.open_places()
	var form: Window = wb.places
	form.fill(Places.recipe(204,1024,2048))
	if not await until(func() -> bool: return not form.get_ok_button().disabled,"a preview"): return
	check(Places.FAMILIES.any(func(row: Array) -> bool: return row[1]+":" in form._said.text),"the preview says what is there / "+form._said.text)
	# Settle one district from the row above the picture.
	var pickers: Array = form._choices.find_children("*","OptionButton",true,false)
	if check(pickers.size() >= 3,"districts can be settled from the form"):
		pickers[0].select(4)
		pickers[0].item_selected.emit(4)
		var held: Dictionary = form.recipe().places.get("districts",{})
		check(held.size() == 1 and held.values()[0] == {"family":Places.FAMILIES[3][0]},"the choice is in the recipe / "+str(held))
		await until(func() -> bool: return not form.get_ok_button().disabled,"a preview of the choice")
		check(Places.FAMILIES[3][1]+":" in form._said.text,"the choice shows / "+form._said.text)
		form._settled = {}
		form._changed()
		if not await until(func() -> bool: return not form.get_ok_button().disabled,"the seed's own again"): return
	var serial: int = host._microscenario_request_serial
	form.hide()
	form.confirmed.emit()
	if not await opened(serial): return
	var name_: String = wb._name.text
	check(name_ == "places-204%s-e1024" % name_.trim_prefix("places-204").trim_suffix("-e1024"),"named after seed and place / "+name_)
	var asked_for: Dictionary = Places.canonical(form.recipe())
	asked_for.places["planner"] = Places.PLANNER
	check(wb.applied.gen_places == asked_for and Setup.extent_of(wb.applied) == Vector2i(2048,1024),"the start remembers its recipe")
	check(Places.next_view(wb) and "Whole" in str(wb.message),"the first view shows everything / "+str(wb.message))
	check(Places._seen.rows.size() >= 3 and Places._seen.rows.all(func(row: Array) -> bool: return Rect2i(0,0,2048,1024).encloses(row[1])),"every view lies on the canvas")
	check(Places.next_view(wb) and "wide" in str(wb.message),"then a district / "+str(wb.message))
	var made: PackedByteArray = wb._material_baseline.cells
	for id: String in ["scripted","effects","background"]:
		var count: int = Document.plane(wb.strata.document(),id).rectangles.size()
		check(count > 100 and count <= Document.MAX_RECTANGLES,"%s holds %d rectangles" % [id,count])
	# Left running it stays as drawn: water stands in what was built for it and nothing loose falls.
	var tick: int = host.latest_snapshot.tick_index
	wb.toggle_pause()
	await until(func() -> bool: return host.latest_snapshot.tick_index >= tick+240,"240 turns",120.0)
	wb.toggle_pause()
	await until(func() -> bool: return host.paused and settled(),"pause again")
	check(not host.simulation_worker.has_failed(),"the World is healthy")
	var before: Dictionary = wb.request_flatten()
	if not check(before.get("status") != "refused","flatten / "+str(before)): return
	await until(func() -> bool: return not wb.is_flatten_pending(),"flatten")
	var stood: PackedByteArray = wb._material_baseline.cells
	var moved := 0
	var solid := 0
	var kinds := {}             # from > to: how many, and the first of them
	for i: int in range(0,made.size(),3):
		var was := made.decode_u16(i)
		var is_now := stood.decode_u16(i)
		if was == is_now: continue
		moved += 1
		if was != Setup.WATER and is_now != Setup.WATER: solid += 1
		var kind := "%d>%d" % [was,is_now]
		if not kinds.has(kind): kinds[kind] = [0,Vector2i((i/3)%2048,(i/3)/2048)]
		kinds[kind][0] += 1
	check(solid == 0,"%d solid cells changed by themselves / %s" % [solid,kinds])
	check(moved < 1200,"%d cells of water moved in 240 turns / %s" % [moved,kinds])
	# A hand edit on Play and one behind it, saved, reopened, and offered again instead of a fresh map.
	var at := Vector2i(1000,900)
	var stamp := PackedInt32Array()
	for y: int in 8: for x: int in 12: stamp.append_array([at.x+x,at.y+y,118])
	check(wb.paint_editor.commit_cells(stamp,"Gold patch"),"a hand edit on Play / "+str(wb.message))
	await until(func() -> bool: return not wb.paint_editor.busy() and settled(),"the edit lands")
	wb.strata.select_layer("scripted")
	check(wb.strata.edit_cells("scripted",PackedInt32Array([1000,100,118,1001,100,118])),"a hand edit on a rear layer / "+str(wb.message))
	wb.strata.select_layer("play")
	check(wb.save_setup(),"save / "+str(wb.message))
	form.fill(Places.recipe(204,1024,2048))
	check(form.get_ok_button().text == "Open your saved map" and not form.get_ok_button().disabled,"the saved map is offered first")
	form.step(1)
	check(form.recipe().places.x == 3072 and form.get_ok_button().text != "Open your saved map","the next stretch is new")
	form.step(-1)
	serial = host._microscenario_request_serial
	form.confirmed.emit()
	if not await opened(serial): return
	check(wb.applied.has("gen_places"),"the recipe came back")
	var again: PackedByteArray = await plane()
	check(again.decode_u16((at.y*2048+at.x)*3) == 118,"the Play edit came back")
	check(wb.strata.layer_owner.material_at("scripted",Vector2i(1000,100)) == 118,"the rear edit came back")
	var other := 0
	for i: int in range(0,again.size(),3): if again.decode_u16(i) != stood.decode_u16(i): other += 1
	check(other > 0 and other < 600,"nothing else was generated again: %d cells differ" % other)
	await save_ownership(form,name_,at)

func save_ownership(form: Window, original: String, mark: Vector2i) -> void:
	var original_path := Setup._path(original)
	check(wb.save_setup(),"ordinary Save still works on a deliberately opened Place")
	var original_hash := FileAccess.get_sha256(original_path)
	wb.open_places()
	form._again.button_pressed = true
	if not await until(func() -> bool: return not form.get_ok_button().disabled,"fresh preview of the same Place"): return
	var serial: int = host._microscenario_request_serial
	form.hide()
	form.confirmed.emit()
	if not await opened(serial): return
	var fresh: String = wb._name.text
	check(fresh != original and not FileAccess.file_exists(Setup._path(fresh)),"regeneration suggests an unused name")
	wb._name.text = original
	check(not wb.save_setup(),"a fresh Place cannot save over the painted original")
	check(FileAccess.get_sha256(original_path) == original_hash,"blocked save leaves the original byte-identical")
	wb._name.text = fresh
	check(wb.save_setup(),"ordinary Save creates the fresh copy")
	check(FileAccess.get_sha256(original_path) == original_hash,"saving the fresh copy leaves the original byte-identical")
	serial = host._microscenario_request_serial
	check(wb.load_setup(),"the copy can be opened independently")
	if not await opened(serial): return
	var copied: PackedByteArray = await plane()
	if copied.is_empty(): return
	check(copied.decode_u16((mark.y*2048+mark.x)*3) != 118,"the regenerated copy does not contain the original hand edit")
	var unrelated := Places.recipe(205,1024,2048)
	var name_ := Places.label(unrelated)
	var other_start := Setup.fresh(wb.session_policy(),Vector2i(1024,1024))
	check(Setup.write_named(name_,other_start).is_empty(),"put an unrelated authored start at another Place's suggested name")
	form.fill(unrelated)
	check(not form._saved,"an unrelated same-name start is not offered by GEN Places")
	wb._name.text = name_
	check(not wb.load_setup(unrelated),"recipe-specific Open rechecks the file before installing")
	serial = host._microscenario_request_serial
	check(wb.load_setup(),"the unrelated start is still available through ordinary Load")
	await opened(serial)

func plane() -> PackedByteArray:
	var asked: Dictionary = wb.request_flatten()
	if not check(asked.get("status") != "refused","read the plane / "+str(asked)): return PackedByteArray()
	await until(func() -> bool: return not wb.is_flatten_pending(),"read the plane")
	return wb._material_baseline.cells
