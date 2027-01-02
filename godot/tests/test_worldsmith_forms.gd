extends "res://tests/test_worldsmith_marks.gd"
## The shelf moves on and maps do not, until they are told to. --part=paper: forms kept whole, the
## same piece under another name, what differs between two forms and a form mixed from both.
## --part=copies: many linked copies weighed and changed in one step, in the ticked parts, with
## pins, refusals and losses said. --part=run: a run laid again with the parts it was laid with.
const Revisions = preload("res://scripts/worldsmith/revisions.gd")


func exercise() -> bool:
	var part := part_of(["paper","copies","run"])
	if part == "paper": return forms_()
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Forms"): return false
	await opened_()
	return await copies_() if part == "copies" else await parts_()


static func made_(width := 60, drop := 60, mass := 1.0) -> Dictionary:
	var recipe := Mechanisms.fresh("carrier")
	recipe.params.width = width
	recipe.params.drop = drop
	var out: Dictionary = Mechanisms.make(recipe).asset
	for i: int in out.knobs.size(): if out.knobs[i].label == "Load": out = Assembly.tuned(out,{i:mass})
	out.title = "My carrier"
	return Assembly.canonical(out)


static func finished(asset: Dictionary) -> Dictionary:
	var out := asset.duplicate(true)
	for row: Array in out.play.cells: if int(row[4]) == (62 | 5 << 16): row[4] = 62 | 120 << 16
	return Assembly.canonical(out)


func forms_() -> bool:
	var library := Library.new()
	var first := made_()
	check(library.save(first,null).has("path"),"on the shelf")
	var entry := func() -> Dictionary: return library.refresh().filter(func(e: Dictionary) -> bool: return e.kind == "piece" and not e.bundled)[0]
	var id: String = library.id_of(entry.call())
	check(id.begins_with("p") and library.id_of(entry.call()) == id,"a name of its own")
	var second := made_(60,84,3.0)
	check(library.save(second,null,true,"longer").has("path"),"changed")
	var rows: Array = library.forms(id)
	check(rows.size() == 2 and rows.map(func(r: Dictionary) -> int: return r.n) == [1,2] and rows[1].note == "longer","two forms / %s" % [rows])
	check(Assembly.text(library.form(rows[0].digest)) == Assembly.text(first) and Assembly.text(library.form(rows[1].digest)) == Assembly.text(second),"each just as it was")
	library.save(second,null,true)
	check(library.forms(id).size() == 2,"saved again with nothing changed, it is the same form")
	# Another name, the same piece; a duplicate, another one.
	check(library.rename(entry.call(),"My other carrier").has("path") and library.id_of(entry.call()) == id and library.forms(id).size() == 3,"renamed, it is the same piece")
	check(library.source_of({"source":id,"title":"My carrier","digest":""}).get("title","") == "My other carrier","and a copy from before finds it")
	check(library.source_of({"source":"p00","title":"My other carrier","digest":""}).is_empty(),"one of the same name is not it")
	# Read again by another shelf, and a damaged form is not taken for it.
	var again := Library.new()
	again.refresh()
	check(again.forms(id) == library.forms(id) and not again.form(rows[0].digest).is_empty(),"all of it is there the next day")
	var path := Library.KEPT.path_join(rows[0].digest+Library.EXTENSION)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(Assembly.text(second))
	file.close()
	check(again.form(rows[0].digest).is_empty() and again.form("../../x").is_empty() and again.form("").is_empty(),"a form that is not what its name says is not used")
	# The oldest go first, and never one that a map was given.
	library.keep(first,id,"",true)
	for n: int in Library.MOST_FORMS+4: library.keep(made_(60,60+n*4 if n < 30 else 60,1.0+n*0.1),id)
	rows = library.forms(id)
	check(rows.size() <= Library.MOST_FORMS+1 and rows.any(func(r: Dictionary) -> bool: return r.digest == Assembly.digest(first)),"bounded, and the one in use is among them / %d" % rows.size())
	# What differs, in words, and only that.
	check(Revisions.differences(first,first).is_empty(),"nothing differs from itself")
	check(Revisions.differences(first,finished(first)).keys() == ["look"],"a finish alone / %s" % [Revisions.differences(first,finished(first))])
	check(Revisions.differences(first,made_(60,60,3.0)).keys() == ["settings"],"a setting alone / %s" % [Revisions.differences(first,made_(60,60,3.0))])
	check("shape" in Revisions.differences(first,second) and "84 × 146" in Revisions.words(Revisions.differences(first,second)),"another size / "+Revisions.words(Revisions.differences(first,second)))
	var lit := first.duplicate(true)
	lit.lights = Mechanisms.make(Mechanisms.fresh("lamps")).asset.lights.slice(0,1)
	lit.lights[0].at = [20,20]
	lit.rear.scripted.cells.append([0,30,4,4,40])
	lit = Assembly.canonical(finished(lit))
	check(Revisions.differences(first,lit).keys() == ["look","rear","lamps"],"and three at once / %s" % [Revisions.differences(first,lit)])
	for take: Array in [["look"],["rear"],["lamps"],["look","lamps"],["shape"]]:
		var got := Revisions.mixed(first,lit,take)
		if not check(got.has("asset"),"%s / %s" % [take,got.get("error","")]): continue
		var left := Revisions.differences(got.asset,lit).keys()
		check(not left.any(func(k: String) -> bool: return k in take) and Revisions.differences(first,got.asset).keys().all(func(k: String) -> bool: return k in take),"only %s / %s left" % [take,left])
	check(Revisions.mixed(first,second,["settings"]).has("error") and Revisions.mixed(first,second,Revisions.PARTS.keys()).asset == second,"of another size it is taken whole or not at all")
	return failures.is_empty()


