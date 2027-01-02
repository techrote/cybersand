extends SceneTree
## The assembly document by itself: what it admits, what it refuses, and that turning, mirroring
## and lengthening move every kind of part the same way.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Selection = preload("res://scripts/worldsmith/selection.gd")
const Library = preload("res://scripts/worldsmith/library.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Lights = preload("res://scripts/light_fixtures.gd")
var checks := 0
var failures: Array[String] = []


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("WORLDSMITH: "+label)
	return ok


## A hanging lamp on an arm: small, lopsided on purpose, with one of everything.
func sample() -> Dictionary:
	var a := Assembly.fresh("Hanging lamp",Vector2i(40,24))
	a.play.cells = [[0,0,40,4,62],[6,10,4,2,62 | 7 << 16],[30,20,10,4,63]]
	a.play.carve = [[20,12,5,5]]
	a.rear.scripted = {"cells":[[2,4,2,18,69 | 48 << 16]],"carve":[],"depth":0.0,"opacity":1.0}
	var light := Lights.fresh("spot",Vector2(8,13))
	light.aim = 60.0
	light.drift = 0.5
	a.lights = Lights.canonical([light])
	a.structures.regions = [{"id":"arm","box":[0,0,40,4],"fixed":true}]
	a.structures.joins = [{"id":"chain","a":[7,3],"b":[7,10],"ma":62,"mb":62,"strength":12.0}]
	a.structures.foreground = [{"id":"shade","box":[4,13,9,5],"material":62,"physical":true,"joins":["chain"],"com_x":2.0,"com_y":1.0}]
	a.sockets = [{"id":"left","at":[0,2],"facing":"left","kind":"edge"},{"id":"right","at":[39,2],"facing":"right","kind":"edge"}]
	a.protect = [[36,20,4,4]]
	a.origin = [7,0]
	a.fit = {"axis":"x","from":14,"to":24,"least":1,"most":6}
	return a


func _initialize() -> void:
	var base := Assembly.canonical(sample())
	check(Assembly.problem(base) == "","a sound piece / "+Assembly.problem(base))
	check(Assembly.digest(Assembly.decode(Assembly.text(base)).get("asset",{})) == Assembly.digest(base),"text and back")
	refusals(base)
	turning(base)
	lengthening(base)
	leaving_out(base)
	choosing()
	shelf(base)
	encoding()
	print("WORLDSMITH_ASSEMBLY ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)


func refusals(base: Dictionary) -> void:
	for row: Array in [
		["another format",func(a: Dictionary) -> void: a.format = "x"],["a newer version",func(a: Dictionary) -> void: a.version = Assembly.VERSION+1],
		["an unknown field",func(a: Dictionary) -> void: a.script = "quit()"],["a missing field",func(a: Dictionary) -> void: a.erase("lights")],
		["a newer catalogue",func(a: Dictionary) -> void: a.looks = 99],["too large",func(a: Dictionary) -> void: a.size = [2049,2]],
		["fractional size",func(a: Dictionary) -> void: a.size = [40.5,24]],["cells outside",func(a: Dictionary) -> void: a.play.cells[0][2] = 41],
		["Empty as content",func(a: Dictionary) -> void: a.play.cells[0][4] = 0],["an unknown material",func(a: Dictionary) -> void: a.play.cells[0][4] = 4000],
		["a finish from another material",func(a: Dictionary) -> void: a.play.cells[0][4] = 2 | 7 << 16],["an unknown layer",func(a: Dictionary) -> void: a.rear.front = a.rear.scripted],
		["a lamp outside",func(a: Dictionary) -> void: a.lights[0].at = [40,2]],["a broken link",func(a: Dictionary) -> void: a.structures.foreground[0].joins = ["gone"]],
		["a tie from outside without its socket",func(a: Dictionary) -> void: a.structures.joins[0].a = [7,-9]],
		["two sockets of one name",func(a: Dictionary) -> void: a.sockets[1].id = "left"],["a wild socket",func(a: Dictionary) -> void: a.sockets[1].facing = "north"],
		["a module that cuts a tie",func(a: Dictionary) -> void: a.fit = {"axis":"y","from":6,"to":9,"least":1,"most":2}],
		["a module that cuts a hung piece",func(a: Dictionary) -> void: a.fit = {"axis":"x","from":8,"to":12,"least":1,"most":2}],
		["an endless module",func(a: Dictionary) -> void: a.fit.most = 1000],["not a list",func(a: Dictionary) -> void: a.play.cells = {}],
		["not a number",func(a: Dictionary) -> void: a.play.cells[0][0] = "0"]]:
		var bad := base.duplicate(true)
		row[1].call(bad)
		check(Assembly.problem(bad) != "","refuses "+row[0])
		check(Assembly.decode(JSON.stringify(bad)).has("error"),"refuses %s from a file" % row[0])
	check(Assembly.decode("{\"format\":").has("error") and Assembly.decode("[]").has("error") and Assembly.decode("x".repeat(Assembly.BYTES+1)).has("error"),"damaged, wrong and huge files")
	var out := base.duplicate(true)
	out.structures.joins[0].a = [7,-9]
	out.sockets.append({"id":"support 1","at":[7,-9],"facing":"up","kind":"support","join":"chain","material":62})
	check(Assembly.problem(out) == "","a tie from outside with its socket / "+Assembly.problem(out))


func turning(base: Dictionary) -> void:
	var size := Assembly.size_of(base)
	var flat := Assembly.raster(base.play,size)
	for mirror: bool in [false,true]:
		for turns: int in 4:
			var what := "%d turns%s" % [turns,", mirrored" if mirror else ""]
			var got := Assembly.turned(base,turns,mirror)
			if not check(got.has("asset"),what+" / "+str(got.get("error",""))): continue
			var t: Dictionary = got.asset
			check(Assembly.problem(t) == "",what+" is sound / "+Assembly.problem(t))
			var now := Assembly.raster(t.play,Assembly.size_of(t))
			var same := true
			for i: int in flat.size():
				var p := Assembly.map_point(Vector2i(i%size.x,i/size.x),size,turns,mirror)
				same = same and now[p.y*Assembly.size_of(t).x+p.x] == flat[i]
			check(same,what+": cells")
			# A lamp still shines at the same cell of the piece.
			var far := func(a: Dictionary) -> Vector2: return Vector2(a.lights[0].at[0],a.lights[0].at[1])+Vector2.from_angle(deg_to_rad(float(a.lights[0].aim)))*10.0
			var aimed: Vector2 = far.call(base)
			if mirror: aimed.x = size.x-1-aimed.x
			var s := Vector2(size)
			for i: int in turns:
				aimed = Vector2(s.y-1-aimed.y,aimed.x)
				s = Vector2(s.y,s.x)
			check(aimed.distance_to(far.call(t)) < 0.01,what+": lamp / %s %s" % [aimed,far.call(t)])
			var join: Dictionary = t.structures.joins[0]
			check(CyberMaterialFinish.material_of(now[join.a[1]*Assembly.size_of(t).x+join.a[0]]) == 62 and CyberMaterialFinish.material_of(now[join.b[1]*Assembly.size_of(t).x+join.b[0]]) == 62,what+": tie on its steel")
			for socket: Dictionary in t.sockets:
				var ahead: Vector2i = Structures.point(socket.at)+[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][Assembly.FACINGS.find(socket.facing)]
				check(not Rect2i(Vector2i.ZERO,Assembly.size_of(t)).has_point(ahead),what+": socket faces out")
			# Long, then turned, is the same as turned, then long.
			var one: Dictionary = Assembly.turned(Assembly.modules(base,3).asset,turns,mirror).asset
			var other: Dictionary = Assembly.modules(t,3).asset
			check(Assembly.size_of(one) == Assembly.size_of(other) and Assembly.raster(one.play,Assembly.size_of(one)) == Assembly.raster(other.play,Assembly.size_of(other)),what+": its module turned too")
	check(Assembly.digest(Assembly.canonical(Assembly.turned(Assembly.turned(base,1,false).asset,3,false).asset)) == Assembly.digest(base),"round and back is the same piece")
	var deck := base.duplicate(true)
	deck.structures.foreground[0].traversal = "deck"
	check(Assembly.turned(deck,1,false).has("error") and Assembly.turned(deck,2,true).has("asset"),"a deck does not lie on its side")
	check("deck" in Assembly.can(deck,1,false),"and says why")
	var set_ := base.duplicate(true)
	set_.fixed = ["mirror"]
	check(Assembly.turned(set_,0,true).has("error") and Assembly.turned(set_,1,false).has("asset"),"its author may fix it")


func lengthening(base: Dictionary) -> void:
	for n: int in [2,6]:
		var got := Assembly.modules(base,n)
		if not check(got.has("asset"),"%d modules / %s" % [n,got.get("error","")]): continue
		var long: Dictionary = got.asset
		check(Assembly.problem(long) == "" and long.size == [40+10*(n-1),24],"%d modules: sound and longer" % n)
		check(long.structures.joins == base.structures.joins and long.structures.foreground == base.structures.foreground and long.lights == base.lights,"%d modules: what hangs keeps its size" % n)
		check(long.play.cells[0] == [0,0,40+10*(n-1),4,62] and long.structures.regions[0].box == [0,0,40+10*(n-1),4],"%d modules: the beam runs through" % n)
		check(Assembly.count(long.play.carve) == 4*5*n+5,"%d modules: openings repeat" % n)
		check(long.sockets[1].at == [39+10*(n-1),2],"%d modules: the far socket moves out" % n)
	check(Assembly.modules(base,7).has("error") and Assembly.modules(base,0).has("error"),"no more than its author allowed")
	var hung := base.duplicate(true)
	hung.fit = {"axis":"x","from":2,"to":14,"least":1,"most":4}
	var many: Dictionary = Assembly.modules(hung,3).get("asset",{})
	if check(not many.is_empty() and Assembly.problem(many) == "","hanging parts in the module / "+str(Assembly.modules(hung,3).get("error",""))):
		check(many.structures.joins.size() == 3 and many.structures.foreground.size() == 3 and many.lights.size() == 3,"each module has its own")
		check(range(3).all(func(i: int) -> bool: return many.structures.foreground[i].joins == [many.structures.joins[i].id] and many.structures.joins[i].b[0] == 7+12*i),"and its own tie")
	var limb := Assembly.fresh("Limb",Vector2i(30,12))
	limb.play.cells = [[0,0,30,12,7]]
	limb.fit = {"axis":"x","from":10,"to":20,"least":1,"most":4,"step":3,"edge":"far"}
	var grown: Dictionary = Assembly.modules(limb,4).get("asset",{})
	check(not grown.is_empty() and Assembly.count(grown.play.cells) == 120+120+90+60+30+120,"a limb tapers by whole cells / %d" % (Assembly.count(grown.play.cells) if not grown.is_empty() else -1))
	limb.fit.step = 4
	check(Assembly.problem(limb) != "","and not to nothing")


func leaving_out(base: Dictionary) -> void:
	var bare := Assembly.without(base,["play"])
	check(bare.structures.joins.is_empty() and Assembly.owners(bare) == ["scripted","lights"] and Assembly.problem(bare) == "","ties go with what they hold")
	check(Assembly.owners(Assembly.without(base,["lights","structures"])) == ["play","scripted"],"parts left out by choice")


func choosing() -> void:
	var held := Selection.new()
	held.box(Rect2i(10,10,20,20))
	held.box(Rect2i(25,25,10,10),1)
	held.box(Rect2i(10,10,5,5),-1)
	check(held.area == Rect2i(10,10,25,25) and held.cells() == 400+100-25-25,"boxes add and take away / %d" % held.cells())
	held.lasso(PackedVector2Array([Vector2(0,0),Vector2(20,0),Vector2(20,20)]))
	check(held.cells() > 180 and held.cells() < 260 and held.mask[5*21+2] == 0 and held.mask[5*21+18] == 1,"a lasso keeps its shape / %d" % held.cells())
	held.box(Rect2i(0,0,64,64),-1)
	check(not held.area.has_area(),"nothing left is no selection")


func shelf(base: Dictionary) -> void:
	var library := Library.new()
	var done := library.save(base,null)
	check(done.has("path"),"kept / "+str(done.get("error","")))
	var file := FileAccess.open(Library.FOLDER.path_join("broken"+Library.EXTENSION),FileAccess.WRITE)
	file.store_string("{\"format\":\"cybersand-assembly\",\"version\":9}")
	file.close()
	library = Library.new()
	var rows := library.refresh().filter(func(e: Dictionary) -> bool: return not e.bundled)
	check(rows.size() == 2 and rows.any(func(e: Dictionary) -> bool: return "newer" in e.error) and rows.any(func(e: Dictionary) -> bool: return e.error.is_empty()),"a file it cannot use is shown with its reason / %s" % [rows.map(func(e: Dictionary) -> String: return e.title+e.error)])
	var mine: Dictionary = rows.filter(func(e: Dictionary) -> bool: return e.error.is_empty())[0]
	check(Library.matches(mine,"lamp ties","") and not Library.matches(mine,"bridge","") and not Library.matches(mine,"","★"),"found by name and part")
	library.mark(mine,true)
	check(Library.new().favourite(mine.key),"favourites last")
	check(library.rename(mine,"Yard lamp").has("path") and Library.read(library.path_of("Yard lamp")).asset.title == "Yard lamp","renamed")
	var away := "user://out.assembly.json"
	check(Library.export_to(base,away) == "" and Assembly.digest(Library.read(away).asset) == Assembly.digest(base),"out to a file and back")


## Fewer rectangles, and the same cells to the last one.
func encoding() -> void:
	var Encode := preload("res://scripts/worldsmith/encode.gd")
	var History := preload("res://scripts/workbench_paint_editor_history.gd")
	var Planes := preload("res://scripts/worldsmith/authored_planes.gd")
	var extent := Vector2i(512,512)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var saved := 0
	var spent := 0
	for kind: int in 6:
		var cells := PackedInt32Array()
		for y: int in 192: for x: int in 256:
			var inside: bool = [absf(y-96-sin(x*0.05)*30) < 14,absf(x-128-sin(y*0.06)*40) < 12,(x-128)*(x-128)+(y-96)*(y-96) < 4900,dice.randf() < 0.3,x > 20 and x < 200 and y > 20 and y < 90,(x+y)%7 < 4 and x < 90][kind]
			if inside: cells.append_array([x,y,[46,46 | 3 << 16,46 | 37 << 16,0][0 if (x+int(sin(y*0.3)*3))%5 < 3 else 1 if y%6 < 4 else 2 if dice.randf() < 0.9 else 3]])
		var plain: Array = History.stamps(cells,extent).stamps
		var best: Array = Encode.fewest(cells,plain)
		var under := [[0,0,512,512,62]]
		check(Planes.compose(extent,PackedByteArray(),under+plain).get_data() == Planes.compose(extent,PackedByteArray(),under+best).get_data(),"picture %d is the same / %d and %d rectangles" % [kind,plain.size(),best.size()])
		check(best.size() <= plain.size(),"and never in more")
		spent += plain.size()
		saved += plain.size()-best.size()
	print("WS  encoder saved ",saved," of ",spent)
	check(saved*10 > spent,"it saves a good part / %d of %d" % [saved,spent])
