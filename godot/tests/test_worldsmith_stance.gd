extends "res://tests/test_worldsmith_brush.gd"
## A recipe outlives being turned. --part=paper: every brush, drawn once, on a map that is then
## turned with it in all eight ways and shifted, and made again there. --part=laid: every family of
## runs and every mechanism the same. --part=hand: on a real map, by the page, with a hand's work
## in it, moved, turned, mirrored, copied, saved and opened.
const Runs = preload("res://scripts/worldsmith/runs.gd")
const Mechanisms = preload("res://scripts/worldsmith/mechanisms.gd")
const Page = preload("res://scripts/worldsmith/brush_page.gd")
const WAYS := [[0,false],[1,false],[2,false],[3,false],[0,true],[1,true],[2,true],[3,true]]
const SHIFT := Vector2i(17,9)


func exercise() -> bool:
	match part_of(["paper","laid","hand"]):
		"paper": return paper_()
		"laid": return laid_()
	return await hand_()


static func turned_image(image: Image, turns: int, mirror: bool) -> Image:
	var out: Image = image.duplicate()
	if mirror: out.flip_x()
	for i: int in turns: out.rotate_90(CLOCKWISE)
	# Further over on a larger map, whose new part is rock.
	var big := Image.create_empty(out.get_width()+40,out.get_height()+30,false,out.get_format())
	big.fill(Color8(40,0,17))
	big.blit_rect(out,Rect2i(Vector2i.ZERO,out.get_size()),SHIFT)
	return big


func paper_() -> bool:
	var size := Vector2i(520,330)
	var flat := Flat.new(size)
	var put := func(layer: String, r: Array, value: int) -> void: flat.sheets[layer].fill_rect(Rect2i(r[0],r[1],r[2],r[3]),Color8(value & 255,value >> 8 & 255,value >> 16))
	for r: Array in [[0,0,520,40],[160,40,140,30],[0,290,520,40],[0,0,20,330],[20,180,120,24]]: put.call("play",r,ROCK)
	put.call("play",[500,0,20,330],62 | 5 << 16)
	put.call("scripted",[330,60,150,80],62)
	var strokes := {"veins":between(Vector2i(30,305),Vector2i(300,307)),"cutaway":between(Vector2i(50,192),Vector2i(120,192)),"wear":between(Vector2i(340,80),Vector2i(470,100)),"curtain":between(Vector2i(40,60),Vector2i(300,90)),
		"moss":between(Vector2i(30,275),Vector2i(470,260)),"ferns":between(Vector2i(30,170),Vector2i(140,170)),"arch":between(Vector2i(200,280),Vector2i(330,280)),
		"lichen":between(Vector2i(30,298),Vector2i(300,298)),"cavity":between(Vector2i(160,62),Vector2i(280,62)),"trim":between(Vector2i(30,186),Vector2i(130,186)),
		"tendrils":between(Vector2i(40,60),Vector2i(300,90)),"cover":between(Vector2i(30,275),Vector2i(470,260)),"crystals":between(Vector2i(60,280),Vector2i(300,280))}
	var lock := Rect2i(260,120,16,20)
	for id: String in Brush.KINDS:
		var recipe := drawn(id,strokes.get(id,between(Vector2i(180,150),Vector2i(330,160))),{"roof":180.0} if id == "ferns" else {})
		recipe.avoid = [[240,155,8]]
		if id in ["roots","truss","canopy"]: recipe.curves = {"width":[[0.0,0.4],[0.3,1.5],[1.0,0.7]],"shade":[[0.0,0.2],[1.0,1.8]]}
		if id == "roots": recipe.joint = {"start":{"at":[180,150],"way":[0,1],"half":20,"bore":false}}
		if id in Brush.RAMPED or Brush.fresh(id).params.has("width"): recipe.ramps = {"width":[0.6,1.0,1.4]}
		var sheets := func(layer: String) -> Image: return flat.image(layer)
		var first := Brush.make(recipe,sheets,func(_l: String) -> Array: return [lock])
		if not check(first.has("asset"),"%s / %s" % [id,first.get("error","")]): continue
		Page.lay(first.asset,first.at)
		var box := Rect2i(first.at,Assembly.size_of(first.asset))
		var wrong := []
		for how: Array in WAYS:
			var world := {"play":turned_image(flat.image("play"),how[0],how[1]),"scripted":turned_image(flat.image("scripted"),how[0],how[1])}
			var piece: Dictionary = Assembly.turned(first.asset,how[0],how[1]).asset
			if how != [0,false] and not (piece.recipe.get("frame") == {"turns":how[0],"mirror":how[1]} and int(piece.recipe.version) >= 2): wrong.append([how,"frame"])
			var moved := func(r: Rect2i) -> Rect2i:
				var b := Assembly.map_box([r.position.x,r.position.y,r.size.x,r.size.y],size,how[0],how[1])
				return Rect2i(b[0]+SHIFT.x,b[1]+SHIFT.y,b[2],b[3])
			var corner: Vector2i = moved.call(box).position
			var kept: Dictionary = JSON.parse_string(JSON.stringify(piece.recipe))
			var stance := Brush.stance_of(kept,corner)
			var again := Brush.make(kept,func(layer: String) -> Image: return world[layer],func(_l: String) -> Array: return [moved.call(lock)],stance)
			if again.has("error"): wrong.append([how,again.error]); continue
			if again.at != first.at or Assembly.raster(again.asset.play,box.size if Assembly.size_of(again.asset) == box.size else Assembly.size_of(again.asset)) != Assembly.raster(first.asset.play,box.size) or again.asset.rear != first.asset.rear: wrong.append([how,"cells",again.at-first.at]); continue
			var stood := Brush.stand(again,stance)
			if stood.at != corner or Assembly.raster(stood.asset.play,Assembly.size_of(stood.asset)) != Assembly.raster(piece.play,Assembly.size_of(piece)) or stood.asset.sockets != piece.sockets or stood.asset.structures != piece.structures: wrong.append([how,"stood"])
			if how[0] > 0 and how[1] and Assembly.frame_of(Assembly.turned(piece,3,true).asset.recipe) != Groups.turned_by({"turns":how[0],"mirror":how[1]},3,true): wrong.append([how,"twice"])
		check(wrong.is_empty(),"%s comes out the same whichever way it stands / %s" % [id,wrong])
	# What is out of this map is not drawn, and a build without frames is told it does not know it.
	var far := drawn("roots",between(Vector2i(180,150),Vector2i(330,160)))
	var made := Brush.make(far,func(layer: String) -> Image: return flat.image(layer),func(_l: String) -> Array: return [])
	Page.lay(made.asset,made.at)
	var s := Brush.stance_of(made.asset.recipe,Vector2i(440,120))
	var cut := Brush.stand(Brush.make(made.asset.recipe,func(layer: String) -> Image: return flat.image(layer),func(_l: String) -> Array: return [],s),s)
	check(cut.has("asset") and cut.at.x+Assembly.size_of(cut.asset).x <= size.x,"past the edge of the map nothing is drawn / %s" % [cut.get("at")])
	for bad: Variant in [{"turns":4,"mirror":false},{"turns":1},"left"]: check(not Brush.problem(far.merged({"frame":bad})).is_empty(),"refused / %s" % [bad])
	return failures.is_empty()


