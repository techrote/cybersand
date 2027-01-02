extends "res://tests/test_worldsmith_freeform.gd"
## Living brushes. --part=recipe: sixteen brushes on ceiling, wall, ground and open air, on paper.
## --part=page: by hand on a real map: change, place, draw into it, pin, take up again, reopen.
const Brush = preload("res://scripts/worldsmith/brush.gd")
const ROCK := 40 | 17 << 16


func exercise() -> bool:
	if part_of(["recipe","page"]) == "recipe": return recipes()
	return await page_()


static func drawn(id: String, path: Array, params := {}, seed_ := 3) -> Dictionary:
	var out := Brush.fresh(id)
	out.params.merge(params,true)
	out.seed = seed_
	out.path = path.map(func(p: Vector2i) -> Array: return [p.x,p.y,1.0])
	return out


static func between(a: Vector2i, b: Vector2i) -> Array: return range(0,21).map(func(i: int) -> Vector2i: return Vector2i(Vector2(a).lerp(b,i/20.0)))


const FIRST := {"arch":"8c476491263d39d8","cables":"ce37306e90886189","canopy":"87dfadc68a3307d7","cladding":"8cf6394f1f26d57a","curtain":"8691411462938f85","cutaway":"a306340f3a52ede3","ferns":"c52c6bf3db3810f9","masonry":"ced9d1d87e417ca7","moss":"b2af8524c363209b","passage":"c8cf1969081e469b",
	"pipe":"091839445afc398f","plates":"e221278c4d1bd95f","ribs":"0396d0f0e6903a44","rocks":"e02a196dcc306f93","roots":"28159d9cd2cd1181","sediment":"0e12271801337f9a","tiles":"06b35db9af8b2729","veins":"64dae4179bf232be","wear":"2594d9cef1750bab"}

## What each of the first nineteen brushes drew when they were first given out, with every number
## that could then change along a stroke. Recipes kept since must go on giving just that.
static func golden(make: Callable) -> Dictionary:
	var flat := Flat.new(Vector2i(560,330))
	for r: Array in [[0,0,560,46],[180,46,120,26],[0,290,560,40],[0,0,26,330],[30,200,130,22]]: flat.sheets.play.fill_rect(Rect2i(r[0],r[1],r[2],r[3]),Color8(40,0,17))
	flat.sheets.play.fill_rect(Rect2i(400,200,130,90),Color8(46,0,37))
	flat.sheets.scripted.fill_rect(Rect2i(330,60,150,80),Color8(62,0,0))
	var sheets := func(id: String) -> Image: return flat.image(id)
	var none := func(_i: String) -> Array: return []
	var out := {}
	for id: String in Brush.KINDS.keys().slice(0,19):
		var all := []
		for path: Array in [between(Vector2i(60,150),Vector2i(480,170)),between(Vector2i(40,280),Vector2i(500,300)),between(Vector2i(60,60),Vector2i(460,90)),between(Vector2i(50,210),Vector2i(150,214))]:
			var r := Brush.fresh(id)
			for later: String in Brush.LATER.get(id,[]): r.params.erase(later)
			r.seed = 7
			r.path = path.map(func(p: Vector2i) -> Array: return [p.x,p.y,1.0])
			for key: String in Brush.RAMPED: if r.params.has(key): r.merge({"ramps":{}})
			for key: String in Brush.RAMPED: if r.params.has(key): r.ramps[key] = [0.6,1.0,1.3]
			if Brush.KINDS[id][2] in ["bear","dress"]: r.also = [{"brush":"moss","params":Brush.fresh("moss").params,"seed":3}]
			var got: Dictionary = make.call(r,sheets,none)
			all.append([got.get("error",""),got.asset.play.cells,got.asset.play.carve,got.asset.rear.keys(),got.asset.rear.values().map(func(l: Dictionary) -> Array: return l.cells),got.asset.sockets.size(),[got.at.x,got.at.y]] if got.has("asset") else got.error)
		out[id] = JSON.stringify(all).sha256_text().left(16)
	return out


