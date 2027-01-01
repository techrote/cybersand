extends "res://tests/test_workbench_worlds.gd"
## One real working assembly, through the real owners: the suspended inspection carrier of Hush
## Vault R18, captured from the owner's saved start, placed in another map, undone, saved,
## reopened, cut loose in native play, and refused whole when one owner says no.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Capture = preload("res://scripts/worldsmith/capture.gd")
const Placement = preload("res://scripts/worldsmith/placement.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Library = preload("res://scripts/worldsmith/library.gd")
const Document_ = preload("res://scripts/depth/workbench_layer_document.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
# In the owner's Hush Vault R18 when WORLDSMITH_SOURCE names it. Otherwise the same bay where it
# now stands in Tailrace Yard, which came from there.
var bay := Rect2i(1250,364,130,92) if not OS.get_environment("WORLDSMITH_SOURCE").is_empty() else Rect2i(494,209,130,92)


func first_map() -> Dictionary:
	var path := OS.get_environment("WORLDSMITH_SOURCE")
	return Document_.read_path(path) if not path.is_empty() else Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy())


static func plain(rows: Array) -> Array: return rows.map(func(r: Dictionary) -> String: return str(r.id).get_slice("~",0))


var planes: Planes
var placement: Placement


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	# 1. Captured where the owner made it.
	if not await open(first_map(),"the first map"): return false
	planes = Planes.new(ui)
	var started := Time.get_ticks_usec()
	var got := Capture.take(ui,planes,bay,PackedByteArray(),[],"Inspection carrier")
	note("capture",started,got)
	if not check(got.has("asset") and got.blocked.is_empty(),"captured whole / %s %s" % [got.get("error",""),got.get("blocked",[])]): return false
	var asset: Dictionary = got.asset
	print("WS owners ",Assembly.owners(asset)," ",Assembly.owners(asset).map(func(o: String) -> String: return Assembly.part_line(asset,o)))
	for row: Dictionary in got.relations: if row.kind != Capture.Kind.INSIDE: print("WS relation ",row)
	check(Assembly.owners(asset) == ["play","background","scripted","lights","structures"],"every owner that lives in the bay")
	check(plain(asset.structures.joins) == ["repair-west-primary","repair-west-spare"] and asset.structures.foreground.size() == 1,"both ties and the hung carrier")
	check(asset.lights.size() == 1 and asset.lights[0].name == "service-crossover","the bay's own lamp")
	asset.sockets.append({"id":"header left","at":[10,8],"facing":"left","kind":"edge"})
	asset.sockets.append({"id":"header right","at":[121,8],"facing":"right","kind":"edge"})
	asset.protect = [[0,84,6,8]]
	asset.clearance = [[28,62,76,14]]
	# 2. Saved, and read back with its source map gone.
	var library := Library.new()
	var saved := library.save(asset,null)
	if not check(saved.has("path"),"saved / "+str(saved.get("error",""))): return false
	check(library.save(asset,null).has("error"),"a second save does not overwrite")
	if not await open(Maps.make(Maps.read("greenglass"),ui._liquids.bridge.default_liquid_policy()),"Greenglass"): return false
	check(ui.applied.get("structures",{}).is_empty(),"the host has no structures of its own")
	library = Library.new()
	var entry: Dictionary = library.refresh().filter(func(e: Dictionary) -> bool: return e.title == "Inspection carrier")[0]
	var piece: Dictionary = Library.read(entry.path).asset
	check(Assembly.digest(piece) == Assembly.digest(Assembly.canonical(asset)),"the shelf gives back the same piece")
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	placement.use(piece)
	var corner := room(Assembly.size_of(piece))
	if not check(corner.x >= 0,"there is room in the host"): return false
	var moved_at := Time.get_ticks_usec()
	for i: int in 20: placement.survey(corner+Vector2i(i%5,-(i%7)),Placement.POLICY)
	note("20 moves",moved_at)
	# 3. A drawing before, the piece, a lamp after: then back and forth in that order.
	var start := state()
	if not await stroke(Vector2i(corner.x-20,corner.y+4)): return false
	var drawn := state()
	if not await place(corner,Placement.POLICY,"completed"): return false
	var placed := state()
	check(placed.lights.size() == start.lights.size()+1 and placed.structures.joins.size() == 2 and placed.rear != drawn.rear,"all owners took their part")
	check(landed(piece,corner),"every cell is what the piece says")
	check(placed.structures.joins.all(func(j: Dictionary) -> bool: return not asset.structures.joins.any(func(s: Dictionary) -> bool: return s.id == j.id)) and placed.structures.joins[0].id in placed.structures.foreground[0].joins,"fresh names, and the link goes to the fresh one")
	ui.light_rig.pull()
	ui.light_rig.chosen.lights = 0
	ui.light_rig.change("lights","strength",0.5)
	ui.light_rig.commit()
	var lit := state()
	check(lit.lights != placed.lights,"an ordinary lamp edit")
	for want: Dictionary in [placed,drawn,start]: if not await step("undo",want): return false
	for want: Dictionary in [drawn,placed,lit]: if not await step("redo",want): return false
	check(lit.structures.joins == state().structures.joins and landed(piece,corner),"redo brings the same parts, once")
	for want: Dictionary in [placed]: if not await step("undo",want): return false
	# 4. Refused whole.
	if not await refusals(piece,corner): return false
	# 5. Saved and opened as an ordinary map, then cut.
	var kept := state()
	ui._name.text = "worldsmith-slice"
	if not check(ui.save_setup(),"save / "+str(ui.message)): return false
	if not await open(Document_.read_named("worldsmith-slice"),"reopened"): return false
	var again := state()
	check(again.play == kept.play and again.lights == kept.lights and again.structures == kept.structures and again.rects == kept.rects,"the map holds the piece in its own format")
	return await works(corner,piece)


func note(what: String, started: int, got: Dictionary = {}) -> void: print("WS %s %.1f ms %s" % [what,(Time.get_ticks_usec()-started)/1000.0,got.get("error","")])


func room(size: Vector2i) -> Vector2i:
	var extent := Setup_.extent_of(ui.applied)
	for y: int in range(40,extent.y-size.y-40,12):
		for x: int in range(60,extent.x-size.x-40,12):
			var raw := planes.bytes("play",Rect2i(Vector2i(x-24,y),size+Vector2i(24,0)))
			if raw.count(0) == raw.size(): return Vector2i(x,y)
	return Vector2i(-1,-1)


func state() -> Dictionary:
	var document: Dictionary = ui.strata.layer_owner.document()
	return {"edits":ui.applied.edits.duplicate(true),"play":planes_now().image("play").get_data().hex_encode().sha256_text(),"lights":document.presentation.get("lights",[]),
		"structures":ui.applied.get("structures",{}).duplicate(true),"rects":document.planes.map(func(p: Dictionary) -> Array: return p.rectangles),
		"rear":document.planes.map(func(p: Dictionary) -> int: return p.rectangles.size()),"next":ui.applied.next_id}


func planes_now() -> Planes: return Planes.new(ui)


func native(area: Rect2i) -> PackedInt32Array:
	var done := [PackedInt32Array()]
	var ask: Dictionary = ui.paint_editor.art_context_capture(area,func(r: Dictionary) -> void: done[0] = r.get("materials",PackedInt32Array()),true)
	if not check(ask.ok,"native read / "+str(ask.get("error",""))): return PackedInt32Array()
	await until(func() -> bool: return not ui.paint_editor.busy(),"native read")
	return done[0]


func landed(piece: Dictionary, corner: Vector2i) -> bool:
	var size := Assembly.size_of(piece)
	for id: String in ["play"]+piece.rear.keys():
		var want := Assembly.raster(piece.play if id == "play" else piece.rear[id],size)
		for i: int in want.size():
			if want[i] < 0: continue
			var cell := corner+Vector2i(i%size.x,i/size.x)
			var has: int = planes.at("play",cell) if id == "play" else ui.strata.layer_owner.paint_at(id,cell)
			if has != want[i] and not (id == "play" and Rect2i(0,84,6,8).has_point(cell-corner)): print("WS differs ",id,cell,has,want[i]); return false
	return true


func stroke(at: Vector2i) -> bool:
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([at.x,at.y,62,at.x+1,at.y,62]),"Paint"),"an ordinary stroke"): return false
	return await until(func() -> bool: return not ui.paint_editor.busy(),"stroke")


