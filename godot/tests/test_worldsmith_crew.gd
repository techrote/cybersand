extends "res://tests/test_worldsmith_marks.gd"
## Machines as part of a piece. --part=place: placed, moved, copied, turned, set, cleared, each in
## one step of Undo that gives back the same cells, the same numbers and the same bodies; saved and
## opened. --part=refuse: no room, wrong class, a World that has run, a session the native side
## turns down: nothing is left half done. --part=play: barrels that go down with their deck in one
## version and stay up in the other.
const Crew = preload("res://scripts/worldsmith/crew.gd")


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Crew"): return false
	await opened_()
	match part_of(["place","refuse","play"]):
		"place": return await placing()
		"refuse": return await refusing()
	return await playing()


func made(id: String, params := {}) -> Dictionary:
	var recipe := Mechanisms.fresh(id)
	recipe.params.merge(params,true)
	return Mechanisms.make(recipe).asset


func settle(what: String) -> bool:
	if not await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0 and not ui.paint_editor.busy(),what): return false
	await frames(2)
	return true


func hold_(asset: Dictionary, at: Vector2i) -> bool:
	smith.show_page("shelf")
	smith.take_in_hand(asset)
	smith.corner = at
	smith._stale()
	smith._process(0.01)
	return smith.place_now()


# All of it: cells of every layer, ties, lamps, pieces, the cast, and where the bodies really are.
func all_() -> Dictionary:
	var out := whole()
	out.cast = ui.applied.actors.duplicate(true)
	out.rows = ui.applied.get("assemblies",[]).duplicate(true)
	out.bodies = ui.applied.actors.map(func(a: Dictionary) -> Array:
		var at: Vector2 = ui.body_state(int(a.id)).get("position",Vector2.INF)
		return [int(a.id),at.snappedf(0.01)])
	out.next = 0
	return out


func bodies_stand() -> bool: return ui.applied.actors.all(func(a: Dictionary) -> bool: return Vector2(ui.body_state(int(a.id)).get("position",Vector2.INF)).distance_to(Vector2(a.spawn[0],a.spawn[1])) < 0.1)


func back_and_forth(before: Dictionary, after: Dictionary, what: String) -> bool:
	ui.paint_editor.undo()
	if not await settle("undo "+what): return false
	var now := all_()
	check(now == before,"%s: one Undo gives all of it back / %s %s" % [what,now.keys().filter(func(k: String) -> bool: return now[k] != before[k]),ui.message])
	ui.paint_editor.redo()
	if not await settle("redo "+what): return false
	now = all_()
	return check(now == after and bodies_stand(),"%s: one Redo brings it again, the same / %s %s" % [what,now.keys().filter(func(k: String) -> bool: return now[k] != after[k]),ui.message])


