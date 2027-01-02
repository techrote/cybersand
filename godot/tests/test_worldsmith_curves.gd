extends "res://tests/test_worldsmith_marks.gd"
## Numbers that change along a stroke, strokes that lead out of others, and recipes taken in part.
## --part=paper|hand


func exercise() -> bool:
	if part_of(["paper","hand"]) == "paper": return on_paper()
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Curves"): return false
	await opened_()
	return await by_hand()


static func wide_at(asset: Dictionary, t: float) -> int:
	var size := Assembly.size_of(asset)
	var raw := Assembly.raster(asset.play,size)
	var x := clampi(int(size.x*t),0,size.x-1)
	var n := 0
	for y: int in size.y: if raw[y*size.x+x] > 0: n += 1
	return n


func on_paper() -> bool:
	for name_: String in Brush.SHAPES:
		var points: Array = Brush.SHAPES[name_]
		check(Brush.curve_ok(points) and points.all(func(p: Array) -> bool: return is_equal_approx(Brush.curve_at(points,p[0]),p[1])),name_+" goes through its points")
		# Nowhere further than the two points it is between.
		var wild := 0
		for i: int in points.size()-1: for k: int in 21:
			var v := Brush.curve_at(points,lerpf(points[i][0],points[i+1][0],k/20.0))
			if v < minf(points[i][1],points[i+1][1])-0.001 or v > maxf(points[i][1],points[i+1][1])+0.001: wild += 1
		check(wild == 0,name_+" never overshoots")
	for bad: Variant in [[[0.0,1.0]],[[0.0,1.0],[0.0,1.0]],[[0.5,1.0],[0.2,1.0]],[[0.0,3.0],[1.0,1.0]],[[0.0,1.0],[1.0,NAN]],"x",range(9).map(func(i: int) -> Array: return [i/8.0,1.0])]: check(not Brush.curve_ok(bad),"refused / %s" % [bad])
	var flat := Flat.new(Vector2i(700,300))
	flat.sheets.play.fill_rect(Rect2i(0,260,700,40),Color8(40,0,17))
	var sheets := func(id: String) -> Image: return flat.image(id)
	var none := func(_id: String) -> Array: return []
	var line := between(Vector2i(60,140),Vector2i(640,140))
	var plain := Brush.make(drawn("plates",line,{"width":40.0}),sheets,none)
	var even := Brush.make(drawn("plates",line,{"width":40.0}).merged({"curves":{"width":[[0.0,1.0],[1.0,1.0]]}}),sheets,none)
	check(Assembly.raster(plain.asset.play,Assembly.size_of(plain.asset)) == Assembly.raster(even.asset.play,Assembly.size_of(even.asset)) and int(plain.asset.recipe.version) == 1 and int(even.asset.recipe.version) == 2,"an even curve changes nothing, and older builds are told of it")
	var knots: Dictionary = drawn("plates",line,{"width":40.0}).merged({"curves":{"width":Brush.SHAPES["Two knots"]}})
	var got := Brush.make(knots,sheets,none)
	var widths := [0.02,0.25,0.5,0.75].map(func(t: float) -> int: return wide_at(got.asset,t))
	check(widths[1] > widths[0]+10 and widths[1] > widths[2]+20 and widths[3] > widths[2]+20,"thick twice and thin between / %s" % [widths])
	# A finish alone, and no stock changes by it.
	var shaded := Brush.make(drawn("roots",line,{"width":30.0}).merged({"curves":{"shade":[[0.0,0.0],[1.0,2.0]]}}),sheets,none)
	var bare := Brush.make(drawn("roots",line,{"width":30.0}),sheets,none)
	var a := Assembly.raster(bare.asset.play,Assembly.size_of(bare.asset))
	var b := Assembly.raster(shaded.asset.play,Assembly.size_of(shaded.asset))
	check(a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return maxi(a[i],0) & 65535 == maxi(b[i],0) & 65535) and a != b,"lighter and darker, and the same wood")
	# Every number that may have a curve really follows it.
	for id: String in Brush.CURVED:
		if id in ["tendrils","lichen","cover","cavity","crystals","veins","cutaway","wear","trim","curtain","moss","ferns","rocks","sediment","arch"]: continue
		for key: String in Brush.CURVED[id]:
			var one := Brush.make(drawn(id,line,{"rust":0.8} if Brush.fresh(id).params.has("rust") else {}),sheets,none)
			var two := Brush.make(drawn(id,line,{"rust":0.8} if Brush.fresh(id).params.has("rust") else {}).merged({"curves":{key:[[0.0,0.2],[1.0,1.9]]}}),sheets,none)
			if key == "lean": continue
			check(one.has("asset") and two.has("asset") and (one.asset.play != two.asset.play or one.asset.rear != two.asset.rear),"%s: %s / %s" % [id,key,two.get("error","")])
	# What comes with the program can be drawn, and is as it is written down.
	for name_: String in Page.bundled():
		var row: Dictionary = Page.bundled()[name_]
		var whole := Brush.fresh(row.brush)
		whole.params.merge(row.params,true)
		whole.merge(Page._more(row),true)
		check(Brush.problem(whole).is_empty(),"%s / %s" % [name_,Brush.problem(whole)])
	# A layer on top has curves of its own.
	var with_ := Brush.make(drawn("roots",line,{"width":30.0}).merged({"also":[{"brush":"cover","params":Brush.fresh("cover").params,"seed":2,"curves":{"tall":[[0.0,0.0],[1.0,2.0]]}}]}),sheets,none)
	check(with_.has("asset") and with_.asset.rear.has("scripted"),"a layer with a curve / "+with_.get("error",""))
	return failures.is_empty()


