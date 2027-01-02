extends "res://tests/test_worldsmith_freeform.gd"
## The shelf as a library. --part=paper: what every piece says of itself, every palette on every
## piece. --part=hand: filters, a palette in hand, a placed piece restyled and taken up again.
const Palettes = preload("res://scripts/worldsmith/palettes.gd")


func exercise() -> bool:
	if part_of(["paper","hand"]) == "paper": return paper()
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[40,40,944,496,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Library"): return false
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(3)
	return await hand_()


func paper() -> bool:
	var all := []
	for file: String in DirAccess.get_files_at("res://data/assemblies"): if file.ends_with(Library.EXTENSION): all.append(Library.read("res://data/assemblies/"+file).asset)
	check(all.size() > 70,"the shelf / %d" % all.size())
	for asset: Dictionary in all:
		var facts := Assembly.facts(asset)
		check(facts.scale in ["small","medium","large"] and not facts.does.is_empty(),"%s says what it is / %s" % [asset.title,facts])
	var named := func(title: String) -> Dictionary: return Assembly.facts(all.filter(func(a: Dictionary) -> bool: return a.title == title)[0])
	check("is laid in runs" in named.call("Water main").does and "carries water" in named.call("Water main").does and named.call("Water main").made == ["steel"],"a main / %s" % [named.call("Water main")])
	check("lights" in named.call("Cage lamp").does and "is mounted" in named.call("Cage lamp").does and "only looks" in named.call("Cage lamp").does,"a lamp")
	check("wood" in named.call("Limb").made and "is solid" in named.call("Limb").does,"a limb")
	for name_: String in Palettes.bundled():
		var palette: Dictionary = Palettes.bundled()[name_]
		if not check(Palettes.problem(palette).is_empty(),"palette %s / %s" % [name_,Palettes.problem(palette)]): continue
		var used := 0
		for asset: Dictionary in all:
			var swaps := Palettes.swaps_for(asset,palette)
			if swaps.is_empty(): continue
			used += 1
			var rows := Palettes.changes(asset,swaps)
			check(rows.size() == swaps.size() and rows.all(func(r: Dictionary) -> bool: return r.stock == ((r.from & 65535) != (r.to & 65535))),"%s on %s tells looks from stock" % [name_,asset.title])
			var made := Assembly.repainted(asset,swaps)
			check(Assembly.problem(made).is_empty(),"%s on %s is sound / %s" % [name_,asset.title,Assembly.problem(made)])
			for join: Dictionary in made.structures.joins:
				var has := 0
				for box: Array in made.play.cells: if Assembly.rect(box).has_point(Structures.point(join.b)): has = CyberMaterialFinish.material_of(int(box[4]))
				check(has == int(join.mb),"its ties are made for what they hold")
		check(used > 0,"%s has something to paint / %d" % [name_,used])
	# Looks alone never change the stock.
	check(Palettes.changes(all[0],{}).is_empty(),"no swap, no change")
	var limb: Dictionary = all.filter(func(a: Dictionary) -> bool: return a.title == "Limb")[0]
	var stone := Assembly.repainted(limb,Palettes.swaps_for(limb,Palettes.bundled()["Turned to stone"]))
	check(stone.sockets.all(func(s: Dictionary) -> bool: return s.stock == "stone") and Assembly.misfit(stone.sockets[0],limb.sockets[1]) == "stone does not join wood","stone joins stone / %s" % [stone.sockets.map(func(s: Dictionary) -> String: return s.stock)])
	# A tie never holds on to water.
	var carrier: Dictionary = preload("res://scripts/worldsmith/mechanisms.gd").make(preload("res://scripts/worldsmith/mechanisms.gd").fresh("carrier")).asset
	var wet := {}
	for row: Array in Assembly.stocks(carrier): if row[0] == "play": wet["play:%d" % row[1]] = 3
	check("does not stay put" in Palettes.stop(carrier,wet),"a tie on water is refused / "+Palettes.stop(carrier,wet))
	for bad: Variant in [{"map":{"62:5":"9999:0"}},{"map":{"x":"62:5"}},{"map":{"62:5":"46:*"}},{}]: check(not Palettes.problem(bad).is_empty(),"refused palette %s" % [bad])
	return failures.is_empty()


func hold(title: String) -> void:
	smith.show_page("shelf")
	smith.take_in_hand(Library.read(smith.library.entries.filter(func(e: Dictionary) -> bool: return e.title == title)[0].path).asset)


func sweep(path: Array) -> void:
	press(path[0],true)
	for p: Vector2i in path.slice(1): move(p)
	press(path[-1],false)


func titles() -> Array: return range(smith._ui.items.item_count).map(func(i: int) -> String: return smith._ui.items.get_item_metadata(i).title)


func hand_() -> bool:
	hold("Water main")
	smith.layout._ui.run.pressed.emit()
	smith.layout.ends = false
	sweep([Vector2i(100,100),Vector2i(300,100),Vector2i(420,100)])
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("laid"): return false
	await frames(2)
	var run_: Dictionary = ui.applied.assemblies[0]
	# What fits it, what it is made of, what it does.
	smith.show_page("shelf")
	var whole_shelf: int = titles().size()
	smith._ui.fits.select(1)
	smith._list()
	var fit := titles()
	check(fit.size() > 4 and "Main bend" in fit and "Root passage" not in fit and "Deck length" not in fit,"only what fits its open ends / %s" % [fit])
	smith._ui.fits.select(0)
	smith._ui.made.select(smith.MADE.find("wood")+1)
	smith._list()
	check("Limb" in titles() and "Water main" not in titles() and titles().size() < whole_shelf,"made of wood / %d of %d" % [titles().size(),whole_shelf])
	smith._ui.does.select(smith.DOES.find("is laid in runs")+1)
	smith._list()
	check("Limb" in titles() and "Limb bend" not in titles(),"and laid in runs / %s" % [titles()])
	smith._ui.made.select(0)
	smith._ui.does.select(0)
	smith._list()
	smith._ui.items.select(0)
	smith._describe_entry()
	check(smith._ui.preview.texture != null and smith._ui.inks.get_child_count() > 0,"it shows the piece and its paints")
	# The run restyled where it stands.
	smith.parts_list.choose([run_.id])
	var placed := whole()
	check(smith.parts_list.restyle() and whole() == placed,"in hand where it stands / "+smith._note.text)
	check(smith.use_palette("Teal works") or smith.use_palette("Scorched steel"),"a palette / "+smith._note.text)
	check(smith.use_palette("Scorched steel") and "only in look" in smith._ui.painted.text and "another stock" not in smith._ui.painted.text,"scorched is a look / "+smith._ui.painted.text)
	smith._process(0.01)
	check(whole() == placed and smith.found.conflicts.is_empty() and smith.place_now(),"seen first, then taken / %s" % [smith.found.conflicts.slice(0,2)])
	if not await settled_edit("restyled"): return false
	await frames(2)
	var now: Dictionary = ui.applied.assemblies[0]
	var styled := whole()
	check(now.id == run_.id and styled.images.play != placed.images.play,"the same run in other paint")
	var stock := func(raw: PackedByteArray) -> PackedByteArray:
		var out := raw.duplicate()
		for i: int in range(2,out.size(),3): out[i] = 0
		return out
	check(stock.call(styled.images.play) == stock.call(placed.images.play),"and not one cell of another stock")
	ui.paint_editor.undo()
	if not await settled_edit("undo"): return false
	check(whole() == placed,"one Undo")
	ui.paint_editor.redo()
	if not await settled_edit("redo"): return false
	# Taken up again it comes in its own paint.
	smith.parts_list.choose([run_.id])
	check(smith.parts_list.rework(),"taken up / "+smith._note.text)
	smith._process(0.01)
	check(smith.layout.changes().added.is_empty(),"as it stands")
	smith.place_now()
	if not await settled_edit("again"): return false
	check(whole().images.play == styled.images.play,"laid again, in its paint")
	# A stroke restyled, with a hand's work in it, still knows which is which.
	smith.show_page("brush")
	smith.brushes.choose("roots")
	sweep(range(0,21).map(func(i: int) -> Vector2i: return Vector2i(120+i*16,300)))
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("stroke"): return false
	await frames(2)
	var root_: Dictionary = ui.applied.assemblies[-1]
	var box := Groups.rect(root_)
	var raw := Groups.mask(root_,"play")
	var n: int = range(raw.size()/2,raw.size()).filter(func(i: int) -> bool: return raw[i] != 0)[0]
	check(ui.paint_editor.commit_cells(PackedInt32Array([box.position.x+n%box.size.x,box.position.y+n/box.size.x,62]),"Paint"),"a nail")
	if not await settled_edit("a nail"): return false
	smith.parts_list.choose([root_.id])
	smith.parts_list.restyle()
	check(smith.use_palette("Silvered wood"),"silvered / "+smith._note.text)
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("silvered"): return false
	await frames(2)
	smith.parts_list.choose([root_.id])
	check(smith.parts_list.rework() and smith.brushes._old.hand == 1,"it finds one cell changed by hand, not all of them / %s" % smith.brushes._old.get("hand"))
	check(smith.brushes.made.has("asset") and Assembly.stocks(smith.piece).any(func(r: Array) -> bool: return r[1] == (46 | 11 << 16) and r[2] > 200) and not Assembly.stocks(smith.piece).any(func(r: Array) -> bool: return r[1] == (46 | 3 << 16)),"and grows in silver / %s" % [Assembly.stocks(smith.piece).slice(0,4)])
	smith.brushes.clear()
	# What is in hand can be kept as it is.
	hold("Girder length")
	check(smith.use_palette("Bone and hazard") and smith.shelve_as(smith.piece.duplicate(true),"Bone girder"),"shelved / "+smith._note.text)
	var kept := Library.read(smith.library.path_of("Bone girder"))
	check(kept.has("asset") and Assembly.stocks(kept.asset).any(func(r: Array) -> bool: return r[1] == (63 | 20 << 16)),"in its new paint")
	smith.library.keep_palette("Mine",smith.palette_now())
	check(Library.new().palettes().has("Mine") and Palettes.problem(Library.new().palettes().Mine).is_empty(),"and its palette too")
	return failures.is_empty()
