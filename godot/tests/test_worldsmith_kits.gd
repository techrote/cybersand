extends "res://tests/test_worldsmith_region.gd"
## Fitting and measuring. --part=paper: runs that close to the cell between two ends, and say so
## when they cannot; pipes that cross; kits whose numbers change the parts that follow them and no
## others; forms of two sizes taken in part where they can be lined up, and refused where not.
## --part=hand: between two ends with the pointer; a kit placed, given other numbers where it
## stands, linked and updated with its own numbers kept; a group made into a kit; a piece pulled.
const Kits = preload("res://scripts/worldsmith/kits.gd")
const Revisions = preload("res://scripts/worldsmith/revisions.gd")


func exercise() -> bool:
	if part_of(["paper","hand"]) == "paper": return in_numbers()
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,640)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,640,ROCK],[24,24,976,592,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Kits"): return false
	await opened_()
	return await on_the_map()


static func piece_(name_: String) -> Dictionary: return preload("res://scripts/worldsmith/library.gd").read("res://data/assemblies/%s.assembly.json" % name_.trim_prefix("bundled:"))


func in_numbers() -> bool:
	# The main has lengths of 8, 24 and 48, and a bend: what eight divides closes, and nothing else.
	var main: Array = ["water-main","water-main-short","main-coupling","main-bend","main-tee","main-cap","water-main-strapped"].map(func(n: String) -> Dictionary: return piece_(n).asset)
	var kit := Runs.new("main",main)
	var closed := 0
	var open_ := 0
	for far: int in range(40,140):
		var a := {"at":[100,100],"facing":"right"}
		var b := {"at":[100+far+1,100],"facing":"left"}
		var got := kit.between(a,b)
		if far%8 == 0:
			if got.is_empty(): open_ += 1
			else:
				var sum := 0
				for part: Dictionary in got[0].laid.parts: sum += int(part.asset.size[0])
				if sum == far: closed += 1
		elif not got.is_empty(): open_ += 1
	check(closed == 13 and open_ == 0,"straight on: it closes just where its lengths come out even / %d %d" % [closed,open_])
	var tries := 0
	for to: Array in [[[260,240],"left"],[[340,20],"left"],[[220,260],"up"],[[20,220],"right"]]:
		var b := {"at":to[0],"facing":to[1]}
		for dx: int in 8:
			for dy: int in 8:
				b.at = [to[0][0]+dx,to[0][1]+dy]
				for way: Dictionary in kit.between({"at":[100,100],"facing":"right"},b,{},2):
					tries += 1
					var made := Runs.joined("x",way.laid)
					var end: Vector2i = way.laid.open[-1].at
					if not check(made.has("asset") and end == Vector2i(b.at[0],b.at[1])+Assembly.step(b.facing),"every way it offers ends at the socket / %s %s" % [end,b]): return false
	check(tries >= 4,"round corners too / %d ways" % tries)
	var r := Runs.recipe("main",kit.between({"at":[100,100],"facing":"right"},{"at":[261,100],"facing":"left"})[0].laid,{"exact":true,"from":{"at":[100,100],"facing":"right"},"ends":false},Vector2i(101,89))
	check(Runs.again(r,Vector2i(101,89)).options.exact and Runs.recipe_problem(r).is_empty(),"and a kept one remembers that it has to")
	# Two legs across each other become one way, with one place where they meet.
	var cross := Net.fresh()
	cross.nodes = {"n1":{"at":[0,100],"as":"open"},"n2":{"at":[300,100],"as":"open"},"n3":{"at":[150,0],"as":"open"},"n4":{"at":[150,220],"as":"cap"}}
	cross.legs = [{"id":"l1","a":"n1","b":"n2","fit":[{"id":"f1","as":"valve","t":0.9}]},{"id":"l2","a":"n3","b":"n4","fit":[]}]
	var met := Net.crossed(cross)
	check(met.met == 1 and met.recipe.legs.size() == 4 and met.recipe.nodes.size() == 5 and straight(met.recipe) and Net.make(met.recipe).has("asset"),"a crossing / %s" % [met.recipe.nodes.keys()])
	check(met.recipe.legs.filter(func(l: Dictionary) -> bool: return not l.fit.is_empty()).size() == 1,"its valve is still on its leg")
	# Every kit that comes with the program.
	for name_: String in ["tree-made-to-measure","tank-stand-made-to-measure","pipe-rack-made-to-measure","truss-bridge-made-to-measure","root-gate-made-to-measure"]:
		var asset: Dictionary = piece_(name_).get("asset",{})
		if not check(not asset.is_empty() and Kits.problem(asset.recipe).is_empty(),name_+" reads / "+Kits.problem(asset.get("recipe"))): continue
		var again := Kits.make(asset.recipe,asset.title,piece_)
		if not check(again.has("asset") and Hands.values(again.asset.recipe,"play") == Hands.values(asset.recipe,"play"),name_+" is made the same again / "+str(again.get("error",""))): continue
		for c: Dictionary in asset.recipe.controls:
			var goes := Kits.depends(asset.recipe,c.id)
			check(not goes.is_empty(),"%s: %s changes something" % [name_,c.label])
	# A number changes what follows from it, and only that.
	var tree: Dictionary = piece_("tree-made-to-measure").asset
	var base := Kits.make(tree.recipe,"Tree",piece_)
	var next: Dictionary = tree.recipe.duplicate(true)
	next.values["leaf"] = 0.25
	var goes := Kits.depends(next,"leaf")
	check(goes == ["crown","leaves"],"leaves are in the crown / %s" % [goes])
	var thin := Kits.make(next,"Tree",piece_)
	var same := 0
	for g: Dictionary in base.asset.groups:
		if not g.has("piece") or str(g.piece).trim_prefix("kit/") in goes or not str(g.piece).begins_with("kit/"): continue
		for h: Dictionary in thin.asset.groups: if h.get("piece","") == g.piece and h.masks.get("play","") == g.masks.get("play","") and Vector2i(h.area[0],h.area[1])+thin.at == Vector2i(g.area[0],g.area[1])+base.at: same += 1
	check(same >= 5,"trunk, limbs and roots are cell for cell where they were / %d" % same)
	check(Kits.fresh_parts < tree.recipe.parts.size(),"and were not made again / %d of %d" % [Kits.fresh_parts,tree.recipe.parts.size()])
	# One number follows another until it is given its own.
	next = tree.recipe.duplicate(true)
	next.values["girth"] = 100.0
	check(Kits.numbers(next).spread > Kits.numbers(tree.recipe).spread,"a thicker trunk, a wider crown")
	next.values["spread"] = 90.0
	check(Kits.numbers(next).spread == 90.0 and "crown" in Kits.depends(next,"spread"),"unless it is said otherwise")
	# A sum is all it can say.
	var bad: Dictionary = tree.recipe.duplicate(true)
	bad.parts[1].bind["params.width"] = {"plus":0.0,"of":[["nobody",1.0]]}
	check("not there" in Kits.problem(bad),"a number that does not exist / "+Kits.problem(bad))
	bad = tree.recipe.duplicate(true)
	bad.parts[1].bind["script.source"] = {"plus":1.0,"of":[]}
	check("has no" in Kits.problem(bad),"a place that is none of its numbers / "+Kits.problem(bad))
	bad = tree.recipe.duplicate(true)
	bad.controls[0]["from"] = {"plus":0.0,"of":[["girth",1.0]]}
	check(not Kits.problem(bad).is_empty(),"nothing follows from itself / "+Kits.problem(bad))
	# Two sizes of one piece: lined up by what both have.
	var old := Assembly.fresh("Bracket",Vector2i(40,30))
	old.play.cells = [[0,10,40,10,62 | 5 << 16]]
	old.sockets = [{"id":"wall","at":[0,14],"facing":"left","kind":"edge","span":9}]
	old.lights = CyberLightFixtures.canonical([CyberLightFixtures.fresh("spot",Vector2(30,4))])
	var new := Assembly.fresh("Bracket",Vector2i(60,40))
	new.play.cells = [[0,20,60,10,62 | 6 << 16]]
	new.rear["scripted"] = {"cells":[[0,0,60,4,62]],"carve":[],"depth":0.0,"opacity":1.0}
	new.sockets = [{"id":"wall","at":[0,24],"facing":"left","kind":"edge","span":9}]
	check(Revisions.correspondence(old,new) == {"by":Vector2i(0,-10)},"their common socket says how they lie / %s" % [Revisions.correspondence(old,new)])
	var mixed := Revisions.mixed(old,new,["rear"])
	check(mixed.has("asset") and mixed.asset.rear.has("scripted") and Assembly.count(mixed.asset.play.cells) == 400 and Assembly.stocks(mixed.asset).any(func(s: Array) -> bool: return s[0] == "play" and s[1] == 62 | 5 << 16),"only what is behind, on the body it had / "+str(mixed.get("error","")))
	new.sockets.append({"id":"far","at":[59,24],"facing":"right","kind":"edge","span":9})
	old.sockets.append({"id":"far","at":[39,14],"facing":"right","kind":"edge","span":9})
	check("2 ways" in Revisions.mixed(old,new,["rear"]).get("error",""),"when its ends moved apart nobody guesses / "+str(Revisions.mixed(old,new,["rear"]).get("error","")))
	old.sockets = []
	new.sockets = []
	check("line them up" in Revisions.mixed(old,new,["rear"]).get("error",""),"nor when they share nothing")
	return true


func sweep_(cells: Array) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	smith.layout.input(event,cells[0])
	for c: Vector2i in cells.slice(1): smith.layout.input(InputEventMouseMotion.new(),c)
	event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	smith.layout.input(event,cells[-1])


func on_the_map() -> bool:
	show(Rect2i(0,0,1024,640))
	# Two lengths of main with a gap that comes out even, and one that does not.
	var main: Dictionary = piece_("water-main").asset
	for at: Vector2i in [Vector2i(60,60),Vector2i(268,60),Vector2i(60,140),Vector2i(271,140)]:
		if not check(hold_(main,at),"a length / "+smith._note.text): return false
		if not await settle("length"): return false
	smith.take_in_hand(main)
	smith.layout.choose("run")
	smith.layout.ends = false
	sweep_([Vector2i(110,71),Vector2i(180,74),Vector2i(266,71)])
	check(not smith.layout.others.is_empty() and smith.layout.laid.has("parts"),"between two ends it closes / "+smith._note.text)
	smith._process(0.01)
	check(smith.found.joints.filter(func(j: Dictionary) -> bool: return j.kind == "pipe" and j.touch == 12).size() == 2,"and opens into both / %s" % [smith.found.get("joints")])
	if not check(smith.place_now(),"placed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("between"): return false
	smith.take_in_hand(main)
	smith.layout.choose("run")
	smith.layout.ends = false
	sweep_([Vector2i(110,151),Vector2i(180,154),Vector2i(269,151)])
	check(smith.layout.others.is_empty() and "do not join" in smith._note.text and smith.layout._ui.drawn.visible,"where it does not, it says by how much / "+smith._note.text)
	check(smith.layout.as_drawn() and smith.page == "net","and the same as one drawn pipe / "+smith._note.text)
	smith._process(0.01)
	check(smith.found.joints.filter(func(j: Dictionary) -> bool: return j.kind == "pipe" and j.touch == 12).size() == 2,"fits / %s %s" % [smith.found.get("joints"),smith.nets._said])
	if not check(smith.place_now(),"placed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("drawn"): return false
	# A kit from the shelf.
	smith.linked = true
	var entry: Dictionary = smith.library.refresh().filter(func(e: Dictionary) -> bool: return e.title == "Tank stand, made to measure")[0]
	var stand: Dictionary = smith.Library.read(entry.path).asset
	smith.take_in_hand(stand,false,{"title":stand.title,"digest":Assembly.digest(stand),"source":smith.library.id_of(entry)})
	check(smith.reshape("wide",200.0) and "parts made again" in smith._note.text,"wider in the hand / "+smith._note.text)
	smith.corner = Vector2i(500,360)
	smith._stale()
	smith._process(0.01)
	if not check(smith.place_now(),"a kit placed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("kit"): return false
	var row: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("recipe",{}).get("kind","") == "kit")[0]
	check(row.recipe.values == {"wide":200.0} or row.recipe.values == {"wide":200},"it remembers its own number, and only that / %s" % [row.recipe.values])
	check(row.has("link") and circuit().valves.size() == 1,"linked, with its valve in the circuit")
	# Somebody draws on it. Then its legs are made higher where it stands.
	var box := Groups.rect(row)
	var spot := box.position
	for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x): if planes_now().at("play",Vector2i(x,y)) & 65535 == 62: spot = Vector2i(x,y)
	check(ui.paint_editor.commit_cells(PackedInt32Array([spot.x,spot.y,43]),"Paint"),"a hand on it")
	if not await settle("paint"): return false
	var before := all_()
	var valve: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("gear",[]).any(func(d: Dictionary) -> bool: return d.kind == "valve"))[0]
	smith.parts_list.choose([valve.id])
	if not check(smith.parts_list.rework() and smith.source.recipe.kind == "kit" and smith.lifted.hand.size() == 1,"taken up by any part of it / "+smith._note.text): return false
	check(smith.reshape("legs",160.0),"higher / "+smith._note.text)
	smith.pin_at(smith.corner+Vector2i(0,-40))
	smith._process(0.01)
	if not check(smith.place_now(),"changed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("remeasured"): return false
	check(ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.id == row.id) and ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.id == valve.id),"the same kit, with the same valve")
	check(planes_now().at("play",spot) == 43,"and the hand's cell")
	if not await back_and_forth(before,all_(),"kit"): return false
	# The kit on the shelf moves on. This copy's own numbers stay its own.
	var moved: Dictionary = stand.duplicate(true)
	moved.recipe.controls[1].value = 60.0
	var fresh := Kits.make(moved.recipe,"Own stand",piece_)
	smith.library.save(stand.merged({"title":"Own stand"},true),null)
	var mine: Dictionary = smith.library.refresh().filter(func(e: Dictionary) -> bool: return e.title == "Own stand")[0]
	var rows_: Array = ui.applied.assemblies
	for g: Dictionary in rows_: if g.id == row.id: g.link.merge({"source":smith.library.id_of(mine),"title":"Own stand","digest":smith.library.digest_of(mine)},true)
	smith.library.save(fresh.asset,null,true)
	smith.library.refresh()
	var made: Dictionary = smith.parts_list.renewed(Groups.find(rows_,row.id))
	check(made.has("asset") and made.asset.recipe.values.get("wide",0) == 200.0 and made.asset.recipe.values.get("legs",0) == 160.0 and Kits.numbers(made.asset.recipe).deep == 60.0,"its width and legs are its own, the depth is the shelf's / %s" % [made.get("error",made.get("asset",{}).get("recipe",{}).get("values"))])
	# A group of an author's own made into a kit.
	smith.show_page("brush")
	smith.brushes.choose("ribs")
	var press_ := InputEventMouseButton.new()
	press_.button_index = MOUSE_BUTTON_LEFT
	press_.pressed = true
	smith.brushes.input(press_,Vector2i(100,400))
	for c: Vector2i in [Vector2i(160,400),Vector2i(220,400),Vector2i(260,400)]: smith.brushes.input(InputEventMouseMotion.new(),c)
	press_ = press_.duplicate()
	press_.pressed = false
	smith.brushes.input(press_,Vector2i(260,400))
	smith._process(0.01)
	if not check(smith.place_now(),"a stroke / "+smith._note.text): return false
	if not await settle("stroke"): return false
	var stroke_: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("recipe",{}).get("brush","") == "ribs")[0]
	if not check(hold_(piece_("girder-length").asset,Vector2i(160,460)),"a girder / "+smith._note.text): return false
	if not await settle("girder"): return false
	var girder: Dictionary = ui.applied.assemblies[-1]
	smith.parts_list.choose([stroke_.id,girder.id])
	check(smith.parts_list.group(),"grouped / "+smith._note.text)
	if not await settle("group"): return false
	smith.parts_list.choose([ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.id == stroke_.id)[0].parent])
	if check(smith.parts_list.as_kit() and smith.source.recipe.parts.size() == 2 and smith.source.recipe.parts.any(func(p: Dictionary) -> bool: return p.has("make")),"a group as a kit / "+smith._note.text):
		var part: Dictionary = smith.source.recipe.parts.filter(func(p: Dictionary) -> bool: return p.has("make"))[0]
		var got := Kits.with_control(smith.source.recipe,"Depth",part.id,"params.width",10.0,90.0)
		check(got.has("recipe") and smith._as_kit(got.recipe) and smith.reshape("c1",70.0) and int(smith.source.size[1]) > 60,"with a number of its own / "+str(got.get("error",smith._note.text)))
		check(Kits.without_control(smith.source.recipe,"c1").parts.filter(func(p: Dictionary) -> bool: return p.id == part.id)[0].make.params.width == 70.0,"taken away again it stays as it was set")
	smith.cancel()
	# Pulled straight off its place with the pointer, and let down.
	var held_: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.title == main.title)[0]
	var from := Groups.rect(held_)
	smith.show_page("select")
	smith.tool = "piece"
	smith.parts_list.choose([held_.id])
	var cell := from.position+Vector2i(10,3)
	before = all_()
	smith.drag = {"from":cell,"to":cell,"grip":true}
	check(smith._on_it(cell),"the pointer is on it")
	smith._pull_off(cell+Vector2i(0,200))
	check(smith.page == "place" and smith.corner == from.position+Vector2i(0,200),"it goes along, held where it was taken / %s" % [smith.corner])
	smith._let_down()
	if not await settle("let down"): return false
	check(Groups.rect(Groups.find(ui.applied.assemblies,held_.id)) == Rect2i(from.position+Vector2i(0,200),from.size),"and stands there")
	return await back_and_forth(before,all_(),"pulled")
