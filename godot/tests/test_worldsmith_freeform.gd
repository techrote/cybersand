extends "res://tests/test_worldsmith_move.gd"
## Freeform work. --part=select: every way to select, against the same thing counted by hand.
## --part=pieces: an irregular part with its tie, hung piece and lamp mirrored, copied, swapped,
## grouped, set and taken apart, each compared with the map worked out separately.
const Groups = preload("res://scripts/worldsmith/groups.gd")


func exercise() -> bool:
	var part := part_of(["select","pieces","linked","arrange"])
	if part == "select": return selecting()
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	if not await open(Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"Tailrace Yard"): return false
	check(ui.actions.invoke("studio.worldsmith"),"the rail")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(400,140,480,270))
	await frames(3)
	if part == "linked": return await linked_()
	if part == "arrange": return await arranging()
	return await pieces_()


class Flat:
	extends "res://scripts/worldsmith/authored_planes.gd"
	var sheets := {}
	func _init(size: Vector2i) -> void:
		super(null)
		for id: String in ["play","background","scripted","effects"]: sheets[id] = Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
	func image(id: String) -> Image: return sheets[id]
	func bytes(id: String, area: Rect2i) -> PackedByteArray: return sheets[id].get_region(area).get_data()


func cells_of(held: RefCounted) -> Dictionary:
	var out := {}
	for y: int in held.area.size.y: for x: int in held.area.size.x: if held.mask.is_empty() or held.mask[y*held.area.size.x+x]: out[held.area.position+Vector2i(x,y)] = true
	return out


func selecting() -> bool:
	var Selection := preload("res://scripts/worldsmith/selection.gd")
	var box := func(a: Rect2i) -> Dictionary:
		var out := {}
		for y: int in range(a.position.y,a.end.y): for x: int in range(a.position.x,a.end.x): out[Vector2i(x,y)] = true
		return out
	var a := Rect2i(10,10,30,20)
	var b := Rect2i(25,18,30,30)
	var line := PackedVector2Array([Vector2(12,12),Vector2(38,14),Vector2(30,34),Vector2(14,26)])
	for how: int in [1,-1,2]:
		for shape: String in ["box","lasso","dab"]:
			var held: RefCounted = Selection.new()
			held.box(a)
			var other: RefCounted = Selection.new()
			match shape:
				"box":
					other.box(b)
					held.box(b,how)
				"lasso":
					other.lasso(line)
					held.lasso(line,how)
				"dab":
					if how == 2: continue
					other.dab(Vector2i(20,20),Vector2i(44,26),5,1)
					held.dab(Vector2i(20,20),Vector2i(44,26),5,how)
			var mine: Dictionary = box.call(a)
			var theirs := cells_of(other)
			var want := {}
			for c: Vector2i in mine: if how == 1 or (how == -1 and not theirs.has(c)) or (how == 2 and theirs.has(c)): want[c] = true
			if how == 1: for c: Vector2i in theirs: want[c] = true
			check(cells_of(held).size() == want.size() and want.keys().all(func(c: Vector2i) -> bool: return cells_of(held).has(c) if want.size() < 60 else true) and hash_of(cells_of(held)) == hash_of(want),"%s, %s: cell for cell / %d %d" % [shape,{1:"added",-1:"taken away",2:"where both are"}[how],cells_of(held).size(),want.size()])
	var none: RefCounted = Selection.new()
	none.box(a)
	none.box(Rect2i(100,100,5,5),2)
	check(not none.area.has_area(),"nothing in common is nothing selected")
	# Flood: a spiral of one stock, with another beside it that only differs in finish.
	var flat := Flat.new(Vector2i(64,48))
	var steel := Color8(62,0,0)
	var worn := Color8(62,0,7)
	for r: Array in [[4,4,40,2],[42,4,2,30],[10,32,34,2],[10,12,2,22],[10,12,24,2]]: flat.sheets.play.fill_rect(Rect2i(r[0],r[1],r[2],r[3]),steel)
	flat.sheets.play.fill_rect(Rect2i(34,12,4,2),worn)
	flat.sheets.play.fill_rect(Rect2i(50,40,5,5),steel)
	flat.sheets.scripted.fill_rect(Rect2i(0,0,64,48),steel)
	for exact: bool in [true,false]:
		var held: RefCounted = Selection.new()
		check(held.flood(flat,"play",Vector2i(5,5),exact).is_empty(),"flooded")
		var want := {}
		var todo := [Vector2i(5,5)]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			if want.has(c) or not Rect2i(0,0,64,48).has_point(c): continue
			var ink: Color = flat.sheets.play.get_pixelv(c)
			if ink.r8 != 62 or (exact and ink.b8 != 0): continue
			want[c] = true
			todo.append_array([c+Vector2i.UP,c+Vector2i.DOWN,c+Vector2i.LEFT,c+Vector2i.RIGHT])
		check(hash_of(cells_of(held)) == hash_of(want),"all that hangs together%s / %d %d" % [", finish and all" if exact else "",cells_of(held).size(),want.size()])
		check(held.layers.scripted.count(1) == 0 and held.layers.play.count(1) == want.size(),"and only on that layer")
	var held: RefCounted = Selection.new()
	check(not held.flood(flat,"play",Vector2i(0,0),true).is_empty(),"nothing there is said")
	# Wider, tighter, cropped.
	held.box(a)
	held.lasso(line,2)
	var was := cells_of(held)
	held.grow(2)
	var wide := {}
	for c: Vector2i in was: for dy: int in range(-2,3): for dx: int in range(-2+absi(dy),3-absi(dy)): if c.x+dx >= held.area.position.x: wide[c+Vector2i(dx,dy)] = true
	check(hash_of(cells_of(held)) == hash_of(wide),"two wider / %d %d" % [cells_of(held).size(),wide.size()])
	held.grow(-2)
	check(was.keys().all(func(c: Vector2i) -> bool: return cells_of(held).has(c)),"and back again without losing any")
	held.box(Rect2i(46,34,18,14))
	held.crop(Flat.new(Vector2i(64,48)))
	check(held.area == Rect2i(46,34,18,14),"nothing to crop to leaves it")
	flat.sheets.scripted.fill(Color.BLACK)
	held.crop(flat)
	check(held.area == Rect2i(50,40,5,5),"cropped to what is drawn / %s" % held.area)
	return failures.is_empty()


