extends "res://tests/test_worldsmith_kits.gd"
## Measured tries in stages. --part=paper: what a plan may ask, and what two receipts come to, with
## counts, devices and times. --part=works: in real copies valves, a drain and ties do what a plan
## says, one after another, while the World can break; two versions that differ in one number are
## told apart by counted water; a version without the valve is not comparable and says so.
const Witness = preload("res://scripts/worldsmith/witness.gd")
const Variants = preload("res://scripts/worldsmith/variants.gd")


func exercise() -> bool:
	if part_of(["paper","works"]) == "paper": return in_words()
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(640,512)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,640,512,ROCK],[24,24,592,464,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Plans"): return false
	await opened_()
	return await in_copies()


func in_words() -> bool:
	var size := Vector2i(640,480)
	var plan := {"acts":[{"kind":"valve","box":[100,100,4,12],"open":true},{"kind":"drain","open":true,"wait":60},{"kind":"nozzle","open":false},{"kind":"piece","id":"g1","wait":30},{"kind":"cut","id":"t1"},{"kind":"open","box":[10,10,8,8]}],"watch":[{"label":"1 tank","box":[20,20,60,40]}],"after":600,"back":true}
	check(Witness.plan_ok(plan,size),"every kind of step")
	for bad: Dictionary in [{"kind":"valve","box":[100,100,4,12]},{"kind":"drain"},{"kind":"piece","id":""},{"kind":"valve","box":[630,100,40,12],"open":true},{"kind":"run","id":"x"},{"kind":"drain","open":true,"wait":9999},{"kind":"drain","open":true,"script":"x"}]:
		check(not Witness.plan_ok(plan.merged({"acts":[bad]},true),size),"refused: %s" % [bad])
	check(not Witness.plan_ok(plan.merged({"acts":range(13).map(func(_i: int) -> Dictionary: return {"kind":"drain","open":true})},true),size),"no more than twelve")
	var other := plan.duplicate(true)
	other.acts[1].wait = 61
	check(Witness.plan_id(plan) != Witness.plan_id(other) and Witness.plan_id(plan) == Witness.plan_id(JSON.parse_string(JSON.stringify(plan))),"a stage a step later is another plan, read from a file it is the same")
	# Two receipts.
	var raw := PackedByteArray()
	raw.resize(16)
	var make := func() -> Dictionary:
		var pic := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
		return {"setup":{"structures":{"joins":[],"foreground":[],"regions":[],"materials":[]}},"seen":{"ok":true,"tick":640,"breaks":true,"ties":0,"held":0,"hung":0,"hanging":0,"loose":0,"cut":[],"fell":[],"plan":plan,
			"told":{"plan":Witness.plan_id(plan),"turns":600,"ended":true,"acts":plan.acts.map(func(_a: Dictionary) -> Dictionary: return {"what":"done","turn":20,"left":0}),"events":[[20,"asked","0"],[90,"dry","0"]],"lost":0,
				"watch":[{"of":400,"wet":[380,4],"solid":[0,0],"water":[2400,30],"line":[[0,380,0],[90,100,0],[600,4,0]]}],"flow":{"drained":900,"fed":0,"trimmed":0},"map":{"pace":4,"w":4,"h":4,"was":pic,"now":pic},"hung":0,"bodies":[]}}}
	check(Witness.report_ok(JSON.parse_string(JSON.stringify(make.call().seen.told))),"a receipt of the right form")
	check("\n".join(Variants.contrast(make.call(),make.call())) == "Both came out alike, under the same plan.","the same twice")
	var say := func(change: Callable) -> String:
		var b: Dictionary = make.call()
		change.call(b)
		return "\n".join(Variants.contrast(make.call(),b))
	for row: Array in [
		["more water left",func(b: Dictionary) -> void: b.seen.told.watch[0].water[1] = 1200,"30 cells of water in A, 1200 in B"],
		["the drain took less",func(b: Dictionary) -> void: b.seen.told.flow.drained = 400,"The drain took 900 cells in A, 400 in B"],
		["later",func(b: Dictionary) -> void: b.seen.told.events[1][0] = 300,"ran dry at step 90 in A, 300 in B"],
		["never",func(b: Dictionary) -> void: b.seen.told.events.pop_back(),"ran dry in A at step 90, and not in B"],
		["a valve that is not there",func(b: Dictionary) -> void: b.seen.told.acts[0].what = "missing","there is no such thing here in B"],
		["a drain that would not",func(b: Dictionary) -> void: b.seen.told.acts[1].what = "refused","the World would not do it in B"]]:
		var line: String = say.call(row[1])
		check(row[2] in line and "Both came out alike" not in line,"%s / %s" % [row[0],line])
	var told := Variants.receipt(make.call())
	check("2400 cells of water → 30, counted by the World" in told and "drain took 900" in told,"and one by itself / "+told.replace("\n"," | "))
	for bad: Dictionary in [{"map":{"pace":4,"w":4,"h":4,"was":"","now":""}},{"flow":{"drained":-1,"fed":0,"trimmed":0}},{"watch":[{"of":4,"wet":[0,0],"solid":[0,0],"water":[0,0],"line":[[1,2]]}]}]:
		check(not Witness.report_ok(make.call().seen.told.merged(bad,true)),"refused / %s" % [bad.keys()])
	return true


func in_copies() -> bool:
	# A tank with its valve, a mouth over a dish with the drain in it, and a load on a tie.
	var r := Net.fresh()
	r.nodes = {"n1":{"at":[160,90],"as":"tank","w":140,"h":60,"fill":0.8,"lid":false},"n2":{"at":[0,0],"as":"port","of":"n1","side":"down","t":0.5},"n3":{"at":[160,240],"as":"open"}}
	r.legs = [{"id":"l1","a":"n2","b":"n3","fit":[{"id":"f1","as":"valve","t":0.5}]}]
	var made := Net.make(r)
	if not check(hold_(made.asset,made.at),"a tank / "+smith._note.text): return false
	if not await settle("tank"): return false
	var dish := Assembly.fresh("Dish",Vector2i(200,90))
	dish.play.cells = [[0,0,6,90,62],[194,0,6,90,62],[0,84,200,6,62]]
	dish["gear"] = {"version":1,"valves":[],"drain":[90,76,16,6,16],"nozzle":[],"supply":0,"pump":false,"pipe_capacity":2000}
	Assembly.stamp(dish)
	if not check(Assembly.problem(dish).is_empty() and hold_(Assembly.canonical(dish),Vector2i(60,300)),"a dish with a drain / %s %s" % [Assembly.problem(dish),smith._note.text]): return false
	if not await settle("dish"): return false
	if not check(hold_(Mechanisms.make(Mechanisms.fresh("carrier")).asset,Vector2i(360,24)),"a carrier / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("carrier"): return false
	var carrier: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.title == "Hanging carrier")[0]
	var net: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("recipe",{}).get("kind","") == "net")[0]
	var tries: RefCounted = smith.variants
	smith.show_page("try")
	var offered := range(tries._ui.work.item_count).map(func(i: int) -> String: return tries._ui.work.get_item_text(i))
	check(offered.any(func(t: String) -> bool: return t.begins_with("Open valve 1")) and "Open the drain" in offered.map(func(t: String) -> String: return t.capitalize().replace("The","the").replace(" Drain"," drain")) or offered.size() >= 5,"its devices are offered / %s" % [offered])
	while not ui._save_block_reason().is_empty(): await process_frame
	tries.pin("A")
	# B: the same but for a narrower bore.
	smith.parts_list.choose([net.id])
	if not check(smith.parts_list.rework(),"taken up / "+smith._note.text): return false
	smith.nets.change(func(q: Dictionary) -> void: q.bore = 6)
	smith._process(0.01)
	if not check(smith.place_now(),"narrower / %s %s" % [smith._note.text,smith.found.get("conflicts")]): return false
	if not await settle("narrower"): return false
	smith.show_page("try")
	while not ui._save_block_reason().is_empty(): await process_frame
	var boxes := [circuit().valves[0].duplicate()]
	tries.pin("B")
	# A valve is named by its piece, which is the same one in both though its gate stands elsewhere.
	var valve: Dictionary = ui.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("piece","") == "net/fit:f1")[0]
	var offer: Array = range(1,tries._ui.work.item_count).map(func(i: int) -> Dictionary: return tries._ui.work.get_item_metadata(i))
	check(tries.slots.A.setup.equipment.valves[0] != boxes[0] and offer.any(func(a: Dictionary) -> bool: return a.get("id","") == valve.id and a.open),"the gates differ, the valve is one / %s" % [offer])
	tries.plan = Witness.fresh()
	tries.add_act({"kind":"valve","id":valve.id,"open":true})
	tries.add_act({"kind":"piece","id":carrier.id,"wait":40})
	tries.plan.watch = [{"label":"1 tank","box":[90,60,140,60]},{"label":"2 dish","box":[66,300,188,84]}]
	tries.plan.after = 300
	check(tries.measure(["A","B"]),"both, by plan / "+smith._note.text)
	if not await until(func() -> bool:
		if smith.page != "try": smith.show_page("try")
		tries.refresh()
		return tries._trying.is_empty() and tries._queue.is_empty() and not ui.test_play.running() and not tries.slots.B.seen.is_empty(),"both came back"): return false
	var a: Dictionary = tries.slots.A.seen
	var b: Dictionary = tries.slots.B.seen
	if not check(a.get("ok",false) and b.get("ok",false),"both gave a receipt / %s %s" % [a.get("ok"),ui.test_play.last_result.keys()]): return false
	print("WS  A ",Variants.receipt(tries.slots.A).replace("\n"," | "))
	print("WS  B ",Variants.receipt(tries.slots.B).replace("\n"," | "))
	var words: String = "\n".join(Variants.contrast(tries.slots.A,tries.slots.B))
	print("WS  apart ",words.replace("\n"," | "))
	check(a.told.acts[0].what == "done" and b.told.acts[0].what == "done","both opened it / %s %s" % [a.told.acts,b.told.acts])
	check(a.told.acts[1].what == "done" and a.told.acts[1].turn >= a.told.acts[0].turn+40 and a.fell.size() == 1,"then, forty steps on, the load was let go / %s" % [a.told.acts])
	var left := [a.told.watch[0].water,b.told.watch[0].water]
	check(left[0][0] > 6000 and left[0][1] < left[1][1],"the wide one let down more, as the World counted it / %s" % [left])
	check(a.told.watch[1].water[1] > 800 and a.told.watch[0].line.size() > 10 and a.told.flow.drained == 0,"into the dish, step by step / %s %d" % [a.told.watch[1].water,a.told.watch[0].line.size()])
	check("cells of water in A" in words and "Both came out alike" not in words and "no such thing" not in words,"and the comparison says it / "+words)
	check(not a.told.map.is_empty() and Witness.sheet(a.told.map,"was") != Witness.sheet(a.told.map,"now"),"with a picture of what changed")
	tries.over = "A"
	check(tries.changed().has("pic"),"to lay over the map")
	# The drain, in the same kind of copy.
	tries.plan = Witness.fresh()
	tries.add_act({"kind":"valve","box":boxes[0].duplicate(),"open":true})
	tries.add_act({"kind":"drain","open":true,"wait":120})
	tries.add_act({"kind":"valve","box":boxes[0].duplicate(),"open":false,"wait":30})
	tries.plan.watch = [{"label":"1 dish","box":[66,300,188,84]}]
	tries.plan.after = 300
	check(tries.measure(["B"]),"with its drain / "+smith._note.text)
	if not await until(func() -> bool:
		if smith.page != "try": smith.show_page("try")
		tries.refresh()
		return tries._trying.is_empty() and not ui.test_play.running(),"it came back"): return false
	b = tries.slots.B.seen
	if not check(b.get("ok",false),"a receipt"): return false
	print("WS  drain ",Variants.receipt(tries.slots.B).replace("\n"," | "))
	return check(b.told.acts.all(func(x: Dictionary) -> bool: return x.what == "done") and b.told.flow.drained > 100,"opened, drained and shut again / %s %s" % [b.told.acts,b.told.flow])
