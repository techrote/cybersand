extends "res://tests/test_worldsmith_bench.gd"
## Moving a real hung assembly with its lamp: one step, or nothing. Every result is compared with
## a picture of the whole map worked out separately: taken from there, put here, all else alike.
## -- --part=move|refuse|late
const HOME := Rect2i(496,210,128,89)


func exercise() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	if not await open(Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"Tailrace Yard"): return false
	if not check(ui.actions.invoke("studio.worldsmith"),"the rail"): return false
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(440,190,420,236))
	await frames(6)
	if not await stroke(Vector2i(700,440)): return false
	var part: String = (CasePart.of(["move","refuse","late"])+[""])[0]
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--part="): part = argument.trim_prefix("--part=")
	match part:
		"refuse": return await refused()
		"late": return await late()
	return await moved()


static func part_of(all: Array) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--part="): continue
		# A name that is not there would otherwise run some other part, and pass.
		if argument.trim_prefix("--part=") not in all: push_error("PIXELBOATS: no part "+argument)
		return argument.trim_prefix("--part=")
	return (CasePart.of(all)+[""])[0]


func select(area: Rect2i) -> void:
	smith.show_page("select")
	smith.tool = "box"
	smith.selection.box(area)
	smith._sync()


func whole() -> Dictionary: return state()


func state() -> Dictionary:
	var out := super()
	out.images = {}
	for id: String in ["play"]+Assembly.REAR: out.images[id] = planes_now().image(id).get_data()
	return out


## The map as it ought to be: the piece's own cells gone from `from`, and written at `to`.
func ought(before: Dictionary, asset: Dictionary, from: Vector2i, to: Vector2i, arriving: Dictionary = {}) -> Dictionary:
	var width: int = ui.applied.extent[0]
	var out := {}
	var size := Assembly.size_of(asset)
	for id: String in before.images:
		var raw: PackedByteArray = before.images[id].duplicate()
		for pass_: int in 2:
			var one: Dictionary = asset if pass_ == 0 or arriving.is_empty() else arriving
			var cells := Assembly.raster(one.play if id == "play" else one.rear.get(id,{"cells":[],"carve":[]}),size)
			var at: Vector2i = from if pass_ == 0 else to
			for i: int in cells.size():
				if cells[i] <= 0: continue
				var n := ((at.y+i/size.x)*width+at.x+i%size.x)*3
				var value := 0 if pass_ == 0 else cells[i]
				raw[n] = value & 255
				raw[n+1] = value >> 8 & 255
				raw[n+2] = value >> 16 & 255
		out[id] = raw
	return out


func history() -> Array:
	return [ui.paint_editor._undo_stack.size(),ui.paint_editor._redo_stack.size(),ui.strata.layer_owner._undo.duplicate(true),ui.strata.layer_owner.document()]


func settled_edit(what: String) -> bool: return await until(func() -> bool: return not ui.paint_editor.busy(),what)


func put_down(at: Vector2i) -> bool:
	smith.corner = at
	smith._stale()
	smith._process(0.01)
	smith.place_now()
	return await settled_edit("put down")


func follows(before: Dictionary, asset: Dictionary, from: Vector2i, to: Vector2i, what: String) -> bool:
	var now := whole()
	var want := ought(before,asset,from,to)
	for id: String in want: check(now.images[id] == want[id],"%s: %s is exactly as it ought to be" % [what,id])
	var by := to-from
	var old: Dictionary = before.structures
	var new: Dictionary = now.structures
	var went := {}
	for row: Dictionary in asset.structures.joins+asset.structures.foreground+asset.structures.regions: went[row.id] = true
	for table: String in ["joins","foreground","regions"]:
		var ok: bool = old[table].size() == new[table].size()
		for i: int in mini(old[table].size(),new[table].size()):
			var row: Dictionary = old[table][i].duplicate(true)
			if went.has(row.id):
				for key: String in ["a","b","box"]:
					if row.has(key):
						row[key][0] += by.x
						row[key][1] += by.y
			for key: String in row: ok = ok and new[table][i].get(key) == row[key]
		check(ok,"%s: %s keep their names, order and links" % [what,table])
	var lamps: Array = before.lights.duplicate(true)
	for lamp: Dictionary in lamps:
		if HOME.has_point(Vector2i(lamp.at[0],lamp.at[1])) and from == HOME.position:
			lamp.at[0] += by.x
			lamp.at[1] += by.y
	return check(now.lights == lamps,"%s: the lamp went along, and no other" % what)


