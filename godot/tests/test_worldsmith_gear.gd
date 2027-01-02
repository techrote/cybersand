extends "res://tests/test_worldsmith_crew.gd"
## Liquid devices as part of a piece. --part=place: taken, moved, turned, copied, set, cleared, each
## one step of Undo that gives back the same circuit and the same cells, saved and opened.
## --part=refuse: what the one circuit of a map cannot take, with nothing changed. --part=flow: in
## native play the copied gate holds its water until its own valve is opened, and only its own.
const Gear = preload("res://scripts/worldsmith/gear.gd")
const WALL := 58


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var part := part_of(["place","refuse","flow"])
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	# A tank of water over a closed gate in its floor, a dish under it, and a nozzle beside it.
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0],[100,100,80,60,62],[104,100,72,56,0],[104,130,72,26,3],[136,156,8,4,WALL],[96,240,88,4,62],[96,220,4,20,62],[180,220,4,20,62]]
	setup.equipment = {"version":1,"valves":[[136,156,8,4]],"drain":[150,234,10,6,8],"nozzle":[200,180,-90.0,3.0,2],"supply":120,"pump":true,"pipe_capacity":4000,"links":[{"when":"wet","at":[110,236,8,4],"do":"drain"}]}
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Gear"): return false
	await opened_()
	match part:
		"place": return await placing()
		"refuse": return await refusing()
		"flow": return await flowing()
	return false


func circuit() -> Dictionary: return ui.applied.get("equipment",{}).duplicate(true)


func all_() -> Dictionary:
	var out := super()
	out.circuit = circuit()
	return out


func pick(area: Rect2i) -> bool:
	smith.show_page("select")
	smith.tool = "box"
	smith.selection.box(area)
	smith._sync()
	return smith.pick_up()


# The World has been given the circuit that is written.
func told() -> bool:
	return await until(func() -> bool: return host.tower_context.get("workbench_equipment",{}).get("serial",-1) == ui.equipment.serial,"the World has the circuit")


