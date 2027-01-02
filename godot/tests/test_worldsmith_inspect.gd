extends "res://tests/test_worldsmith_mechanisms.gd"
## The inspector, on things built wrong on purpose. --part=look: what it finds, against the same
## counted by hand, and its repairs. --part=measure: two versions under one plan in real copies.


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[24,24,976,520,0],[300,300,20,20,62],[322,300,20,20,62],[500,200,10,10,3],[500,212,10,4,2]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Inspect"): return false
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	show(Rect2i(0,0,1024,576))
	await frames(3)
	if part_of(["look","measure"]) == "measure": return await measuring()
	return await looking()


func found(title: String) -> Array: return smith.checks.seen.findings.filter(func(r: Dictionary) -> bool: return title in r.title)


func looking() -> bool:
	var page: RefCounted = smith.checks
	smith._tabs.check.pressed.emit()
	page.inspect(Rect2i(200,150,400,250))
	var start := state()
	# Two blocks a hair apart: each its own body, and it says how far.
	check(page.seen.bodies.size() == 2 and page.seen.bodies.all(func(b: Dictionary) -> bool: return b.cells == 400),"two bodies of 400 / %s" % [page.seen.bodies.map(func(b: Dictionary) -> int: return b.cells)])
	check(found("touch nothing").size() == 2 and "gap of 2" in found("touch nothing")[0].why and found("touch nothing")[0].sure == "drawn","and the gap between them / %s" % [found("touch nothing")])
	check(page.seen.sums.liquid == 100 and page.seen.sums.loose == 40 and page.seen.sums.solid == 800 and page.seen.sums.open == 400*250-940,"what is what / %s" % [page.seen.sums])
	check(state() == start,"looking changes nothing")
	# Every body against a flood worked out here.
	page.inspect(Rect2i(0,0,200,120))
	check(page.seen.bodies.size() == 1 and page.seen.bodies[0].edge and page.seen.bodies[0].cells == 200*120-176*96,"the hull goes on outside / %d" % page.seen.bodies[0].cells)
	# A run whose second half was put down three cells low.
	var girder: Dictionary = Library.read("res://data/assemblies/girder-length.assembly.json").asset
	if (await put(girder,Vector2i(60,60))).is_empty(): return false
	if (await put(girder,Vector2i(108,63))).is_empty(): return false
	page.inspect(Rect2i(40,40,200,80))
	var miss := found("misses")
	if not check(miss.size() == 1 and "0 across and 3 down" in miss[0].why and miss[0].fixes.size() == 1,"an offset joint is found / %s" % [miss]): return false
	var before := state()
	check(page.repair(miss[0].fixes[0]) and not smith.lifted.is_empty() and smith.page == "place" and state() == before,"its repair is in hand, and the map as it was / "+smith._note.text)
	check(smith.found.conflicts.is_empty() and smith.found.joints.any(func(j: Dictionary) -> bool: return j.kind == "edge" and j.touch > 0),"where it would join / %s" % [smith.found.get("joints")])
	smith.place_now()
	if not await settled_edit("repaired"): return false
	page.inspect(Rect2i(40,40,200,80))
	check(found("misses").is_empty() and found("are joined").size() == 1 and page.seen.joints.size() == 1,"now they are joined / %s" % [page.seen.findings.map(func(r: Dictionary) -> String: return r.title)])
	ui.paint_editor.undo()
	if not await settled_edit("repair undone"): return false
	check(state() == before,"one Undo")
	# A hanging load on one tie, with its spare beside it.
	var carrier := await put(of("carrier"),Vector2i(600,60))
	if carrier.is_empty(): return false
	page.inspect(Rect2i(580,40,160,200))
	var hangs := found("hangs on 1 tie")
	if not check(hangs.size() == 1 and hangs[0].sure == "try" and hangs[0].fixes.size() == 2,"it says what hangs on one tie, and that only a try can tell / %s" % [hangs]): return false
	check(not JSON.stringify(page.seen.findings).to_lower().contains("safe") and not page.Inspector.report(page.seen,smith._stock_name).to_lower().contains("stable"),"and never that something is safe")
	before = state()
	check(page.repair(hangs[0].fixes[0]) and "After this" in smith._dialog.dialog_text and state() == before,"the change is told first")
	smith._dialog.hide()
	check(page.apply(hangs[0].fixes[0]),"linked / "+smith._note.text)
	if not await settled_edit("linked"): return false
	page.inspect(Rect2i(580,40,160,200))
	check(found("hangs on 2 ties").size() == 1 and found("hangs on 1 tie").is_empty(),"now on two")
	ui.paint_editor.undo()
	if not await settled_edit("unlinked"): return false
	check(state() == before,"one Undo")
	# Steel gone from under a tie, and a wall through the load.
	var tie: Dictionary = ui.applied.structures.joins.filter(func(j: Dictionary) -> bool: return j.id == carrier.ties[0])[0]
	page.inspect(Rect2i(580,40,160,200))
	var old: Dictionary = page.seen.findings[0]
	check(ui.paint_editor.commit_cells(PackedInt32Array([tie.b[0],tie.b[1],0,640,145,62]),"Paint"),"broken by hand")
	if not await settled_edit("broken"): return false
	check(page.stale() and not page.repair(hangs[0].fixes[0]),"an old finding repairs nothing / "+smith._note.text)
	page.inspect(Rect2i(580,40,160,200))
	check(found("has no load").size() == 1 and found("hangs inside").size() == 1 and page.seen.findings[0].rank == 0,"both are wrong as drawn / %s" % [page.seen.findings.filter(func(r: Dictionary) -> bool: return r.rank == 0).map(func(r: Dictionary) -> String: return r.title)])
	check(old.rank > 0,"and were not before")
	# A fitting that lost its wall.
	placement.use(Library.read("res://data/assemblies/cage-lamp.assembly.json").asset)
	if not await place(Vector2i(800,24),Placement.POLICY,"completed"): return false
	page.inspect(Rect2i(780,10,80,60))
	check(found("sits on nothing").is_empty(),"a lamp on its ceiling is fine")
	placement.use(Library.read("res://data/assemblies/cage-lamp.assembly.json").asset)
	if not await place(Vector2i(860,40),Placement.POLICY.merged({"any_support":true},true),"completed"): return false
	page.inspect(Rect2i(840,10,80,80))
	check(found("sits on nothing").size() == 1 and found("sits on nothing")[0].fixes[0].by == Vector2i(0,-16),"one that hangs in the air is found, and where to / %s" % [found("sits on nothing")])
	var words: String = page.Inspector.report(page.seen,smith._stock_name)
	check("sits on nothing" in words and "Construction" in words,"the same as text")
	return failures.is_empty()


