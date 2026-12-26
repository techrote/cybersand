
func planes() -> Array: return ui.strata.layer_owner.document().planes.map(func(p: Dictionary) -> Array: return [p.id,p.rectangles])
func rows() -> Array: return ui.applied.edits.duplicate(true)
func quiet() -> bool: return fresh() and host.paused and not ui.paint_editor.busy() and ui._save_block_reason().is_empty()
func name_field() -> LineEdit:
	for l: LineEdit in controls("LineEdit"): if l.text == str(ui._name.text): return l
	return null
func play_author() -> bool:
	await until(func() -> bool: return fresh() and ui.applied.extent[0] == 8192,"the Kettle opens",60000)
	await wait(40)
	var art: Array = planes(); var first := rows()
	# 1. A name of its own and a clean save, from the Scene panel.
	if not await click("Scene"): return false
	var field := name_field()
	if field == null: return say(false,"no field for the start's name in Scene")
	await typed("my-kettle",field); say(str(ui._name.text) == "my-kettle","typing names the start: "+str(ui._name.text))
	if not await click("Save start"): return false
	await until(quiet,"saved"); say("aved" in str(ui.message),"clean copy saved")
	# 2. A material edit: pick, see it, paint, undo, redo.
	if not await click("Paint"): return false
	var seek: LineEdit = null
	for l: LineEdit in controls("LineEdit"): if l.placeholder_text.begins_with("Find material"): seek = l
	await typed("copper",seek); await wait(6); await shot("find")
	var list: ItemList = controls("ItemList").filter(func(l: ItemList) -> bool: return l.item_count > 0 and l.get_window() == root)[0] if not controls("ItemList").is_empty() else null
	if list == null: say(false,"no material list")
	else:
		print("HAND found ",range(list.item_count).map(func(i: int) -> String: return list.get_item_text(i)))
		var r := list.get_item_rect(0); click_at(list.get_global_transform_with_canvas()*(r.position+Vector2(20,r.size.y*0.5))); await wait(6)
	print("HAND material now ",ui.paint_editor.material if "material" in ui.paint_editor else "?")
	await click("Brush"); var a := Vector2(470,250); var b := Vector2(560,250)
	var m := InputEventMouseMotion.new(); m.position = cell(a); m.global_position = m.position; root.push_input(m); await wait(10); await shot("preview")
	await stroke(a,b); await until(quiet,"stroke settles"); await wait(10); await shot("painted")
	var painted := rows(); say(painted != first,"the stroke is in the authored start, %d rows to %d" % [first.size(),painted.size()])
	await key(KEY_Z,true); await until(quiet,"undo settles"); say(rows() == first,"Ctrl+Z takes it back")
	await key(KEY_Y,true); await until(quiet,"redo settles"); say(rows() == painted,"Ctrl+Y brings it again"); await shot("redone")
	# 3. The scenery too: another layer, one stroke, undone with the same key.
	if await click("Scripted"):
		await stroke(Vector2(300,300),Vector2(340,300)); await until(quiet,"scenery settles")
		say(planes() != art,"a stroke on the near scenery"); await shot("scenery")
		await key(KEY_Z,true); await until(quiet,"scenery undo settles"); say(planes() == art,"and Ctrl+Z takes that back")
		await click("Play")
	# 4. Save, spoil it, reopen.
	await click("Scene"); await click("Save start"); await until(quiet,"saved again")
	var kept := rows(); await click("Paint"); await stroke(Vector2(600,250),Vector2(640,250)); await until(quiet,"spoiled"); say(rows() != kept,"spoiled after saving")
	await click("Scene"); var t := Time.get_ticks_msec(); await click("Load"); await until(func() -> bool: return quiet() and rows() == kept,"the saved start is back",40000); print("HAND reopened in ",Time.get_ticks_msec()-t," ms")
	say(rows() == kept and planes() == art,"reopened as saved, scenery too"); await shot("reopened")
	# 5. A test copy, and back.
	var view := [host.camera_origin,host.current_view_size]; t = Time.get_ticks_msec()
	if not await click("Test play"): return false
	await wait(20); await shot("waiting"); await until(func() -> bool: return not ui.test_play.running(),"the test returns",80000)
	print("HAND test took ",Time.get_ticks_msec()-t," ms result ",JSON.stringify(ui.test_play.last_result).left(400)," dialogs ",dialogs())
	await wait(20); await shot("returned"); say(rows() == kept and [host.camera_origin,host.current_view_size] == view and host.paused,"the start, the view and the pause are as they were")
	return true
func guest_author() -> bool:
	note("HAND guest after %d ms renderer " % Time.get_ticks_msec()+str([RenderingServer.get_current_rendering_driver_name()," lit ",ui.lighting.values.on," window ",root.size," actors ",ui.applied.actors.size()," pilot ",ui.pilot_id()," paused ",host.paused," view ",host.current_view_size]))
	await wait(60); await shot("opened")
	if host.paused: await key(KEY_P)
	say(not host.paused,"P plays the copy")
	var at: Vector2 = ui.body_state(ui.pilot_id()).get("position",Vector2.ZERO)
	press(KEY_D,true); await wait(240); press(KEY_D,false); await wait(20)
	say(ui.body_state(ui.pilot_id()).get("position",Vector2.ZERO).x > at.x+30,"D drives: "+str(at)+" to "+str(ui.body_state(ui.pilot_id()).get("position",Vector2.ZERO))); await shot("driven")
	note("HAND guest fps %.0f buttons " % Engine.get_frames_per_second()+str(controls("BaseButton").map(func(b: Control) -> String: return str(b.text)).filter(func(s: String) -> bool: return not s.is_empty()).slice(0,40)))
	return await click("Return")
