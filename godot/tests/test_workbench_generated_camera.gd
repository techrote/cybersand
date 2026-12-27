extends "res://tests/test_workbench_gen_authoring.gd"
## Use the normal Godot generator, PAINT and offline Parts batch. No route replay.
const Store = preload("res://scripts/workbench_generated_map.gd")
const BAY := Rect2i(294,256,96,64)
const GAP := Vector2i(344,338)
var studio: Control
var dialog: ConfirmationDialog


func settle() -> void:
	for i: int in 8: await process_frame


func report(label: String) -> void:
	print("WORKSHOP_VIEW ",label," ",JSON.stringify({"origin":host.camera_origin,"view":host.current_view_size,
		"pixels":host.view_cell_pixels,"canvas":ui.display.canvas_pixels(),"camera":ui._applied_camera_mode,
		"studio":studio._zoom.text,"selection":editor.selection}))


func install() -> bool:
	if not await until(func() -> bool:
		return dialog._phase=="ready" or dialog._status.text.begins_with("Refused"),"Native proposal"): return false
	if not check(dialog._phase=="ready" and dialog._ready_packet.cells.size()==1024*1024,"Verify 1024² · "+dialog._status.text): return false
	var generation: int = editor._current().generation
	dialog.confirmed.emit()
	dialog.hide()
	if not await until(func() -> bool:
		return idle() and not ui._generated_active.is_empty() and editor._current().generation!=generation,"Install Deepworks"): return false
	await settle()
	return true


