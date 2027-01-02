extends "res://tests/test_worldsmith_gear.gd"
## Networks of pipe. --part=paper: the recipe alone: the same again, moved and turned with every leg
## straight, what is read from it against a flood worked out here. --part=hand: drawn with the
## pointer, placed, taken up, changed, with a hand's work kept and the valve still the same valve.
## --part=run: in native play the water does what the drawing said it could, and where it was said
## to be stopped it is.
const Net = preload("res://scripts/worldsmith/net.gd")
const Flow = preload("res://scripts/worldsmith/flow.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")


func exercise() -> bool:
	var part := part_of(["paper","hand","run"])
	if part == "paper": return on_paper()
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
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Net"): return false
	await opened_()
	match part:
		"hand": return await by_hand()
		"run": return await running()
	return false


# A tank, a main down from it with a valve, a tee, one way to a sump and one to an open mouth.
static func works_() -> Dictionary:
	var r := Net.fresh()
	r.nodes = {"n1":{"at":[200,120],"as":"tank","w":160,"h":80,"fill":0.75,"lid":false},"n2":{"at":[0,0],"as":"port","of":"n1","side":"down","t":0.5},
		"n3":{"at":[200,300],"as":"joint"},"n4":{"at":[360,300],"as":"joint"},"n5":{"at":[360,420],"as":"open"},"n6":{"at":[60,300],"as":"joint"},"n7":{"at":[60,380],"as":"sump"}}
	r.legs = [{"id":"l1","a":"n2","b":"n3","fit":[{"id":"f1","as":"valve","t":0.5}]},{"id":"l2","a":"n3","b":"n4","fit":[{"id":"f2","as":"glass","t":0.5}]},{"id":"l3","a":"n4","b":"n5","fit":[]},{"id":"l4","a":"n3","b":"n6","fit":[{"id":"f3","as":"valve","t":0.5}]},{"id":"l5","a":"n6","b":"n7","fit":[]}]
	return r


static func sheet_of(asset: Dictionary) -> Image:
	var size := Assembly.size_of(asset)
	var out := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
	for box: Array in asset.play.cells: out.fill_rect(Assembly.rect(box),Color8(int(box[4]) & 255,int(box[4]) >> 8 & 255,int(box[4]) >> 16 & 255))
	return out


func straight(r: Dictionary) -> bool: return r.legs.all(func(l: Dictionary) -> bool:
	var a := Net.place_of(r,l.a)
	var b := Net.place_of(r,l.b)
	return (a.x == b.x) != (a.y == b.y))


