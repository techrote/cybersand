extends "res://tests/test_worldsmith_freeform.gd"
## Working assemblies. --part=make: every size there is, on paper. --part=ties, slab, drain: the
## same assembly with two settings, in native play, where one holds and the other does not.
## --part=hand: sized, set, placed, reshaped and set again through the rail.
const Mechanisms = preload("res://scripts/worldsmith/mechanisms.gd")
const PARTS := ["make","hand","ties","slab","drain"]


func exercise() -> bool:
	var part := part_of(PARTS)
	if part == "make": return sizes()
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[24,24,976,520,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Mechanisms"): return false
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	match part:
		"ties": return await ties()
		"slab": return await slab()
		"drain": return await drain()
	return await hand()


# With a display the World is often in the middle of a step, and then neither reads nor takes a cut.
func spend(turns: int) -> void:
	if host.paused: ui.toggle_pause()
	await super(turns)
	if not host.paused: ui.toggle_pause()
	await until(func() -> bool: return not ctl.fault.is_empty() or ctl.material._boundary(),"the World at rest")


static func of(id: String, params := {}, knobs := {}) -> Dictionary:
	var recipe := Mechanisms.fresh(id)
	recipe.params.merge(params,true)
	var made := Mechanisms.make(recipe)
	return Assembly.tuned(made.asset,knobs) if made.has("asset") else made


func sizes() -> bool:
	for id: String in Mechanisms.KINDS:
		var rows: Array = Mechanisms.KINDS[id][2]
		var tried := [{}]
		for row: Array in rows: tried.append_array([{row[0]:row[2]},{row[0]:row[3]}])
		tried.append_array([rows.reduce(func(all: Dictionary, r: Array) -> Dictionary: return all.merged({r[0]:r[2]}),{}),rows.reduce(func(all: Dictionary, r: Array) -> Dictionary: return all.merged({r[0]:r[3]}),{})])
		for params: Dictionary in tried:
			var asset := of(id,params)
			if not check(not asset.has("error"),"%s %s / %s" % [id,params,asset.get("error","")]): continue
			var size := Assembly.size_of(asset)
			var cells := Assembly.raster(asset.play,size) if not asset.play.cells.is_empty() else PackedInt32Array()
			for join: Dictionary in asset.structures.joins:
				for end: Array in [["a","ma"],["b","mb"]]: check(CyberMaterialFinish.material_of(cells[join[end[0]][1]*size.x+join[end[0]][0]]) == join[end[1]],"%s %s: tie %s has its steel" % [id,params,join.id])
			for front: Dictionary in asset.structures.foreground:
				var box := Structures.rect(front)
				var free := true
				for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x): free = free and cells[y*size.x+x] <= 0
				check(free and box.get_area() <= 4096,"%s %s: %s hangs in open space" % [id,params,front.id])
			# Machines have a left and a right, and say so. Everything else mirrors.
			var mirrored := Assembly.turned(asset,0,true)
			check(mirrored.has("asset") != asset.has("crew") and (mirrored.has("asset") or "left and a right" in mirrored.error),"%s mirrors, or says why not / %s" % [id,mirrored.get("error","")])
		check(Assembly.digest(of(id)) == Assembly.digest(of(id)) and Assembly.decode(Assembly.text(of(id))).has("asset"),id+" is the same again, and from a file")
	var spare := of("carrier",{},{0:1.0})
	check(spare.structures.foreground[0].joins == ["main tie","spare tie"] and of("carrier").structures.foreground[0].joins == ["main tie"],"a setting links the spare")
	check(of("weight",{},{0:900.0}).structures.regions.filter(func(r: Dictionary) -> bool: return r.id == "slab")[0].impact_threshold == 900.0,"a setting is the owner's own field")
	check(of("lamps",{"count":4},{0:1.5}).lights.all(func(l: Dictionary) -> bool: return is_equal_approx(l.strength,1.5)),"all lamps together")
	check(Mechanisms.make(Mechanisms.fresh("carrier").merged({"mechanism":"teleporter"},true)).has("error") and of("gate",{"width":4000}).has("error"),"what it does not know it refuses")
	var said := Capture.works(of("carrier"),[])
	check(said.any(func(r: Dictionary) -> bool: return r.part == "Ties" and r.n == 2 and r.goes == "along") and said.any(func(r: Dictionary) -> bool: return r.part == "Hung loads and gates"),"it says what works / %s" % [said])
	return failures.is_empty()