static func shelf(name_: String) -> Array:
	var out := []
	for file: String in DirAccess.get_files_at("res://data/assemblies"):
		var got := Library.read("res://data/assemblies/"+file)
		if got.has("asset") and got.asset.sockets.any(func(s: Dictionary) -> bool: return s.get("family","") == name_) and "by hand" not in got.asset.tags: out.append(got.asset)
	return out


func laid_() -> bool:
	for name_: String in ["root passage","limb","main","conduit","girder","trunk","gallery"]:
		var kit := Runs.new(name_,shelf(name_))
		var options := {"seed":5,"tees":[Vector2i(560,350)]}
		var route := [Vector2i(300,300),Vector2i(860,300),Vector2i(860,700)]
		var made := kit.build("t",route,options)
		if not check(made.has("asset"),name_+" / "+str(made.get("error",""))): continue
		# One part chosen by hand.
		for n: int in made.laid.parts.size():
			var got := kit.others(made.laid,n)
			if got.titles.size() < 2: continue
			options.parts = {got.key:got.titles[(got.titles.find(made.laid.parts[n].asset.title)+1)%got.titles.size()]}
			made = kit.build("t",route,options)
			break
		var wrong := []
		for how: Array in WAYS:
			var piece := Assembly.turned(made.asset,how[0],how[1])
			if piece.has("error"): continue
			var at := Vector2i(90,140)
			var told := Runs.again(JSON.parse_string(JSON.stringify(piece.asset.recipe)),at)
			var twice := kit.build("t",told.points,told.options)
			if twice.has("error"): wrong.append([how,twice.error]); continue
			if twice.at != at: wrong.append([how,"at",twice.at]); continue
			if Assembly.raster(twice.asset.play,Assembly.size_of(twice.asset)) != Assembly.raster(piece.asset.play,Assembly.size_of(piece.asset)) or twice.asset.sockets.map(func(x: Dictionary) -> Array: return [x.at,x.facing]) != piece.asset.sockets.map(func(x: Dictionary) -> Array: return [x.at,x.facing]): wrong.append([how,"cells"])
			if twice.asset.recipe.parts != piece.asset.recipe.parts or twice.asset.recipe.route != piece.asset.recipe.route or twice.asset.recipe.get("frame",{}) != piece.asset.recipe.get("frame",{}): wrong.append([how,"recipe"])
		check(wrong.is_empty(),"%s is laid again whichever way it stands, with the part that was chosen / %s" % [name_,wrong])
	for id: String in Mechanisms.KINDS:
		var recipe := Mechanisms.fresh(id)
		var made := Mechanisms.make(recipe)
		var wrong := []
		for how: Array in WAYS:
			var piece := Assembly.turned(made.asset,how[0],how[1])
			if piece.has("error"): continue
			var frame := Assembly.frame_of(piece.asset.recipe)
			var again := Assembly.turned(Mechanisms.make(piece.asset.recipe).asset,frame.turns,frame.mirror)
			if Assembly.text(again.asset) != Assembly.text(piece.asset): wrong.append(how)
		check(wrong.is_empty(),"%s / %s" % [id,wrong])
		# Which of them still hang, and hold their water, when they are turned.
		var hangs := [0,1,2,3].map(func(t: int) -> bool: return Assembly.unhung(Assembly.turned(made.asset,t,false).asset).is_empty() if Assembly.can(made.asset,t,false).is_empty() else false)
		var holds := [0,1,2,3].map(func(t: int) -> bool: return Assembly.outlets(Assembly.turned(made.asset,t,false).asset).is_empty() if Assembly.can(made.asset,t,false).is_empty() else true)
		check(hangs == ([true,false,false,false] if id in ["carrier","gate","deck","weight","rack","berth"] else [true,true,true,true]) and holds == ([true,false,false,false] if id == "drain" else [true,true,true,true]),"%s: what still hangs and holds / %s %s" % [id,hangs,holds])
	return failures.is_empty()