func recipes() -> bool:
	# The last bit of a sine is the platform's own, so the record is for the one it was made on.
	if OS.get_name() == "Windows":
		var now_ := golden(func(r: Dictionary, s: Callable, n: Callable) -> Dictionary: return Brush.make(r,s,n))
		check(now_ == FIRST,"old recipes draw what they always drew / %s" % [now_.keys().filter(func(k: String) -> bool: return now_[k] != FIRST[k])])
	# A cave: a roof with a step in it, a ledge that shelters one side, a slope, a steel wall.
	var size := Vector2i(640,384)
	var flat := Flat.new(size)
	var put := func(layer: String, r: Array, value: int) -> void: flat.sheets[layer].fill_rect(Rect2i(r[0],r[1],r[2],r[3]),Color8(value & 255,value >> 8 & 255,value >> 16))
	for r: Array in [[0,0,640,40],[200,40,140,30],[0,340,640,44],[0,0,20,384],[20,200,160,24]]: put.call("play",r,ROCK)
	for i: int in 60: put.call("play",[420+i*2,340-i,220-i*2,1],ROCK)
	put.call("play",[620,0,20,384],62 | 5 << 16)
	put.call("scripted",[420,60,160,80],62)
	var sheets := func(id: String) -> Image: return flat.image(id)
	var none := func(_id: String) -> Array: return []
	var lock := Rect2i(90,300,20,40)
	var solid := func(c: Vector2i) -> bool: return not Rect2i(Vector2i.ZERO,size).has_point(c) or flat.image("play").get_pixelv(c).r8 != 0
	var strokes := {
		"roots":between(Vector2i(60,120),Vector2i(380,160)),"arch":between(Vector2i(240,330),Vector2i(380,330)),"curtain":between(Vector2i(40,60),Vector2i(400,90)),
		"canopy":between(Vector2i(220,180),Vector2i(400,170)),"moss":between(Vector2i(30,320),Vector2i(600,290)),"ferns":between(Vector2i(30,320),Vector2i(400,320)),
		"rocks":between(Vector2i(40,330),Vector2i(380,330)),"sediment":between(Vector2i(230,320),Vector2i(330,325)),"veins":between(Vector2i(30,360),Vector2i(400,362)),
		"cladding":between(Vector2i(420,100),Vector2i(600,100)),"ribs":between(Vector2i(220,140),Vector2i(390,150)),"cables":between(Vector2i(350,80),Vector2i(600,90)),
		"plates":between(Vector2i(200,240),Vector2i(400,240)),"masonry":between(Vector2i(210,280),Vector2i(390,280)),"cutaway":between(Vector2i(60,212),Vector2i(140,212)),"wear":between(Vector2i(430,90),Vector2i(570,110)),
		"passage":between(Vector2i(30,360),Vector2i(400,362)),"pipe":between(Vector2i(210,120),Vector2i(400,122)),"tiles":between(Vector2i(220,200),Vector2i(400,210)),
		"tendrils":between(Vector2i(40,60),Vector2i(400,90)),"lichen":between(Vector2i(40,350),Vector2i(380,350)),"cover":between(Vector2i(30,320),Vector2i(400,320)),"cavity":between(Vector2i(120,362),Vector2i(220,362)),
		"crystals":between(Vector2i(40,330),Vector2i(380,330)),"duct":between(Vector2i(210,120),Vector2i(400,122)),"trim":between(Vector2i(30,206),Vector2i(170,206)),"truss":between(Vector2i(210,160),Vector2i(400,160))}
	for id: String in Brush.KINDS:
		var recipe := drawn(id,strokes[id],{"roof":130.0} if id == "ferns" else {})
		var started := Time.get_ticks_usec()
		var got := Brush.make(recipe,sheets,none)
		print("WS  %s %.0f ms" % [id,(Time.get_ticks_usec()-started)/1000.0])
		if not check(got.has("asset"),"%s draws / %s" % [id,got.get("error","")]): continue
		check(Assembly.problem(got.asset).is_empty(),id+" makes a sound piece")
		check(Assembly.digest(got.asset) == Assembly.digest(Brush.make(JSON.parse_string(JSON.stringify(recipe)),sheets,none).asset),id+" is the same again, and from a file")
		if id != "plates": check(Assembly.digest(got.asset) != Assembly.digest(Brush.make(drawn(id,strokes[id],{"roof":130.0} if id == "ferns" else {},9),sheets,none).asset),id+" differs with the seed")
		var play := Assembly.raster(got.asset.play,Assembly.size_of(got.asset))
		var rear := Assembly.raster(got.asset.rear.scripted,Assembly.size_of(got.asset)) if got.asset.rear.has("scripted") else PackedInt32Array()
		var what: String = Brush.KINDS[id][2]
		var wide := Assembly.size_of(got.asset).x
		var into := 0
		var turned := 0
		for i: int in play.size():
			var c: Vector2i = got.at+Vector2i(i%wide,i/wide)
			if play[i] > 0 and what == "bear" and solid.call(c): into += 1
			if what in ["tone","open"]:
				for row: Array in [["play",play],["scripted",rear]]:
					if row[1].is_empty() or row[1][i] <= 0: continue
					var was: Color = flat.image(row[0]).get_pixelv(c)
					if (was.r8 | was.g8 << 8) != CyberMaterialFinish.material_of(row[1][i]) and what == "tone": turned += 1
		if what == "tone": check(turned == 0,"%s never changes what a thing is / %d" % [id,turned])
		if what == "bore": check(not got.asset.play.carve.is_empty() and not got.asset.play.cells.is_empty() and got.asset.sockets.size() == (0 if id == "cavity" else 2),id+" has a wall, a way through it and its open ends / %d" % got.asset.sockets.size())
		if what == "dress": check(got.asset.play.cells.is_empty(),id+" puts nothing on Play")
		if what == "bear": check(got.asset.rear.is_empty() and not got.asset.play.cells.is_empty(),id+" is solid")
		if id in ["rocks","sediment","plates","masonry","ribs"]: check(into == 0,"%s stops at what is there / %d" % [id,into])
	# What grows is where it would grow.
	var hung := Brush.make(drawn("curtain",strokes.curtain,{"lean":0.0}),sheets,none)
	var size_ := Assembly.size_of(hung.asset)
	var cells := Assembly.raster(hung.asset.rear.scripted,size_)
	var roots_ := 0
	var loose := 0
	for x: int in size_.x:
		for y: int in size_.y:
			if cells[y*size_.x+x] <= 0: continue
			var c: Vector2i = hung.at+Vector2i(x,y)
			if solid.call(c+Vector2i.UP): roots_ += 1
			elif (y == 0 or cells[(y-1)*size_.x+x] <= 0) and not range(-3,4).any(func(d: int) -> bool: return y > 0 and x+d >= 0 and x+d < size_.x and cells[(y-1)*size_.x+x+d] > 0): loose += 1
	check(roots_ > 10 and loose < 12,"hanging roots start at the roof, at both its heights / %d from it, %d loose" % [roots_,loose])
	var moss := Brush.make(drawn("moss",strokes.moss),sheets,none)
	size_ = Assembly.size_of(moss.asset)
	cells = Assembly.raster(moss.asset.rear.scripted,size_)
	var columns := 0
	var astray := 0
	for i: int in cells.size():
		if cells[i] <= 0: continue
		columns += 1
		var c: Vector2i = moss.at+Vector2i(i%size_.x,i/size_.x)
		if not range(0,9).any(func(d: int) -> bool: return solid.call(c+Vector2i(0,d)) or solid.call(c+Vector2i(-1,-d)) or solid.call(c+Vector2i(1,-d))): astray += 1
	check(columns > 40 and astray == 0 and size_.y > 30,"moss follows the ground up the slope / %d cells, %d in the air, %d high" % [columns,astray,size_.y])
	check(columns < 570*3,"and is sparse")
	var ferns := Brush.make(drawn("ferns",strokes.ferns,{"density":1.0,"roof":130.0}),sheets,none)
	check(ferns.at.x+Assembly.size_of(ferns.asset).x < 225,"ferns only under the ledge / %s %s" % [ferns.at,ferns.asset.size])
	check(Brush.make(drawn("ferns",between(Vector2i(300,300),Vector2i(400,300)),{"roof":100.0}),sheets,none).has("error"),"and none in the open")
	var arch := Brush.make(drawn("arch",between(Vector2i(440,250),Vector2i(580,200))),sheets,none)
	check(arch.has("asset") and arch.at.y+Assembly.size_of(arch.asset).y > 300,"an arch finds ground for each foot, on a slope too / %s %s" % [arch.at,arch.asset.size])
	var open := Brush.make(drawn("cutaway",strokes.cutaway),sheets,none)
	check(open.asset.play.carve.size() > 0 and Rect2i(20,200,160,24).encloses(Rect2i(open.at+Vector2i(0,0),Vector2i(1,1))),"a cutaway opens what is there and nothing else")
	check(Brush.make(drawn("cutaway",strokes.canopy),sheets,none).has("error") and Brush.make(drawn("curtain",between(Vector2i(30,370),Vector2i(90,370))),sheets,none) is Dictionary,"nothing to open is said")
	# Protected cells stay out of every brush.
	var kept := func(_id: String) -> Array: return [lock]
	for id: String in ["moss","rocks","roots","sediment"]:
		var got := Brush.make(drawn(id,between(Vector2i(40,325),Vector2i(200,325))),sheets,kept)
		if got.has("error"): continue
		var inside := 0
		for layer: Dictionary in [got.asset.play]+got.asset.rear.values(): for box: Array in layer.cells: if Rect2i(got.at+Vector2i(box[0],box[1]),Vector2i(box[2],box[3])).intersects(lock): inside += 1
		check(inside == 0,id+" leaves protected cells alone / %d" % inside)
	# Thickness is a number, or a ramp, with no pen.
	var thick := func(params: Dictionary, path: Array) -> Array:
		var got := Brush.make({"kind":"brush","brush":"plates","version":1,"seed":1,"params":Brush.fresh("plates").params.merged(params,true),"path":path},sheets,none)
		var s := Assembly.size_of(got.asset)
		var raw := Assembly.raster(got.asset.play,s)
		return [10,s.x/2,s.x-11].map(func(x: int) -> int: return range(0,s.y).filter(func(y: int) -> bool: return raw[y*s.x+x] > 0).size())
	var level := [[210,240,1.0],[300,240,1.0],[390,240,1.0]]
	check(thick.call({"width":16.0},level) == [16,16,16] or thick.call({"width":16.0},level) == [17,17,17],"sixteen wide is sixteen wide / %s" % [thick.call({"width":16.0},level)])
	var ramp: Array = thick.call({"width":30.0},[[210,240,0.0],[300,240,0.5],[390,240,1.0]])
	check(ramp[0] < ramp[1] and ramp[1] < ramp[2],"pressure ramps smoothly / %s" % [ramp])
	deeper(flat,sheets,none)
	# A stroke kept before a brush learned something new is still that stroke.
	var old := drawn("roots",strokes.roots)
	var same_ := Assembly.raster(Brush.make(old,sheets,none).asset.play,Assembly.size_of(Brush.make(old,sheets,none).asset))
	old.params.erase("hug")
	var got_ := Brush.make(old,sheets,none)
	check(got_.has("asset") and Assembly.raster(got_.asset.play,Assembly.size_of(got_.asset)) == same_,"an older recipe is read, and draws the same / "+str(got_.get("error","")))
	# Every kept recipe works, and bad ones are refused.
	for name_: String in BrushPageOf.bundled():
		var row: Dictionary = BrushPageOf.bundled()[name_]
		var recipe := Brush.fresh(row.brush)
		recipe.params.merge(row.params,true)
		check(Brush.problem(recipe).is_empty(),"recipe %s / %s" % [name_,Brush.problem(recipe)])
	for bad: Array in [["brush","laser"],["version",3],["params",{}],["path",[[0,0]]]]:
		var wrong := drawn("roots",strokes.roots)
		wrong[bad[0]] = bad[1]
		check(Brush.make(wrong,sheets,none).has("error"),"refused: a strange "+bad[0])
	check(Brush.make(drawn("roots",strokes.roots,{"width":4000.0}),sheets,none).has("error"),"refused: out of range")
	return failures.is_empty()