func on_paper() -> bool:
	var r := works_()
	check(Net.problem(r).is_empty() and straight(r),"a sound recipe")
	var t := Time.get_ticks_usec()
	var made := Net.make(r)
	t = (Time.get_ticks_usec()-t)/1000
	if not check(made.has("asset"),"made / "+str(made.get("error"))): return false
	var asset: Dictionary = made.asset
	print("WS  a network of ",Assembly.size_of(asset)," in ms ",t,", cells ",Assembly.count(asset.play.cells))
	check(Assembly.digest(Net.make(r).asset) == Assembly.digest(asset) and Assembly.decode(Assembly.text(asset)).asset == asset,"the same again, and from a file")
	check(asset.gear.valves.size() == 2 and not asset.gear.drain.is_empty() and asset.gear.nozzle.is_empty() and asset.version == 4,"two valves and a drain")
	check(asset.groups.size() == 5+7+3 and asset.groups.all(func(g: Dictionary) -> bool: return g.piece.begins_with("net/")),"every length, place and fitting is a part / %d" % asset.groups.size())
	check(asset.sockets.size() == 1 and asset.sockets[0].family == "main" and asset.sockets[0].facing == "down" and asset.sockets[0].span == 12,"its mouth meets a water main / %s" % [asset.sockets])
	# Cells are owned once.
	var size := Assembly.size_of(asset)
	var seen := PackedByteArray()
	seen.resize(size.x*size.y)
	for g: Dictionary in asset.groups:
		if not g.masks.has("play"): continue
		var box := Groups.rect(g)
		var mask := Groups.mask(g,"play")
		for i: int in mask.size(): if mask[i]: seen[(box.position.y+i/box.size.x)*size.x+box.position.x+i%box.size.x] += 1
	var raster := Assembly.raster({"cells":asset.play.cells,"carve":[]},size)
	check(range(seen.size()).all(func(i: int) -> bool: return seen[i] == (1 if raster[i] > 0 else 0)),"each cell belongs to one part")
	# What is open to what: as read, and by a plain flood.
	var flow := Flow.of_piece(r,asset,made.at,sheet_of(asset))
	check(flow.leaks.is_empty() and flow.blocked.is_empty() and flow.narrow.is_empty() and flow.rooms.size() == 3 and flow.valves == 2,"two shut gates make three parts / %s" % [flow.rooms.map(func(m: Dictionary) -> Array: return [m.cells,m.wet,m.has])])
	check(flow.of.n2 == flow.of.n1 and flow.of.n3 == flow.of.n5 and flow.of.n6 == flow.of.n7 and flow.of.n1 != flow.of.n3,"and these three / %s" % [flow.of])
	check(flow.ends == [{"id":"n5","open":0,"of":12,"to":""}] or flow.ends[0].of == 12,"the mouth is looked at")
	var open_ := Assembly.raster({"cells":asset.play.cells.map(func(b: Array) -> Array: return b.slice(0,4)+[0 if b[4] == WALL else b[4]]),"carve":asset.play.carve},size)
	var todo := [Net.place_of(r,"n1")-made.at]
	var got := {}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if got.has(c) or not Rect2i(Vector2i.ZERO,size).has_point(c): continue
		var v := open_[c.y*size.x+c.x]
		if v != 0 and v != 3: continue
		got[c] = true
		for way: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]: todo.append(c+way)
	check(got.has(Net.place_of(r,"n5")-made.at) and got.has(Net.place_of(r,"n7")-made.at),"with both gates gone it is open from tank to mouth and sump")
	# Something in the bore; a hole in the wall; and half of it filled.
	var sheet := sheet_of(asset)
	sheet.fill_rect(Rect2i(Net.place_of(r,"n4")-made.at+Vector2i(-40,-6),Vector2i(3,13)),Color8(62,0,0))
	flow = Flow.of_piece(r,asset,made.at,sheet)
	check(flow.blocked.size() == 1 and flow.blocked[0].leg == "l2","a stopped leg is named / %s" % [flow.blocked])
	sheet = sheet_of(asset)
	sheet.fill_rect(Rect2i(Net.place_of(r,"n4")-made.at+Vector2i(-40,-6),Vector2i(3,5)),Color8(62,0,0))
	flow = Flow.of_piece(r,asset,made.at,sheet)
	check(flow.blocked.is_empty() and flow.narrow.size() == 1 and flow.narrow[0].open in [7,8],"a narrow one too / %s" % [flow.narrow])
	sheet = sheet_of(asset)
	sheet.fill_rect(Rect2i(Net.place_of(r,"n3")-made.at+Vector2i(40,6),Vector2i(3,8)),Color8(0,0,0))
	flow = Flow.of_piece(r,asset,made.at,sheet)
	check(flow.leaks.size() > 0 and "outside" in Flow.lines(r,flow)[0],"and a hole / %s" % [flow.leaks.size()])
	# Pulled: every leg stays straight, and only what has to comes along.
	var moved := Net.dragged(r,"n4",Vector2i(420,330))
	check(moved.has("recipe") and straight(moved.recipe) and Net.place_of(moved.recipe,"n5") == Vector2i(420,420) and Net.place_of(moved.recipe,"n3") == Vector2i(200,330) and Net.place_of(moved.recipe,"n1") == Vector2i(200,120),"a joint moved / %s" % [moved.get("moved",moved.get("error"))])
	moved = Net.dragged(r,"n1",Vector2i(230,100))
	check(moved.has("recipe") and straight(moved.recipe) and Net.place_of(moved.recipe,"n3").x == Net.place_of(moved.recipe,"n2").x and Net.place_of(moved.recipe,"n5") == Vector2i(360,420),"the tank moved / %s" % [moved.get("error","")])
	check(Net.dragged(r,"n5",Vector2i(360,290)).has("error"),"a leg is not turned inside out")
	var fixed := r.duplicate(true)
	fixed.nodes.n5.held = true
	check("joined" in Net.dragged(fixed,"n4",Vector2i(420,300)).get("error",""),"what is joined elsewhere holds it")
	# A joint taken out of a straight leg leaves the leg, with what was on it.
	var cut := Net.split(r,"l2",Vector2i(250,300))
	check(cut.has("recipe") and cut.recipe.legs.size() == 6,"cut")
	var whole_ := Net.without(cut.recipe,cut.node)
	check(whole_.legs.size() == 5 and absf(whole_.legs[1].fit[0].t-0.5) < 0.02 and straight(whole_),"and closed up / %s" % [whole_.legs[1].fit])
	var many := Net.manifold(r,"l2","down",3,50)
	check(many.has("error") or straight(many.recipe),"a row of branches / %s" % [many.get("error","")])
	# Turned every way, it is made again as it stands.
	check("turned" in Assembly.turned(asset,1,false).get("error",""),"a tank does not lie on its side")
	var bare := r.duplicate(true)
	for id: String in ["n1","n2"]: bare.nodes.erase(id)
	bare.nodes["n8"] = {"at":[200,140],"as":"cap"}
	bare.legs[0].a = "n8"
	bare.nodes.n7.as = "spout"
	var plain: Dictionary = Net.make(bare).asset
	for how: Array in [[0,true],[1,false],[2,false],[3,true],[10,true]]:
		var turned := Assembly.turned(plain if how[0] < 10 else asset,how[0]%10,how[1])
		if not check(turned.has("asset"),"turned / "+str(turned.get("error"))): continue
		var own: Dictionary = turned.asset.recipe
		check(straight(own) and own.nodes.keys() == (bare if how[0] < 10 else r).nodes.keys(),"%s: every leg straight" % [how])
		var laid := Hands.values(own,"play")
		check(laid == Assembly.raster(turned.asset.play,Assembly.size_of(turned.asset)),"%s: what was laid turned with it" % [how])
		var again := Net.make(own)
		if not check(again.has("asset"),"made as it stands / "+str(again.get("error"))): continue
		# The same pipe: open where it was open, solid where it was solid.
		var a := Assembly.raster(turned.asset.play,Assembly.size_of(turned.asset))
		var b := Assembly.raster(again.asset.play,Assembly.size_of(again.asset))
		var wa: int = turned.asset.size[0]
		var wb_: int = again.asset.size[0]
		var off := 0
		var all := 0
		for y: int in int(turned.asset.size[1]): for x: int in wa:
			var c: Vector2i = Vector2i(x,y)-again.at
			var v := b[c.y*wb_+c.x] if Rect2i(Vector2i.ZERO,Assembly.size_of(again.asset)).has_point(c) else -1
			if a[y*wa+x] < 0 and v < 0: continue
			all += 1
			if (a[y*wa+x] > 0) != (v > 0): off += 1
		check(off < all/40,"%s: made again it is the same pipe, but for a wheel or a collar / %d of %d" % [how,off,all])
	var bad := r.duplicate(true)
	bad.legs[0].b = "n9"
	check(not Net.problem(bad).is_empty() and Net.make(bad).has("error"),"a leg to nowhere is refused")
	return true