var _id := ""                       # the piece looked at. A lambda would keep the first one.

func hand_() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Stance"): return false
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(3)
	var page: RefCounted = smith.brushes
	smith._tabs.brush.pressed.emit()
	page.choose("pipe")
	draw(between(Vector2i(120,120),Vector2i(360,120)))
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("placed"): return false
	_id = ui.applied.assemblies[-1].id
	var row := func() -> Dictionary: return Groups.find(ui.applied.assemblies,_id)
	var ends: int = row.call().sockets.size()
	var zones: int = row.call().zones.size()
	check(ends == 2 and zones > 0,"a pipe with two ends and its straps")
	# By hand: six cells out of its wall.
	var area := Groups.rect(row.call())
	var cells := PackedInt32Array()
	for i: int in 6: cells.append_array([area.position.x+20+i,area.position.y+4,0])
	check(ui.paint_editor.commit_cells(cells,"Paint"),"by hand")
	if not await settled_edit("by hand"): return false
	var up := func(what: String) -> Dictionary:
		smith.parts_list.choose([_id])
		smith.show_page("brush")
		smith.parts_list.chosen = [_id]
		check(page.take_up(),what+": taken up / "+smith._note.text)
		smith._process(0.01)
		return page._old
	var old: Dictionary = up.call("first")
	check(old.hand == 6 and old.other == 0,"six by hand, and the rest as it was / %s %s" % [old.hand,old.other])
	page.reseed(1)
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("another seed"): return false
	check(row.call().recipe.seed == 2 and row.call().sockets.size() == ends and row.call().zones.size() == zones,"changed, and it has its ends and straps still / %d %d" % [row.call().sockets.size(),row.call().zones.size()])
	old = up.call("second")
	check(old.hand == 6 and old.other == 0,"and the hand's work is still the hand's / %s %s" % [old.hand,old.other])
	key(KEY_ESCAPE)
	# Moved, turned and mirrored, by hand on the Place page.
	var standing: String = ""
	for how: Array in [[1,false,Vector2i(600,80)],[2,true,Vector2i(500,250)]]:
		smith.parts_list.choose([_id])
		smith.move_selected()
		smith.turn(how[0])
		if how[1]: key(KEY_M)
		if not await put_down(how[2]): return false
		check(row.call().has("recipe") and row.call().recipe.kind == "brush","turned, and it knows how it was made")
		standing = state().play
		var was_: Image = planes.image("play").duplicate()
		old = up.call("turned %s" % [how])
		check(old.hand == 6 and old.other == 0 and smith.found.conflicts.is_empty(),"six by hand, and as it was / %s %s %s" % [old.hand,old.other,smith.found.conflicts.slice(0,2)])
		check(Groups.rect(row.call()) == Rect2i(page.made.at,Assembly.size_of(page.made.asset)),"just where it stands")
		smith._process(0.01)
		smith.place_now()
		if not await settled_edit("again"): return false
		var diff := []
		if state().play != standing:
			var now_: Image = planes.image("play")
			for y: int in now_.get_height(): for x: int in now_.get_width(): if now_.get_pixel(x,y) != was_.get_pixel(x,y) and diff.size() < 12: diff.append([x,y,was_.get_pixel(x,y).r8,now_.get_pixel(x,y).r8])
		check(state().play == standing,"put back, nothing has changed / %s %s %s" % [how,diff,Groups.rect(row.call())])
	var frame: Dictionary = row.call().recipe.frame
	check(int(frame.turns) == 1 and frame.mirror,"both turnings together / %s" % frame)
	# Its line, pulled where it stands.
	up.call("bend")
	page._mode("bending",true)
	var node: int = page.nodes()[1]
	var p: Array = page.recipe.path[node]
	var on := Vector2i(Brush.outward(page.stance,Vector2(p[0],p[1])))
	press(on,true)
	move(on+Vector2i(40,0))
	press(on+Vector2i(40,0),false)
	p = page.recipe.path[node]
	check(Brush.outward(page.stance,Vector2(p[0],p[1])).distance_to(Vector2(on+Vector2i(40,0))) < 2.0 and page.made.has("asset"),"a handle goes where it is pulled")
	key(KEY_ESCAPE)
	# Saved and opened.
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "StanceKept"
	var rows: Array = ui.applied.assemblies.duplicate(true)
	check(ui.save_setup(),"saved / "+str(ui.message))
	if not await open(Layers.read_named("StanceKept"),"StanceKept"): return false
	check(ui.applied.assemblies == rows,"reopened with its recipe")
	ui.actions.invoke("studio.worldsmith")
	show(Rect2i(0,0,1024,576))
	await frames(3)
	old = up.call("reopened")
	check(old.hand == 6 and old.other == 0,"and it is taken up as it stands / %s %s" % [old.hand,old.other])
	key(KEY_ESCAPE)
	# What hangs goes on hanging the way it was drawn, until it is told to grow for here.
	smith.show_page("brush")
	page.choose("curtain")
	draw(between(Vector2i(100,60),Vector2i(200,60)))
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("curtain"): return false
	check(ui.applied.assemblies[-1].recipe.brush == "curtain","hangs from the roof / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	_id = ui.applied.assemblies[-1].id
	var hung := Groups.rect(row.call())
	smith.parts_list.choose([_id])
	smith.move_selected()
	smith.turn(3)
	if not await put_down(Vector2i(300,90)): return false
	up.call("curtain")
	check(page.made.has("error") and "not here" in page._ui.trouble.text and not smith.pinned,"there is no roof beside it here, and it says so / "+page._ui.trouble.text)
	check(page._ui.regrow.visible,"and offers to grow it for here")
	page.regrow()
	check(page.stance.is_empty() and page.made.has("asset") and not page.made.asset.recipe.has("frame") and Assembly.size_of(page.made.asset).y > 20,"down is down again / "+str(page.made.get("error","")))
	key(KEY_ESCAPE)
	# A mechanism on its side, and made longer there.
	smith.show_page("place")
	var made := smith.Mechanisms.make(smith.Mechanisms.fresh("carrier")) as Dictionary
	smith.take_in_hand(made.asset)
	smith.turn(1)
	if not await put_down(Vector2i(700,300)): return false
	_id = ui.applied.assemblies[-1].id
	var before := Groups.rect(row.call())
	smith.parts_list.choose([_id])
	check(smith.parts_list.rework(),"a turned mechanism is taken up / "+smith._note.text)
	smith._process(0.01)
	check(smith.piece.play.cells.size() > 0 and Assembly.size_of(smith.piece) == before.size,"as it stands / %s %s" % [Assembly.size_of(smith.piece),before.size])
	smith.reshape("width",120)
	check(Assembly.size_of(smith.piece) == before.size+Vector2i(0,32) and smith.piece.recipe.frame.turns == 1,"and is longer the way it lies / %s" % [Assembly.size_of(smith.piece)])
	return failures.is_empty()
