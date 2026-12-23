extends "verify.gd"
# Looks, end to end, in the real Workbench. FINISH_STEP=paint works through the picker and the
# mouse, then saves; FINISH_STEP=reopen is a fresh process that loads the save and compares.
const Finish = preload("res://scripts/material_finish.gd")
var bad := 0
var out := ""
func say(ok: bool, what: String) -> void:
	bad += int(not ok)
	print("LOOK ","ok   " if ok else "FAIL ",what)
func quiet() -> void:
	await process_frame
	while wb.paint_editor.busy() or host.simulation_worker.paint_state().busy or wb.busy(true): await process_frame
	for i: int in 4: await process_frame
func screen(cell: Vector2i) -> Vector2:
	var c: Rect2 = host.view_content_rect()
	return host._world_view_screen_transform()*(c.position+(Vector2(cell)+Vector2(0.5,0.5)-host.camera_origin)*c.size/Vector2(host.current_view_size))
func mouse(cell: Vector2i, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = screen(cell); e.global_position = e.position; e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed
	root.push_input(e,true)
	await process_frame
func drag(a: Vector2i, b: Vector2i) -> void:
	# A person waits for the last edit to settle before drawing again; so does this.
	if host.paused:
		while not wb.paint_editor._ready_to_author(): await process_frame
	await mouse(a,true)
	for k: int in 5:
		var m := InputEventMouseMotion.new()
		m.position = screen(Vector2i(Vector2(a).lerp(Vector2(b),(k+1)/5.0))); m.global_position = m.position; m.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m,true)
		await process_frame
	await mouse(b,false)
	await quiet()
func pick(material: int, look: int) -> void:
	var list: OptionButton = wb._material
	list.select(list.get_item_index(material)); list.item_selected.emit(list.selected)
	var looks: OptionButton = wb.paint_editor._finish_select
	if look == 0 and not looks.visible: return
	looks.select(looks.get_item_index(look)); looks.item_selected.emit(looks.selected)
func cells(area: Rect2i) -> PackedInt32Array:
	wb.paint_editor.selection = area
	wb.paint_editor.clipboard = {}
	while not wb.paint_editor.copy_selection(): await process_frame
	await quiet()
	return wb.paint_editor.clipboard.materials.duplicate()
func all_are(area: Rect2i, value: int) -> bool:
	for v: int in await cells(area):
		if v != value: return false
	return true
func box(a: Vector2i, size: Vector2i, material: int, look: int = 0) -> void:
	pick(material,look)
	wb.paint_editor.select_tool("Rectangle")
	await drag(a,a+size-Vector2i.ONE)