# Whether open cells lead from one place to another inside an area.
func leads(from: Vector2i, to: Vector2i, area: Rect2i) -> bool:
	var seen := {from:true}
	var todo := [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c == to: return true
		for way: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q := c+way
			if seen.has(q) or not area.has_point(q) or planes.at("play",q) != 0: continue
			seen[q] = true
			todo.append(q)
	return false


func by_hand() -> bool:
	var page: RefCounted = smith.brushes
	# A pipe out of the side of a pipe: water could go from the one into the other.
	var main := await put_stroke("pipe",between(Vector2i(80,120),Vector2i(480,120)),{"width":16.0})
	if main.is_empty(): return false
	check(planes.at("play",Vector2i(280,131)) != 0,"its wall is whole")
	smith.brushes.choose("pipe")
	page.recipe.params.width = 12.0
	draw(between(Vector2i(280,126),Vector2i(280,300)))
	check(page.recipe.get("joint",{}).has("start") and page.recipe.path[0][1] == 120.0,"it begins in the middle of the other / %s %s" % [page.recipe.get("joint"),page.recipe.path[0]])
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("branch"): return false
	check(leads(Vector2i(100,120),Vector2i(280,290),Rect2i(70,100,430,210)),"open from the one into the other")
	check(planes.at("play",Vector2i(230,131)) != 0 and planes.at("play",Vector2i(330,109)) != 0 and planes.at("play",Vector2i(280,109)) != 0,"and nowhere else")
	var branch: Dictionary = ui.applied.assemblies[-1]
	check(branch.sockets.size() == 1 and int(branch.recipe.version) == 2,"one open end to go on from / %d" % branch.sockets.size())
	# Wood out of wood.
	var limb := await put_stroke("roots",between(Vector2i(560,140),Vector2i(900,160)),{"width":40.0})
	if limb.is_empty(): return false
	smith.brushes.choose("roots")
	page.recipe.params.width = 12.0
	draw(between(Vector2i(700,160),Vector2i(740,320)))
	check(page.recipe.joint.start.bore == false and page.recipe.joint.start.half == 20.0,"a branch of it / %s" % [page.recipe.get("joint")])
	# A passage into a chamber.
	page.clear()
	var hollow := await put_stroke("cavity",between(Vector2i(300,548),Vector2i(360,548)),{"width":40.0,"bare":0.0})
	if hollow.is_empty(): return false
	check(Groups.rect(hollow).size.x > 60,"a chamber in the rock / %s" % [hollow.area])
	# A recipe taken in part.
	var kept := {"brush":"roots","seed":9,"params":Brush.fresh("roots").params.merged({"width":33.0,"branch":0.1},true),"curves":{"width":Brush.SHAPES["Swells"]}}
	smith.brushes.choose("roots")
	draw(between(Vector2i(560,300),Vector2i(900,330)))
	var apart_: Array = page.apart(kept).map(func(r: Array) -> String: return r[0])
	check(apart_ == ["width","branch","seed","curves"],"what it has otherwise / %s" % [apart_])
	check(page.adopt(kept,["width","curves"]) and page.recipe.params.width == 33.0 and page.recipe.params.branch == 0.55 and page.recipe.seed == 1 and page.recipe.curves == kept.curves,"only the ticked parts of it")
	smith.library.keep_recipe("Mine",{"brush":"roots","seed":1,"params":{}})
	smith.library.keep_recipe("Mine",{"brush":"roots","seed":2,"params":{}})
	check(smith.library.recipes()["Mine"].seed == 2 and smith.library.recipes()["Mine · before"].seed == 1,"kept under the same name, the one before it stays at hand")
	# An older ramp reads as a curve and is one only when it is touched.
	page.recipe.erase("curves")
	page.recipe.ramps = {"width":[0.5,1.0,1.5]}
	check(page.curve_of("width") == [[0.0,0.5],[0.5,1.0],[1.0,1.5]] and not page.recipe.has("curves"),"an old ramp stays as it was")
	page.shape("width","Swells")
	check(not page.recipe.has("ramps") and page.recipe.curves.width == Brush.SHAPES["Swells"],"until a hand changes it")
	return failures.is_empty()
