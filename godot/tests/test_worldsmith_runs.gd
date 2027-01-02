extends "res://tests/test_worldsmith_move.gd"
## Construction grammar. --part=plan: families, laid on paper. --part=hand: the same by pointer
## and keys on a real map, with what is refused, put right, undone, saved and reopened.
const Runs = preload("res://scripts/worldsmith/runs.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")


func exercise() -> bool:
	match part_of(["plan","hand","rework"]):
		"plan": return plan()
		"rework": return await reworked()
	return await hand()


static func shelf(name_: String) -> Array:
	var out := []
	for file: String in DirAccess.get_files_at("res://data/assemblies"):
		var got := Library.read("res://data/assemblies/"+file)
		if got.has("asset") and got.asset.sockets.any(func(s: Dictionary) -> bool: return s.get("family","") == name_) and "by hand" not in got.asset.tags: out.append(got.asset)
	return out


func plan() -> bool:
	var routes := [[Vector2i(300,300),Vector2i(900,300)],[Vector2i(900,300),Vector2i(300,300)],[Vector2i(300,300),Vector2i(900,300),Vector2i(900,760)],
		[Vector2i(300,300),Vector2i(300,800),Vector2i(820,800),Vector2i(820,420)],[Vector2i(300,300),Vector2i(840,700)]]
	for name_: String in ["root passage","limb","main","conduit","girder","trunk","gallery"]:
		var kit := Runs.new(name_,shelf(name_))
		check(Runs.ROLES.slice(0,3).all(func(r: String) -> bool: return kit.has(r)) and kit.has("end"),"%s has lengths, a corner, a branch and an end / %s" % [name_,kit.line()])
		for n: int in routes.size():
			var made := kit.build("t",routes[n],{"seed":n+3})
			if not check(made.has("asset"),"%s route %d / %s" % [name_,n,made.get("error","")]): continue
			joined(made.laid,"%s route %d" % [name_,n])
			var last: Dictionary = made.laid.parts[-1]
			var far := Rect2i(last.at,Assembly.size_of(last.asset))
			check(Vector2(far.get_center()-routes[n][-1]).length() < maxf(70.0,far.size.length()*0.5+20.0),"%s route %d ends where the hand did / %s %s" % [name_,n,far,routes[n][-1]])
			check(Assembly.digest(made.asset) == Assembly.digest(kit.build("t",routes[n],{"seed":n+3}).asset),"%s route %d is the same again" % [name_,n])
			var told := Runs.again(JSON.parse_string(JSON.stringify(made.asset.recipe)),made.at)
			var twice := kit.build("t",told.points,told.options)
			check(twice.get("at") == made.at and Assembly.digest(twice.asset) == Assembly.digest(made.asset),"%s route %d is laid again from what it remembers" % [name_,n])
			check(made.asset.groups.size() == made.laid.parts.size() and Assembly.problem(made.asset).is_empty(),"%s route %d is made of its pieces" % [name_,n])
		var mixed := range(1,9).map(func(s: int) -> String: return Assembly.digest(kit.build("t",routes[0],{"seed":s}).asset))
		check(mixed.any(func(d: String) -> bool: return d != mixed[0]) or name_ == "girder","%s varies with the seed" % name_)
		var tee := kit.build("t",routes[0],{"seed":2,"tees":[Vector2i(600,360)]})
		check(tee.has("asset") and "tee" in tee.laid.roles and tee.asset.sockets.any(func(s: Dictionary) -> bool: return s.facing == "down"),"%s branches and leaves the branch open" % name_)
	# What is not in the family is not made up.
	var deck := Runs.new("deck",shelf("deck"))
	var bent := deck.lay([Vector2i(300,300),Vector2i(900,300),Vector2i(900,760)])
	check(bent.has("error") and "no corner" in bent.error,"a deck has no corner and says so / "+str(bent.get("error")))
	check(deck.lay([Vector2i(300,300),Vector2i(300,760)]).has("error"),"and no length that runs down")
	var far := deck.build("t",[Vector2i(300,300),Vector2i(900,300)],{"seed":1,"every":3})
	check(far.laid.parts.any(func(p: Dictionary) -> bool: return p.asset.title == "Deck on braces"),"every third is the marked one")
	# Sockets that do not fit say why.
	var a := {"id":"a","at":[0,0],"facing":"right","kind":"edge","family":"deck","span":6,"stock":"steel"}
	var b := {"id":"b","at":[1,0],"facing":"left","kind":"edge","family":"deck","span":6,"stock":"steel"}
	check(Assembly.misfit(a,b).is_empty() and Assembly.mates(a,b),"alike and face to face")
	for other: Array in [[{"family":"girder"},"deck does not join girder"],[{"span":16},"6 wide meets 16 wide"],[{"stock":"wood"},"steel does not join wood"],[{"kind":"decor"},"edge does not join decor"]]:
		check(Assembly.misfit(a,b.merged(other[0],true)) == other[1],"refused: "+other[1])
	check(Assembly.misfit(a,b.merged({"span":9,"give":3},true)).is_empty(),"a socket may give")
	check(not Assembly.mates(a,b.merged({"facing":"right"},true)) and not Assembly.mates(a,b.merged({"at":[1,1]},true)),"offset or turned away is no joint")
	# Looks are not contact.
	var open := Runs.Assembly
	var Placement_ := preload("res://scripts/worldsmith/placement.gd")
	var nothing := func(_c: Vector2i) -> int: return 0
	check(Placement_.contact(a,b,nothing).touch == 0 and "Not joined" in Placement_.joint_line(Placement_.contact(a,b,nothing).merged({"with":"x"})),"a joint with no cells in it is not joined")
	check("Nothing holds" in Placement_.joint_line({"kind":"decor","touch":0,"of":6,"with":"x"}),"what only looks joined says so")
	# Rows and pairs.
	var one: Dictionary = shelf("girder").filter(func(p: Dictionary) -> bool: return p.title == "Girder splice")[0]
	var row := Runs.row(one,Vector2i(100,100),Vector2i(400,110),20,true)
	check(row.parts.size() == 8 and row.parts[-1].at.x+15 == 399 and Runs.joined("t",row).has("asset"),"a row ends where the hand did / %s %s" % [row.parts.size(),row.parts[-1].at])
	var lamp: Dictionary = Library.read("res://data/assemblies/bulkhead-lamp.assembly.json").asset
	var pair := Runs.joined("t",Runs.pair(lamp,Vector2i.ZERO,60))
	check(pair.has("asset") and pair.asset.lights.size() == 2 and is_equal_approx(fposmod(float(pair.asset.lights[1].aim),360.0),fposmod(180.0-float(pair.asset.lights[0].aim),360.0)),"a pair shines both ways")
	check(Runs.joined("t",{"parts":[{"asset":one,"at":Vector2i.ZERO},{"asset":shelf("limb")[0],"at":Vector2i(4,0)}]}).has("error"),"two things in one place are refused")
	# A piece of pieces turns, mirrors and comes apart.
	var run_ := Runs.new("main",shelf("main")).build("t",routes[2],{"seed":4})
	for how: Array in [[1,false],[0,true],[3,true]]:
		var turned := Assembly.turned(run_.asset,how[0],how[1])
		check(turned.has("asset") and Assembly.problem(turned.asset).is_empty(),"turned %s / %s" % [how,turned.get("error","")])
		if turned.has("asset"): inside(turned.asset,"turned %s" % [how])
	inside(run_.asset,"as laid")
	return failures.is_empty()