func run() -> void:
	ran_empty = true
	await super.run()
	out = OS.get_environment("REACTION_ATLAS_OUT")
	fold.pressed.emit()
	panel.visible = false
	wb.set_camera(0)
	wb._set_view(Vector2(20,20),Vector2i(240,135))
	await quiet()
	var editor: Control = wb.paint_editor
	var whole := Rect2i(20,20,240,135)
	if OS.get_environment("FINISH_STEP") == "react":
		await react()
		print("LOOK DONE failures ",bad); quit(mini(bad,1)); return
	if OS.get_environment("FINISH_STEP") == "reopen":
		var want: PackedInt32Array = bytes_to_var(FileAccess.get_file_as_bytes(OS.get_environment("FINISH_WANT")))
		wb._name.text = "Look-check"
		var was: int = host.latest_snapshot.physics_world_generation
		say(wb.load_setup(),"saved scene opens in a fresh process")
		while host.latest_snapshot.physics_world_generation == was or wb.busy(true): await process_frame
		await quiet()
		say(await cells(whole) == want,"every material and look came back")
		say(int(wb.applied.get("material_looks",0)) == Finish.VERSION,"start names its look catalogue")
		wb._set_view(Vector2(20,20),Vector2i(240,135))
		for i: int in 20: await process_frame
		await shot(out.path_join("reopened.png"))
		editor.refresh_kit()
		var mine: Array = editor._kit.filter(func(e: Dictionary) -> bool: return e.name == "Look check")
		say(mine.size() == 1 and mine[0].mine,"reusable stamp is listed on the next launch")
		say(editor.select_kit(editor._kit.find(mine[0])),"stamp selected")
		await drag(Vector2i(200,100),Vector2i(200,100))
		say(await cells(Rect2i(200,100,40,20)) == slice(want,whole,Rect2i(30,30,40,20)),"stamp places the same looks")
		say(host.world_shader.get_shader_parameter("finish_enabled"),"presenter has the look plane")
		# ---- the shipped kit: every file opens, one stamp and one tile go in through the picker
		var shipped: Array = editor._kit.filter(func(e: Dictionary) -> bool: return not e.mine)
		say(shipped.size() >= 20 and shipped.all(func(e: Dictionary) -> bool: return str(e.error).is_empty()),"all %d shipped kit files open" % shipped.size())
		for want_name: String in ["Lamp that stays lit","Board-marked wall"]:
			var at: int = 0
			while editor._kit[at].name != want_name: at += 1
			var entry: Dictionary = editor.Stamps.unpack(editor.Stamps.read(editor._kit[at].path))
			var size: Vector2i = entry.size
			say(editor.select_kit(at),want_name+" selected")
			if editor._kit[at].tile:
				await drag(Vector2i(48,96),Vector2i(143,143))
				var got := await cells(Rect2i(48,96,96,48))
				var same := true
				for y: int in 48:
					for x: int in 96: same = same and got[y*96+x] == entry.materials[(y+96)%size.y*size.x+(x+48)%size.x]
				say(same,"tile repeats across the drag and keeps its looks")
			else:
				await drag(Vector2i(180,30),Vector2i(180,30))
				say(await cells(Rect2i(Vector2i(180,30),size)) == entry.materials,"stamp arrives cell for cell")
		print("LOOK DONE failures ",bad); quit(mini(bad,1)); return
	# ---- fixed structural material: two looks and the default, by mouse
	await box(Vector2i(30,30),Vector2i(20,20),58,1)
	await box(Vector2i(50,30),Vector2i(20,20),58,2)
	await box(Vector2i(70,30),Vector2i(20,20),58)
	say(await all_are(Rect2i(30,30,20,20),Finish.value(58,1)) and await all_are(Rect2i(50,30,20,20),Finish.value(58,2)) and await all_are(Rect2i(70,30,20,20),58),"soot, pale and default concrete sit side by side")
	# ---- condition-bearing control
	await box(Vector2i(110,60),Vector2i(60,5),46,3)
	await box(Vector2i(110,80),Vector2i(60,5),46)
	say(await all_are(Rect2i(110,60,60,5),Finish.value(46,3)) and await all_are(Rect2i(110,80,60,5),46),"tarred and plain oak painted")
	var before := await cells(whole)
	# ---- undo, redo
	await box(Vector2i(30,30),Vector2i(10,10),58,2)
	var changed := await cells(whole)
	editor.undo(); await quiet()
	say(await cells(whole) == before,"undo restores the earlier look")
	editor.redo(); await quiet()
	say(await cells(whole) == changed,"redo returns the later look")
	editor.undo(); await quiet()
	# ---- copy, paste, save as a stamp
	var patch := await cells(Rect2i(30,30,40,20))
	say(editor.save_kit("Look check","Test stamp."),"saved as a reusable stamp")
	editor.select_tool("Paste")
	await drag(Vector2i(30,60),Vector2i(30,60))
	say(await cells(Rect2i(30,60,40,20)) == patch,"copy and paste keep looks")
	# ---- the crucial negative: a look must not haunt its place
	pick(58,0); editor.select_tool("Eraser"); wb._brush.value = 4
	await drag(Vector2i(38,68),Vector2i(38,68))
	say((await cells(Rect2i(38,68,1,1)))[0] == 0,"erased")
	await box(Vector2i(34,64),Vector2i(9,9),58)
	say(await all_are(Rect2i(34,64,9,9),58),"same base painted after erase has the default look")
	await box(Vector2i(50,60),Vector2i(6,6),43)
	await box(Vector2i(50,60),Vector2i(6,6),58)
	say(await all_are(Rect2i(50,60,6,6),58),"same base painted after another material has the default look")
	await box(Vector2i(60,60),Vector2i(6,6),58)
	say(await all_are(Rect2i(60,60,6,6),58),"default painted straight over a look replaces it")
	# ---- fill respects looks
	pick(58,1); editor.select_tool("Fill"); editor.selection = Rect2i(66,30,30,24)
	await drag(Vector2i(80,40),Vector2i(80,40))
	print("LOOK fill message ",wb.paint_editor._message)
	say(await all_are(Rect2i(70,30,20,20),Finish.value(58,1)) and await all_are(Rect2i(50,30,16,20),Finish.value(58,2)),"fill stops at a different look")
	editor.undo(); await quiet()
	await box(Vector2i(100,65),Vector2i(12,12),6)
	await box(Vector2i(100,85),Vector2i(12,12),6)
	# ---- a shipped kit piece: placed, undone, redone, then saved with everything else
	var clear := await cells(whole)
	editor.refresh_kit()
	for want_name: String in ["Rimmed window","Lamp that stays lit"]:
		var at := 0
		while editor._kit[at].name != want_name: at += 1
		var piece: Dictionary = editor.Stamps.unpack(editor.Stamps.read(editor._kit[at].path))
		var spot := Vector2i(182,30) if want_name == "Rimmed window" else Vector2i(182,90)
		var put := Rect2i(spot,piece.size)
		say(editor.select_kit(at),"kit "+want_name+" selected")
		await drag(spot,spot)
		say(await cells(put) == piece.materials,"kit piece arrives cell for cell, looks included")
		editor.undo(); await quiet()
		say(await cells(whole) == clear,"undo removes the kit piece and nothing else")
		editor.redo(); await quiet()
		say(await cells(put) == piece.materials,"redo returns the kit piece")
		clear = await cells(whole)
	var start := await cells(whole)
	FileAccess.open(out.path_join("want.bin"),FileAccess.WRITE).store_buffer(var_to_bytes(start))
	wb._name.text = "Look-check"
	say(wb.save_setup(),"saved · "+wb.message.left(60))
	wb._set_view(Vector2(20,20),Vector2i(240,135))
	for i: int in 20: await process_frame
	await shot(out.path_join("painted.png"))
	# ---- live: burning keeps the look, the product does not inherit it
	for t: int in [150,330,600,1300]:
		await playing(true)
		while int(host.latest_snapshot.tick_index) < t: await process_frame
		await playing(false)
		await quiet()
		for i: int in 12: await process_frame
		await shot(out.path_join("burn-%04d.png" % t))
		var tally := {}
		for v: int in await cells(Rect2i(105,55,70,35)): tally[v] = int(tally.get(v,0))+1
		var stray := 0
		for v: int in tally: stray += int(v > 255 and v != Finish.value(46,3))
		say(stray == 0,"tick %d %s" % [t,JSON.stringify(tally)])
	# burnt ground repainted natively plain
	await box(Vector2i(110,60),Vector2i(60,5),46)
	say(await all_are(Rect2i(110,60,60,5),46),"oak repainted where tarred oak burnt has the default look")
	# ---- live brush
	pick(58,2); editor.select_tool("Brush"); wb._brush.value = 4
	await playing(true)
	await drag(Vector2i(200,40),Vector2i(230,40))
	for i: int in 20: await process_frame
	await playing(false); await quiet()
	say((await cells(Rect2i(215,40,1,1)))[0] == Finish.value(58,2),"brush keeps its look while the World runs")
	say(not host.simulation_worker.has_failed(),"World healthy")
	print("LOOK DONE failures ",bad)
	quit(mini(bad,1))