func put(asset: Dictionary, at: Vector2i) -> Dictionary:
	placement.use(asset)
	if not await place(at,Placement.POLICY,"completed"): return {}
	return ui.applied.assemblies[-1]


func awake() -> bool:
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	if host.paused: ui.toggle_pause()
	await spend(20)
	return check(ui.applied.structures.joins.all(func(j: Dictionary) -> bool: return ctl.structures._attached.get(j.id,false)),"every tie holds while nobody cuts it / %s" % [ui.applied.structures.joins.filter(func(j: Dictionary) -> bool: return not ctl.structures._attached.get(j.id,false)).map(func(j: Dictionary) -> String: return j.id)])


func ties() -> bool:
	var one := await put(of("carrier"),Vector2i(40,40))
	var two := await put(of("carrier",{},{0:1.0}),Vector2i(200,40))
	var gate := await put(of("gate"),Vector2i(360,40))
	var half := await put(of("gate"),Vector2i(500,40))
	var deck := await put(of("deck"),Vector2i(640,40))
	var still := await put(of("deck",{"width":120}),Vector2i(860,40))
	if [one,two,gate,half,deck,still].any(func(g: Dictionary) -> bool: return g.is_empty()): return false
	var box: Array = ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id == deck.zones[1])[0].box
	if not await awake(): return false
	var phase := func(g: Dictionary) -> String: return ui.foreground.state(g.hung[0]).get("phase","attached")
	check([one,two,gate,half].all(func(g: Dictionary) -> bool: return phase.call(g) == "attached"),"everything hangs first")
	for id: String in [one.ties[0],two.ties[0],gate.ties[0],gate.ties[1],half.ties[0],deck.ties[0],deck.ties[1]]: check(ctl.structures.cut_join(id),"cut "+id)
	await spend(90)
	check(phase.call(one) != "attached","the load on one tie comes down / "+phase.call(one))
	check(phase.call(two) == "attached","with its spare linked it stays / "+phase.call(two))
	check(phase.call(gate) != "attached" and phase.call(half) == "attached","the gate falls off both ties, and hangs on one / %s %s" % [phase.call(gate),phase.call(half)])
	var steel := func(b: Array) -> int:
		var n := 0
		for x: int in range(b[0],b[0]+b[2],4):
			var hit: Dictionary = ctl.material.inspect(Vector2i(x,b[1]+6))
			if int(hit.get("material",0)) == 62 and not hit.has("body"): n += 1
		return n
	var other: Array = ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id == still.zones[1])[0].box
	print("WS  deck let go ",steel.call(box)," of ",box[2]/4,", deck left alone ",steel.call(other)," of ",other[2]/4)
	check(steel.call(box) < box[2]/8 and steel.call(other) > other[2]/4-3,"the slung deck comes down when its ties go, and stands when they do not")
	return check(ctl.fault.is_empty(),"no fault / "+ctl.fault)