## A kept run taken up again: what changes, what stays the same one, and what is refused.
func reworked() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[40,40,944,496,0],[700,360,284,176,40]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Rework"): return false
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(3)
	hold("Water main")
	var lay: RefCounted = smith.layout
	lay._ui.run.pressed.emit()
	sweep([Vector2i(80,100),Vector2i(300,100),Vector2i(420,100)])
	sweep([lay.points[-1],Vector2i(420,200),Vector2i(420,330)])
	lay.every = 2
	lay.again()
	smith._process(0.01)
	key(KEY_ENTER)
	if not await settled_edit("laid"): return false
	await frames(2)
	var first: Dictionary = ui.applied.assemblies[0].duplicate(true)
	var kids: Array = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.parent == first.id)
	check(first.recipe.kind == "run" and first.zones.size() > 0 and smith.parts_list.held()[0].id == first.id,"it remembers how it was laid / %s" % [first.recipe.get("route")])
	# Someone sets a strap of it stronger. That has to last.
	var doc_: Dictionary = ui.applied.structures.duplicate(true)
	var strap: String = kids.filter(func(g: Dictionary) -> bool: return g.zones.size() > 0)[0].zones[0]
	for r: Dictionary in doc_.regions: if r.id == strap: r.strength = 33.0
	ui.applied.structures = doc_
	smith.placement.fence()
	var placed := whole()
	# Taken up as it stands: nothing to change.
	smith.parts_list.choose([first.id])
	check(smith.parts_list.rework(),"taken up / "+smith._note.text)
	var got: Dictionary = lay.changes()
	check(got.added.is_empty() and got.gone.is_empty() and got.kept.size() == kids.size(),"as it stands, nothing would change / %d %d %d" % [got.added.size(),got.gone.size(),got.kept.size()])
	check(whole() == placed,"and nothing has")
	# Its corner pulled over: the parts before it stay the very same ones.
	sweep([lay.points[1],Vector2i(460,104),Vector2i(560,102)])
	got = lay.changes()
	check(got.added.size() > 0 and got.gone.size() > 0 and got.kept.size() > 2,"it tells what stays, comes and goes / "+lay.changes_line())
	check(whole() == placed,"and has still changed nothing")
	smith._process(0.01)
	check(smith.found.conflicts.is_empty(),"it fits / %s" % [smith.found.conflicts.slice(0,2)])
	check(smith.place_now(),"changed / "+smith._note.text)
	if not await settled_edit("changed"): return false
	await frames(2)
	var now: Array = ui.applied.assemblies
	check(now[0].id == first.id and now[0].title == first.title,"it is still that piece")
	var stay: Array = kids.filter(func(k: Dictionary) -> bool: return now.any(func(g: Dictionary) -> bool: return g.id == k.id and g.area == k.area and g.zones == k.zones))
	check(stay.size() == got.kept.size(),"%d parts kept their names and zones / %d" % [got.kept.size(),stay.size()])
	check(ui.applied.structures.regions.any(func(r: Dictionary) -> bool: return r.id == strap and r.get("strength") == 33.0),"and what was set on them")
	check(ui.applied.structures.regions.all(func(r: Dictionary) -> bool: return now.any(func(g: Dictionary) -> bool: return r.id in g.zones)) and ui.applied.structures.regions.size() == now[0].zones.size(),"no zone is left over or lost / %d" % ui.applied.structures.regions.size())
	var changed := whole()
	ui.paint_editor.undo()
	if not await settled_edit("undone"): return false
	check(whole() == placed and ui.applied.assemblies[0] == first,"one Undo")
	ui.paint_editor.redo()
	if not await settled_edit("redone"): return false
	check(whole() == changed,"one Redo")
	# Lengthened at its end, into the rock: refused, with everything as it was.
	smith.parts_list.choose([first.id])
	smith.parts_list.rework()
	var end: Vector2i = lay.points[-1]
	sweep([end,end+Vector2i(0,40),Vector2i(end.x,end.y+60),Vector2i(820,end.y+60)])
	smith._process(0.01)
	check(not smith.found.conflicts.is_empty() and not smith.place_now() and whole() == changed,"into the rock it says so / %s" % [smith.found.conflicts.slice(0,1)])
	key(KEY_ESCAPE)
	check(smith.lifted.is_empty() and whole() == changed and ui.applied.assemblies[0].id == first.id,"let go, it stands as before")
	# Another part, a branch, and an open end, in one go.
	smith.parts_list.choose([first.id])
	smith.parts_list.rework()
	var n: int = range(lay.laid.parts.size()).filter(func(i: int) -> bool: return lay.laid.parts[i].asset.title == "Water main")[0]
	var spot: Vector2i = Rect2i(lay.laid.parts[n].at,Assembly.size_of(lay.laid.parts[n].asset)).get_center()
	press(spot,true)
	press(spot,false)
	check(lay.picked == n,"a click picks a part / %d %d" % [lay.picked,n])
	lay._ui.swap.pressed.emit()
	var other: String = lay.laid.parts[n].asset.title
	check(other != "Water main" and "1 new, 1 go" in lay.changes_line(),"one part for another / %s, %s" % [other,lay.changes_line()])
	lay._ui.tail.button_pressed = false
	lay._ui.tail.pressed.emit()
	check(lay.laid.open.size() == 1 and lay.laid.parts[n].asset.title == other,"and its end open")
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("swapped"): return false
	await frames(2)
	check(ui.applied.assemblies[0].id == first.id and ui.applied.assemblies.any(func(g: Dictionary) -> bool: return g.title == other and g.parent == first.id),"both are in")
	# Split where a part was clicked: the same parts, two runs, each one laid again as it stands.
	var before := whole()
	smith.parts_list.choose([first.id])
	smith.parts_list.rework()
	lay.picked = 3
	lay._ui.split.pressed.emit()
	if not await settled_edit("split"): return false
	await frames(2)
	var tops: Array = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.parent.is_empty())
	check(tops.size() == 2 and tops[0].id == first.id and whole().images == before.images and whole().structures == before.structures,"two runs, and nothing drawn / "+smith._note.text)
	for half: Dictionary in tops.duplicate(true):
		smith.parts_list.choose([half.id])
		check(smith.parts_list.rework(),half.title+" can be taken up / "+smith._note.text)
		got = lay.changes()
		check(got.added.is_empty() and got.gone.is_empty(),"and is laid just as it stands / "+lay.changes_line())
		key(KEY_ESCAPE)
	# A mirrored copy is laid the other way round.
	smith.parts_list.choose([tops[1].id])
	smith.copy_in_hand()
	key(KEY_M)
	smith.placement.use(smith.piece)
	var spot_ := Vector2i(-1,-1)
	for y: int in range(44,500,12): for x: int in range(44,900,12): if spot_.x < 0 and smith.placement.survey(Vector2i(x,y),smith.policy).conflicts.is_empty(): spot_ = Vector2i(x,y)
	smith.pin_at(spot_)
	smith._process(0.01)
	check(smith.found.conflicts.is_empty() and smith.place_now(),"a mirrored copy / %s" % [smith.found.conflicts.slice(0,2)])
	if not await settled_edit("copied"): return false
	await frames(2)
	var twin: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.parent.is_empty())[-1]
	smith.parts_list.choose([twin.id])
	check(smith.parts_list.rework(),"can be taken up too / "+smith._note.text)
	got = lay.changes()
	check(got.kept.size()+got.added.size() == lay.laid.parts.size() and lay.laid.parts.size() > 1,"by its own route / "+lay.changes_line())
	key(KEY_ESCAPE)
	# Saved and opened, it is still a run.
	var rows: Array = ui.applied.assemblies.duplicate(true)
	ui._name.text = "Reworked"
	while not ui._save_block_reason().is_empty(): await process_frame
	check(ui.save_setup(),"saved / "+str(ui.message))
	if not await open(Layers.read_named("Reworked"),"Reworked"): return false
	check(ui.applied.assemblies == rows,"reopened with its runs")
	smith.parts_list.choose([first.id])
	check(smith.parts_list.rework() and lay.changes().added.is_empty(),"and can be taken up / "+smith._note.text)
	return failures.is_empty()