func placing() -> bool:
	var start := all_()
	if not check(pick(Rect2i(90,90,100,160)),"taken / "+smith._note.text): return false
	var got: Dictionary = smith.draft.get("gear",{})
	check(got.get("valves",[]) == [[46,66,8,4]] and got.get("drain",[]) == [60,144,10,6,8] and got.get("nozzle",[1]) == [] and got.get("links",[]) == [{"when":"wet","at":[20,146,8,4],"do":"drain"}],"its valve, drain and link, measured from its corner / %s" % [got])
	check(smith.draft.version == 4 and Assembly.decode(Assembly.text(smith.draft)).get("asset",{}) == smith.draft,"and the same from a file")
	check(Assembly.without(smith.draft,["gear"]).version == 2,"without them an older build can read it")
	# Moved: the same numbers, the same cells, somewhere else.
	smith.move_selected()
	smith.corner = Vector2i(390,90)
	smith._stale()
	smith._process(0.01)
	if not check(smith.place_now(),"moved / "+smith._note.text): return false
	if not await settle("move"): return false
	check(circuit().valves == [[436,156,8,4]] and circuit().drain == [450,234,10,6,8] and circuit().nozzle == start.circuit.nozzle and circuit().links[0].at == [410,236,8,4] and circuit().supply == 120,"the circuit moved, its nozzle stayed / %s" % [circuit()])
	check(planes_now().at("play",Vector2i(438,157)) == WALL and planes_now().at("play",Vector2i(138,157)) == 0,"with its gate")
	if not await told(): return false
	if not await back_and_forth(start,all_(),"move"): return false
	# A copy, mirrored: a second valve. The drain is left behind, since a map has one.
	var there := all_()
	if not check(pick(Rect2i(390,90,100,160)),"taken again / "+smith._note.text): return false
	var asset: Dictionary = smith.draft.duplicate(true)
	asset.gear.drain = []
	asset.gear.erase("links")
	asset.title = "Gated tank"
	var flipped: Dictionary = Assembly.turned(Assembly.canonical(asset),0,true)
	check(flipped.asset.gear.valves == [[46,66,8,4]],"mirrored about its middle")
	if not check(hold_(flipped.asset,Vector2i(600,90)),"a copy / "+smith._note.text): return false
	if not await settle("copy"): return false
	check(circuit().valves == [[436,156,8,4],[646,156,8,4]] and circuit().links[0].do == "drain","two valves, the first still the first")
	var row: Dictionary = ui.applied.assemblies[-1]
	check(row.gear == [{"kind":"valve","box":[646,156,8,4],"name":"Valve"}],"and the piece knows its own / %s" % [row.get("gear")])
	if not await back_and_forth(there,all_(),"copy"): return false
	# Turned in the hand, valves and aim turn along.
	var quarter: Dictionary = Assembly.turned(flipped.asset.merged({"gear":flipped.asset.gear.merged({"nozzle":[10,10,-90.0,3.0,2],"supply":5},true)},true),1,false)
	check(quarter.asset.gear.valves == [[90,46,4,8]] and quarter.asset.gear.nozzle[2] == 0.0,"a quarter turn / %s" % [quarter.asset.gear])
	# The first one goes; the second closes up and is valve 1 now.
	var two := all_()
	if not check(pick(Rect2i(390,90,100,160)),"and again"): return false
	smith.clear_selected()
	if not await settle("clear"): return false
	check(circuit().valves == [[646,156,8,4]] and circuit().drain.is_empty() and not circuit().has("links"),"cleared with its drain and link / %s" % [circuit()])
	if not await back_and_forth(two,all_(),"clear"): return false
	# Moved by its name.
	smith.parts_list.choose([ui.applied.assemblies[-1].id])
	smith.move_selected()
	smith.corner = Vector2i(600,140)
	smith._stale()
	smith._process(0.01)
	if not check(smith.place_now(),"moved by name / "+smith._note.text): return false
	if not await settle("by name"): return false
	check(circuit().valves == [[646,206,8,4]] and ui.applied.assemblies[-1].gear[0].box == [646,206,8,4],"the piece and the circuit agree")
	# A number of it, set on the circuit's own.
	ui.equipment._speed.set_value_no_signal(5.0)
	var still := all_()
	check(ui.equipment.tune(),"the nozzle is set by its own panel")
	if not await settle("tuned"): return false
	check(circuit().nozzle[3] == 5.0,"and it holds")
	ui.paint_editor.undo()
	if not await settle("untuned"): return false
	check(all_() == still,"with its turn in Undo")
	# Saved and opened.
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "my-gear"
	check(ui.save_setup(),"saved / "+str(ui.message))
	var held := circuit()
	var rows: Array = ui.applied.assemblies.duplicate(true)
	if not await open(preload("res://scripts/depth/workbench_layer_document.gd").read_named("my-gear"),"my-gear"): return false
	return check(circuit() == held and ui.applied.assemblies == rows,"opened as it was")