var answer := {}
func place(corner: Vector2i, policy: Dictionary, want: String) -> bool:
	var started := Time.get_ticks_usec()
	placement.survey(corner,policy)
	note("survey",started)
	started = Time.get_ticks_usec()
	var plan := placement.prepare(corner,policy)
	note("prepare",started)
	if not check(plan.ok,"plan / %s" % [plan.conflicts]): return false
	return await commit(plan,want)


func commit(plan: Dictionary, want: String) -> bool:
	answer = {}
	var hear := func(token: int, receipt: Dictionary) -> void: if token == 77: answer = receipt
	ui.paint_editor.cells_operation_finished.connect(hear)
	var started := Time.get_ticks_usec()
	var parts := Transaction.from_plan(ui,plan,placement.fence)
	ui.paint_editor.commit_assembly(parts,plan.play.cells,plan.play.expected,plan.title,77)
	note("submit",started)
	var ok: bool = await until(func() -> bool: return not answer.is_empty() and not ui.paint_editor.busy(),"placement answered")
	note("whole placement",started)
	ui.paint_editor.cells_operation_finished.disconnect(hear)
	return ok and check(answer.status == want,"placement %s / %s" % [want,answer.get("reason","")])


func step(action: String, want: Dictionary) -> bool:
	var started := Time.get_ticks_usec()
	if not check(ui.paint_editor.undo() if action == "undo" else ui.paint_editor.redo(),"%s / %s" % [action,ui.message]): return false
	if not await until(func() -> bool: return not ui.paint_editor.busy(),action): return false
	note(action,started)
	return same(want,action)


