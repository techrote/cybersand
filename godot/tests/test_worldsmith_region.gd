extends "res://tests/test_worldsmith_net.gd"
## Areas filled by rules, and the tiles they use. --part=tiles: every family that comes with the
## program is sound, repeats without a seam, draws only what it says it does, and can be cut from a
## map. --part=rules: what a rule changes and what it leaves, place by place. --part=hand: outlined
## and painted with the pointer, placed, taken up with a hand's work in it, saved and opened.
const Regions = preload("res://scripts/worldsmith/regions.gd")
const Tiles = preload("res://scripts/worldsmith/tiles.gd")


func exercise() -> bool:
	match part_of(["tiles","rules","hand"]):
		"tiles": return of_tiles()
		"rules": return of_rules()
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,640)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,640,ROCK],[24,24,976,592,0],[24,500,976,116,ROCK]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Region"): return false
	await opened_()
	return await filling()


func of_tiles() -> bool:
	var all_ := Tiles.all(true)
	check(all_.size() >= 16 and all_.values().all(func(e: Dictionary) -> bool: return e.has("family")),"every family reads / %d %s" % [all_.size(),all_.keys().filter(func(k: String) -> bool: return all_[k].has("error"))])
	for id: String in all_:
		var f: Dictionary = all_[id].family
		var t: RefCounted = Tiles.new(f)
		var tile := Vector2i(f.tile[0],f.tile[1])
		if f.tiles.is_empty(): continue
		# Filled from anywhere it is the same filling: there is no first tile and no seam where it begins.
		var how := {"seed":5,"age":0.4,"wet":0.2,"at":Vector2i(3,7)}
		var a: Dictionary = t.fill(Rect2i(0,0,tile.x*3,tile.y*3),how)
		var b: Dictionary = t.fill(Rect2i(tile.x+1,tile.y-3,tile.x,tile.y),how)
		for layer: String in b:
			if f.soft: continue           # its patches are two cells to a step, counted from the corner
			check(a[layer].get_region(Rect2i(tile.x+1,tile.y-3,tile.x,tile.y)).get_data() == b[layer].get_data(),"%s: the same wherever one begins / %s" % [id,layer])
		var values := {}
		for layer: String in a: for v: int in a[layer].get_data().to_int32_array(): values[[layer,v & 0xffffff if v != 0 else -1]] = true
		if f.mode == "behind": check(not values.keys().any(func(k: Array) -> bool: return k[0] == "play"),id+" draws nothing on Play")
		if f.mode != "finish": check(values.keys().all(func(k: Array) -> bool: return k[1] <= 0 or CyberMaterialFinish.valid_value(k[1])),id+" draws only stock that there is")
		if f.mode == "stock": check(values.keys().any(func(k: Array) -> bool: return k[0] == "play" and k[1] > 0),id+" is made of something")
		# Side by side: the right edge of one goes on in the left edge of the next, as well as any two
		# columns inside a tile go on.
		if f.soft and f.mode == "stock":
			var raw: PackedInt32Array = t.fill(Rect2i(0,0,tile.x*3,tile.y*3),{"seed":9})["play"].get_data().to_int32_array()
			var w := tile.x*3
			var jump := func(x: int) -> float:
				var n := 0
				for y: int in tile.y*3: if raw[y*w+x] != raw[y*w+x-1]: n += 1
				return float(n)/(tile.y*3)
			var inner := 0.0
			for x: int in range(2,tile.x-1): inner = maxf(inner,jump.call(x))
			check(jump.call(tile.x) <= inner+0.02,"%s: no seam / %.2f against %.2f" % [id,jump.call(tile.x),inner])
	# Wrong ones are refused by name.
	var bad: Dictionary = Tiles.family("porous-rock").duplicate(true)
	bad.tiles[0].cells.play[0][4] = 1 << 23
	check("cannot place" in Tiles.problem(bad),"stock that does not exist / "+Tiles.problem(bad))
	bad = Tiles.family("canopy-mass").duplicate(true)
	bad.tiles[0].cells["play"] = [[0,0,4,4,62]]
	check("may not draw" in Tiles.problem(bad),"a family behind Play does not get on to it")
	bad = Tiles.family("rust-and-runs").duplicate(true)
	bad.table["62"] = [16]
	check("no such look" in Tiles.problem(bad),"a look its stock does not have / "+Tiles.problem(bad))
	check(Tiles.decode(JSON.stringify(Tiles.family("weathered-brick"))).family == Tiles.family("weathered-brick"),"the same from a file")
	# Cut from a piece of a map.
	var asset := Assembly.fresh("Sample",Vector2i(96,96))
	asset.play.cells = [[0,0,96,96,62],[0,0,96,6,63 | 122 << 16],[40,40,10,10,43 | 50 << 16]]
	var cut := Tiles.cut("Nine",asset,Vector2i(32,32))
	check(cut.has("family") and cut.family.tiles.size() == 9 and cut.family.tiles.any(func(t: Dictionary) -> bool: return t.role == "top left"),"three by three: corners, edges, a middle / "+str(cut.get("error","")))
	check(Tiles.cut("Small",asset,Vector2i(128,128)).has("error"),"smaller than a tile is refused")
	# A family with ends puts them where the area ends.
	var r := Regions.fresh(full(Vector2i(144,108)),Vector2i(144,108))
	r.rules = [Regions.rule("p","tiles",{"family":"riveted-panels"})]
	var made := grow(r,Vector2i(100,100))
	var raw := Assembly.raster(made.asset.play,Assembly.size_of(made.asset))
	check(raw[2*144+60] == (62 | 114 << 16) and raw[106*144+60] == (63 | 122 << 16) and raw[54*144+70] != raw[2*144+60],"its bolted top and its banded foot / %s" % [Assembly.size_of(made.asset)])
	return true