func press(cell: Vector2i, shift := false, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.shift_pressed = shift
	smith.nets.input(event,cell)


func drag_to(cells: Array) -> void:
	for c: Vector2i in cells: smith.nets.input(InputEventMouseMotion.new(),c)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	smith.nets.input(event,cells[-1])


func by_hand() -> bool:
	var page: RefCounted = smith.nets
	var start := all_()
	show(Rect2i(0,0,1024,640))
	smith.show_page("net")
	page.tool = "tank"
	press(Vector2i(300,120))
	check(page.recipe.nodes.size() == 1 and page.tool == "draw","a tank")
	# From its floor down and round to the right.
	press(Vector2i(300,158))
	drag_to([Vector2i(300,200),Vector2i(320,300),Vector2i(520,320)])
	check(page.recipe.legs.size() == 2 and straight(page.recipe),"a leg and a turn / %s %s" % [page.recipe.legs.size(),page._said])
	page.tool = "valve"
	press(Net.place_of(page.recipe,"n2")+Vector2i(0,70))
	page.tool = "draw"
	check(page.recipe.legs[0].fit.size() == 1 or page.recipe.legs[1].fit.size() == 1,"a valve on it")
	# A branch off the level leg, down into a sump.
	press(Vector2i(420,Net.place_of(page.recipe,page.recipe.legs[1].b).y))
	drag_to([Vector2i(420,380),Vector2i(422,420)])
	check(page.recipe.legs.size() == 4 and straight(page.recipe),"a branch / %s %s" % [page.recipe.legs.size(),page._said])
	page.change(func(r: Dictionary) -> void: r.nodes[page.picked.node].as = "sump")
	smith._process(0.01)
	if not check(smith.found.get("conflicts",[1]).is_empty() and smith.pinned and not page._ui.go.disabled,"it can go in / %s" % [smith.found.get("conflicts")]): return false
	check("kept apart by its valves" in page._ui.flow.text,"and what it is open to is told / "+page._ui.flow.text)
	check(all_() == start,"nothing is changed by looking")
	if not check(smith.place_now(),"placed / "+smith._note.text): return false
	if not await settle("network"): return false
	check(circuit().valves.size() == 1 and circuit().drain.size() == 5,"its valve and drain are the map's / %s" % [circuit()])
	var placed := all_()
	if not await back_and_forth(start,placed,"network"): return false
	# A hand draws on it, and sets its drain.
	var row: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.parent.is_empty())[0]
	var spot := Vector2i(300,230)
	while planes_now().at("play",spot) == 0: spot.x -= 1
	check(ui.paint_editor.commit_cells(PackedInt32Array([spot.x,spot.y,43,spot.x,spot.y+1,43]),"Paint"),"a hand on the pipe")
	if not await settle("paint"): return false
	var valve: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("gear",[]).any(func(d: Dictionary) -> bool: return d.kind == "valve"))[0]
	smith.parts_list.choose([row.id])
	check(smith.parts_list.turn(row.id,row.knobs.find_custom(func(k: Dictionary) -> bool: return "Drain" in k.label),20.0),"the drain set")
	if not await settle("set"): return false
	check(circuit().drain[4] == 20,"on the circuit itself")
	var before := all_()
	if not check(smith.parts_list.rework() and smith.page == "net" and page.editing == row.id,"taken up / "+smith._note.text): return false
	check(page._hand.size() == 2 and page.recipe.nodes.values().any(func(n: Dictionary) -> bool: return n.as == "sump" and n.rate == 20),"with the hand's two cells and the drain as it was set / %s" % [page._hand])
	smith._process(0.01)
	check(smith.found.conflicts.is_empty() or "already stands" in str(smith.found.conflicts),"just as it stands / %s" % [smith.found.conflicts])
	# The end of the level leg is pulled further and lower; the tank stays.
	var far: String = ""
	for id: String in page.recipe.nodes: if page.recipe.nodes[id].as == "open": far = id
	press(Net.place_of(page.recipe,far))
	drag_to([Vector2i(600,330),Vector2i(640,340)])
	check(straight(page.recipe) and Net.place_of(page.recipe,far).x == 640,"pulled / "+page._said)
	if not check(smith.place_now(),"changed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("change"): return false
	var after := all_()
	check(ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.id == row.id) and ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.id == valve.id and g.title == valve.title),"it is the same network, with the same valve")
	check(planes_now().at("play",spot) == 43 and circuit().drain[4] == 20,"the hand's work and the setting stayed")
	check(planes_now().at("play",Vector2i(640,340)) == 0 and planes_now().at("play",Vector2i(640,332)) != 0,"and it goes where it was pulled")
	if not await back_and_forth(before,after,"change"): return false
	# On from another pipe's mouth.
	smith.show_page("net")
	page.clear()
	press(Vector2i(644,342))
	drag_to([Vector2i(700,342),Vector2i(760,344)])
	check(page.recipe.nodes.values().any(func(n: Dictionary) -> bool: return n.get("held",false)) and Net.place_of(page.recipe,"n1") == Net.place_of(Net.fresh().merged({"nodes":{"a":{"at":[641,340],"as":"open"}}},true),"a"),"it begins right at the mouth / %s" % [page.recipe.nodes])
	smith._process(0.01)
	print("WS  ends ",smith.piece.sockets.map(func(s: Dictionary) -> Array: return [s.at[0]+smith.corner.x,s.at[1]+smith.corner.y,s.facing,s.family])," here ",smith.placement.sockets_here().map(func(s: Dictionary) -> Array: return [s.at,s.facing,s.family]))
	check(smith.found.joints.any(func(j: Dictionary) -> bool: return j.kind == "pipe" and j.touch == 12),"and opens into it over the whole bore / %s" % [smith.found.get("joints")])
	page.clear()
	# Off a wall when it may not go through.
	page.through = false
	press(Vector2i(900,300))
	drag_to([Vector2i(960,300),Vector2i(1010,300)])
	smith._process(0.01)
	check(not smith.found.conflicts.is_empty() and page._ui.go.disabled,"refused into rock when it may not go through")
	page.through = true
	page.clear()
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "my-net"
	check(ui.save_setup(),"saved / "+str(ui.message))
	var rows: Array = ui.applied.assemblies.duplicate(true)
	if not await open(preload("res://scripts/depth/workbench_layer_document.gd").read_named("my-net"),"my-net"): return false
	ui.actions.invoke("studio.worldsmith")
	planes = smith.planes
	await process_frame
	smith.parts_list.choose([row.id])
	return check(ui.applied.assemblies == rows and smith.parts_list.rework() and smith.nets._hand.size() == 2,"opened, and taken up again with the same hand in it / "+smith._note.text)