# A World whose next step is always under way, as it is with a display. Until that is in, it gives
# no cell and takes no cut.
class Steel extends RefCounted:
	var out := true
	var cells := {}
	func _boundary() -> bool: return not out
	func inspect(c: Vector2i) -> Dictionary: return {"material":cells.get(c,0)} if not out else {"accepted":false}


class Hurried extends Node:
	var completed_intervals := 0
	var material := Steel.new()
	func active() -> bool: return true
	func settle_for_pause() -> bool:
		if material.out: completed_intervals += 1
		material.out = false
		return true
	func cut(c: Vector2i) -> Dictionary:
		if material.out: return {"accepted":false}
		for y: int in 3: for x: int in 3: material.cells.erase(c+Vector2i(x,y))
		return {"accepted":true}


class Copy extends Control:
	var host := {"paused":false,"workbench_mechanics":null,"tower_context":{}}
	var breakable := {"awake":true}
	var applied := {"extent":[64,64]}


func hurried() -> void:
	var ctl := Hurried.new()
	var copy := Copy.new()
	copy.host.workbench_mechanics = ctl
	for y: int in range(10,22): for x: int in range(10,22): ctl.material.cells[Vector2i(x,y)] = 76
	var seen: RefCounted = preload("res://scripts/worldsmith/witness.gd").new(copy,{"acts":[{"kind":"open","box":[10,10,12,12]}],"watch":[{"label":"plug","box":[10,10,12,12]}],"after":60,"back":true})
	for i: int in 400:
		ctl.material.out = true
		if seen.step(): break
		if ctl.material.out: ctl.completed_intervals += 1
	check(seen.done and seen.acts[0].get("what") == "done" and ctl.material.cells.is_empty(),"a place is opened while the World goes on / %s" % [seen.acts])
	check(seen.watch[0].solid == [144,0],"and what was there is counted, before and after / %s" % [seen.watch])
	ctl.free()
	copy.free()