func stand(title: String, at: Vector2i, linked := true) -> Dictionary:
	smith.show_page("shelf")
	smith.fill_shelf()
	for i: int in smith._ui.items.item_count: if smith._ui.items.get_item_metadata(i).title == title and smith._ui.items.get_item_metadata(i).kind == "piece": smith._ui.items.select(i)
	smith.linked = linked
	smith.place_entry()
	if not await put_down(at): return {}
	await frames(1)
	return ui.applied.assemblies[-1]


func copies_() -> bool:
	var first := made_()
	smith.library.save(first,null)
	var ids := []
	for n: int in 5:
		var got := await stand("My carrier",Vector2i(60+n*140,60))
		if not check(not got.is_empty() and got.has("link") and got.link.source == smith.library.id_of(smith.library.source_of(got.link)),"copy %d / %s" % [n,smith._note.text]): return false
		ids.append(got.id)
	# The second has a load of its own, the third is drawn in, the fourth is pinned, the fifth has no room below.
	smith.parts_list.turn(ids[1],1,7.0)
	if not await settled_edit("set"): return false
	check(ui.paint_editor.commit_cells(PackedInt32Array([60+2*140+20,62,109]),"Paint"),"drawn in")
	if not await settled_edit("drawn in"): return false
	smith.parts_list.pin([ids[3]],true)
	if not await settled_edit("pinned"): return false
	var low := Groups.rect(row(ids[4]))
	check(ui.paint_editor.commit_cells(PackedInt32Array(range(0,low.size.x).reduce(func(a: Array, x: int) -> Array: return a+[low.position.x+x,low.end.y+6,ROCK],[])),"Paint"),"rock under the last")
	if not await settled_edit("rock"): return false
	var before := whole()
	smith.library.save(finished(made_(60,84,3.0)),null,true)
	check(whole() == before and smith.parts_list.older() == [ids[0],ids[1],ids[2],ids[4]],"the shelf moved on, and the map did not / %s" % [smith.parts_list.older().size()])
	check("pinned" == smith.parts_list.standing(row(ids[3])).state and "Pinned" in smith.parts_list.standing(row(ids[3])).says,"one is pinned / "+smith.parts_list.standing(row(ids[3])).says)
	var page: RefCounted = smith.parts_list.copies()
	page.open()
	var ticked: Array = page.ticked().map(func(r: Dictionary) -> String: return r.id)
	check(ticked == [ids[0],ids[1]],"ticked are those that lose nothing / %s %s" % [ticked.size(),page.ready.map(func(r: Dictionary) -> Array: return [r.says,r.warn])])
	check(page.ready.any(func(r: Dictionary) -> bool: return r.id == ids[2] and "drawn in it" in r.warn) and not page.ready.any(func(r: Dictionary) -> bool: return r.id == ids[4]),"one would lose what was drawn, one has no room")
	check(whole() == before,"and looking changes nothing")
	var steps: int = ui.paint_editor._undo_stack.size()
	check(page.go(),"both / "+smith._note.text)
	if not await settled_edit("both"): return false
	var load_ := func(id: String) -> float: return ui.applied.structures.foreground.filter(func(f: Dictionary) -> bool: return f.id in row(id).hung)[0].get("mass",1.0)
	check(ui.paint_editor._undo_stack.size() == steps+1 and load_.call(ids[0]) == 3.0 and load_.call(ids[1]) == 7.0 and load_.call(ids[2]) == 1.0,"one step: the new load, its own load, and the one left as it was / %s %s %s" % [load_.call(ids[0]),load_.call(ids[1]),load_.call(ids[2])])
	check(ids.map(func(i: String) -> int: return row(i).area[3]) == [first.size[1]+24,first.size[1]+24,first.size[1],first.size[1],first.size[1]] and ui.applied.assemblies.size() == 5 and ui.applied.structures.foreground.size() == 5,"two are longer, and all are there once")
	var after := whole()
	ui.paint_editor.undo()
	if not await settled_edit("undone"): return false
	check(whole() == before,"one Undo takes both back")
	ui.paint_editor.redo()
	if not await settled_edit("redone"): return false
	check(whole() == after,"one Redo")
	# Only the finish, of the next form. What was not taken is known, and is not asked about again.
	var third := finished(made_(60,84,9.0))
	for box: Array in third.play.cells: if int(box[4]) == (62 | 6 << 16): box[4] = 62 | 121 << 16
	third = Assembly.canonical(third)
	smith.library.save(third,null,true)
	page.take.assign(["look"])
	page.refresh()
	check(page.ready.any(func(r: Dictionary) -> bool: return r.id == ids[0]),"the finish alone can be had")
	for r: Dictionary in page.ready: page.tick(r.id,r.id == ids[0])
	check(page.go(),"only that / "+smith._note.text)
	if not await settled_edit("finish"): return false
	check(load_.call(ids[0]) == 3.0 and row(ids[0]).link.kept.keys() == ["settings"] and ids[0] not in smith.parts_list.older(),"its load is the one it had / %s %s" % [load_.call(ids[0]),row(ids[0]).link.get("kept")])
	check("settings of form 2" in smith.parts_list.standing(row(ids[0])).says,"and it says so / "+smith.parts_list.standing(row(ids[0])).says)
	check(planes.image("play").get_data().count(121) > 0,"in the new finish")
	# Back to the first form, by name.
	smith.parts_list.choose([ids[0]])
	check(smith.parts_list.update(Assembly.digest(first)),"an earlier form / "+smith._note.text)
	smith._process(0.01)
	check(smith.place_now(),"back / "+smith._note.text)
	if not await settled_edit("back"): return false
	check(row(ids[0]).area[3] == first.size[1] and row(ids[0]).link.digest == Assembly.digest(first),"as it was at first")
	# The piece leaves the shelf: nothing on the map is lost, and its form is still here.
	check(smith.library.remove(smith.library.source_of(row(ids[1]).link)).is_empty(),"off the shelf")
	smith.library.refresh()
	check(smith.parts_list.standing(row(ids[1])).state == "gone" and "Its form is kept here" in smith.parts_list.standing(row(ids[1])).says and smith.parts_list.older().is_empty(),"orphans are named, and not asked about / "+smith.parts_list.standing(row(ids[1])).says)
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "FormsKept"
	var rows: Array = ui.applied.assemblies.duplicate(true)
	check(ui.save_setup(),"saved / "+str(ui.message))
	if not await open(preload("res://scripts/depth/workbench_layer_document.gd").read_named("FormsKept"),"FormsKept"): return false
	check(ui.applied.assemblies == rows and row(ids[3]).link.pinned,"reopened with every link, and the pin")
	return failures.is_empty()