func slice(all: PackedInt32Array, area: Rect2i, part: Rect2i) -> PackedInt32Array:
	var r := PackedInt32Array()
	for y: int in part.size.y:
		for x: int in part.size.x: r.append(all[(part.position.y-area.position.y+y)*area.size.x+part.position.x-area.position.x+x])
	return r
func react() -> void:
	# One reaction recipe twice: the first gets its trigger, the second is the matched control.
	const Reactions = preload("res://scripts/workbench_reaction_recipes.gd")
	var stamp: Dictionary = Reactions.stamp(0)
	var lit := Rect2i(Vector2i(30,30),stamp.size)
	var control := Rect2i(Vector2i(30,100),stamp.size)
	for area: Rect2i in [lit,control]:
		say(wb.paint_editor.select_recipe(0) and wb.paint_editor.paste_at(area.position),str(Reactions.RECIPES[0][0])+" placed")
		await quiet()
		say(await cells(area) == stamp.materials,"arrives cell for cell")
	pick(6,0); wb.paint_editor.select_tool("Rectangle")
	await drag(lit.position+Vector2i(2,34),lit.position+Vector2i(9,43))
	var start_lit := await cells(lit)
	var start_control := await cells(control)
	say(start_lit != start_control,"only the first has fire in its cup")
	wb._name.text = "React-check"
	say(wb.save_setup(),"saved")
	for run_: int in 2:
		var from: int = host.latest_snapshot.tick_index
		await playing(true)
		while int(host.latest_snapshot.tick_index)-from < 900 and not host.simulation_worker.has_failed(): await process_frame
		await playing(false)
		await quiet()
		var now_lit := await cells(lit)
		var now_control := await cells(control)
		print("LOOK run %d: triggered changed %d cells, control changed %d, powder %d and %d" % [run_+1,differ(start_lit,now_lit),differ(start_control,now_control),now_lit.count(26),now_control.count(26)])
		say(differ(start_lit,now_lit) > 60 and now_lit.count(26) >= 60,"the triggered copy reacted")
		say(now_control.count(26) == start_control.count(26) and differ(start_control,now_control)*4 < differ(start_lit,now_lit),"the control did not")
		say(not host.simulation_worker.has_failed(),"World healthy")
		for i: int in 12: await process_frame
		await shot(out.path_join("react-%d.png" % run_))
		var was: int = host.latest_snapshot.physics_world_generation
		while not wb.load_setup(): await process_frame
		while host.latest_snapshot.physics_world_generation == was or wb.busy(true): await process_frame
		await quiet()
		say(await cells(lit) == start_lit and await cells(control) == start_control,"reset restores both exactly")
func differ(a: PackedInt32Array, b: PackedInt32Array) -> int:
	var n := 0
	for i: int in a.size(): n += int(a[i] != b[i])
	return n
