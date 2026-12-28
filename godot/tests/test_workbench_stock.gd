extends "res://tests/test_workbench_gen_authoring.gd"

## Only reuse the empty Workbench harness, pointer gestures and native
## readback helper. Drive the actual picker, appearance and level commands.
var studio: Control
const TEST_ID := 260
const TEST_FINISH := 82
const EDGE := Vector2i(238,234)
const MIDDLE := Vector2i(224,222)


func surface_sample(frame: Image, x_start: int) -> Vector3:
	var area: Rect2 = host.view_content_rect()
	var origin := Vector2(host.presentation_camera_origin())
	var average := Vector3.ZERO
	for x: int in range(x_start+4,x_start+29):
		for y: int in range(214,231):
			var p := area.position+(Vector2(x,y)+Vector2(0.5,0.5)-origin)*area.size/Vector2(host.current_view_size)
			var pixel := frame.get_pixelv(Vector2i(host._world_view_screen_transform()*p))
			average += Vector3(pixel.r,pixel.g,pixel.b)
	return average/(25.0*17.0)


func idle() -> bool:
	return installed() and not editor.busy() and not editor._current().busy


func choose(text: String) -> bool:
	studio.search.text = text
	studio.search.text_changed.emit(text)
	if studio.palette.item_count < 1: return check(false,"Missing "+text)
	studio.palette.item_selected.emit(0)
	return true


func settle() -> void:
	for frame: int in 7: await process_frame


func exercise() -> bool:
	# Original v1 Assay Hall file, unchanged. Steel Plate with finish 33
	# starts at (41,150). The old packed value is 0x213e.
	var old := preload("res://scripts/workbench_exemplar_maps.gd").read("assay")
	if not check(old.has("cells") and int(old.version)==1,"Read original Assay Hall"): return false
	var offset := (41+150*int(old.extent[0]))*3
	if not check(old.cells.decode_u16(offset)==62 and old.cells[offset+2]==33,"Legacy Steel Plate + finish 33"): return false
	editor = ui.paint_editor
	brush = editor.gen_brush
	var layout: Node = ui.workspace_layout
	if layout.canvas_only: layout.toggle_canvas()
	if layout.preset != "Studio": layout.apply_preset("Studio")
	studio = layout.studio
	studio.show_tools(true)
	studio.set_scene_mode(false)
	studio.show_palette(true)
	if not check(ui.actions.invoke("paint.rectangle"),"Select rectangle"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(139,143),Vector2i(224,150))
	await settle()
	print("PROOF device=",RenderingServer.get_video_adapter_name()," renderer=",RenderingServer.get_current_rendering_method()," native=",_native_sha256," view=",host.current_view_size," channels=",host.render_channels)
	studio.family.select(1)
	studio.family.item_selected.emit(1)
	print("PROOF stock ",studio.palette.item_count," last ",studio.palette.get_item_text(studio.palette.item_count-1) if studio.palette.item_count else "")
	var stock_ids := {}
	for row: int in studio.palette.item_count:
		stock_ids[studio.palette.get_item_metadata(row)] = true
	if not check(studio.palette.item_count == 91 and stock_ids.size() == 91,"91 distinct new stocks"): return false
	for id: int in range(238,329):
		if not check(stock_ids.has(id),"new stock %d is available by ID"%id): return false
	if not choose("260") or not check(editor.material_id == TEST_ID,"ID search"): return false
	studio._select_slot(true)
	if not choose("glacier glass"): return false
	studio._swap()
	var value := CyberMaterialFinish.value(TEST_ID,TEST_FINISH)
	if not check(editor.paint_value()==value and editor.procedural_options.secondary == TEST_ID,"Use finish in B and swap"): return false
	studio.search.clear()
	studio._filter("")
	editor.shelf.compare.button_pressed = true
	await settle()
	await capture("compare-stock")
	editor.shelf.compare.button_pressed = false
	stroke([Vector2i(206,210),EDGE],1)
	if not await until(idle,"Paint the glacier"): return false
	print("PROOF paint ",editor._message," actual ",await read_cell(MIDDLE)," wanted ",value)
	if not check(await read_cell(MIDDLE)==value,"Finish and ID after drawing"): return false
	if not check(editor.undo(),"Undo") or not await until(idle,"Undo receipt"): return false
	if not check(await read_cell(MIDDLE)==0,"Undo clears ID and look"): return false
	if not check(editor.redo(),"Redo") or not await until(idle,"Redo receipt"): return false
	# Pick a coated source into B, then limit the change to that appearance.
	studio._swap()
	if not check(editor.replace_region(Rect2i(206,210,33,25)),"Replace Glacier with plain"): return false
	if not await until(idle,"Refinish receipt"): return false
	if not check(await read_cell(MIDDLE)==TEST_ID,"Replace removes only the finish"): return false
	if not check(editor.undo(),"Undo replacement") or not await until(idle,"Restored coat"): return false
	stroke([Vector2i(244,210),Vector2i(276,234)],1)
	if not await until(idle,"Paint plain control"): return false
	ui._name.text = "Stock-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	saved = Setup._path(ui._name.text)
	if not check(ui.save_setup(),"Save · "+ui.message): return false
	var generation: int = editor._current().generation
	if not check(ui.load_setup(),"Reopen · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation != generation,"Reopened"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(139,143),Vector2i(224,150))
	await settle()
	if not check(await read_cell(MIDDLE)==value and await read_cell(Vector2i(249,222))==TEST_ID,"Coated and plain survive"): return false
	if not ui.actions.invoke("paint.rectangle"): return false
	studio.dropper.button_pressed = true
	studio._pick()
	stroke([MIDDLE,MIDDLE],1)
	if not await until(idle,"Pick cell"): return false
	print("PROOF picked ",editor.paint_value()," ",editor._message)
	if not check(editor.paint_value()==value,"Pick restores material and finish"): return false
	await settle()
	var tex: Texture2D = host.world_shader.get_shader_parameter("current_world_texture")
	var look: Texture2D = host.world_shader.get_shader_parameter("finish_texture")
	if not check(tex!=null and look!=null,"Live material and finish planes available"): return false
	var cell: Color = tex.get_image().get_pixelv(MIDDLE)
	var coat: int = look.get_image().get_pixelv(MIDDLE).r8
	print("PROOF packed ",cell.r8," ",cell.g8," ",cell.b8," finish ",coat)
	if not check((cell.r8 | (cell.b8 << 8)) == TEST_ID and coat == TEST_FINISH,"Live stock and finish"): return false
	await capture("glacier-reopened")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var painted := surface_sample(frame,206)
		var bare := surface_sample(frame,244)
		print("PROOF Glacier and bare mean RGB ",painted," ",bare)
		if not check(painted.z > painted.x and painted.distance_to(bare)>0.05,"Displayed blue coating is distinct from the unpainted stock"): return false
	if not check(editor.commit_cells(PackedInt32Array([239,234,9]),"Ice touches warm side"),"Cold source") or not await until(idle,"Ice laid"): return false
	if not check(ui.step_once(),"Step") or not await until(func() -> bool: return not ui.step_pending and idle(),"Contact complete"): return false
	print("PROOF product ",await read_cell(EDGE))
	if not check(await read_cell(EDGE)==105 and await read_cell(MIDDLE)==value,"Ice sets Frost Block edge to Packed Snow. The core stays coated."): return false
	await capture("glacier-frozen")
	return true