# Every piece meets the next with every cell of its face.
func joined(laid: Dictionary, label: String) -> void:
	var solid := {}
	for part: Dictionary in laid.parts: for box: Array in part.asset.play.cells: for y: int in box[3]: for x: int in box[2]: solid[part.at+Vector2i(box[0]+x,box[1]+y)] = 1
	var after := func(c: Vector2i) -> int: return solid.get(c,0)
	var sockets: Array = laid.parts.map(func(p: Dictionary) -> Array: return p.asset.sockets.map(func(s: Dictionary) -> Dictionary: return s.merged({"at":[s.at[0]+p.at.x,s.at[1]+p.at.y]},true)))
	var ok := true
	for i: int in sockets.size()-1:
		var met := []
		for a: Dictionary in sockets[i]: for b: Dictionary in sockets[i+1]: if Assembly.mates(a,b): met.append([a,b])
		if met.size() != 1: ok = false; break
		var got := preload("res://scripts/worldsmith/placement.gd").contact(met[0][0],met[0][1],after)
		if met[0][0].kind != "decor" and (got.touch*3 < got.of or got.of < 6): ok = false; print("WS  ",label," ",i," ",laid.parts[i].asset.title," > ",laid.parts[i+1].asset.title," ",got); break
	check(ok,label+" meets socket to socket")