## Ramps, layers, places kept clear, lines that follow the ground, and ends that meet a kit.
func deeper(flat: Flat, sheets: Callable, none: Callable) -> void:
	var tall := func(got: Dictionary, part: float) -> int:
		var s := Assembly.size_of(got.asset)
		var raw := Assembly.raster(got.asset.play,s)
		return range(0,s.y).filter(func(y: int) -> bool: return raw[y*s.x+int(part*(s.x-1))] >= 0).size()
	var line := between(Vector2i(200,240),Vector2i(400,240))
	var even := Brush.make(drawn("plates",line,{"width":20.0}),sheets,none)
	var ramped := Brush.make(drawn("plates",line,{"width":20.0}).merged({"ramps":{"width":[0.5,1.0,1.5]}}),sheets,none)
	check(tall.call(even,0.1) == tall.call(even,0.9) and tall.call(ramped,0.06) < tall.call(ramped,0.5) and tall.call(ramped,0.5) < tall.call(ramped,0.94),"a ramp goes from thin to thick / %d %d %d" % [tall.call(ramped,0.06),tall.call(ramped,0.5),tall.call(ramped,0.94)])
	# Layers: moss lies on this limb, strands hang under it, rust stays on its own cells.
	var limb := drawn("roots",between(Vector2i(200,150),Vector2i(400,150)),{"branch":0.0,"vary":0.1,"width":20.0})
	var plain := Brush.make(limb,sheets,none)
	var rich := Brush.make(limb.merged({"also":[{"brush":"moss","params":Brush.fresh("moss").params.merged({"density":1.0,"width":40.0},true),"seed":2},{"brush":"curtain","params":Brush.fresh("curtain").params.merged({"density":1.0,"long":30.0},true),"seed":2}]}),sheets,none)
	check(plain.asset.rear.is_empty() and rich.asset.rear.has("scripted") and count_of(plain.asset.play.cells) == count_of(rich.asset.play.cells),"layers go on top and leave the limb as it was")
	var over := 0
	var under := 0
	for box: Array in rich.asset.rear.scripted.cells:
		if rich.at.y+box[1] < 145: over += box[2]*box[3]
		if rich.at.y+box[1] > 160: under += box[2]*box[3]
	check(over > 60 and under > 60,"moss over it and strands under it / %d %d" % [over,under])
	var steel := drawn("plates",line,{"width":20.0,"rust":0.0}).merged({"also":[{"brush":"wear","params":Brush.fresh("wear").params.merged({"density":1.0,"width":90.0},true),"seed":2}]})
	var worn := Brush.make(steel,sheets,none)
	check(worn.at == even.at and worn.asset.size == even.asset.size and Assembly.digest(worn.asset) != Assembly.digest(Brush.make(drawn("plates",line,{"width":20.0,"rust":0.0}),sheets,none).asset),"rust on a stroke is only on that stroke")
	# Kept clear.
	var open := Brush.make(limb.merged({"avoid":[[300,150,16]]}),sheets,none)
	var hole := 0
	for box: Array in open.asset.play.cells: for y: int in box[3]: for x: int in box[2]: if Vector2(open.at.x+box[0]+x-300,open.at.y+box[1]+y-150).length() <= 15.0: hole += 1
	check(hole == 0 and count_of(open.asset.play.cells) < count_of(plain.asset.play.cells),"what is to stay open stays open / %d" % hole)
	# Along the ground.
	var high := between(Vector2i(210,318),Vector2i(400,318))
	var free := Brush.make(drawn("roots",high,{"branch":0.0,"vary":0.0,"width":10.0}),sheets,none)
	var laid := Brush.make(drawn("roots",high,{"branch":0.0,"vary":0.0,"width":10.0,"hug":1.0}),sheets,none)
	check(free.at.y+int(free.asset.size[1]) < 330 and laid.at.y+int(laid.asset.size[1]) >= 339,"it lies down on the ground when told to / %d %d" % [free.at.y+int(free.asset.size[1]),laid.at.y+int(laid.asset.size[1])])
	# A drawn way of the kit's own width ends in the kit's own socket, cell for cell.
	for pair: Array in [["passage","root-passage.assembly.json",Vector2i(150,230),44],["pipe","water-main.assembly.json",Vector2i(260,120),12]]:
		var kit: Dictionary = Library.read("res://data/assemblies/"+pair[1]).asset
		var size := Assembly.size_of(kit)
		var at: Vector2i = pair[2]
		var out: Dictionary = kit.sockets.filter(func(s: Dictionary) -> bool: return s.facing == "right")[0]
		var tip := Vector2(at.x+int(out.at[0])+0.5,at.y+int(out.at[1])+0.5)
		var way := [[tip.x,tip.y,1.0]]
		for i: int in range(1,16): way.append([tip.x+i*8.0,tip.y+sin(i*0.3)*8.0,1.0])
		var made := Brush.make({"kind":"brush","brush":pair[0],"version":1,"seed":2,"params":Brush.fresh(pair[0]).params.merged({"width":float(pair[3])},true),"path":way},sheets,none)
		if not check(made.has("asset"),"%s from a socket / %s" % [pair[0],made.get("error","")]): continue
		var mine: Array = made.asset.sockets.filter(func(s: Dictionary) -> bool: return s.facing == "left")
		if not check(mine.size() == 1,"%s opens to the left / %s" % [pair[0],made.asset.sockets]): continue
		var a := out.merged({"at":[out.at[0]+at.x,out.at[1]+at.y]},true)
		var b: Dictionary = mine[0].merged({"at":[mine[0].at[0]+made.at.x,mine[0].at[1]+made.at.y]},true)
		check(Assembly.mates(a,b),"%s meets %s / %s %s, %s" % [pair[0],kit.title,a.at,b.at,Assembly.misfit(a,b)])
		var cells := {}
		for part: Array in [[kit,at],[made.asset,made.at]]: for box: Array in part[0].play.cells: for y: int in box[3]: for x: int in box[2]: cells[part[1]+Vector2i(box[0]+x,box[1]+y)] = 1
		var met := preload("res://scripts/worldsmith/placement.gd").contact(a,b,func(c: Vector2i) -> int: return cells.get(c,0))
		check(met.touch == pair[3] and met.of == pair[3],"over its whole bore / %s" % [met])
	check(Brush.make(limb.merged({"ramps":{"width":[9.0,1.0,1.0]}}),sheets,none).has("error") and Brush.make(limb.merged({"also":[{"brush":"cutaway","params":{},"seed":1}]}),sheets,none).has("error"),"strange ramps and layers are refused")


