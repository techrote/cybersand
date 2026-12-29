extends "verify.gd"
# Places every reaction recipe in the real Workbench, compares native cells with the recipe, undoes it,
# then runs one recipe from its own trigger, resets, saves, reopens and compares again.
const Reactions = preload("res://scripts/workbench_reaction_recipes.gd")
var bad := 0
func say(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("RA RECIPE ","ok   " if ok else "FAIL ",what)
func cells(area: Rect2i) -> PackedByteArray:
	var path := OS.get_environment("REACTION_ATLAS_OUT").path_join("r.cells")
	await dump(area,path)
	return last_cells.duplicate()
func same(area: Rect2i, want: PackedInt32Array) -> bool:
	var got_cells := await cells(area)
	if got_cells.size() != want.size(): return false
	for i: int in want.size():
		if got_cells[i] != want[i]: return false
	return true
func quiet() -> void:
	await process_frame
	while wb.paint_editor.busy() or host.simulation_worker.paint_state().busy or wb.busy(true): await process_frame
	await settle(3)
func put(area: Rect2i, id: int) -> bool:
	var rows := PackedInt32Array()
	for y: int in area.size.y:
		for x: int in area.size.x: rows.append_array([area.position.x+x,area.position.y+y,id])
	var ok: bool = wb.paint_editor.commit_cells(rows,"Trigger")
	await quiet()
	return ok
func run() -> void:
	ran_empty = true
	await super.run()
	fold.pressed.emit()
	var editor: Control = wb.paint_editor
	var room := Rect2i(40,60,200,100)
	var before := await cells(room)
	for i: int in Reactions.RECIPES.size():
		var want: Dictionary = Reactions.stamp(i)
		var area := Rect2i(room.position,want.size)
		var chosen: bool = editor.select_recipe(i)
		var placed: bool = editor.paste_at(room.position)
		await quiet()
		say(chosen and placed and await same(area,want.materials),"%s placed %s cells exactly" % [Reactions.RECIPES[i][0],want.materials.size()])
		editor.undo()
		await quiet()
		say(await cells(room) == before,Reactions.RECIPES[i][0]+" undone")
	# the sprinkler from its own trigger: fire in the cup at the left end
	editor.select_recipe(0)
	editor.paste_at(room.position)
	await quiet()
	say(await put(Rect2i(room.position+Vector2i(2,34),Vector2i(8,10)),6),"trigger painted")
	var start := await cells(room)
	wb.step_once()
	await settle(5)
	print("RA RECIPE step tick ",host.latest_snapshot.tick_index)
	await playing(true)
	while int(host.latest_snapshot.tick_index) < 1200 and not host.simulation_worker.has_failed(): await process_frame
	await playing(false)
	await settle(3)
	var after := await cells(Rect2i(room.position,Vector2i(122,48)))
	var n := {}
	for m: int in after: n[m] = int(n.get(m,0))+1
	say(not host.simulation_worker.has_failed(),"World healthy at tick %d" % host.latest_snapshot.tick_index)
	say(int(n.get(26,0)) >= 60,"powder survived: %d cells" % int(n.get(26,0)))
	say(int(n.get(90,0)) >= 4,"beam left charred: %d cells" % int(n.get(90,0)))
	await shot(OS.get_environment("REACTION_ATLAS_OUT").path_join("recipe-sprinkler.png"))
	# save this live arrangement under a new name, reload it, compare materials
	var live := await cells(room)
	wb._name.text = "Quality-recipe-check"
	var saved: bool = wb.save_setup()
	await settle(30)
	print("RA RECIPE save ",saved," ",wb.message)
	while not wb.load_setup(): await process_frame
	await settle(30)
	var again := await cells(room)
	var off := 0
	for i: int in live.size(): off += int(live[i] != again[i])
	print("RA RECIPE reopen differs from live by ",off,", from authored start by ",_diff(start,again))
	print("RA RECIPES DONE failures ",bad)
	quit(0 if bad == 0 else 1)
func _diff(a: PackedByteArray, b: PackedByteArray) -> int:
	var n := 0
	for i: int in a.size(): n += int(a[i] != b[i])
	return n
