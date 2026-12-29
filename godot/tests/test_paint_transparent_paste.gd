extends "res://tests/test_paint_editor_workbench.gd"
## Uses the ordinary mounted PAINT controls and a real native copy, re-read,
## undo and redo. Rendering itself is not scored in headless mode.

func preview(expected: PackedInt32Array) -> void:
	var overlay: Control = editor._overlay
	var ok: bool = overlay._cache_paste(editor.clipboard,editor._transparent_paste.button_pressed)
	check(ok and not overlay._clipboard_bounds_only, "small preview has cell spans")
	var visible := PackedInt32Array()
	visible.resize(8)
	visible.fill(-1)
	for span: Dictionary in overlay._clipboard_spans:
		var region: Rect2i = span.region
		for x: int in range(region.position.x,region.end.x):
			visible[region.position.y*4+x] = span.material
	check(visible == expected, "preview spans match copied IDs and holes")

func author() -> void:
	var fresh := Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	fresh.edits = [[40,40,1,1,58],[42,40,1,1,7],[41,41,1,1,3],[80,80,4,2,28]]
	check(bench.apply(fresh),"fixture setup accepted")
	if not await until(ready,"512 blank with test patches ready"): return
	bench._set_view(Vector2.ZERO,Vector2i(480,270))
	await process_frame
	var target := Rect2i(80,80,4,2)
	var original := PackedInt32Array([28,28,28,28,28,28,28,28])
	var copied := PackedInt32Array([58,0,7,0,0,3,0,0])
	var transparent := PackedInt32Array([58,28,7,28,28,3,28,28])
	await gesture("Select",Vector2i(40,40),Vector2i(43,41))
	check(editor.copy_selection(),"native select and copy")
	await until(settled,"copy completes")
	if not check(editor.clipboard.get("materials") == copied,"copied native packet includes Empty"): return
	editor.select_tool("Paste")
	var toggle: CheckBox = editor._transparent_paste
	check(editor._creative_popup.is_ancestor_of(toggle) and not toggle.button_pressed,"Creative option present, opaque by default")
	preview(copied)
	await gesture("Paste",target.position,target.position)
	check(await capture(target) == copied,"default paste still erases under Empty")
	check(editor.undo(),"undo opaque paste")
	await until(settled,"undo completes")
	check(await capture(target) == original,"restored destination")
	toggle.button_pressed = true
	preview(PackedInt32Array([58,-1,7,-1,-1,3,-1,-1]))
	await gesture("Flip H",target.position,target.position)
	check(await capture(target) == PackedInt32Array([0,7,0,58,0,0,3,0]),"Flip H still stamps Empty with the Play option on")
	check(editor.undo(),"undo transformed stamp")
	await until(settled,"transformed stamp undone")
	await gesture("Paste",target.position,target.position)
	check(await capture(target) == transparent,"transparent paste preserves underlying metal")
	check(editor.clipboard.materials == copied,"copied source still includes every Empty")
	check(editor.undo(),"undo transparent paste")
	await until(settled,"undo completes")
	check(await capture(target) == original,"undo changes only the pasted cells")
	check(editor.redo(),"redo transparent paste")
	await until(settled,"redo completes")
	check(await capture(target) == transparent,"redo restores exact sparse edit")
	toggle.button_pressed = false
	preview(copied)
	toggle.button_pressed = true
	var count: int = editor.completed_actions
	var revision: int = editor._current().revision
	check(editor.paste_at(Vector2i(509,80)),"plan a stamp whose trailing Empty falls out of world")
	await until(settled,"out-of-world attempt returns")
	check("no partial paste" in editor._message and editor._current().revision == revision,"refuse whole footprint including Empty edge")
	await gesture("Select",Vector2i(110,80),Vector2i(113,81))
	check(editor.copy_selection(),"copy an empty region")
	await until(settled,"Empty capture completes")
	check(editor.paste_at(target.position),"plan all-Empty transparent stamp")
	await until(settled,"all-Empty attempt returns")
	check("nothing to place" in editor._message and editor._current().revision == revision,"transparent Empty is a reported no-op")
	check(await capture(target) == transparent,"no hidden erasure or partial changes")
	editor.clipboard.generation -= 1
	check(not editor.paste_at(target.position) and editor.clipboard.is_empty(),"stale generation cannot paste")
	check(editor.completed_actions == count and editor.undo(),"refusals have not added history")
	await until(settled,"post-refusal undo completes")
	check(await capture(target) == original,"undo still targets previous accepted sparse paste")