func exercise() -> bool:
	# Scripted harnesses default to Fit. Exercise the actual desktop display policy.
	ui.display.start()
	editor = ui.paint_editor
	if not ui.workspace_layout.apply_preset("Studio"): return false
	studio = ui.workspace_layout.studio
	brush = editor.gen_brush
	studio.show_tools(true)
	studio.set_scene_mode(false)
	studio.show_palette(true)
	dialog = ui._generated_dialog
	dialog.open_new()
	if not check(dialog._profile.get_item_text(dialog._profile.selected)=="gen007-deepworks","Discovered Deepworks profile"): return false
	dialog._extent.select(dialog._extent.get_item_index(1024))
	dialog._preview_button.pressed.emit()
	if not await install(): return false
	report("fresh")
	var fresh_step: float = host.view_cell_pixels
	var fresh_centre: Vector2 = host.camera_origin+Vector2(host.current_view_size)*0.5
	if not check(not ui.applied.has("paint_context") and ui._applied_camera_mode==0 and host.camera_origin==Vector2.ZERO,"Ordinary fresh framing"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(160,155),Vector2i(380,270))
	await settle()
	# Cut a machine bay through whatever the discovered recipe placed here.
	editor.select_tool("Eraser")
	for y: int in [272,306,339]:
		stroke([Vector2i(290,y),Vector2i(390,y)],24)
		if not await until(idle,"Clear the site"): return false
	if not check(ui.actions.invoke("paint.gen_brush"),"Choose GEN"): return false
	await settle()
	preset("Glass")
	brush.protect_mode.pressed.emit()
	stroke([GAP-Vector2i(0,9),GAP+Vector2i(0,9)],3)
	brush.add_mode.pressed.emit()
	stroke([Vector2i(290,333),Vector2i(343,338),Vector2i(401,331)],6)
	if not await until(idle,"Generate a glass base"): return false
	if not check(brush.has_candidate() and brush.candidate.masked>0 and brush.accept(true),"Keep protected recipe · "+brush.status.text): return false
	if not await until(idle,"Install the base") or not check(await read_cell(GAP)==0,"Protected opening"): return false
	editor.select_tool("Select")
	stroke([BAY.position,BAY.end-Vector2i.ONE],1)
	if not check(editor.selection==BAY,"Select the flywheel site"): return false
	ui.open_art_batches()
	await settle()
	ui.art_batches.workshop.pressed.emit()
	var panel: Control = editor.review
	if not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Open comparison"): return false
	if not check(panel.batch.mix.brief.role=="Flywheel" and panel.batch.stage(),"Stage offline flywheel"): return false
	if not await until(idle,"Preview") or not check(panel.adopt(),"Adopt flywheel · "+panel.status.text): return false
	if not await until(idle,"Adoption receipt"): return false
	panel.close()
	studio.show_palette(true)
	await settle()
	for i: int in 8:
		if host.view_cell_pixels==2.0: break
		ui.zoom_by(-1 if host.view_cell_pixels<2.0 else 1)
		await settle()
	ui._set_view(Vector2(127.5,136.75),host.current_view_size)
	await settle()
	report("save")
	if not check(host.view_cell_pixels==2.0 and "200%" in studio._zoom.text,"200% whole pixels"): return false
	var origin: Vector2 = host.camera_origin
	var view: Vector2i = host.current_view_size
	var recipe: Dictionary = ui.applied.gen_regions[0].duplicate(true)
	var wheel: Dictionary = ui.applied.art_receipts[0].duplicate(true)
	var placed: Array = wheel.placed[0]
	var hub := BAY.position+Vector2i(placed[0],placed[1])
	var plate := await read_cell(hub)
	if not check(plate==int(placed[4]),"Visible flywheel material"): return false
	await capture("01-deepworks-save")
	ui._name.text = "Wheel-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	saved = Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(saved) and ui.save_setup(),"Save · "+ui.message): return false
	var inner: Dictionary = Store.read_named(ui._name.text)
	if not check(inner.get("generated",false) and inner.setup.has("paint_context"),"Generated start with placement context"): return false
	print("WORKSHOP_FILE ",JSON.stringify(inner.setup.paint_context))
	if not check(inner.setup.paint_context.cell_pixels==2.0,"File stores actual whole-cell magnification"): return false
	var legacy: Dictionary = inner.setup.paint_context.duplicate(true)
	legacy.erase("cell_pixels")
	if not check(ui.PaintContext.valid(legacy,editor.extent()),"Existing paint context remains readable"): return false
	var bad: Dictionary = legacy.duplicate(true)
	bad.cell_pixels = 1.9
	if not check(not ui.PaintContext.valid(bad,editor.extent()),"Reject unsupported magnification"): return false
	ui.set_camera(2)
	editor.selection = Rect2i()
	await settle()
	report("away")
	if not check(ui.load_setup() and dialog.visible,"Load verified recipe · "+ui.message): return false
	if not await install(): return false
	report("reinstalled")
	await capture("02-deepworks-installed")
	if not check(ui.applied.gen_regions[0]==recipe and ui.applied.art_receipts[0]==wheel and editor.selection==BAY,"Exact recipe, flywheel source and selection"): return false
	if not check(await read_cell(GAP)==0 and await read_cell(hub)==plate,"Protected opening and wheel survive regeneration"): return false
	if not check(host.view_cell_pixels==2.0 and "200%" in studio._zoom.text and
			(host.camera_origin+Vector2(host.current_view_size)*0.5).is_equal_approx(origin+Vector2(view)*0.5),
			"200% with the same centre while the location receipt takes space"): return false
	if not check(ui.toggle_save_location(),"Hide the Save receipt"): return false
	await settle()
	report("same canvas")
	await capture("03-deepworks-return")
	if not check(host.view_cell_pixels==2.0 and "200%" in studio._zoom.text and host.current_view_size==view \
			and host.camera_origin.is_equal_approx(origin),"Restored authored placement and magnification"): return false
	if not check(ui.toggle_save_location(),"Show the Save receipt again"): return false
	await settle()
	# The previous file format gave only counts. Test the same old save when
	# the width still identifies the exact step but available height changed.
	ui.set_camera(2)
	await settle()
	ui.PaintContext.restore(ui,legacy)
	await settle()
	if not check(host.view_cell_pixels==2.0,"Pre-existing named view survives the receipt too"): return false
	if not check(ui.toggle_save_location(),"Close the Save receipt"): return false
	await settle()
	# On a new process My starts begins on a broad Classic canvas. At
	# 1600 × 900 it would clip the desired centre before Studio lays out.
	root.size = Vector2i(1600,900)
	if not ui.workspace_layout.apply_preset("Classic"): return false
	await settle()
	if not check(ui.display.canvas_pixels().x>1278.0,"Wide pre-install canvas"): return false
	ui.PaintContext.restore(ui,inner.setup.paint_context)
	await settle()
	report("from classic")
	if not check(host.view_cell_pixels==2.0 and host.current_view_size.x>view.x and
			(host.camera_origin+Vector2(host.current_view_size)*0.5).is_equal_approx(origin+Vector2(view)*0.5),
			"Use the saved centre after the Studio rails narrow the window"): return false
	root.size = Vector2i(1280,720)
	await settle()
	var pilot := Setup.fresh(ui.session_policy(),Vector2i(1024,1024))
	pilot.actors = [Setup.instance("pxf_wisp",1,Vector2(300,200))]
	pilot.selected = 1
	pilot.start_pilot = 1
	pilot.next_id = 2
	var generation: int = editor._current().generation
	if not check(ui.apply(pilot),"Install a pilot start · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"New pilot"): return false
	await settle()
	report("pilot")
	# Wisp instruments reduce the available height. Their resize preserves
	# the centre of the initial frame, moving the origin down by half a HUD.
	var pilot_centre: Vector2 = host.camera_origin+Vector2(host.current_view_size)*0.5
	return check(ui.pilot_id()==1 and ui._applied_camera_mode==0 and pilot_centre.is_equal_approx(fresh_centre) \
		and host.view_cell_pixels==fresh_step and not editor.selection.has_area(),"A pilot start retains ordinary initial framing")