func refusing() -> bool:
	if not check(pick(Rect2i(90,90,100,160)),"taken"): return false
	var whole_: Dictionary = smith.draft.duplicate(true)
	var start := all_()
	var no := func(asset: Dictionary, at: Vector2i, word: String) -> bool:
		var before := all_()
		var went := hold_(asset,at)
		var why: Array = smith.found.get("conflicts",[]).map(func(c: Dictionary) -> String: return c.why)
		return check(not went and why.any(func(w: String) -> bool: return w.to_lower().contains(word)) and all_() == before,"refused for “%s” / %s %s" % [word,went,why])
	no.call(whole_,Vector2i(600,90),"drain already")
	var gated: Dictionary = whole_.duplicate(true)
	gated.gear.drain = []
	gated.gear.erase("links")
	# Nine valves are one too many.
	ui.applied.equipment.valves = range(8).map(func(i: int) -> Array: return [136,156,8,4] if i == 0 else [300+i*20,400,4,8])
	start = all_()
	no.call(gated,Vector2i(600,90),"9 valves")
	ui.applied.equipment.valves = [[136,156,8,4]]
	start = all_()
	# Over the gate of another, and half of one.
	var block := Assembly.fresh("Block",Vector2i(20,20))
	block.play.cells = [[0,0,20,20,62]]
	smith.policy.overlap = "replace"
	no.call(block,Vector2i(130,150),"gate of valve 1")
	smith.policy.overlap = "refuse"
	smith.show_page("select")
	smith.selection.box(Rect2i(90,90,50,160))
	smith._sync()
	check(smith.pick_up() and not smith.blocked.is_empty() and "cut by the selection" in smith.blocked[0].why,"half a valve is not taken / %s" % [smith.blocked])
	# A link whose place would stay behind.
	ui.applied.equipment.links[0].at = [300,300,4,4]
	check(pick(Rect2i(90,90,100,160)) and smith.relations.any(func(r: Dictionary) -> bool: return r.id == "Link to drain"),"a link that reaches out is named")
	start = all_()
	smith.move_selected()
	check("watches a place" in smith._note.text and smith.lifted.is_empty() and all_() == start,"and is not parted from its device by a move / "+smith._note.text)
	ui.applied.equipment.links[0].at = [110,236,8,4]
	# Another owner changes its own part while this is in hand: that change stays.
	pick(Rect2i(90,90,100,160))
	smith.move_selected()
	smith.corner = Vector2i(600,90)
	smith._stale()
	smith._process(0.01)
	ui.applied.equipment.nozzle[3] = 4.0
	check(smith.place_now(),"moved / "+smith._note.text)
	if not await settle("beside"): return false
	check(circuit().nozzle[3] == 4.0 and circuit().valves == [[646,156,8,4]],"the nozzle as it was set meanwhile, the valve as it was moved / %s" % [circuit()])
	# But a plan made before such a change is refused whole.
	pick(Rect2i(600,90,100,160))
	smith.move_selected()
	var plan: Dictionary = smith.placement.prepare(Vector2i(600,140),smith.policy)
	var late_: RefCounted = smith.Transaction.relocating(ui,plan,{"asset":smith.lifted.asset,"area":smith.lifted.area,"pieces":smith.lifted.pieces,"whole":smith.lifted.whole},smith.placement.going(),smith.placement.fence)
	ui.applied.equipment.nozzle[3] = 3.5
	start = all_()
	check("changed after the preview" in late_.apply(true) and all_() == start,"a plan from before it changes nothing / "+late_.refused)
	smith.cancel()
	# The last owner says no: every part that had gone in comes out again.
	var parts: RefCounted = smith.Transaction.new()
	parts.wb = ui
	parts.token = "t"
	parts.label = "Test"
	parts.gear = {"before":circuit(),"after":{}}
	parts.lights = {"before":[{"no":1}],"after":[]}
	check(not parts.apply(true).is_empty() and all_() == start,"a wrong lamp list leaves the circuit alone")
	parts.lights = {}
	parts.gear.after = circuit().merged({"valves":[[0,0,4,4]]},true)
	check("valve" in parts.apply(true) and all_() == start,"the owner's own check has the last word / "+parts.refused)
	return true


func wet(area: Rect2i) -> int:
	if not check(area.size.x <= 256 and area.size.y <= 256,"the World counts up to 256 cells a side"): return -1
	var key := "a%d" % Time.get_ticks_usec()
	host.workbench_equipment({"command":"observe","regions":{key:[area.position.x,area.position.y,area.size.x,area.size.y]}})
	if not await until(func() -> bool: return host.tower_context.get("workbench_equipment",{}).get("observations",{}).has(key),"counted"): return -1
	return int(host.tower_context.workbench_equipment.observations[key].water_cells)


func run_(ticks: int) -> void:
	var from := native_tick()
	if host.paused: ui.toggle_pause()
	while native_tick() < from+ticks: await process_frame
	if not host.paused: ui.toggle_pause()
	await until(func() -> bool: return host.latest_snapshot.paused,"at rest")


func flowing() -> bool:
	pick(Rect2i(90,90,100,160))
	var asset: Dictionary = smith.draft.duplicate(true)
	asset.gear.drain = []
	asset.gear.erase("links")
	asset.title = "Gated tank"
	if not check(hold_(asset,Vector2i(390,90)),"a copy / "+smith._note.text): return false
	if not await settle("copy"): return false
	if not await told(): return false
	var first := Rect2i(104,100,72,56)
	var other := Rect2i(404,100,72,56)
	await run_(60)
	var held := [await wet(first),await wet(other)]
	check(held[0] > 1500 and held[1] > 1500,"both hold while closed / %s" % [held])
	check(ui.equipment.toggle("valve",1),"the copy's own valve / "+ui.equipment.message)
	await run_(240)
	var then := [await wet(first),await wet(other),await wet(Rect2i(400,200,80,40))]
	print("WS  gated tanks ",held," -> ",then)
	check(then[0] > held[0]*0.97 and then[1] < held[1]*0.5 and then[2] > 200,"it lets its water down, and the first keeps its own / %s" % [then])
	return check(host.tower_context.workbench_equipment.last_refusal.is_empty(),"no command was turned down / "+host.tower_context.workbench_equipment.last_refusal)