func moved() -> bool:
	var before := whole()
	var then := history()
	select(HOME)
	key(KEY_G)
	if not check(smith.page == "place" and not smith.lifted.is_empty(),"in hand / "+smith._note.text): return false
	var asset: Dictionary = smith.lifted.asset.duplicate(true)
	check(asset.structures.foreground.size() == 1 and asset.lights.size() == 1 and asset.structures.joins.size() == 2,"a hung carrier, its ties and its lamp")
	# It still stands there while it is carried about, and when it is let go.
	show(Rect2i(440,390,420,236))
	await frames(6)
	move(Vector2i(660,500))
	move(Vector2i(640,490))
	await frames(4)
	same(before,"in hand")
	key(KEY_ESCAPE)
	check(smith.page == "select" and smith.lifted.is_empty() and smith.piece.is_empty(),"let go")
	same(before,"let go")
	check(history() == then,"let go: no history")
	# One step, somewhere else.
	select(HOME)
	key(KEY_G)
	var to := Vector2i(580,436)
	move(to+Vector2i(64,44))
	check(smith.corner == to and smith.found.conflicts.is_empty(),"it would fit there / %s %s" % [smith.corner,smith.found.get("conflicts")])
	click(to+Vector2i(64,44))
	if not await settled_edit("moved"): return false
	check("Moved" in smith._note.text and ui.paint_editor._undo_stack.size() == then[0]+1,"one step / "+smith._note.text)
	follows(before,asset,HOME.position,to,"moved")
	check(await native(Rect2i(HOME.position,Vector2i(128,89))) == Planes.values(planes.bytes("play",HOME)),"native cells agree where it stood")
	check(await native(Rect2i(to,Vector2i(128,89))) == Planes.values(planes.bytes("play",Rect2i(to,Vector2i(128,89)))),"native cells agree where it stands")
	check(smith.selection.area == Rect2i(to,Vector2i(128,89)),"and is selected there")
	var after := whole()
	if not await step("undo",before): return false
	check(whole().images == before.images,"Undo: every layer as it was")
	if not await step("redo",after): return false
	if not await step("undo",before): return false
	# A little to the side, over its own place.
	for by: Vector2i in [Vector2i(10,3),Vector2i(-9,-2)]:
		select(HOME)
		smith.move_selected()
		if not await put_down(HOME.position+by): return false
		check("Moved" in smith._note.text,"over itself by %s / %s" % [by,smith._note.text])
		follows(before,asset,HOME.position,HOME.position+by,"over itself by %s" % by)
		if not await step("undo",before): return false
	# Turned over on the way.
	select(HOME)
	smith.move_selected()
	smith.mirror = true
	smith._make()
	if not await put_down(to): return false
	var turned: Dictionary = Assembly.turned(asset,0,true).asset
	var now := whole()
	check("Moved" in smith._note.text and now.structures.joins.map(func(j: Dictionary) -> String: return j.id) == before.structures.joins.map(func(j: Dictionary) -> String: return j.id),"mirrored on the way, same names / "+smith._note.text)
	check(now.images == ought(before,asset,HOME.position,to,turned),"mirrored cells, and all else as it was")
	if not await step("undo",before): return false
	# Chosen cells only: what shares the box with them stays.
	select(HOME)
	smith.selection.box(Rect2i(496,290,60,10),-1)
	smith._sync()
	smith.skip = ["background","scripted","effects"]
	smith.pick_up()
	smith.move_selected()
	if not check(not smith.lifted.is_empty(),"part of it in hand / "+smith._note.text): return false
	var some: Dictionary = smith.lifted.asset.duplicate(true)
	if not await put_down(to): return false
	now = whole()
	var want := ought(before,some,HOME.position,to)
	check("Moved" in smith._note.text and now.images == want,"only what was chosen went / "+smith._note.text)
	check(now.images.play != before.images.play and now.structures.regions.size() == before.structures.regions.size()+1,"the ledge that stays keeps its support, and the part that went has one / %d" % now.structures.regions.size())
	# And in native play what was moved still works.
	if not await step("undo",before): return false
	select(HOME)
	smith.move_selected()
	if not await put_down(to): return false
	smith.close()
	return await hangs(asset.structures.foreground[0].id,asset.structures.joins[0].id)


func hangs(carrier: String, tie: String) -> bool:
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	if host.paused: ui.toggle_pause()
	await spend(12)
	check(ui.foreground.state(carrier).phase == "attached","it hangs where it was put")
	check(ctl.structures.cut_join(tie),"cut")
	await spend(40)
	return check(ui.foreground.state(carrier).phase != "attached","and comes down there when cut")