func running() -> bool:
	# The same network twice; in the second something lies in the bore of one leg.
	for twice: int in 2:
		var r := works_()
		for id: String in r.nodes: r.nodes[id].at = [int(r.nodes[id].at[0])+40+twice*460,int(r.nodes[id].at[1])+40]
		if twice == 1:
			r.nodes.n7.as = "cap"
			r.legs[1].fit = [{"id":"f2","as":"plug","t":0.5}]
		var made := Net.make(r)
		if not check(made.has("asset") and hold_(made.asset,made.at),"network %d / %s %s" % [twice,made.get("error",""),smith._note.text]): return false
		if not await settle("network"): return false
	print("WS  placed at ms ",Time.get_ticks_msec())
	if not await told(): return false
	check(circuit().valves.size() == 4,"four valves / %s" % [circuit().valves])
	var tanks := [Rect2i(160,120,160,84),Rect2i(620,120,160,84)]
	var mouths := [Rect2i(380,466,40,100),Rect2i(840,466,40,100)]
	await run_(60)
	var shut := [await wet(tanks[0]),await wet(tanks[1])]
	check(shut[0] > 8000 and shut[1] > 8000,"both hold while shut / %s" % [shut])
	print("WS  60 steps by ms ",Time.get_ticks_msec())
	for i: int in [0,2]: check(ui.equipment.toggle("valve",i),"the upright valve of each")
	await run_(420)
	var then := [await wet(tanks[0]),await wet(tanks[1]),await wet(Rect2i(300,500,244,116)),await wet(mouths[1])]
	print("WS  tanks ",shut," -> ",then," steps ",native_tick())
	then.append(await wet(Rect2i(760,500,240,116)))
	check(then[2] > 200,"the first runs out of its mouth / %s" % [then])
	check(then[1] < shut[1] and then[3] == 0 and then[4] == 0,"the second only fills its pipe: the plug stops it / %s" % [then])
	var drained: int = host.tower_context.workbench_equipment.drain.drained_water
	check(drained == 0,"nothing has come to the drain while its valve is shut")
	ui.equipment.toggle("valve",1)
	ui.equipment.toggle("drain")
	await run_(300)
	var unit := maxi(1,int(host.tower_context.workbench_equipment.water_unit))
	print("WS  drained ",int(host.tower_context.workbench_equipment.drain.drained_water)/unit)
	return check(int(host.tower_context.workbench_equipment.drain.drained_water)/unit > 200,"and then it does")
