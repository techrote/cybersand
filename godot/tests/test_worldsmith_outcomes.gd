extends "res://tests/test_worldsmith_mechanisms.gd"
## Two things an author must be able to believe. --part=apart: two carriers of one name in Verdigris
## Shaft, the one cut in A and held by its spare in B, are never taken for the same outcome; nor is
## anything cut short, done differently or not looked at. --part=history: the list of pieces after
## Undo and Redo, on the page it is read on.


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var apart := part_of(["apart","history"]) == "apart"
	if apart: judged()
	if not await open(Maps.make(Maps.read("verdigris-shaft" if apart else "tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"the map"): return false
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	await frames(3)
	if apart: return await measured()
	return await listing()


## Receipts as a copy might bring them. What is missing is said and is never likeness.
func judged() -> void:
	var tries := preload("res://scripts/worldsmith/variants.gd")
	var Witness := tries.Witness
	var plan := {"acts":[{"kind":"cut","id":"main~1"}],"watch":[{"label":"1 area","box":[10,10,20,20]}],"after":120,"back":true,"view":[0,0,400,300]}
	var front := func(id: String, x: int) -> Dictionary: return {"id":id,"box":[x,20,10,10],"joins":[],"physical":true}
	var make := func() -> Dictionary:
		return {"setup":{"structures":{"joins":[{"id":"main~1","a":[5,5],"b":[5,20]},{"id":"main~2","a":[45,5],"b":[45,20]}],"foreground":[front.call("load~1",0),front.call("load~2",40)],"regions":[],"materials":[]}},
			"seen":{"ok":true,"tick":140,"breaks":true,"ties":2,"held":1,"hung":2,"hanging":1,"loose":0,"cut":["main~1"],"fell":["load~1"],"plan":plan,
				"told":{"plan":Witness.plan_id(plan),"turns":120,"ended":true,"acts":[{"what":"done","turn":12,"left":0}],"events":[[12,"asked","0"],[13,"fell","load~1"]],"lost":0,
					"watch":[{"of":400,"wet":[0,0],"solid":[40,40],"water":[-1,-1],"line":[[0,0,40]]}],"flow":{"drained":0,"fed":0,"trimmed":0},"map":{},"hung":2,"bodies":[{"id":"load~1","fell":true,"across":0,"down":24,"still":true,"seen":true},{"id":"load~2","fell":false,"across":0,"down":0,"still":true,"seen":true}]}}}
	var say := func(change: Callable) -> String:
		var b: Dictionary = make.call()
		change.call(b)
		if b.seen.has("told"): check(Witness.report_ok(JSON.parse_string(JSON.stringify(b.seen.told))),"still a receipt of the right form")
		return "\n".join(tries.contrast(make.call(),b))
	check(say.call(func(_b: Dictionary) -> void: pass) == "Both came out alike, under the same plan.","the same to the last thing looked at")
	check("alike within a few cells" in say.call(func(b: Dictionary) -> void: b.seen.told.bodies[0].down = 25),"a cell apart is said to be a cell apart")
	# The owner's case: two of one name, and the one that fell is not the last in the list.
	var held := func(b: Dictionary) -> void:
		b.seen.merge({"held":1,"hanging":2,"fell":[]},true)
		b.seen.told.events = [[12,"asked","0"]]
		b.seen.told.bodies[0].merge({"fell":false,"down":0},true)
	var line: String = say.call(held)
	check("load at 5, 25 came down 24 in A and hung in B" in line and "alike" not in line,"which of two loads, and how far / "+line)
	for row: Array in [
		["the other of the two fell",func(b: Dictionary) -> void:
			held.call(b)
			b.seen.told.bodies[1].merge({"fell":true,"down":24},true),"load at 45, 25 came down 24 in B"],
		["went further to the side",func(b: Dictionary) -> void: b.seen.told.bodies[0].across = 9,"0 across in A, 9 in B"],
		["still moving",func(b: Dictionary) -> void: b.seen.told.bodies[0].still = false,"still moving in B"],
		["later",func(b: Dictionary) -> void: b.seen.told.events[1][0] = 60,"step 13 in A, 60 in B"],
		["another tie",func(b: Dictionary) -> void: b.seen.cut = ["main~2"],"held in B"],
		["less solid",func(b: Dictionary) -> void: b.seen.told.watch[0].solid = [40,2],"solid 40 left in A, 2 in B"]]:
		line = say.call(row[1])
		check(row[2] in line and "alike" not in line,"%s / %s" % [row[0],line])
	for row: Array in [
		["stopped",func(b: Dictionary) -> void: b.seen.told.merge({"turns":40,"ended":false},true),"stopped at step 40 of 120"],
		["refused",func(b: Dictionary) -> void: b.seen.told.acts = [{"what":"refused","turn":133,"left":0}],"the World would not do it"],
		["no such tie",func(b: Dictionary) -> void: b.seen.told.acts = [{"what":"missing","turn":12,"left":0}],"no such thing"],
		["never came to it",func(b: Dictionary) -> void: b.seen.told.acts = [{"what":"waiting","turn":0,"left":0}],"never came"],
		["more than the list holds",func(b: Dictionary) -> void: b.seen.told.lost = 3,"More happened in B"],
		["not all looked at",func(b: Dictionary) -> void:
			b.seen.told.bodies.pop_back(),"looked at only in A"],
		["lost from sight",func(b: Dictionary) -> void: b.seen.told.bodies[0].seen = false,"no longer be followed in B"],
		["ties not named",func(b: Dictionary) -> void: b.seen.held = 0,"1 of 2 ties that let go in B"]]:
		line = say.call(row[1])
		check(row[2] in line and "Both came out alike" not in line,"%s / %s" % [row[0],line])
	check("only in A" in say.call(func(b: Dictionary) -> void:
		b.setup.structures.foreground.pop_back()
		b.seen.told.bodies.pop_back()
		b.seen.told.hung = 1),"a piece that only one version has")
	var neither: Dictionary = make.call()
	neither.seen.told.acts = [{"what":"refused","turn":133,"left":0}]
	check("done in neither" in "\n".join(tries.contrast(neither,neither.duplicate(true))) and "Both came" not in "\n".join(tries.contrast(neither,neither.duplicate(true))),"two that did nothing are not two that came out alike")
	for row: Array in [["different plans",func(b: Dictionary) -> void: b.seen.told.plan = Witness.plan_id(plan.merged({"after":300},true))],["by hand",func(b: Dictionary) -> void: b.seen.erase("told")],["no result",func(b: Dictionary) -> void: b.seen.ok = false]]:
		check(say.call(row[1]).begins_with("Not compared"),row[0])
	check(tries.contrast(make.call(),{"seen":{}}).is_empty(),"and nothing of one that was not tried")
	check(Witness.plan_id(plan) == Witness.plan_id(JSON.parse_string(JSON.stringify(plan.merged({"back":false},true)))),"a kept plan read again is the same plan")
	# What the schema will not take.
	var told: Dictionary = make.call().seen.told
	for bad: Dictionary in [{"bodies":[told.bodies[0],told.bodies[0]]},{"plan":"x"},{"acts":[{"what":"fine","turn":1,"left":0}]},{"events":[[1,"fell",""]]},{"hung":1},{"bodies":[told.bodies[0].merged({"name":"load"})]}]:
		check(not Witness.report_ok(told.merged(bad,true)),"refused / %s" % [bad.keys()])


func measured() -> bool:
	var tries: RefCounted = smith.variants
	var pair: Array = smith.parts_list.rows().filter(func(r: Dictionary) -> bool: return r.title == "Hanging carrier")
	if not check(pair.size() == 2,"two of them, and both loads are called load"): return false
	# The first hangs by one tie. Its twin has the spare linked, and comes after it in the list.
	var one: Dictionary = pair[0]
	smith.show_page("try")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"settled before A"): return false
	tries.pin("A")
	check(smith.parts_list.turn(one.id,0,1.0),"B has the spare linked / "+smith._note.text)
	if not await settled_edit("linked"): return false
	tries.pin("B")
	tries.add_act({"kind":"cut","id":one.ties[0]})
	tries.plan.after = 60
	if not check(tries.measure(["A","B"]),"both / "+smith._note.text): return false
	if not await until(func() -> bool:
		tries.refresh()
		return tries._queue.is_empty() and tries._trying.is_empty(),"both came back"): return false
	print("WS  A\n",tries.told(tries.slots.A),"\nWS  B\n",tries.told(tries.slots.B),"\nWS  apart\n",tries._ui.seen.text)
	var fell := func(slot: String) -> Array: return tries.slots[slot].seen.told.bodies.filter(func(b: Dictionary) -> bool: return b.fell).map(func(b: Dictionary) -> String: return b.id)
	check(fell.call("A") == one.hung and fell.call("B").is_empty(),"the very load of that carrier, by its own id / %s %s" % [fell.call("A"),fell.call("B")])
	check("came down" in tries._ui.seen.text and "in A and hung in B" in tries._ui.seen.text and "alike" not in tries._ui.seen.text,"and the page says so / "+tries._ui.seen.text)
	# The plan changes, and A alone is tried by it.
	tries.plan.after = 90
	if not check(tries.measure(["A"]),"A by another plan"): return false
	if not await until(func() -> bool:
		tries.refresh()
		return tries._trying.is_empty(),"A came back"): return false
	check("Not compared" in tries._ui.seen.text and "different plans" in tries._ui.seen.text,"two plans are not one experiment / "+tries._ui.seen.text)
	return failures.is_empty()


func set_down(title: String) -> Dictionary:
	hold(title)
	var size := Assembly.size_of(smith.piece)
	var extent := Setup_.extent_of(ui.applied)
	for y: int in range(20,extent.y-size.y-20,16):
		for x: int in range(20,extent.x-size.x-20,16):
			if planes.bytes("play",Rect2i(x,y,size.x,size.y)).count(0) != size.x*size.y*3: continue
			if not smith.placement.prepare(Vector2i(x,y),smith.policy).ok: continue
			if not await put_down(Vector2i(x,y)): return {}
			if not check(smith.page == "select","put down / "+smith._note.text): return {}
			return smith.parts_list.held()[0]
	check(false,"room for "+title)
	return {}


func hold(title: String) -> void:
	smith.show_page("shelf")
	smith.take_in_hand(Library.read(smith.library.entries.filter(func(e: Dictionary) -> bool: return e.title == title)[0].path).asset)


func press_undo(how: String, by: String) -> void:
	if by == "key":
		var event := InputEventKey.new()
		event.keycode = KEY_Z if how == "Undo" else KEY_Y
		event.ctrl_pressed = true
		event.pressed = true
		ui._input(event)
	else: smith._pages.select.find_children("*","Button",true,false).filter(func(b: Button) -> bool: return b.text == how)[0].pressed.emit()


func names() -> Array:
	var out := []
	var todo: Array = [smith.parts_list._ui.tree.get_root()]
	while not todo.is_empty():
		var item: TreeItem = todo.pop_back()
		if item.get_metadata(0) != null: out.append(item.get_metadata(0))
		todo.append_array(item.get_children())
	out.sort()
	return out


func known() -> Array:
	var out: Array = smith.parts_list.rows().map(func(r: Dictionary) -> String: return r.id)
	out.sort()
	return out


func item_of(id: String) -> TreeItem:
	var todo: Array = [smith.parts_list._ui.tree.get_root()]
	while not todo.is_empty():
		var item: TreeItem = todo.pop_back()
		if item.get_metadata(0) == id: return item
		todo.append_array(item.get_children())
	return null


func listing() -> bool:
	var list: RefCounted = smith.parts_list
	# The map keeps no pieces of its own. One with parts goes in first, and is what nothing here is about.
	var parts := []
	for title: String in ["Inspection carrier","Inspection carrier"]:
		var got := await set_down(title)
		if got.is_empty(): return false
		parts.append(got.id)
	smith.parts_list.choose(parts)
	smith.parts_list.group()
	if not await settled_edit("grouped"): return false
	var before := known()
	smith.show_page("select")
	check(names() == before and before.size() > 2,"the list is the map's / %d" % before.size())
	var placed := await set_down("Inspection carrier")
	if placed.is_empty(): return false
	check(smith.page == "select" and placed.id in names() and list.chosen == [placed.id] and not placed.hung.is_empty() and placed.masks.size() > 1,"placed, listed and held, with its layers and its hung part / %s" % [placed.masks.keys()])
	# Something beside it, opened up by hand, that no Undo here is about.
	var other: Dictionary = list.rows().filter(func(r: Dictionary) -> bool: return r.parent.is_empty() and list.rows().any(func(p: Dictionary) -> bool: return p.parent == r.id))[0] if list.rows().any(func(r: Dictionary) -> bool: return r.parent != "" and r.id != placed.id) else {}
	if not other.is_empty(): item_of(other.id).collapsed = false
	var back: Callable = func(by: String, how: String) -> bool:
		var was: int = list._shown
		press_undo(how.capitalize(),by)
		if not check(ui.paint_editor.busy(),"%s by %s has begun / %s" % [how,by,ui.paint_editor._message]): return false
		check(list._shown == was,how+": the list waits for the map")
		return await until(func() -> bool: return not ui.paint_editor.busy(),how+" by "+by)
	for by: String in ["key","button"]:
		if not await back.call(by,"undo"): return false
		check(known() == before and names() == before,"undone by %s: gone from the list, on the same page" % by)
		check(list.chosen.is_empty() and list._ui.tree.get_next_selected(null) == null and not smith.selection.area.has_area() and smith.draft.is_empty() and smith.page == "select","and nothing of it is held")
		smith.select_last()
		check(not smith.selection.area.has_area() and "no longer" in smith._note.text,"nor can it be picked as the last placed / "+smith._note.text)
		if not await back.call(by,"redo"): return false
		check(placed.id in names() and names() == known(),"redone by %s: in the list again" % by)
		list.choose([placed.id])
		check(smith.draft.get("structures",{}).get("foreground",[]).size() == placed.hung.size() and not smith.draft.play.cells.is_empty(),"and it is whole when it is picked")
	if not other.is_empty(): check(not item_of(other.id).collapsed,"what was open is open still")
	# Held: one that has nothing to do with the step that is undone.
	var still: Dictionary = list.rows().filter(func(r: Dictionary) -> bool: return r.parent.is_empty() and r.id != placed.id)[0]
	list.choose([still.id])
	var area: Rect2i = smith.selection.area
	if not await back.call("key","undo"): return false
	check(list.chosen == [still.id] and smith.selection.area == area and item_of(still.id).is_selected(0) and placed.id not in names(),"what is held stays held")
	if not await back.call("key","redo"): return false
	# Both held, and only one of them goes.
	list.choose([still.id,placed.id])
	if not await back.call("button","undo"): return false
	check(list.chosen == [still.id] and smith.selection.area == area,"of two, the one that is left / %s" % [smith.selection.area])
	return failures.is_empty()