func slab() -> bool:
	var weak := await put(of("weight"),Vector2i(60,40))
	var strong := await put(of("weight",{},{0:2000.0}),Vector2i(300,40))
	if weak.is_empty() or strong.is_empty(): return false
	var slabs: Array = [weak,strong].map(func(g: Dictionary) -> Array: return ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id in g.zones and str(r.id).begins_with("slab"))[0].box)
	if not await awake(): return false
	for g: Dictionary in [weak,strong]: check(ctl.structures.cut_join(g.ties[0]),"let the weight go")
	await spend(120)
	var left: Array = slabs.map(func(b: Array) -> float:
		var n := 0
		for x: int in range(b[0],b[0]+b[2]):
			var hit: Dictionary = ctl.material.inspect(Vector2i(x,b[1]+4))
			if int(hit.get("material",0)) == 46 and not hit.has("body"): n += 1
		return float(n)/b[2])
	print("WS  slabs left ",left)
	check(left[0] < 0.9 and left[1] > 0.95,"the slab breaks at 40 and holds at 2000, and nothing else differs / %s" % [left])
	return check(ctl.fault.is_empty(),"no fault / "+ctl.fault)


func drain() -> bool:
	var open_ := await put(of("drain"),Vector2i(80,60))
	var shut := await put(of("drain"),Vector2i(420,60))
	if open_.is_empty() or shut.is_empty(): return false
	var tank := func(g: Dictionary) -> Rect2i: return Rect2i(g.area[0]+8,g.area[1],int(g.area[2])-16,72)
	var wet := func(area: Rect2i) -> int:
		var n := 0
		for y: int in range(area.position.y,area.end.y,2): for x: int in range(area.position.x,area.end.x,4): if int(ctl.material.inspect(Vector2i(x,y)).get("material",0)) == 3: n += 1
		return n
	if not await awake(): return false
	var before := [wet.call(tank.call(open_)),wet.call(tank.call(shut))]
	var plug: Array = ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id in open_.zones and str(r.id).begins_with("plug"))[0].box
	for y: int in range(plug[1]-1,plug[1]+plug[3]+2,3): for x: int in range(plug[0]-1,plug[0]+plug[2]+2,3): if int(ctl.material.inspect(Vector2i(x,y)).get("material",0)) == 76: ctl.cut(Vector2i(x,y))
	await spend(260)
	var after := [wet.call(tank.call(open_)),wet.call(tank.call(shut))]
	print("WS  water ",before," -> ",after)
	check(before[0] > 100 and after[0] < before[0]*0.5,"cut, the chamber empties")
	check(after[1] > before[1]*0.95,"uncut, the other keeps its water")
	return check(ctl.fault.is_empty(),"no fault / "+ctl.fault)