# What each part remembers is really there.
func inside(asset: Dictionary, label: String) -> void:
	var size := Assembly.size_of(asset)
	var all := Groups.cover(asset.play.cells,size)
	var sum := 0
	var out := 0
	for group: Dictionary in asset.groups:
		var box := Groups.rect(group)
		var raw := Groups.mask(group,"play") if group.masks.has("play") else PackedByteArray()
		for i: int in raw.size():
			if not raw[i]: continue
			sum += 1
			if not all[(box.position.y+i/box.size.x)*size.x+box.position.x+i%box.size.x]: out += 1
	check(out == 0 and sum == all.count(1),"%s: its parts cover it exactly / %d of %d, %d astray" % [label,sum,all.count(1),out])


func hand() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[40,40,944,496,0],[600,300,384,236,40]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Runs"): return false
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(4)
	var start := state()
	# A conduit with a corner, then a way through rock that is refused, then put right.
	hold("Root passage")
	smith.layout._ui.run.pressed.emit()
	check(smith.layout.mode == "run" and "corner" in smith.layout._ui.told.text,"the family says what it has / "+smith.layout._ui.told.text)
	sweep([Vector2i(80,120),Vector2i(300,122),Vector2i(560,124)])
	check(smith.pinned and smith.piece.groups.size() > 5 and smith.corner != smith.NOWHERE,"a drag lays it / %s" % smith._note.text)
	var first: Dictionary = smith.piece.duplicate(true)
	sweep([smith.layout.points[-1],Vector2i(560,300),Vector2i(560,440)])
	check(smith.layout.laid.roles.count("corner") == 1,"dragging on from its end turns a corner / %s" % [smith.layout.laid.get("roles")])
	await until(func() -> bool: return not smith.found.is_empty(),"looked at")
	check(smith.found.conflicts.is_empty(),"it fits / %s" % [smith.found.conflicts])
	key(KEY_BACKSPACE)
	check(Assembly.digest(smith.piece) == Assembly.digest(first),"one leg off again")
	sweep([smith.layout.points[-1],Vector2i(700,124),Vector2i(880,124),Vector2i(880,300),Vector2i(880,440)])
	await until(func() -> bool: return not smith.found.is_empty(),"looked at")
	check(not smith.found.conflicts.is_empty() and "already taken" in smith.found.conflicts[0].why,"into the rock it says what is in the way / %s" % [smith.found.conflicts.slice(0,1)])
	key(KEY_ENTER)
	check(not ui.paint_editor.busy() and alike(start,state()),"and nothing is drawn")
	smith._ui.overlap.select(2)
	smith._ui.overlap.item_selected.emit(2)
	await until(func() -> bool: return not smith.found.is_empty(),"looked at")
	check(smith.found.conflicts.is_empty(),"told to replace it, it may / %s" % [smith.found.conflicts.slice(0,2)])
	var laid: Dictionary = smith.piece.duplicate(true)
	var at: Vector2i = smith.corner
	key(KEY_ENTER)
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"placed"): return false
	await frames(2)
	check("Placed" in smith._note.text,"placed / "+smith._note.text)
	var after := state()
	var held: Array = ui.applied.assemblies
	check(held.size() == laid.groups.size()+1 and held.filter(func(g: Dictionary) -> bool: return g.parent.is_empty()).size() == 1,"the map remembers it and its parts / %d" % held.size())
	check(smith.pieces.whole == held[0].id and smith.draft.sockets.size() == laid.sockets.size(),"it is that piece when it is selected / %s" % [smith.pieces])
	ui.paint_editor.undo()
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"undone"): return false
	check(alike(start,state()) and not ui.applied.has("assemblies"),"one Undo takes all of it back, its names too")
	ui.paint_editor.redo()
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"redone"): return false
	check(alike(after,state()) and ui.applied.assemblies == held,"one Redo brings it back under the same names")
	# A second run starts at an open socket of the first.
	hold("Water main")
	smith.layout._ui.run.pressed.emit()
	smith.layout.ends = false
	smith._ui.overlap.select(0)
	smith._ui.overlap.item_selected.emit(0)
	sweep([Vector2i(100,300),Vector2i(300,300)])
	await until(func() -> bool: return not smith.found.is_empty(),"looked at")
	key(KEY_ENTER)
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"main placed"): return false
	await frames(2)
	var end: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.parent.is_empty())[-1].sockets.filter(func(s: Dictionary) -> bool: return s.facing == "right")[0]
	hold("Water main")
	smith.layout._ui.run.pressed.emit()
	sweep([Vector2i(end.at[0]+6,end.at[1]+4),Vector2i(460,306),Vector2i(460,420)])
	await until(func() -> bool: return not smith.found.is_empty(),"looked at")
	check(smith.found.joints.any(func(j: Dictionary) -> bool: return j.kind == "pipe" and j.touch == 12 and j.of == 12),"it opens into the first over its whole bore / %s" % [smith.found.get("joints")])
	check(smith.found.conflicts.is_empty(),"and lies clear / %s" % [smith.found.conflicts])
	key(KEY_ENTER)
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"branch placed"): return false
	# A fitting finds the ceiling by itself, and is refused in mid air.
	hold("Cage lamp")
	move(Vector2i(300,62))
	await until(func() -> bool: return smith.found.get("corner") == smith.corner,"looked at")
	check(smith.corner.y == 40 and smith.found.conflicts.is_empty(),"the lamp seats itself / %s %s" % [smith.corner,smith.found.conflicts])
	move(Vector2i(330,480))
	await until(func() -> bool: return smith.found.get("corner") == smith.corner,"looked at")
	check(smith.found.conflicts.any(func(c: Dictionary) -> bool: return "solid to sit on" in c.why),"and hangs on nothing nowhere / %s" % [smith.found.conflicts])
	# A capture of the whole arrangement is a piece of pieces.
	smith.show_page("select")
	smith.selection.box(Rect2i(at-Vector2i(4,4),Assembly.size_of(laid)+Vector2i(8,8)))
	smith._sync()
	check(smith.draft.get("groups",[]).size() >= laid.groups.size(),"captured with its parts / %d" % smith.draft.get("groups",[]).size())
	smith.draft.title = "Labyrinth leg"
	smith._ui.title.text = "Labyrinth leg"
	smith.show_page("piece")
	smith._ui.title.text = "Labyrinth leg"
	smith._ui.keep.pressed.emit()
	await frames(3)
	var kept := Library.read(smith.library.path_of("Labyrinth leg"))
	check(kept.has("asset") and kept.asset.groups.size() >= laid.groups.size(),"kept as a kit of its own / "+str(kept.get("error","")))
	# Saved and opened again.
	var names: Array = ui.applied.assemblies.duplicate(true)
	var was := state()
	ui._name.text = "RunsKept"
	while not ui._save_block_reason().is_empty(): await process_frame
	check(ui.save_setup(),"saved / "+str(ui.message))
	var back := Layers.read_named("RunsKept")
	if not check(not back.has("error"),"read back / "+str(back.get("error",""))): return false
	if not await open(back,"RunsKept"): return false
	check(ui.applied.get("assemblies",[]) == names and alike(was,state(),["edits"]),"reopened with its pieces")
	return failures.is_empty()


func hold(title: String) -> void:
	smith.show_page("shelf")
	var entry: Dictionary = smith.library.entries.filter(func(e: Dictionary) -> bool: return e.title == title)[0]
	smith.take_in_hand(Library.read(entry.path).asset)


func sweep(path: Array) -> void:
	press(path[0],true)
	for p: Vector2i in path.slice(1): move(p)
	press(path[-1],false)


func alike(a: Dictionary, b: Dictionary, but: Array = []) -> bool:
	for key_: String in a:
		if key_ not in but and a[key_] != b.get(key_):
			print("WS  differs: ",key_)
			return false
	return true
