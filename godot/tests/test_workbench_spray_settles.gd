extends "res://tests/test_workbench_session_lifetime.gd"

## A start opened after a boating one gives the World its former spray back. The World's answer has
## to be read while the author goes on drawing: nobody pauses so that a Save may be allowed.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")


func exercise() -> bool:
	if not check(ui.ensure_strata().load_document(Maps.make(Maps.read("greenglass"),ui._liquids.bridge.default_liquid_policy())),"open / "+ui.message): return false
	if not await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0,"opened"): return false
	check(ui.pixelboats.pending(),"the former spray is still owed to the new World")
	# One edit straight after another, so that no frame finds the Workbench at rest.
	var edits := 0
	var began := Time.get_ticks_msec()
	while ui.pixelboats.pending() and Time.get_ticks_msec()-began < 6000:
		if not ui.paint_editor.busy():
			if not ui.paint_editor.commit_cells(PackedInt32Array([300+edits%40,200,62 if edits%80 < 40 else 0]),"Paint"): break
			edits += 1
		await process_frame
	check(edits > 0 and not ui.pixelboats.pending(),"answered while drawing went on / %d edits in %d ms" % [edits,Time.get_ticks_msec()-began])
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"the last edit"): return false
	ui._name.text = "spray-settles"
	check(ui.save_setup(),"and Save is allowed at once / "+ui.message)
	return true