func measuring() -> bool:
	hurried()
	var carrier := await put(of("carrier"),Vector2i(60,40))
	var drain_ := await put(of("drain"),Vector2i(560,60))
	if carrier.is_empty() or drain_.is_empty(): return false
	var tries: RefCounted = smith.variants
	smith.show_page("try")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"settled before A"): return false
	tries.pin("A")
	check(smith.parts_list.turn(carrier.id,0,1.0),"B has its spare linked")
	if not await settled_edit("linked"): return false
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"settled before B"): return false
	tries.pin("B")
	var map := state()
	check(not tries.measure(["A"]) and "first" in smith._note.text,"with nothing to do it says so / "+smith._note.text)
	tries.add_act({"kind":"cut","id":carrier.ties[0]})
	var plug: Array = ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id in drain_.zones and str(r.id).begins_with("plug"))[0].box
	tries.drawing = "open"
	drag_over(Vector2i(plug[0]-1,plug[1]-1),Vector2i(plug[0]+plug[2],plug[1]+plug[3]))
	tries.drawing = "watch"
	drag_over(Vector2i(drain_.area[0]+10,drain_.area[1]+4),Vector2i(drain_.area[0]+125,drain_.area[1]+68))
	check(tries.plan.acts.size() == 2 and tries.plan.watch.size() == 1 and smith.page == "try","a plan, drawn on the map / %s" % [tries.plan])
	tries.plan.after = 300
	check(tries.measure(["A","B"]),"both, one after the other / "+smith._note.text)
	if not await until(func() -> bool:
		tries.refresh()
		return tries._queue.is_empty() and tries._trying.is_empty(),"both came back"): return false
	var a: Dictionary = tries.slots.A.seen
	var b: Dictionary = tries.slots.B.seen
	print("WS  A\n",tries.told(tries.slots.A),"\nWS  B\n",tries.told(tries.slots.B))
	if not check(a.get("ok",false) and b.get("ok",false) and a.has("told") and b.has("told"),"both gave a receipt / %s %s" % [a,ui.test_play.last_result]): return false
	var what := func(seen: Dictionary, kind: String) -> Array: return seen.told.events.filter(func(e: Array) -> bool: return e[1] == kind)
	check(what.call(a,"asked").size() == 2 and what.call(b,"asked").size() == 2 and [a,b].all(func(s: Dictionary) -> bool: return s.told.acts.all(func(r: Dictionary) -> bool: return r.what in ["done","partly"])),"each did the same two things / %s %s" % [a.told.acts,b.told.acts])
	check(what.call(a,"fell").size() == 1 and what.call(b,"fell").is_empty(),"the load came down in A and stayed in B")
	check(what.call(a,"fell")[0][0] >= what.call(a,"asked")[0][0],"after its tie was cut, not before")
	check(what.call(a,"dry").size() == 1 and a.told.watch[0].wet[1]*2 < a.told.watch[0].wet[0],"the chamber ran dry / %s" % [a.told.watch])
	check(state() == map,"the map is as it was")
	var load_ := func(seen: Dictionary) -> Dictionary: return seen.told.bodies.filter(func(r: Dictionary) -> bool: return r.id == carrier.hung[0])[0]
	check(load_.call(a).fell and load_.call(a).down > 10 and load_.call(a).still and load_.call(b).down == 0,"how far it fell, and that it lies still / %s %s" % [load_.call(a),load_.call(b)])
	var apart: PackedStringArray = tries.contrast(tries.slots.A,tries.slots.B)
	check("load came down" in "".join(apart) and "in A and hung in B" in "".join(apart) and "alike" not in "".join(apart),"what came out otherwise, in words / %s" % [apart])
	# The plan kept, and taken up again with a tie gone.
	tries.keep_experiment("cut the left one")
	tries.plan = tries.Witness.fresh()
	check(tries.use_experiment("cut the left one") and tries.plan.acts.size() == 2 and tries.plan.watch.size() == 1,"a kept plan / "+smith._note.text)
	# From a finding straight to a try of it.
	smith.show_page("check")
	smith.checks.inspect(Rect2i(540,40,180,180))
	var wet: Array = found("holds back a liquid")
	if check(wet.size() == 1 and wet[0].sure == "try","it sees what the plug holds back, and that only a try can tell / %s" % [smith.checks.seen.findings.map(func(r: Dictionary) -> String: return r.title)]):
		check(smith.checks.repair(wet[0].fixes[0]) and smith.page == "try" and tries.plan.acts[0].kind == "open" and tries.plan.watch.size() == 1 and state() == map,"one click makes it a plan, and no more / "+smith._note.text)
	check(not ui.test_play.seen_ok(a.merged({"told":a.told.merged({"events":[[1,"flew","x"]]},true)},true)),"a receipt that says something else is not taken")
	check(ui.test_play.seen_ok(JSON.parse_string(JSON.stringify(ui.test_play.last_result.seen))),"and the one that came is")
	return failures.is_empty()