func placing() -> bool:
	# Something drawn before, so that there is a history to keep.
	var line := await put_stroke("plates",between(Vector2i(500,300),Vector2i(700,300)),{"width":20.0})
	if line.is_empty(): return false
	var drawn_ := all_()
	var steps: int = ui.paint_editor._undo_stack.size()
	check(hold_(made("rack",{"barrels":3}),Vector2i(100,41)),"barrels may go in / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	check(ui.busy() and ui.paint_editor.busy(),"nothing else is taken on meanwhile")
	if not await settle("barrels"): return false
	var rack: Dictionary = ui.applied.assemblies[-1]
	var with_barrels := all_()
	check(ui.applied.actors.size() == 3 and rack.crew == [1,2,3] and bodies_stand(),"three real bodies, known to their piece / %s %s" % [rack.get("crew"),with_barrels.bodies])
	check(ui.paint_editor._undo_stack.size() == steps+1 and smith.parts_list.chosen == [rack.id],"one step, and the piece is held / %d" % ui.paint_editor._undo_stack.size())
	var there: PackedInt32Array = await native(Rect2i(480,260,240,80))
	var mine: PackedInt32Array = Planes.values(planes.bytes("play",Rect2i(480,260,240,80)))
	var off := range(mine.size()).filter(func(i: int) -> bool: return i >= there.size() or there[i] != mine[i])
	check(off.is_empty(),"the new World holds every cell that was drawn / %d of %d, %s" % [off.size(),there.size(),off.slice(0,4).map(func(i: int) -> Array: return [i%240+480,i/240+260,there[i] if i < there.size() else -9,mine[i]])])
	if not await back_and_forth(drawn_,with_barrels,"placed"): return false
	# Further back than the machines, and forth again through them.
	ui.paint_editor.undo()
	if not await settle("undo barrels"): return false
	ui.paint_editor.undo()
	if not await settle("undo plates"): return false
	check(ui.applied.actors.is_empty() and ui.applied.get("assemblies",[]).is_empty(),"and what was drawn before them can be undone too / "+ui.message)
	for what: String in ["plates","barrels"]:
		ui.paint_editor.redo()
		if not await settle("redo "+what): return false
	check(all_() == with_barrels,"and all of it comes again")
	# Moved: the same machines, somewhere else.
	smith.parts_list.choose([rack.id])
	check(smith.draft.crew.size() == 3 and smith.pieces.crew == [1,2,3],"in hand with its machines")
	smith.move_selected()
	smith.corner = Vector2i(300,41)
	smith._stale()
	smith._process(0.01)
	check(smith.place_now(),"moved / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settle("moved"): return false
	var moved := all_()
	check(row(rack.id).crew == [1,2,3] and ui.applied.actors[0].spawn[0] == with_barrels.cast[0].spawn[0]+200 and bodies_stand(),"the same three, two hundred on / %s" % [moved.bodies])
	if not await back_and_forth(with_barrels,moved,"moved"): return false
	# Only a little: what is drawn crosses where a barrel stood.
	smith.parts_list.choose([rack.id])
	smith.move_selected()
	smith.corner = Vector2i(312,49)
	smith._stale()
	smith._process(0.01)
	check(smith.place_now(),"moved a little / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settle("moved a little"): return false
	check(row(rack.id).crew == [1,2,3] and row(rack.id).area[0] == 312 and bodies_stand(),"through its own old place / "+smith._note.text)
	if not await back_and_forth(moved,all_(),"moved a little"): return false
	# A copy has machines of its own.
	smith.parts_list.choose([rack.id])
	smith.copy_in_hand()
	smith.corner = Vector2i(600,41)
	smith._stale()
	smith._process(0.01)
	check(smith.place_now(),"copied / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settle("copied"): return false
	var twin: Dictionary = ui.applied.assemblies[-1]
	check(twin.crew == [4,5,6] and row(rack.id).crew == [1,2,3] and bodies_stand() and twin.knobs[-1].ids == ["crew:4","crew:5","crew:6"],"three more, under numbers of their own / %s %s" % [twin.crew,twin.knobs[-1].ids])
	# Set on the map, one piece and not the other.
	var copied := all_()
	check(smith.parts_list.turn(twin.id,twin.knobs.size()-1,5.0),"heavier / "+smith._note.text)
	if not await settle("heavier"): return false
	check(ui.applied.actors.map(func(a: Dictionary) -> float: return a.options.mass_multiplier) == [1.0,1.0,1.0,5.0,5.0,5.0] and is_equal_approx(smith.parts_list.reads(row(twin.id).knobs[-1],row(twin.id)),5.0),"these three and no others")
	if not await back_and_forth(copied,all_(),"heavier"): return false
	# Made again with one barrel more: three stay who they are.
	smith.parts_list.choose([twin.id])
	check(smith.parts_list.rework(),"taken up / "+smith._note.text)
	smith.reshape("barrels",4)
	smith._process(0.01)
	check(smith.place_now(),"one more / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settle("one more"): return false
	check(row(twin.id).crew == [4,5,6,7] and ui.applied.actors.size() == 7 and bodies_stand(),"four, three of them the same / %s" % [row(twin.id).crew])
	# Cleared, with what stands on it.
	var before := all_()
	smith.parts_list.choose([rack.id])
	smith.clear_selected()
	if not await settle("cleared"): return false
	check(ui.applied.actors.size() == 4 and row(rack.id).is_empty(),"its machines went with it / "+smith._note.text)
	if not await back_and_forth(before,all_(),"cleared"): return false
	# Saved and opened.
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "CrewKept"
	var was := [ui.applied.assemblies.duplicate(true),ui.applied.actors.duplicate(true)]
	check(ui.save_setup(),"saved / "+str(ui.message))
	if not await open(preload("res://scripts/depth/workbench_layer_document.gd").read_named("CrewKept"),"CrewKept"): return false
	await opened_()
	check([ui.applied.assemblies,ui.applied.actors] == was and bodies_stand(),"opened with the same pieces and the same machines")
	smith.parts_list.choose([twin.id])
	check(smith.pieces.crew == [4,5,6,7] and smith.draft.has("crew"),"and they are still one piece")
	# On the shelf, and from there into the map.
	smith.draft.title = "Four barrels"
	check(smith.library.save(smith.draft,null).has("path"),"kept on the shelf")
	var got := Library.read(smith.library.path_of("Four barrels"))
	check(got.has("asset") and int(got.asset.version) == 3 and got.asset.crew.size() == 4 and not Assembly.can(got.asset,0,true).is_empty(),"with its machines, which have a left and a right / %s" % [got.get("error","")])
	return failures.is_empty()


func refusing() -> bool:
	var start := all_()
	# Not every machine can be part of a piece, and each says why.
	for id: String in ["pxf_wisp","pixelboat_motor","cw_pure","no_such"]: check(not Crew.refusal(id).is_empty(),"%s: %s" % [id,Crew.refusal(id)])
	for id: String in ["reference_barrel"]+Mechanisms.MACHINES: check(Crew.refusal(id).is_empty(),id+" can")
	# No room for the machine, though there is room for the deck.
	var rack := made("rack",{"barrels":3})
	check(ui.paint_editor.commit_cells(PackedInt32Array([100+int(rack.crew[1].spawn[0]),41+int(rack.crew[1].spawn[1]),ROCK]),"Paint"),"a stone where a barrel would stand")
	if not await settle("stone"): return false
	var stone := all_()
	check(not hold_(rack,Vector2i(100,41)) and smith.found.conflicts.any(func(c: Dictionary) -> bool: return c.owner == "crew" and "its own room" in c.why),"refused, and it says which / %s" % [smith.found.conflicts.slice(0,2)])
	check(all_() == stone and not ui.paint_editor.busy(),"and nothing is touched")
	ui.paint_editor.undo()
	if not await settle("stone away"): return false
	# The native side turns the session down after the drawing is in.
	var history_ := [ui.paint_editor._undo_stack.size(),ui.paint_editor._redo_stack.size()]
	smith.show_page("shelf")
	smith.take_in_hand(rack)
	var plan: Dictionary = smith.placement.prepare(Vector2i(100,41),smith.policy)
	check(plan.ok,"a good plan / %s" % [plan.conflicts.slice(0,2)])
	plan.crew.cast.actors[1].hash = "0".repeat(64)
	var answer_ := [{}]
	ui.paint_editor.cells_operation_finished.connect(func(token: int, receipt: Dictionary) -> void: if token == 991: answer_[0] = receipt)
	check(smith.placement.crew().commit(Transaction.from_plan(ui,plan,smith.placement.fence),plan.play.cells,plan.play.expected,"Rack",plan.crew,991),"begun")
	if not await settle("turned down"): return false
	check(answer_[0].get("status") == "refused" and "Definition changed" in str(answer_[0].reason),"turned down, in its own words / %s" % [answer_[0]])
	check(all_() == start and ui.paint_editor._undo_stack.size() == history_[0] and ui.paint_editor.save_allowed(),"the drawing went back out with it / %s %s" % [ui.paint_editor._undo_stack.size(),history_])
	# Undo that cannot put the machines back leaves the step where it was.
	check(hold_(rack,Vector2i(100,41)),"now really / "+smith._note.text)
	if not await settle("in"): return false
	var in_ := all_()
	var record: Dictionary = ui.paint_editor._undo_stack.back()
	record.crew.before.next_id = 0
	ui.paint_editor.undo()
	if not await settle("bad undo"): return false
	check(all_() == in_ and ui.paint_editor._undo_stack.back() == record,"an Undo the cast will not take changes nothing / "+ui.message)
	record.crew.before.next_id = 1
	# While it runs, and after it has run.
	if host.paused: ui.toggle_pause()
	await frames(30)
	smith.parts_list.choose([ui.applied.assemblies[-1].id])
	check(not "".is_empty() or "Pause" in smith.placement.crew().obstacle(),"not while the World runs / "+smith.placement.crew().obstacle())
	ui.toggle_pause()
	if not await settle("paused"): return false
	return failures.is_empty()


func playing() -> bool:
	check(hold_(made("rack",{"barrels":3,"drop":60}),Vector2i(200,41)),"barrels / "+smith._note.text)
	if not await settle("barrels"): return false
	check(hold_(made("berth",{"machine":1}),Vector2i(500,41)),"a crawler in its berth / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settle("berth"): return false
	var rack: Dictionary = ui.applied.assemblies[0]
	var tries: RefCounted = smith.variants
	smith.show_page("try")
	while not ui._save_block_reason().is_empty(): await process_frame
	tries.pin("A")
	# B: the same deck on ties as strong as ever, but its barrels are gone from it.
	tries.pin("B")
	for tie: String in rack.ties: tries.add_act({"kind":"cut","id":tie})
	tries.plan.after = 90
	check(tries.measure(["A"]),"A, cut / "+smith._note.text)
	if not await until(func() -> bool:
		tries.refresh()
		return tries._trying.is_empty(),"A came back"): return false
	tries.plan.acts.clear()
	tries.plan.watch = [{"label":"deck","box":[210,100,80,20]}]
	check(tries.measure(["B"]),"B, left alone / "+smith._note.text)
	if not await until(func() -> bool:
		tries.refresh()
		return tries._trying.is_empty(),"B came back"): return false
	print("WS  A\\n",tries.told(tries.slots.A),"\\nWS  B\\n",tries.told(tries.slots.B))
	if not check(tries.slots.A.seen.ok and tries.slots.B.seen.ok,"both gave a receipt"): return false
	var went := func(slot: String) -> Array: return tries.slots[slot].seen.told.bodies.filter(func(b: Dictionary) -> bool: return b.fell).map(func(b: Dictionary) -> String: return b.id)
	check(went.call("A") == ["crew:1","crew:2","crew:3"],"the three barrels went down with their deck, the crawler did not / %s" % [went.call("A")])
	check(went.call("B").is_empty(),"and nobody did where nothing was cut / %s" % [went.call("B")])
	check("Not compared" in "\\n".join(tries.contrast(tries.slots.A,tries.slots.B)),"two plans are two experiments")
	return failures.is_empty()