static func full(size: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size.x*size.y)
	out.fill(1)
	return out


var _blank := {}
func grow(r: Dictionary, at: Vector2i, locks := {}, edition := "") -> Dictionary:
	if _blank.is_empty(): for id: String in Regions.PLANES: _blank[id] = Image.create_empty(900,640,false,Image.FORMAT_RGB8)
	return Regions.make(r,at,func(id: String) -> Image: return _blank[id],func(id: String) -> Array: return locks.get(id,[] as Array),
		func(id: String) -> Dictionary: return preload("res://scripts/worldsmith/library.gd").read("res://data/assemblies/%s.assembly.json" % id.trim_prefix("bundled:")),"Area",edition)


func rules_() -> Array:
	return [Regions.rule("rock","tiles",{"family":"porous-rock","age":0.2}),
		Regions.rule("hollows","open",{"space":120.0,"size":76.0,"way":26.0,"where":{"part":"core","from":14,"to":0,"axis":"","curve":[]}}),
		Regions.rule("moss","strokes",{"brush":"moss","mode":"along","sides":["up"],"space":64.0,"long":60.0,"density":0.8}),
		Regions.rule("caps","pieces",{"set":[{"piece":"bundled:lantern-caps","weight":1.0},{"piece":"bundled:shelf-fungus","weight":1.0}],"space":90.0,"density":0.8,"most":12.0})]


# Every cell of a made area by where it is on the map: [layer, cell] -> value.
func cells_(made: Dictionary) -> Dictionary:
	var out := {}
	var size := Assembly.size_of(made.asset)
	for id: String in Regions.PLANES:
		var raw := Assembly.raster(Hands.layer(made.asset,id),size)
		for i: int in raw.size(): if raw[i] >= 0: out[[id,made.at.y+i/size.x,made.at.x+i%size.x]] = raw[i]
	return out