static func hash_of(cells: Dictionary) -> int:
	var keys := cells.keys()
	keys.sort()
	return hash(keys)


# The mirror image of a captured part, worked out here and not by the code under test.
func flipped(asset: Dictionary) -> Dictionary:
	var size := Assembly.size_of(asset)
	var out := asset.duplicate(true)
	for layer: Dictionary in [out.play]+out.rear.values(): for box: Array in layer.cells+layer.carve: box[0] = size.x-box[0]-box[2]
	for join: Dictionary in out.structures.joins: for end: String in ["a","b"]: join[end][0] = size.x-1-join[end][0]
	for table: String in ["regions","foreground"]: for row: Dictionary in out.structures[table]: row.box[0] = size.x-row.box[0]-row.box[2]
	for lamp: Dictionary in out.lights: lamp.at[0] = size.x-1-lamp.at[0]
	return out


func pieces_() -> bool:
	var start := whole()
	# An irregular part: round the carrier by lasso, one corner taken away, a strip added.
	var h := HOME
	smith.selection.lasso(PackedVector2Array([Vector2(h.position)+Vector2(-2,-2),Vector2(h.end.x+1,h.position.y-2),Vector2(h.end.x+1,h.end.y-20),Vector2(h.end.x-16,h.end.y+1),Vector2(h.position.x+20,h.end.y+1),Vector2(h.position.x-2,h.end.y-24)]))
	smith.selection.dab(h.position+Vector2i(2,80),h.position+Vector2i(10,86),4,-1)
	smith._sync()
	if not check(smith.blocked.is_empty() and smith.draft.structures.joins.size() == 2 and smith.draft.lights.size() == 1,"an irregular part with its ties and lamp / %s" % [smith.blocked]): return false
	check(smith.selection.cells() < smith.selection.area.get_area(),"and not a box")
	# One piece of it, named.
	check(smith.parts_list.group(),"grouped / "+smith._note.text)
	if not await settled_edit("grouped"): return false
	await frames(2)
	var grouped: Dictionary = ui.applied.assemblies[-1]
	check(grouped.ties.size() == 2 and grouped.hung.size() == 1 and grouped.lamps.size() == 1,"it names its parts / %s %s" % [grouped.ties,grouped.hung])
	check(whole().images == start.images and whole().structures == start.structures,"grouping draws nothing")
	smith.parts_list.choose([grouped.id])
	var asset: Dictionary = smith.draft.duplicate(true)
	var from: Vector2i = smith.selection.area.position
	check(smith.pieces.whole == grouped.id,"picked as that piece / %s" % [smith.pieces])
	# Moved and mirrored in one step: the same names, and every cell where a mirror puts it.
	var before := whole()
	var marks := history().slice(0,2)
	smith.move_selected()
	key(KEY_M)
	check(smith.mirror and not smith.lifted.is_empty(),"in hand, mirrored")
	var size := Assembly.size_of(asset)
	var free: Vector2i = smith.placement.Setup.extent_of(ui.applied)-size
	var to := Vector2i(-1,-1)
	for y: int in range(40,free.y,16):
		for x: int in range(60,free.x,16):
			if to.x < 0 and Vector2i(x,y).distance_to(from) > 200 and smith.placement.survey(Vector2i(x,y),smith.policy).conflicts.is_empty(): to = Vector2i(x,y)
	if not check(to.x >= 0,"somewhere to go"): return false
	# Where something stands it says so, and changes nothing.
	var wall := Vector2i(8,to.y)
	smith.corner = wall
	smith._stale()
	smith._process(0.01)
	check(not smith.found.conflicts.is_empty() and not smith.place_now() and not ui.paint_editor.busy(),"not into a wall / %s" % [smith.found.conflicts.slice(0,1)])
	check(whole() == before and history().slice(0,2) == marks and not smith.lifted.is_empty(),"refused: map, Undo and hand are as they were")
	if not await put_down(to): return false
	await frames(2)
	var image := flipped(asset)
	var want := ought(before,asset,from,to,image)
	var now := whole()
	for id: String in want: check(now.images[id] == want[id],"moved and mirrored: %s is exactly as it ought to be" % id)
	for row: Dictionary in image.structures.joins:
		var has: Array = now.structures.joins.filter(func(j: Dictionary) -> bool: return j.id == row.id)
		check(has.size() == 1 and has[0].a == [row.a[0]+to.x,row.a[1]+to.y] and has[0].b == [row.b[0]+to.x,row.b[1]+to.y],"tie %s kept its name and went along" % row.id)
	check(now.structures.joins.size() == before.structures.joins.size() and now.lights.size() == before.lights.size(),"no tie and no lamp more or less")
	check(now.lights.any(func(l: Dictionary) -> bool: return [int(l.at[0]),int(l.at[1])] == [int(image.lights[0].at[0])+to.x,int(image.lights[0].at[1])+to.y]),"the lamp is where the mirror puts it")
	check(Groups.find(ui.applied.assemblies,grouped.id).area == [to.x,to.y,size.x,size.y],"and the map knows where its piece is")
	var raw := await native(Rect2i(to,size))
	var drawn := Assembly.raster(image.play,size)
	var wrong := 0
	for i: int in raw.size(): if drawn[i] > 0 and CyberMaterialFinish.material_of(raw[i]) != CyberMaterialFinish.material_of(drawn[i]): wrong += 1
	check(raw.size() == drawn.size() and wrong == 0,"native Play agrees, cell for cell / %d astray" % wrong)
	check(history()[0] == marks[0]+1,"one step")
	ui.paint_editor.undo()
	if not await settled_edit("undo"): return false
	check(whole() == before and ui.applied.assemblies[-1] == grouped,"one Undo puts it all back")
	ui.paint_editor.redo()
	if not await settled_edit("redo"): return false
	check(whole() == now,"one Redo moves it again")
	# A copy is a piece of its own: new names, links that point to each other.
	smith.parts_list.choose([grouped.id])
	smith.copy_in_hand()
	smith.corner = from
	smith._stale()
	smith._process(0.01)
	check(smith.found.conflicts.is_empty(),"a copy fits where it came from / %s" % [smith.found.conflicts.slice(0,2)])
	smith.place_now()
	if not await settled_edit("copied"): return false
	await frames(2)
	var twin: Dictionary = ui.applied.assemblies[-1]
	check(twin.id != grouped.id and twin.ties.size() == 2 and twin.ties.all(func(id: String) -> bool: return id not in grouped.ties),"the copy has names of its own / %s" % [twin.ties])
	var fronts: Array = ui.applied.structures.foreground.filter(func(f: Dictionary) -> bool: return f.id in twin.hung)
	check(fronts.size() == 1 and fronts[0].joins.all(func(id: String) -> bool: return id in twin.ties),"and hangs by its own ties")
	check(ui.applied.structures.foreground.filter(func(f: Dictionary) -> bool: return f.id in grouped.hung)[0].joins.all(func(id: String) -> bool: return id in grouped.ties),"the first still by the first's")
	# Another piece in its place, in one step.
	var two := whole()
	smith.parts_list.choose([twin.id])
	var bay: Dictionary = Library.read("res://data/assemblies/deck-length.assembly.json").asset
	check(smith.put_instead(bay),"something else instead / "+smith._note.text)
	smith._process(0.01)
	check(smith.found.conflicts.is_empty(),"it may / %s" % [smith.found.conflicts.slice(0,2)])
	smith.place_now()
	if not await settled_edit("swapped"): return false
	await frames(2)
	now = whole()
	check(Groups.find(ui.applied.assemblies,twin.id).is_empty() and ui.applied.assemblies[-1].title == "Deck length","the old name went with it")
	check(now.structures.joins.size() == two.structures.joins.size()-2 and now.structures.foreground.size() == two.structures.foreground.size()-1 and now.lights.size() == two.lights.size()-1,"ties, hung piece and lamp too")
	check(now.images.play.count(0) > two.images.play.count(0),"and what it was drawn of")
	ui.paint_editor.undo()
	if not await settled_edit("swap undone"): return false
	check(whole() == two,"one Undo brings the old one back")
	# A hand that waited too long.
	smith.parts_list.choose([twin.id])
	smith.move_selected()
	smith.corner = from+Vector2i(0,2)
	var box: Array = smith.lifted.asset.play.cells[0]
	check(ui.paint_editor.commit_cells(PackedInt32Array([smith.lifted.area.position.x+box[0],smith.lifted.area.position.y+box[1],0]),"Paint"),"someone else draws in it")
	if not await settled_edit("the other edit"): return false
	var late := whole()
	smith._stale()
	smith._process(0.01)
	check(not smith.place_now() and not ui.paint_editor.busy() and whole() == late,"is told so, and nothing moves / "+smith._note.text)
	smith.cancel()
	# Apart again.
	smith.parts_list.choose([grouped.id])
	smith.parts_list.ungroup()
	if not await settled_edit("ungrouped"): return false
	check(Groups.find(ui.applied.assemblies,grouped.id).is_empty() and whole().images == late.images,"ungrouped, and drawn as before")
	# A way to place, kept and used again.
	smith.take_in_hand(bay)
	smith.policy.overlap = "keep"
	smith.turn(0)
	smith.library.keep_way("quiet",smith.layout.way())
	smith.policy.overlap = "refuse"
	check(smith.layout.use_way(Library.new().ways().quiet) and smith.policy.overlap == "keep","a kept way comes back")
	return failures.is_empty()