func parts_() -> bool:
	# A family of one's own: the girders, kept under one's own names so they can change.
	for asset: Dictionary in shelf("girder"):
		var own: Dictionary = asset.duplicate(true)
		own.title = "Own "+asset.title.to_lower()
		for socket: Dictionary in own.sockets: if socket.get("family","") == "girder": socket.family = "own"
		smith.library.save(Assembly.canonical(own),null)
	smith.library.refresh()
	var all: Array = smith.library.entries.filter(func(e: Dictionary) -> bool: return e.kind == "piece" and "own" in e.get("families",[]))
	var lengths := all.filter(func(e: Dictionary) -> bool: return Assembly.roles(Library.read(e.path).asset).get("own","") == "run") as Array
	if not check(lengths.size() > 0,"a family of %d" % all.size()): return false
	smith.take_in_hand(Library.read(lengths[0].path).asset)
	smith.layout.choose("run")
	smith.policy.any_support = true
	draw(between(Vector2i(80,200),Vector2i(520,200)))
	smith._process(0.01)
	check(smith.place_now(),"laid / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settled_edit("laid"): return false
	var run: Dictionary = ui.applied.assemblies.filter(func(r: Dictionary) -> bool: return r.get("recipe",{}).get("kind","") == "run")[0]
	check(run.recipe.modules.size() > 0 and run.recipe.modules.values().all(func(d: String) -> bool: return not smith.library.form(d).is_empty()),"it knows the form of every part, and each is kept / %s" % [run.recipe.modules.keys()])
	var drawn_ := cells()
	# One of the parts is changed on the shelf.
	var title: String = run.recipe.modules.keys().filter(func(t: String) -> bool: return lengths.any(func(e: Dictionary) -> bool: return e.title == t))[0]
	var entry: Dictionary = lengths.filter(func(e: Dictionary) -> bool: return e.title == title)[0]
	var next: Dictionary = Library.read(entry.path).asset
	for box: Array in next.play.cells: box[4] = 62 | 121 << 16
	smith.library.save(Assembly.canonical(next),null,true)
	smith.parts_list.choose([run.id])
	check(smith.parts_list.rework(),"taken up / "+smith._note.text)
	check(smith.layout.behind == [title] and "newer form" in smith.layout._ui.told.text and smith.layout._ui.renew.visible,"laid as it was, and it says there is a newer / "+smith.layout._ui.told.text)
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("as it was"): return false
	check(cells() == drawn_,"and it is as it was, cell for cell")
	smith.parts_list.choose([run.id])
	smith.parts_list.rework()
	smith.layout.renew()
	smith._process(0.01)
	check(smith.layout.behind.is_empty() and smith.place_now(),"with the new parts, when asked / "+smith._note.text)
	if not await settled_edit("renewed"): return false
	check(cells() != drawn_ and row(run.id).recipe.modules[title] == Assembly.digest(Assembly.canonical(next)),"changed, and it knows with what")
	return failures.is_empty()