func other_(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k: Array in a: if b.get(k,-1) != a[k]: out.append(k)
	for k: Array in b: if not a.has(k): out.append(k)
	return out


func of_rules() -> bool:
	var size := Vector2i(420,300)
	var r := Regions.fresh(full(size),size)
	r.rules = rules_()
	var at := Vector2i(200,160)
	var made := grow(r,at)
	if not check(made.has("asset"),"made / "+str(made.get("error"))): return false
	var was := cells_(made)
	print("WS  an area of ",size,", cells ",was.size()," things ",made.items.size()," ms ",Regions.took)
	check(Assembly.digest(grow(r,at).asset) == Assembly.digest(made.asset) and Assembly.decode(Assembly.text(made.asset)).asset == made.asset,"the same again, and from a file")
	# Nothing solid outside the outline, except what hangs or stands from it.
	check(was.keys().filter(func(k: Array) -> bool: return k[0] == "play" and was[k] & 65535 == 40 and not Rect2i(at,size).has_point(Vector2i(k[2],k[1]))).is_empty(),"its rock keeps to the outline")
	check(made.asset.groups.all(func(g: Dictionary) -> bool: return str(g.get("piece","")).begins_with("region/")),"every part has a lasting name")
	# One thing taken away: its own cells, and no others.
	var caps: Array = made.items.filter(func(it: Dictionary) -> bool: return it.rule == "caps")
	if not check(caps.size() >= 3,"things stand in it / %d" % caps.size()): return false
	var less := r.duplicate(true)
	less.over[caps[1].key] = {"off":true}
	var diff := other_(was,cells_(grow(less,at)))
	check(not diff.is_empty() and diff.all(func(k: Array) -> bool: return caps[1].box.has_point(Vector2i(k[2],k[1]))),"one thing gone, and nothing else is otherwise / %d" % diff.size())
	# A rule changed: what does not depend on it stays cell for cell.
	var next := r.duplicate(true)
	next.rules[3].density = 0.3
	diff = other_(was,cells_(grow(next,at)))
	check(diff.all(func(k: Array) -> bool: return caps.any(func(it: Dictionary) -> bool: return it.box.has_point(Vector2i(k[2],k[1])))),"fewer of them, and those that are left are where they were / %d" % diff.size())
	# Stirred in one corner: the other corners are as they were.
	next = r.duplicate(true)
	next.stirs = [[60,60,60,1]]
	diff = other_(was,cells_(grow(next,at)))
	var far := diff.filter(func(k: Array) -> bool: return Vector2(k[2]-at.x-60,k[1]-at.y-60).length() > 210.0).size()
	check(diff.size() > 200 and far == 0,"stirred here, the far side does not move / %d, far %d" % [diff.size(),far])
	# What the author keeps open is open, and what is protected is not touched, whatever the rules say.
	next = r.duplicate(true)
	next.ways = [{"points":[[0,150],[200,120],[419,170]],"width":30.0}]
	var open_ := grow(next,at)
	var now := cells_(open_)
	var hit := 0
	for x: int in range(5,415,3): if now.get(["play",at.y+roundi(lerpf(150,120,x/200.0) if x < 200 else lerpf(120,170,(x-200)/219.0)),at.x+x],0) > 0: hit += 1
	check(hit == 0,"a way drawn through it is open from side to side / %d" % hit)
	var guard := Rect2i(330,250,60,50)
	now = cells_(grow(r,at,{"play":[guard] as Array,"scripted":[guard] as Array}))
	check(not now.keys().any(func(k: Array) -> bool: return k[0] in ["play","scripted"] and guard.has_point(Vector2i(k[2],k[1]))),"a protected place is left alone")
	# Worked on from where it changed, it is the same as worked from the beginning.
	Regions.forget()
	grow(r,at,{},"m")
	next = r.duplicate(true)
	next.rules[3].seed = 4
	next.rules[2].density = 0.5
	var t := Time.get_ticks_usec()
	var quick := grow(next,at,{},"m")
	var a := (Time.get_ticks_usec()-t)/1000
	t = Time.get_ticks_usec()
	var slow := grow(next,at)
	var b := (Time.get_ticks_usec()-t)/1000
	print("WS  from where it changed ",a," ms, from the beginning ",b)
	check(Assembly.digest(quick.asset) == Assembly.digest(slow.asset) and a < b,"and it is the same area / %d %d" % [a,b])
	# Looks only: no stock changes, no opening closes.
	next = r.duplicate(true)
	next.rules = next.rules.slice(0,2)
	var plain := cells_(grow(next,at))
	next.rules.append(Regions.rule("old","tiles",{"family":"rust-and-runs","age":0.7}))
	next.rules.append(Regions.rule("damp","tiles",{"family":"damp-edge"}))
	now = cells_(grow(next,at))
	diff = other_(plain,now)
	check(diff.size() > 500 and diff.all(func(k: Array) -> bool: return now.has(k) and plain.has(k) and now[k] & 65535 == plain[k] & 65535),"a family of looks changes looks / %d cells" % diff.size())
	# Turned, what was laid turns along, and its outline and ways too.
	for how: Array in [[0,true],[1,false],[2,true]]:
		var turned := Assembly.turned(open_.asset,how[0],how[1])
		if not check(turned.has("asset"),"turned / "+str(turned.get("error"))): continue
		var own: Dictionary = turned.asset.recipe
		check(Hands.values(own,"play") == Assembly.raster(turned.asset.play,Assembly.size_of(turned.asset)) and Regions.problem(own).is_empty() and Regions.outline(own).count(1) == size.x*size.y,"%s: what was laid and the outline" % [how])
	# Recipes that come with the program, in an outline like a hand's.
	var mask := PackedByteArray()
	mask.resize(360*240)
	for y: int in 240: for x: int in 360: if pow((x-180)/180.0,2)+pow((y-120)/120.0,2) < 0.95: mask[y*360+x] = 1
	var presets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/assemblies/regions.json"))
	for name_: String in presets:
		var one := Regions.fresh(mask,Vector2i(360,240))
		one.rules = Groups.plain(presets[name_])
		var got := grow(one,Vector2i(250,180))
		check(got.has("asset") and got.notes.is_empty() and got.asset.play.cells.size() < 16000,"%s / %s %s" % [name_,got.get("error",""),got.get("notes","")])
	# Wrong recipes.
	var wrong := r.duplicate(true)
	wrong.rules[0].age = 7.0
	check("out of range" in Regions.problem(wrong),"a number out of range / "+Regions.problem(wrong))
	wrong = r.duplicate(true)
	wrong.mask = ""
	check("damaged" in Regions.problem(wrong),"a damaged outline")
	return true


func drag_(cells: Array) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	smith.fills.input(event,cells[0])
	for c: Vector2i in cells.slice(1): smith.fills.input(InputEventMouseMotion.new(),c)
	event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	smith.fills.input(event,cells[-1])


# What is in hand would change no cell of the map.
func nothing_() -> bool:
	var plan: Dictionary = smith.placement.prepare(smith.corner,smith.policy)
	return plan.ok and plan.play.expected.is_empty() and plan.rear.values().all(func(l: Dictionary) -> bool: return l.expected.is_empty())


func filling() -> bool:
	var page: RefCounted = smith.fills
	var start := all_()
	show(Rect2i(0,0,1024,640))
	smith.show_page("select")
	smith.selection.box(Rect2i(200,240,360,260))
	smith.show_page("fill")
	check(page.from_selection() and page.recipe.area == [360,260],"an outline from the selection")
	check(page.use(rules_()),"with rules")
	page.redraw()
	smith._process(0.01)
	if not check(smith.pinned and smith.found.conflicts.is_empty(),"it can go in / %s %s" % [page.made.get("error",""),smith.found.get("conflicts")]): return false
	check(all_() == start,"nothing is changed by looking")
	# Painted wider, and a way through it.
	page.tool = "add"
	page.wide = 60
	drag_([Vector2i(570,300),Vector2i(610,300),Vector2i(640,310)])
	check(int(page.recipe.area[0]) > 360 and Regions.outline(page.recipe).count(1) > 360*260,"painted wider / %s" % [page.recipe.area])
	page.tool = "way"
	page.wide = 30
	drag_([Vector2i(190,380),Vector2i(300,390),Vector2i(420,370),Vector2i(560,385),Vector2i(700,380)])
	check(page.recipe.ways.size() == 1,"a way")
	page.redraw()
	smith._process(0.01)
	if not check(smith.place_now(),"placed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("area"): return false
	var placed := all_()
	check(range(200,560,7).all(func(x: int) -> bool: return planes_now().at("play",Vector2i(x,roundi(lerpf(380,390,(x-190)/110.0) if x < 300 else lerpf(390,370,(x-300)/120.0) if x < 420 else lerpf(370,385,(x-420)/140.0)))) & 65535 in [0,97]),"and the way is open on the map")
	if not await back_and_forth(start,placed,"area"): return false
	# A hand draws in it; the floor beside it is somebody else's.
	var spot := Vector2i(230,262)
	check(ui.paint_editor.commit_cells(PackedInt32Array([spot.x,spot.y,43,spot.x+1,spot.y,43,620,560,62]),"Paint"),"a hand")
	if not await settle("paint"): return false
	var before := all_()
	var row: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.parent.is_empty())[0]
	smith.parts_list.choose([row.id])
	if not check(smith.parts_list.rework() and smith.page == "fill" and page.editing == row.id,"taken up / "+smith._note.text): return false
	check(page._hand.size() == 2,"with the two cells of the hand / %d" % page._hand.size())
	smith._process(0.01)
	check(nothing_(),"just as it stands / "+smith._note.text)
	# Another seed for the caps. The rock stays as it is.
	page.chosen = "caps"
	page._rule_change(func(q: Dictionary) -> void: q.seed = 9)
	page.redraw()
	smith._process(0.01)
	if not check(smith.place_now(),"changed / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("change"): return false
	var after := all_()
	check(planes_now().at("play",spot) == 43 and planes_now().at("play",Vector2i(620,560)) == 62,"what the hand did stays")
	check(ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.id == row.id) and ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return str(g.get("piece","")) == "region/rock")[0].id == before.rows.filter(func(g: Dictionary) -> bool: return str(g.get("piece","")) == "region/rock")[0].id,"it is the same area, with the same rock in it")
	if not await back_and_forth(before,after,"change"): return false
	# A part of it picked: that is what is looked at.
	var part: Array = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return str(g.get("piece","")).begins_with("region/caps/"))
	if check(not part.is_empty(),"its things are parts"):
		smith.parts_list.choose([part[0].id])
		check(smith.parts_list.rework() and page.thing == str(part[0].piece).trim_prefix("region/") and page.chosen == "caps","the thing that was picked is in hand / "+page.thing)
		page._over({"off":true})
		page.redraw()
		smith._process(0.01)
		check(smith.place_now(),"taken away / "+smith._note.text)
		if not await settle("less"): return false
		check(not ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.get("piece","") == part[0].piece),"and gone, for good: the recipe knows")
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "my-area"
	check(ui.save_setup(),"saved / "+str(ui.message))
	var rows: Array = ui.applied.assemblies.duplicate(true)
	if not await open(preload("res://scripts/depth/workbench_layer_document.gd").read_named("my-area"),"my-area"): return false
	ui.actions.invoke("studio.worldsmith")
	planes = smith.planes
	await process_frame
	smith.parts_list.choose([row.id])
	check(ui.applied.assemblies == rows and smith.parts_list.rework() and smith.fills._hand.size() == 2,"opened, and taken up again / "+smith._note.text)
	smith._process(0.01)
	return check(nothing_(),"just as it was left / "+smith._note.text)