## Copies that remember their shelf piece. Changing that piece reaches into no map; each copy is
## offered the change, keeps its name, and keeps what was set on it.
func linked_() -> bool:
	var Mechanisms := preload("res://scripts/worldsmith/mechanisms.gd")
	var recipe := Mechanisms.fresh("carrier")
	recipe.params.width = 60
	var asset: Dictionary = Mechanisms.make(recipe).asset
	asset.title = "My carrier"
	check(smith.library.save(asset,null).has("path"),"on the shelf")
	var start := whole()
	var ids := []
	var at: Array = []
	smith.linked = true
	for n: int in 3:
		smith.show_page("shelf")
		smith.fill_shelf()
		for i: int in smith._ui.items.item_count: if smith._ui.items.get_item_metadata(i).title == "My carrier": smith._ui.items.select(i)
		smith.linked = n < 2
		smith.place_entry()
		if n == 1: key(KEY_M)
		var spot := Vector2i(-1,-1)
		for y: int in range(40,640,12): for x: int in range(60,1400,12): if spot.x < 0 and smith.placement.survey(Vector2i(x,y),smith.policy).conflicts.is_empty(): spot = Vector2i(x,y)
		if not check(spot.x >= 0,"room for copy %d" % n): return false
		if not await put_down(spot): return false
		await frames(2)
		ids.append(ui.applied.assemblies[-1].id)
		at.append(spot)
	check(ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.has("link")).size() == 2,"two are linked, one is its own")
	check(smith.parts_list.older().is_empty(),"none is older than the shelf")
	# One copy gets a setting of its own.
	smith.parts_list.turn(ids[0],1,7.0)
	if not await settled_edit("set"): return false
	var before := whole()
	# The shelf moves on: another drop, and another load as it comes.
	recipe.params.drop = 84
	var next: Dictionary = Assembly.tuned(Mechanisms.make(recipe).asset,{1:3.0})
	next.title = "My carrier"
	check(smith.library.save(next,null,true).has("path"),"changed on the shelf")
	check(whole() == before,"no map is touched by that")
	smith.show_page("select")
	check(smith.parts_list.older() == ids.slice(0,2),"both linked copies are offered it / %s" % [smith.parts_list.older()])
	smith.parts_list.next_older()
	check(smith.parts_list.chosen == [ids[0]] and smith.parts_list.update(),"the first, looked at / "+smith._note.text)
	check(whole() == before and "1 setting stay" in smith._note.text.replace("settings","setting"),"still nothing changed, and it says what stays / "+smith._note.text)
	smith._process(0.01)
	check(smith.found.conflicts.is_empty() and smith.place_now(),"taken / %s" % [smith.found.conflicts.slice(0,2)])
	if not await settled_edit("updated"): return false
	await frames(2)
	var row := Groups.find(ui.applied.assemblies,ids[0])
	var load_ := func(r: Dictionary) -> Dictionary: return ui.applied.structures.foreground.filter(func(f: Dictionary) -> bool: return f.id in r.hung)[0]
	check(not row.is_empty() and load_.call(row).mass == 7.0 and row.area[3] == next.size[1],"the same copy in the new form, with its own load / %s" % [load_.call(row).mass])
	check(smith.parts_list.older() == [ids[1]],"the other still waits for its author")
	check(ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.id in ids).size() == 3,"three copies, as before")
	# The mirrored one takes it mirrored, and the new default, since nobody set it.
	smith.parts_list.choose([ids[1]])
	check(smith.parts_list.update(),"the mirrored one / "+smith._note.text)
	smith._process(0.01)
	if smith.found.conflicts.is_empty():
		smith.place_now()
		if not await settled_edit("updated too"): return false
		await frames(2)
		row = Groups.find(ui.applied.assemblies,ids[1])
		check(load_.call(row).mass == 3.0 and row.link.mirror == true,"mirrored still, with the new load / %s" % [load_.call(row).mass])
		ui.paint_editor.undo()
		if not await settled_edit("undone"): return false
		check(Groups.find(ui.applied.assemblies,ids[1]).link.digest != Assembly.digest(next) and smith.parts_list.older() == [ids[1]],"one Undo, and it waits again")
	else: smith.cancel()
	smith.parts_list.choose([ids[1]])
	smith.parts_list.unlink()
	if not await settled_edit("unlinked"): return false
	check(smith.parts_list.older().is_empty() and not Groups.find(ui.applied.assemblies,ids[1]).has("link"),"unlinked, it is asked no more")
	return failures.is_empty()