func hand() -> bool:
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(3)
	var start := whole()
	smith.show_page("shelf")
	smith._ui.find.text = "hanging carrier mechanism"
	smith._ui.find.text_changed.emit("")
	if not check(smith._ui.items.item_count == 1,"on the shelf / %d" % smith._ui.items.item_count): return false
	smith._ui.items.select(0)
	smith._describe_entry()
	smith._ui.use.pressed.emit()
	check(smith.page == "place" and smith._ui.shape.get_child_count() == 6,"in hand, with its size and settings / %d" % smith._ui.shape.get_child_count())
	smith.corner = Vector2i(200,40)
	check(smith.reshape("width",120.0) and smith.piece.size[0] == 144,"another width / %s" % [smith.piece.size])
	smith.tune(1,5.0)
	check(smith.piece.structures.foreground[0].mass == 5.0 and smith.reshape("drop",80.0) and smith.piece.structures.foreground[0].mass == 5.0,"a setting stays when the size changes")
	if not await put_down(Vector2i(200,40)): return false
	await frames(2)
	var placed := whole()
	var row: Dictionary = ui.applied.assemblies[-1]
	check(row.recipe.params.width == 120 and row.knobs.size() == 3,"the map remembers size and settings")
	smith.parts_list.choose([row.id])
	check(smith.parts_list.reads(row.knobs[1],row) == 5.0,"read from the owner")
	# A setting on what stands: one field of one owner, in one step.
	check(smith.parts_list.turn(row.id,0,1.0),"link the spare / "+smith._note.text)
	if not await settled_edit("linked"): return false
	var linked := whole()
	check(linked.images == placed.images and ui.applied.structures.foreground[-1].joins == row.ties and smith.parts_list.reads(row.knobs[0],row) == 1.0,"the spare is linked, and nothing was drawn / %s" % [ui.applied.structures.foreground[-1].joins])
	ui.paint_editor.undo()
	if not await settled_edit("unlinked"): return false
	check(whole() == placed and smith.parts_list.reads(row.knobs[0],row) == 0.0,"one Undo")
	ui.paint_editor.redo()
	if not await settled_edit("relinked"): return false
	check(whole() == linked,"one Redo")
	# Inside a group its settings are still its own, and reached from the group.
	smith.parts_list.choose([row.id])
	smith.selection.named = {}
	smith.selection.box(Rect2i(190,30,170,180))
	smith._sync()
	check(smith.parts_list.group(),"grouped / "+smith._note.text)
	if not await settled_edit("grouped"): return false
	await frames(2)
	var outer: Dictionary = ui.applied.assemblies[-1]
	smith.parts_list.choose([outer.id])
	var inner: Array = smith.parts_list._with_knobs()
	check(inner.size() == 1 and inner[0].id == row.id and inner[0].parent == outer.id,"its settings are reached from the group / %s" % [inner.map(func(r: Dictionary) -> String: return r.title)])
	check(smith.parts_list.turn(row.id,1,9.0),"set from there")
	if not await settled_edit("set inside"): return false
	check(ui.applied.structures.foreground[-1].mass == 9.0 and ui.applied.structures.foreground[-1].joins == row.ties and Groups.find(ui.applied.assemblies,row.id).ties == row.ties,"one field changed, every name and link kept")
	for n: int in 2:
		ui.paint_editor.undo()
		if not await settled_edit("back out"): return false
	check(whole() == linked,"and back")
	# Another size in its place keeps the setting.
	smith.parts_list.choose([row.id])
	check(smith.parts_list.reshape(),"taken up / "+smith._note.text)
	check(smith.piece.structures.foreground[0].joins.size() == 2 and smith.pinned,"as it is set now")
	smith.reshape("tall",20.0)
	smith._process(0.01)
	check(smith.found.conflicts.is_empty(),"fits / %s" % [smith.found.conflicts])
	if not check(smith.place_now(),"changed / "+smith._note.text): return false
	if not await settled_edit("changed"): return false
	await frames(2)
	check(ui.applied.structures.foreground.size() == 1 and ui.applied.structures.foreground[0].box[3] == 20 and ui.applied.structures.joins.size() == 2 and ui.applied.assemblies.size() == 1,"one carrier still, the new size")
	ui.paint_editor.undo()
	if not await settled_edit("change undone"): return false
	check(whole() == linked,"one Undo brings the old size back")
	# Cleared, it takes everything of its own along.
	smith.parts_list.choose([row.id])
	smith.clear_selected()
	if not await settled_edit("cleared"): return false
	check(whole().images == start.images and ui.applied.get("structures",{}).get("joins",[]).is_empty() and ui.applied.get("structures",{}).get("foreground",[]).is_empty() and not ui.applied.has("assemblies"),"cleared whole / %s" % [ui.applied.get("structures")])
	# A tie that hangs from outside finds another support only when it is told to.
	ui.paint_editor.undo()
	if not await settled_edit("back"): return false
	smith.selection.box(Rect2i(202,50,140,110))
	smith._sync()
	check(smith.draft.sockets.any(func(s: Dictionary) -> bool: return s.has("join")),"taken without its header, it hangs from outside / %s" % [smith.relations.map(func(r: Dictionary) -> String: return r.why)])
	smith.copy_in_hand()
	smith.corner = Vector2i(600,300)
	smith._stale()
	smith._process(0.01)
	check(smith.found.conflicts.any(func(c: Dictionary) -> bool: return "at its support" in c.why),"where nothing holds it says so / %s" % [smith.found.conflicts.slice(0,1)])
	smith._ui.reach.pressed.emit()
	check("not fixed" in smith._note.text or "holds on to" in smith._note.text,"and it looks for one when told / "+smith._note.text)
	return failures.is_empty()
