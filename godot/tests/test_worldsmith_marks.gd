extends "res://tests/test_worldsmith_stance.gd"
## Tones and openings are remembered. Each is laid on what is there, made again, turned with the
## piece it is on, laid over by another, drawn into by hand, saved, and taken off: and what was
## under it comes back wherever nobody has changed it since. --part=alone|along
const Marks = preload("res://scripts/worldsmith/marks.gd")


func exercise() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var extent := Vector2i(1024,576)
	var setup: Dictionary = preload("res://scripts/workbench_setup.gd").fresh(ui._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = [[0,0,1024,576,ROCK],[40,40,944,480,0]]
	var Layers := preload("res://scripts/depth/workbench_layer_document.gd")
	var doc := Layers.default_document(extent)
	doc.presentation.enabled = true
	if not await open({"setup":setup,"document":Layers.canonical(doc)},"Marks"): return false
	await opened_()
	if part_of(["alone","along"]) == "along": return await along()
	return await alone_()


func opened_() -> void:
	ui.actions.invoke("studio.worldsmith")
	smith = ui.worldsmith
	planes = smith.planes
	show(Rect2i(0,0,1024,576))
	await frames(3)


func cells(id := "play") -> PackedByteArray: return planes.image(id).get_data()
func row(id: String) -> Dictionary: return Groups.find(ui.applied.get("assemblies",[]),id)


func put_stroke(brush: String, path: Array, params := {}) -> Dictionary:
	smith.show_page("brush")
	smith.brushes.choose(brush)
	smith.brushes.recipe.params.merge(params,true)
	draw(path)
	smith._process(0.01)
	if not check(smith.brushes.made.has("asset") and smith.found.get("conflicts",["?"]).is_empty(),"%s may go in / %s %s" % [brush,smith.brushes.made.get("error",""),smith.found.get("conflicts",[]).slice(0,2)]): return {}
	key(KEY_ENTER)
	if not await settled_edit(brush): return {}
	await frames(1)
	return ui.applied.assemblies[-1]


func up_(id: String) -> bool:
	smith.parts_list.choose([id])
	smith.parts_list.rework()
	smith._process(0.01)
	return check(smith.brushes.editing == id and smith.brushes.made.has("asset"),"taken up / %s %s" % [smith._note.text,smith.brushes.made.get("error","")])


func off_(ids: Array) -> bool:
	smith.parts_list.choose(ids)
	if not check(smith.parts_list.take_off(),"off / "+smith._note.text): return false
	return await settled_edit("off")


static func apart(a: PackedByteArray, b: PackedByteArray) -> int:
	var n := 0
	for i: int in range(0,a.size(),3): if a[i] != b[i] or a[i+1] != b[i+1] or a[i+2] != b[i+2]: n += 1
	return n


func alone_() -> bool:
	var wall := await put_stroke("plates",between(Vector2i(140,200),Vector2i(460,200)),{"width":60.0})
	if wall.is_empty(): return false
	var bare := cells()
	var steps: int = ui.paint_editor._undo_stack.size()
	var wear := await put_stroke("wear",between(Vector2i(180,200),Vector2i(420,200)))
	if wear.is_empty(): return false
	check(Marks.is_mark(wear) and wear.masks.is_empty() and wear.parent == wall.id and ui.paint_editor._undo_stack.size() == steps+1,"remembered, on the plates, in one step / %s" % [[wear.title,wear.parent == wall.id]])
	check(Marks.count(wear) == apart(bare,cells()) and Marks.count(wear) > 500,"just the cells it changed / %d" % Marks.count(wear))
	check(smith.parts_list.chosen == [wear.id] and not smith.selection.area.has_area(),"it is held in the list, and nothing is taken in hand with it")
	smith.show_page("select")
	check("cells changed, on “Riveted plates”" in smith._ui.sum.text and smith.parts_list._ui.off.visible,"and says what it is / "+smith._ui.sum.text)
	# Clicks go in from the piece to what was laid on it.
	var laid := Marks.standing(wear)
	var i: int = -1
	for n: int in laid.play.laid.size(): if laid.play.laid[n] > 0 and n > laid.play.laid.size()/2: i = n; break
	var on := Groups.rect(wear).position+Vector2i(i%Groups.rect(wear).size.x,i/Groups.rect(wear).size.x)
	smith.parts_list.at(on,0)
	check(smith.parts_list.chosen == [wall.id],"first the plates")
	smith.parts_list.at(on,0)
	check(smith.parts_list.chosen == [wear.id],"then what is on them")
	# A hand goes over some of it.
	var mine := PackedInt32Array()
	for n: int in range(i,laid.play.laid.size()):
		if laid.play.laid[n] > 0 and mine.size() < 15: mine.append_array([Groups.rect(wear).position.x+n%Groups.rect(wear).size.x,Groups.rect(wear).position.y+n/Groups.rect(wear).size.x,109])
	check(ui.paint_editor.commit_cells(mine,"Paint"),"by hand")
	if not await settled_edit("by hand"): return false
	var by_hand := cells()
	if not up_(wear.id): return false
	check(smith.brushes._old.hand == 5 and "5 cells that changed" in smith._note.text,"five are the hand's / %s %s" % [smith.brushes._old.hand,smith._note.text])
	smith.place_now()
	if not await settled_edit("as it was"): return false
	check(cells() == by_hand,"made again with nothing changed, nothing changes")
	# Other numbers: what it no longer covers is given back, what the hand drew stays.
	if not up_(wear.id): return false
	smith.brushes.recipe.params.width = 24.0
	smith.brushes.recipe.params.runs = 0.0
	smith.brushes.redraw()
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("narrower"): return false
	wear = row(wear.id)
	var held := true
	for n: int in 5: held = held and planes.image("play").get_pixel(mine[n*3],mine[n*3+1]).r8 == 109
	check(held and Marks.count(wear) < apart(bare,by_hand) and apart(bare,cells()) == Marks.count(wear)+5,"narrower, and the rest is as it was before it / %d %d" % [Marks.count(wear),apart(bare,cells())])
	var narrow := cells()
	ui.paint_editor.undo()
	if not await settled_edit("undone"): return false
	check(cells() == by_hand,"one Undo")
	ui.paint_editor.redo()
	if not await settled_edit("redone"): return false
	check(cells() == narrow and row(wear.id) == wear,"one Redo")
	# Another over it, and then the lower one goes.
	var second := await put_stroke("wear",between(Vector2i(300,190),Vector2i(450,205)),{"width":60.0,"density":1.0})
	if second.is_empty(): return false
	if not await off_([wear.id]): return false
	check(row(wear.id).is_empty() and not row(second.id).is_empty(),"the lower one is off, the upper one stands")
	if not await off_([second.id]): return false
	check(apart(bare,cells()) == 5,"and under both of them is what was there, but for the hand's five / %d" % apart(bare,cells()))
	# An opening with bars in it, closed again.
	var whole := cells()
	var rear := cells("scripted")
	var cut := await put_stroke("cutaway",between(Vector2i(220,200),Vector2i(300,200)),{"width":36.0,"bars":1.0})
	if cut.is_empty(): return false
	check(Marks.is_mark(cut) and apart(whole,cells()) > 800,"opened")
	if not await off_([cut.id]): return false
	check(cells() == whole and cells("scripted") == rear,"and closed: every plate and no bar / %d" % apart(whole,cells()))
	# Two at once, then saved and opened.
	var a := await put_stroke("wear",between(Vector2i(180,200),Vector2i(300,200)))
	var b := await put_stroke("veins",between(Vector2i(60,540),Vector2i(400,545)))
	check(b.parent == "","veins in the rock belong to no piece")
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "MarksKept"
	var rows: Array = ui.applied.assemblies.duplicate(true)
	check(ui.save_setup(),"saved / "+str(ui.message))
	if not await open(preload("res://scripts/depth/workbench_layer_document.gd").read_named("MarksKept"),"MarksKept"): return false
	await opened_()
	check(ui.applied.assemblies == rows,"reopened with both")
	if not up_(a.id): return false
	check(smith.brushes._old.hand == 0,"and can be made again")
	key(KEY_ESCAPE)
	if not await off_([a.id,b.id]): return false
	check(cells() == whole,"both off in one step / %d" % apart(whole,cells()))
	# What cannot be read is refused, and nothing goes.
	var bad: Dictionary = a.duplicate(true)
	bad.recipe.under = {}
	check(not Marks.sound(bad.recipe) and Marks.standing(bad).is_empty() and Marks.lifted(bad,planes).kept == 0,"damaged: nothing is given back")
	return failures.is_empty()


func along() -> bool:
	var wall := await put_stroke("plates",between(Vector2i(140,120),Vector2i(360,120)),{"width":40.0})
	if wall.is_empty(): return false
	var bare := cells()
	var wear := await put_stroke("wear",between(Vector2i(170,120),Vector2i(330,120)))
	var worn := Marks.count(wear)
	# Moved and turned, with what is on it.
	smith.parts_list.choose([wall.id])
	smith.move_selected()
	smith.turn(1)
	if not await put_down(Vector2i(600,80)): return false
	check(Marks.count(row(wear.id)) == worn and row(wear.id).recipe.frame.turns == 1 and row(wear.id).parent == wall.id,"it went along / %s" % [row(wear.id).get("area")])
	if not up_(wear.id): return false
	check(smith.brushes._old.hand == 0,"and is known there cell for cell / %d" % smith.brushes._old.hand)
	key(KEY_ESCAPE)
	# A copy has its own.
	smith.parts_list.choose([wall.id])
	smith.copy_in_hand()
	if not check(not smith.piece.is_empty(),"a copy in hand / %s %s %s" % [smith._note.text,smith.page,smith.selection.area]): return false
	smith.turn(1)
	if not await put_down(Vector2i(200,300)): return false
	var twin: Dictionary = ui.applied.assemblies.filter(func(r: Dictionary) -> bool: return Marks.is_mark(r) and r.id != wear.id)[0]
	check(row(twin.parent).title == "Riveted plates" and twin.parent != wall.id and Marks.count(twin) == worn,"the copy is worn too, by a mark of its own")
	var both := cells()
	if not await off_([twin.id]): return false
	check(apart(both,cells()) == worn and Marks.count(row(wear.id)) == worn,"off the copy, and not off the other / %d" % apart(both,cells()))
	# The plates are made again under it: the wear stays where it was, and can still come off.
	if not up_(wall.id): return false
	check(smith.brushes._old.hand == worn,"to the plates the wear is somebody else's / %d" % smith.brushes._old.hand)
	smith.brushes.reseed(0)
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("plates again"): return false
	check(row(wear.id).get("parent","") == wall.id,"still on them")
	if not await off_([wear.id]): return false
	smith.parts_list.choose([wall.id])
	smith.move_selected()
	smith.turn(-1)
	if not await put_down(Groups.rect(wall).position): return false
	check(cells().slice(0,1024*3*200) == bare.slice(0,1024*3*200),"and back where it began it is bare / %d" % apart(cells().slice(0,1024*3*200),bare.slice(0,1024*3*200)))
	# A mechanism worn, then made wider: worn again where it is the same.
	smith.show_page("shelf")
	smith.take_in_hand(smith.Mechanisms.make(smith.Mechanisms.fresh("gate")).asset)
	if not await put_down(Vector2i(420,300)): return false
	var gate: Dictionary = ui.applied.assemblies[-1]
	wear = await put_stroke("wear",between(Vector2i(430,305),Vector2i(470,305)),{"density":1.0})
	if not check(wear.parent == gate.id,"on the gate"): return false
	smith.parts_list.choose([gate.id])
	smith.parts_list.rework()
	smith.tune(0,2.0)
	smith._process(0.01)
	smith.place_now()
	if not await settled_edit("gate again"): return false
	check(row(wear.id).get("parent","") == gate.id and Marks.lifted(row(wear.id),planes).kept == 0,"set otherwise, and still worn / %s" % [Marks.lifted(row(wear.id),planes).kept])
	# The piece goes, and what was on it goes with it.
	smith.parts_list.choose([gate.id])
	smith.clear_selected()
	if not await settled_edit("gone"): return false
	check(row(gate.id).is_empty() and row(wear.id).is_empty(),"cleared, and no mark is left of nothing")
	return failures.is_empty()