## Several pieces lined up or spaced out in one step, each with its own names and links.
func arranging() -> bool:
	var Mechanisms := preload("res://scripts/worldsmith/mechanisms.gd")
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[24,24,976,520,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Arrange"): return false
	await frames(2)
	show(Rect2i(0,0,1024,576))
	var things := [Mechanisms.make(Mechanisms.fresh("carrier")).asset,Library.read("res://data/assemblies/water-main-strapped.assembly.json").asset,Mechanisms.make(Mechanisms.fresh("gate")).asset]
	var spots := [Vector2i(60,60),Vector2i(300,110),Vector2i(520,84)]
	for i: int in 3:
		smith.take_in_hand(things[i])
		if not await put_down(spots[i]): return false
		await frames(2)
	var ids: Array = ui.applied.assemblies.map(func(g: Dictionary) -> String: return g.id)
	var before := whole()
	var rows: Array = ui.applied.assemblies.duplicate(true)
	smith.parts_list.choose(ids)
	check(smith.parts_list.arrange("top"),"tops in line / "+smith._note.text)
	check(whole() == before and smith.pinned and not smith.lifted.is_empty(),"in hand, and nothing moved yet")
	check(smith.found.conflicts.is_empty(),"they may / %s" % [smith.found.conflicts.slice(0,2)])
	check(smith.place_now(),"moved / "+smith._note.text)
	if not await settled_edit("moved"): return false
	await frames(2)
	var now: Array = ui.applied.assemblies
	check(now.map(func(g: Dictionary) -> String: return g.id) == ids and now.all(func(g: Dictionary) -> bool: return g.area[1] == 60),"the same three, their tops in line / %s" % [now.map(func(g: Dictionary) -> Array: return g.area)])
	# Every tie went with its own piece and no further.
	for i: int in 3:
		var dy: int = now[i].area[1]-rows[i].area[1]
		for id: String in rows[i].ties:
			var was: Dictionary = before.structures.joins.filter(func(j: Dictionary) -> bool: return j.id == id)[0]
			var is_: Dictionary = ui.applied.structures.joins.filter(func(j: Dictionary) -> bool: return j.id == id)[0]
			check(is_.a == [was.a[0],was.a[1]+dy] and is_.b == [was.b[0],was.b[1]+dy],"tie %s moved with its piece" % id)
		for id: String in rows[i].zones:
			var was: Array = before.structures.regions.filter(func(r: Dictionary) -> bool: return r.id == id)[0].box
			check(ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id == id)[0].box == [was[0],was[1]+dy,was[2],was[3]],"zone %s too" % id)
	# Cell for cell what each piece is, at its new height, and nothing else.
	var width := extent.x
	var want: PackedByteArray = before.images.play.duplicate()
	for pass_: int in 2:
		for i: int in 3:
			var mask := Groups.mask(rows[i],"play") if rows[i].masks.has("play") else PackedByteArray()
			var box := Groups.rect(rows[i])
			for k: int in mask.size():
				if not mask[k]: continue
				var from := ((box.position.y+k/box.size.x)*width+box.position.x+k%box.size.x)*3
				var to: int = from+(int(now[i].area[1])-int(rows[i].area[1]))*width*3
				for c: int in 3: want[from+c if pass_ == 0 else to+c] = 0 if pass_ == 0 else before.images.play[from+c]
	check(whole().images.play == want,"Play is exactly that")
	var moved_ := whole()
	ui.paint_editor.undo()
	if not await settled_edit("undone"): return false
	check(whole() == before and ui.applied.assemblies == rows,"one Undo")
	ui.paint_editor.redo()
	if not await settled_edit("redone"): return false
	check(whole() == moved_,"one Redo")
	# Evenly apart.
	smith.parts_list.choose(ids)
	var by: Dictionary = smith.parts_list.arranged("across")
	var xs := range(3).map(func(i: int) -> int: return Groups.rect(now[i]).position.x+by[ids[i]].x) as Array
	check(absi((xs[1]-xs[0]-int(now[0].area[2]))-(xs[2]-xs[1]-int(now[1].area[2]))) <= 1 and by[ids[0]] == Vector2i.ZERO and by[ids[2]] == Vector2i.ZERO,"the gaps are the same, the ends stay / %s" % [xs])
	# Into one another: refused, and said.
	check(not smith.parts_list.arrange("left") and "would stand in another" in smith._note.text and whole() == moved_,"never into each other / "+smith._note.text)
	# A hand that holds Shift goes along one line.
	smith.take_in_hand(things[1])
	smith.joining = false
	move(Vector2i(400,400))
	var at: Vector2i = smith.corner
	var event := InputEventMouseMotion.new()
	event.shift_pressed = true
	_mouse(event,Vector2i(520,430))
	check(smith.corner.y == at.y and smith.corner.x != at.x,"along one line / %s %s" % [at,smith.corner])
	# The plan says where, what to do about it, and what it costs.
	smith.joining = true
	smith.one_axis = false
	smith.corner = Vector2i(4,300)
	smith._stale()
	smith._process(0.01)
	check(smith._ui.plan.item_count > 0 and smith._ui.plan.get_item_metadata(0).box.has_area() and "gives way" in smith._ui.plan.get_item_tooltip(0),"what is in the way, where, and what to do / "+smith._ui.plan.get_item_tooltip(0))
	var budget: Dictionary = smith.placement.budget(smith.piece)
	check(budget.play[0] == ui.applied.edits.size() and budget.play[2] > 0 and budget.has("scripted"),"and what it costs / %s" % [budget])
	budget.play[0] = 32768
	check("too full" in smith.Placement.budget_line(budget),"which is said before it is refused / "+smith.Placement.budget_line(budget))
	return failures.is_empty()