static func count_of(cells: Array) -> int: return cells.reduce(func(n: int, b: Array) -> int: return n+b[2]*b[3],0)


const BrushPageOf := preload("res://scripts/worldsmith/brush_page.gd")


func page_() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Brush"): return false
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(3)
	var start := state()
	smith._tabs.brush.pressed.emit()
	var page: RefCounted = smith.brushes
	page.choose("roots")
	draw(between(Vector2i(120,200),Vector2i(520,240)))
	check(page.made.has("asset") and smith.pinned,"a stroke is shown / "+smith._note.text)
	check(state() == start and not ui.applied.has("assemblies"),"and nothing is drawn yet")
	var first := Assembly.digest(page.made.asset)
	page._ui.p_width.value = 30.0
	page.process(0.2)
	check(page.recipe.params.width == 30.0 and Assembly.digest(page.made.asset) != first,"its numbers change it")
	page._ui.p_width.value = 18.0
	page.process(0.2)
	check(Assembly.digest(page.made.asset) == first,"and change it back exactly")
	var four: Array = page.others()
	check(four.size() == 6 and four.all(func(r: Array) -> bool: return r[1].has("asset") and Assembly.digest(r[1].asset) != first),"six others to choose from")
	page.reseed(2)
	check(Assembly.digest(page.made.asset) == Assembly.digest(four[1][1].asset),"the one that was shown is the one you get")
	smith._process(0.01)
	check(smith.found.conflicts.is_empty(),"it may go in / %s" % [smith.found.conflicts])
	key(KEY_ENTER)
	if not await settled_edit("placed"): return false
	await frames(2)
	var placed := state()
	var row: Dictionary = ui.applied.assemblies[-1]
	check(smith.page == "brush" and row.recipe.brush == "roots" and row.recipe.seed == 3,"placed, and it remembers how / "+smith._note.text)
	ui.paint_editor.undo()
	if not await settled_edit("undone"): return false
	check(state() == start,"one Undo")
	ui.paint_editor.redo()
	if not await settled_edit("redone"): return false
	check(state() == placed,"one Redo")
	# A hand draws into it: a notch out, and a steel nail in.
	var area := Groups.rect(row)
	var raw := Groups.mask(row,"play")
	var mine := []
	for i: int in range(raw.size()/2,raw.size()): if raw[i] and mine.size() < 12: mine.append(area.position+Vector2i(i%area.size.x,i/area.size.x))
	var cells := PackedInt32Array()
	for i: int in mine.size(): cells.append_array([mine[i].x,mine[i].y,0 if i < 6 else 62])
	check(ui.paint_editor.commit_cells(cells,"Paint"),"by hand")
	if not await settled_edit("by hand"): return false
	smith.parts_list.choose([row.id])
	smith.show_page("brush")
	smith.parts_list.chosen = [row.id]
	check(page.take_up(),"taken up again / "+smith._note.text)
	check(page._old.hand == 12,"it knows what the hand did / %s" % page._old.get("hand"))
	# Pin the left third, and change everything else.
	page.pinning = true
	for c: Vector2i in cells_in(Rect2i(area.position,Vector2i(area.size.x/3,area.size.y))): page.pins[c] = true
	page.pinning = false
	var before := state()
	var was := planes_now().image("play")
	page.reseed(5)
	page._ui.p_width.value = 26.0
	page.process(0.2)
	smith._process(0.01)
	check(smith.found.conflicts.is_empty() and state() == before,"looked at first / %s" % [smith.found.conflicts.slice(0,2)])
	key(KEY_ENTER)
	if not await settled_edit("changed"): return false
	await frames(2)
	var now := planes_now().image("play")
	var third := Rect2i(area.position,Vector2i(area.size.x/3,area.size.y))
	check(now.get_region(third).get_data() == was.get_region(third).get_data(),"the pinned part is as it was")
	check(mine.all(func(c: Vector2i) -> bool: return now.get_pixelv(c) == was.get_pixelv(c)),"what the hand did is as the hand left it")
	check(now.get_data() != was.get_data(),"and the rest is new")
	var held: Array = ui.applied.assemblies
	check(held.size() == 1 and held[0].recipe.seed == 8 and held[0].id == row.id,"the same stroke, and not two / %d" % held.size())
	check(history()[0] >= 1,"in one step")
	ui.paint_editor.undo()
	if not await settled_edit("change undone"): return false
	check(state() == before and ui.applied.assemblies[-1].id == row.id,"one Undo brings the old stroke back")
	# Its line bent, a way kept open, a layer added, and two variants blended: all before anything is drawn.
	page.choose("roots")
	draw(between(Vector2i(120,360),Vector2i(520,360)))
	var flat_: String = Assembly.digest(page.made.asset)
	page._ui.bend.button_pressed = true
	page._ui.bend.pressed.emit()
	var node: int = page.nodes()[page.nodes().size()/2]
	var on := Vector2i(int(page.recipe.path[node][0]),int(page.recipe.path[node][1]))
	draw([on,on+Vector2i(0,30),on+Vector2i(0,60)])
	check(absf(page.recipe.path[node][1]-on.y-60) < 2.0 and page.recipe.path[0][1] == 360 and Assembly.digest(page.made.asset) != flat_,"its line bends where it is pulled, and only there / %s" % [page.recipe.path[node]])
	page._ui.clear.button_pressed = true
	page._ui.clear.pressed.emit()
	draw([Vector2i(200,362),Vector2i(204,362)])
	check(page.recipe.get("avoid",[]).size() > 0 and not page.bending,"a place kept open")
	smith.set_expert(true)
	check(page._ui.curve.is_visible_in_tree() and page.curved().has("width"),"a curve is there for those who want one")
	await frames(3)
	# By hand: a point put in the middle, and the far end pulled up.
	var view: Control = page._ui.curve
	var poke := func(at: Vector2, to: Vector2) -> void:
		for n: int in 3:
			var event: InputEventMouse = InputEventMouseButton.new() if n != 1 else InputEventMouseMotion.new()
			event.position = at if n == 0 else to
			if n != 1:
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = n == 0
			view._gui_input(event)
	poke.call(view._place([0.5,1.0]),view._place([0.5,0.5]))
	poke.call(view._place([1.0,1.0]),view._place([1.0,1.6]))
	page.process(0.3)
	var bent: Array = page.recipe.get("curves",{}).get("width",[])
	check(bent.size() == 3 and absf(bent[1][1]-0.5) < 0.06 and absf(bent[2][1]-1.6) < 0.06 and not page.recipe.has("ramps"),"a curve is drawn / %s" % [bent])
	check(page.add_layer("moss") and page.made.asset.rear.has("scripted"),"and moss grows on it")
	smith.set_expert(false)
	page.axis = "width"
	var along: Array = page.others()
	check(along.size() == 6 and range(1,6).all(func(i: int) -> bool: return along[i][0] > along[i-1][0]),"variants along one number / %s" % [along.map(func(r: Array) -> float: return r[0])])
	page.keep_beside(along[0][2],null)
	page.keep_beside(along[4][2],null)
	page.blend(0.5)
	check(absf(page.recipe.params.width-(along[0][0]+along[4][0])/2.0) <= 1.0,"two kept variants blend / %s" % page.recipe.params.width)
	check(state() == before,"and still nothing is drawn")
	# Dropped, and refused.
	page.choose("curtain")
	draw(between(Vector2i(100,60),Vector2i(400,60)))
	key(KEY_ESCAPE)
	check(page.made.is_empty() and not smith.pinned and state() == before,"dropped without a trace")
	page.choose("cutaway")
	draw(between(Vector2i(600,300),Vector2i(700,300)))
	check(page.made.has("error") and "Nothing here" in page._ui.trouble.text,"nothing to open, and it says so / "+page._ui.trouble.text)
	check(not smith.place_now() and state() == before,"so nothing goes in")
	# Reopened.
	page.choose("moss")
	draw(between(Vector2i(600,500),Vector2i(900,500)))
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("moss"): return false
	await frames(2)
	var names: Array = ui.applied.assemblies.duplicate(true)
	ui._name.text = "BrushKept"
	while not ui._save_block_reason().is_empty(): await process_frame
	check(ui.save_setup(),"saved / "+str(ui.message))
	if not await open(Layers.read_named("BrushKept"),"BrushKept"): return false
	check(ui.applied.assemblies == names,"reopened with its recipes")
	smith.show_page("brush")
	smith.parts_list.choose([names[-1].id])
	smith.show_page("brush")
	smith.parts_list.chosen = [names[-1].id]
	check(page.take_up() and page._old.hand == 0,"and can be taken up again / %s %s" % [smith._note.text,page._old.get("hand")])
	return failures.is_empty()


static func cells_in(area: Rect2i) -> Array:
	var out := []
	for y: int in range(area.position.y,area.end.y): for x: int in range(area.position.x,area.end.x): out.append(Vector2i(x,y))
	return out


func draw(path: Array) -> void:
	press(path[0],true)
	for p: Vector2i in path.slice(1): move(p)
	press(path[-1],false)