func same(want: Dictionary, what: String) -> bool:
	var has := state()
	var ok := true
	for key: String in want: if has[key] != want[key]: ok = check(false,"%s: %s differs / %s" % [what,key,ui.message])
	return ok


func refusals(piece: Dictionary, corner: Vector2i) -> bool:
	var before := state()
	var deep := [ui.strata.layer_owner.document(),ui.strata.layer_owner._undo.duplicate(true),ui.paint_editor._undo_stack.size(),ui.paint_editor._redo_stack.size()]
	var unchanged := func(what: String) -> bool:
		return same(before,what) and check([ui.strata.layer_owner.document(),ui.strata.layer_owner._undo,ui.paint_editor._undo_stack.size(),ui.paint_editor._redo_stack.size()] == deep,what+": histories and revisions too") \
			and check(ui.paint_editor.save_allowed(),what+": and the map can be saved")
	# Taken already.
	var plan := placement.prepare(Vector2i(corner.x,Setup_.extent_of(ui.applied).y-100),Placement.POLICY)
	check(not plan.ok and plan.conflicts.any(func(c: Dictionary) -> bool: return c.owner == "play"),"occupied ground is refused / %s" % [plan.conflicts.slice(0,2)])
	var spot := corner+Vector2i(0,Assembly.size_of(piece).y+6)
	# Room for the frame, but the carrier itself would sit in a deck that runs behind it.
	planes_now()
	placement.use(piece)
	var wall := corner+Vector2i(0,Assembly.size_of(piece).y+40)
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([wall.x+60,wall.y+50,62]),"Paint"),"a cell where it would hang"): return false
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"cell"): return false
	plan = placement.prepare(wall,Placement.POLICY.merged({"overlap":"keep"},true))
	check(plan.conflicts.any(func(c: Dictionary) -> bool: return "solid material" in c.why),"a hung piece needs its own room / %s" % [plan.conflicts])
	if not await step("undo",before): return false
	ui.paint_editor._redo_stack.clear()
	deep.assign([ui.strata.layer_owner.document(),ui.strata.layer_owner._undo.duplicate(true),ui.paint_editor._undo_stack.size(),ui.paint_editor._redo_stack.size()])
	# The map moves on between the look and the click.
	var free := Placement.POLICY.merged({"overlap":"replace"},true)
	var moved := Assembly.without(piece,["structures"])
	placement.use(moved)
	plan = placement.prepare(spot,free)
	if not check(plan.ok,"plan beside it / %s" % [plan.conflicts]): return false
	plan.fence.actions = -1
	if not await commit(plan,"refused"): return false
	if not unchanged.call("stale plan"): return false
	# Play says no after the rear layers and the lamp have said yes: native cells are not what was seen.
	plan = placement.prepare(spot,free)
	plan.play.expected[plan.play.expected.size()-1] = 7 if plan.play.expected[-1] != 7 else 8
	if not await commit(plan,"refused"): return false
	if not unchanged.call("Play refuses last"): return false
	# Lamps say no after the rear layers have said yes.
	plan = placement.prepare(spot,free)
	plan.lights[0].at = [-5,0]
	if not await commit(plan,"refused"): return false
	if not unchanged.call("a lamp refuses"): return false
	# Stopped while it is being staged, and while cells are landing.
	plan = placement.prepare(spot,free)
	answer = {}
	ui.paint_editor.commit_assembly(Transaction.from_plan(ui,plan,placement.fence),plan.play.cells,plan.play.expected,plan.title,77)
	ui.paint_editor.cancel()
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"stopped"): return false
	if not unchanged.call("stopped while staging"): return false
	placement.use(piece)
	return true


func works(corner: Vector2i, piece: Dictionary) -> bool:
	var tie: Dictionary = ui.applied.structures.joins[0]
	var carrier: Dictionary = ui.applied.structures.foreground[0]
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	check(ctl.structures._attached.get(tie.id,false),"the tie holds in native structures")
	if host.paused: ui.toggle_pause()
	await spend(12)
	check(ui.foreground.state(carrier.id).get("phase","attached") == "attached","the carrier hangs while the tie holds / %s" % [ui.foreground.state(carrier.id)])
	check(ctl.structures.cut_join(tie.id),"cut")
	await spend(60)
	var fell: Dictionary = ui.foreground.state(carrier.id)
	print("WS carrier ",fell)
	return check(int(fell.get("body_id",0)) > 0 or fell.get("phase","attached") != "attached","it comes down as its own body / %s" % [fell])


func open(record: Dictionary, label: String) -> bool:
	if not check(not record.has("error"),"read / "+str(record.get("error",""))): return false
	if not check(ui.ensure_strata().load_document(record),"open %s / %s" % [label,ui.message]): return false
	return await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0 and host.latest_snapshot != null and host.latest_snapshot.paused,label)