func refused() -> bool:
	var before := whole()
	# Half of it: the map would have to cut something.
	for part: Array in [[Rect2i(496,236,128,63),"hangs from outside"],[Rect2i(496,210,128,20),"holds something outside"]]:
		select(part[0])
		smith.move_selected()
		check(smith.lifted.is_empty() and part[1] in smith._note.text,"refused with a reason / "+smith._note.text)
	select(HOME)
	smith.skip = ["structures"]
	smith.move_selected()
	smith.corner = Vector2i(580,436)
	smith._look()
	check(smith.found.conflicts.any(func(c: Dictionary) -> bool: return "Would cut tie" in c.why),"ties left behind are not cut without a word / %s" % [smith.found.conflicts])
	smith.place_now()
	same(before,"ties left behind")
	smith.cancel()
	# Ground that is taken.
	select(HOME)
	smith.skip = []
	smith.move_selected()
	if not await put_down(Vector2i(60,60)): return false
	check(smith.page == "place" and not smith.found.conflicts.is_empty() and not smith.lifted.is_empty(),"taken ground / "+smith._note.text)
	same(before,"taken ground")
	if not await put_down(HOME.position): return false
	same(before,"where it already stands")
	# The piece itself is changed while it is in hand.
	if not await stroke(Vector2i(560,230)): return false
	var edited := whole()
	if not await put_down(Vector2i(580,436)): return false
	check(smith.lifted.get("gone",false) and smith.found.conflicts.any(func(c: Dictionary) -> bool: return "has changed where it stands" in c.why),"a changed source / %s" % [smith.found.conflicts])
	same(edited,"a changed source")
	smith.cancel()
	if not await step("undo",before): return false
	# Something else is changed while it is in hand: that is no reason to refuse.
	select(HOME)
	smith.move_selected()
	if not await stroke(Vector2i(760,450)): return false
	edited = whole()
	var then := history()
	# The map changes between the click and the writing.
	smith.corner = Vector2i(580,436)
	smith._stale()
	smith._process(0.01)
	check(smith.found.conflicts.is_empty(),"an edit elsewhere does not matter / %s" % [smith.found.conflicts])
	var lamps: Array = ui.strata.placed_lights().duplicate(true)
	var dimmed := lamps.duplicate(true)
	dimmed[0].strength = 0.3
	check(smith.place_now() and ui.strata.set_scenery({"lights":dimmed}),"a lamp is dimmed meanwhile")
	if not await settled_edit("stale"): return false
	check("changed after the preview" in smith._note.text and ui.strata.placed_lights() == dimmed,"a stale plan / "+smith._note.text)
	ui.strata.set_scenery({"lights":lamps})
	same(edited,"a stale plan")
	return check(history() == then and ui.paint_editor.save_allowed(),"a stale plan: histories and revisions")


func late() -> bool:
	var to := Vector2i(580,436)
	var before := whole()
	var then := history()
	# Stopped after the other owners have agreed.
	select(HOME)
	smith.move_selected()
	smith.corner = to
	smith._stale()
	smith._process(0.01)
	check(smith.place_now(),"on its way")
	while ui.paint_editor._planner != null: await process_frame
	ui.paint_editor.cancel()
	if not await settled_edit("stopped"): return false
	if "Moved" in smith._note.text:
		if not await step("undo",before): return false
		ui.paint_editor._redo_stack.clear()
	else:
		same(before,"stopped late")
		check(history() == then,"stopped late: histories and revisions / "+smith._note.text)
	smith.cancel()
	# A body stands where it would go. Only the native World knows, and it is asked last.
	if not check(ui.place("reference_barrel",Vector2(640,446)),"a barrel / "+ui.message): return false
	if not await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0 and host.physical_actor_session != null,"barrel"): return false
	await frames(12)
	before = whole()
	then = history()
	select(HOME)
	smith.skip = ["cast"]
	smith.move_selected()
	if not await put_down(to): return false
	check("body" in smith._note.text and not smith.lifted.is_empty(),"the World refuses last / %s %s" % [smith._note.text,smith.found.get("conflicts")])
	same(before,"refused last")
	check(whole().images == before.images and history() == then,"refused last: every layer, history and revision")
	check(ui.paint_editor.save_allowed(),"and the map can be saved")
	# Still in hand, and good for another place.
	if not await put_down(HOME.position+Vector2i(8,2)): return false
	check("Moved" in smith._note.text,"still good to put down elsewhere / "+smith._note.text)
	return await step("undo",before)
